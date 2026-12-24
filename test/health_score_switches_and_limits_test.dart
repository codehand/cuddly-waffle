import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuddly_waffle/models/app_limit.dart';
import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/models/health_score.dart';
import 'package:cuddly_waffle/services/calendar_service.dart';
import 'package:cuddly_waffle/services/health_score_service.dart';
import 'package:cuddly_waffle/services/storage_service.dart';

import 'support/storage.dart';

/// Tests for issue #10: adherence to limits is only stored when a limit
/// applied, and app switches are real changes from one app to another,
/// rated per active hour.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final service = HealthScoreService.instance;
  final storage = StorageService.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    // StorageService caches its SharedPreferences instance across tests, so
    // reset through the service rather than relying on fresh mock values.
    await clearStorage();
  });

  /// Builds a day of raw usage records from (appName, duration) steps,
  /// starting at [start], with irregular gaps between sessions.
  List<AppUsage> buildDay(
    DateTime start,
    List<(String, Duration)> steps,
  ) {
    final records = <AppUsage>[];
    var clock = start;
    var gapSeconds = 11;
    for (final (appName, duration) in steps) {
      records.add(AppUsage(
        appName: appName,
        executablePath: '/Applications/$appName.app',
        startTime: clock,
        endTime: clock.add(duration),
        duration: duration,
        date: clock,
      ));
      // Irregular, but deterministic, gaps of 11..190 seconds.
      clock = clock.add(duration + Duration(seconds: gapSeconds));
      gapSeconds = (gapSeconds * 3 + 17) % 180 + 11;
    }
    return records;
  }

  /// Aggregates raw records into the per-app daily summaries the tracker
  /// produces, treating back-to-back records of the same app as one session.
  List<DailyAppUsage> aggregate(List<AppUsage> records) {
    final totals = <String, Duration>{};
    final sessions = <String, int>{};
    String? previousApp;
    for (final record in records) {
      totals[record.appName] =
          (totals[record.appName] ?? Duration.zero) + record.duration;
      if (record.appName != previousApp) {
        sessions[record.appName] = (sessions[record.appName] ?? 0) + 1;
      }
      previousApp = record.appName;
    }
    return totals.entries
        .map((entry) => DailyAppUsage(
              appName: entry.key,
              date: records.first.date,
              totalDuration: entry.value,
              sessionCount: sessions[entry.key] ?? 1,
            ))
        .toList();
  }

  group('app switches are real changes between apps', () {
    test('switching between two apps 10 times is stored as 10 switches',
        () async {
      final day = DateTime(2026, 12, 18);
      // A morning alternating between editor and browser, with one session
      // split into two consecutive records (sleep/refresh) that must not
      // count as a switch. Transitions: 10 changes of app across 12 records.
      final records = buildDay(day.add(const Duration(hours: 9, minutes: 7)), [
        ('Code', const Duration(minutes: 13)),
        ('Safari', const Duration(minutes: 4)),
        ('Code', const Duration(minutes: 27)),
        ('Code', const Duration(minutes: 9)), // split, not a switch
        ('Safari', const Duration(minutes: 41)),
        ('Code', const Duration(minutes: 6)),
        ('Safari', const Duration(minutes: 18)),
        ('Code', const Duration(minutes: 11)),
        ('Safari', const Duration(minutes: 3)),
        ('Code', const Duration(minutes: 22)),
        ('Safari', const Duration(minutes: 7)),
        ('Code', const Duration(minutes: 5)),
      ]);
      // Store out of time order: counting must sort by start time.
      final shuffled = List<AppUsage>.from(records)..shuffle(Random(7));
      await storage.saveAppUsage(shuffled);

      final score = await service.calculateHealthScore(day, aggregate(records));

      expect(score.appSwitches, 10);
      // Ordinary data stays intact.
      expect(
        score.totalScreenTime,
        const Duration(minutes: 13 + 4 + 27 + 9 + 41 + 6 + 18 + 11 + 3 + 22 + 7 + 5),
      );
    });

    test('records of other days do not count', () async {
      final day = DateTime(2026, 12, 18);
      final dayBefore = buildDay(
        day.subtract(const Duration(hours: 10)),
        [
          ('Mail', const Duration(minutes: 21)),
          ('Safari', const Duration(minutes: 34)),
        ],
      );
      final theDay = buildDay(day.add(const Duration(hours: 13, minutes: 2)), [
        ('Code', const Duration(minutes: 52)),
        ('Slack', const Duration(minutes: 8)),
        ('Code', const Duration(minutes: 37)),
      ]);
      final dayAfter = buildDay(
        day.add(const Duration(days: 1, hours: 8)),
        [
          ('Safari', const Duration(minutes: 16)),
          ('Mail', const Duration(minutes: 5)),
        ],
      );
      await storage.saveAppUsage([...dayBefore, ...theDay, ...dayAfter]);

      final score = await service.calculateHealthScore(day, aggregate(theDay));

      expect(score.appSwitches, 2);
    });

    test('falls back to an estimate when no per-session records exist',
        () async {
      // Older days may only have the aggregated summaries left.
      final day = DateTime(2026, 11, 2);
      final dailyUsage = [
        DailyAppUsage(
          appName: 'Safari',
          date: day,
          totalDuration: const Duration(minutes: 74),
          sessionCount: 9,
        ),
        DailyAppUsage(
          appName: 'Mail',
          date: day,
          totalDuration: const Duration(minutes: 23),
          sessionCount: 4,
        ),
      ];

      final score = await service.calculateHealthScore(day, dailyUsage);

      // 13 sessions mean at most 12 switches.
      expect(score.appSwitches, 12);
    });
  });

  group('switching warning depends on switches per active hour', () {
    test('a calm full work day with 36 switches is not flagged', () async {
      // The case from the issue: alternating between few apps all day.
      final day = DateTime(2026, 12, 18);
      final steps = <(String, Duration)>[];
      final random = Random(42);
      const apps = ['Code', 'iTerm2', 'Safari'];
      for (var i = 0; i < 37; i++) {
        // Uneven sessions of 4..20 minutes, always changing app: 36 switches.
        steps.add((
          apps[i % apps.length],
          Duration(minutes: 4 + random.nextInt(16), seconds: random.nextInt(60)),
        ));
      }
      final records = buildDay(day.add(const Duration(hours: 8, minutes: 23)), steps);
      await storage.saveAppUsage(records);
      final dailyUsage = aggregate(records);

      final score = await service.calculateHealthScore(day, dailyUsage);

      expect(score.appSwitches, 36);
      // Precondition for the scenario: a long active day, low switch rate.
      final activeHours = score.totalScreenTime.inMinutes / 60.0;
      expect(activeHours, greaterThan(5));
      expect(36 / activeHours, lessThan(30));
      expect(score.factors, isNot(contains('Frequent app switching')));
    });

    test('a sustained high switch rate is flagged', () async {
      final day = DateTime(2026, 12, 18);
      final steps = <(String, Duration)>[];
      final random = Random(17);
      const apps = ['Slack', 'Safari', 'Mail', 'Discord'];
      for (var i = 0; i < 76; i++) {
        // Uneven bursts of 40..160 seconds, always changing app: 75 switches.
        steps.add((
          apps[i % apps.length],
          Duration(seconds: 40 + random.nextInt(121)),
        ));
      }
      final records = buildDay(day.add(const Duration(hours: 14, minutes: 41)), steps);
      await storage.saveAppUsage(records);
      final dailyUsage = aggregate(records);

      final score = await service.calculateHealthScore(day, dailyUsage);

      expect(score.appSwitches, 75);
      // Precondition for the scenario: over an hour active, rate above 30/h.
      final activeHours = score.totalScreenTime.inMinutes / 60.0;
      expect(activeHours, greaterThanOrEqualTo(1));
      expect(75 / activeHours, greaterThanOrEqualTo(30));
      expect(score.factors, contains('Frequent app switching'));
    });

    test('less than one active hour: no warning, component left out',
        () async {
      final day = DateTime(2026, 12, 18);
      final steps = <(String, Duration)>[];
      final random = Random(3);
      const apps = ['Slack', 'Safari'];
      for (var i = 0; i < 21; i++) {
        // A frantic 40-minute burst: 20 switches, but too little active
        // time to judge a rate.
        steps.add((
          apps[i % apps.length],
          Duration(seconds: 60 + random.nextInt(81)),
        ));
      }
      final records = buildDay(day.add(const Duration(hours: 19, minutes: 12)), steps);
      await storage.saveAppUsage(records);
      final dailyUsage = aggregate(records);

      final score = await service.calculateHealthScore(day, dailyUsage);

      expect(score.appSwitches, 20);
      expect(score.totalScreenTime, lessThan(const Duration(hours: 1)));
      expect(score.factors, isNot(contains('Frequent app switching')));
      expect(score.factors, isNot(contains('Good focus on fewer apps')));

      // The switching component is left out, not scored: the remaining
      // components share its weight. Screen time 100 (under 2h),
      // productivity 0 (all time in distracting apps), no applicable limit:
      // (100*0.40 + 0*0.30) / 0.70 = 57.1 -> 57. A placeholder score of 100
      // would have given (40 + 0 + 15) / 0.85 = 65.
      expect(score.score, 57);
    });
  });

  group('adherence to limits is only stored when a limit applied', () {
    test('no limits set: no value stored, weight shared among the rest',
        () async {
      final day = DateTime(2026, 12, 18);
      final records = buildDay(day.add(const Duration(hours: 10, minutes: 19)), [
        ('YouTube', const Duration(minutes: 38)),
        ('Some Unknown App', const Duration(minutes: 29)),
        ('YouTube', const Duration(minutes: 22)),
        ('Some Unknown App', const Duration(minutes: 31)),
      ]);
      await storage.saveAppUsage(records);
      final dailyUsage = aggregate(records);

      final score = await service.calculateHealthScore(day, dailyUsage);

      expect(score.adherenceToLimits, isNull);
      expect(score.toJson().containsKey('adherenceToLimits'), isFalse);
      expect(score.factors, isNot(contains('Poor adherence to app limits')));
      expect(score.factors, isNot(contains('Excellent adherence to limits')));

      // The three remaining components share the weight: screen time 100
      // (120 min), productivity 25 (half the time distracting, none
      // productive), switching 100 (3 switches in 2 hours).
      // (100*0.40 + 25*0.30 + 100*0.15) / 0.85 = 73.5 -> 74.
      expect(score.score, 74);
    });

    test('a limit on an unused app does not produce a value', () async {
      final day = DateTime(2026, 12, 18);
      await storage.saveAppLimits([
        AppLimit(
          appName: 'TikTok',
          dailyLimit: const Duration(minutes: 30),
          isEnabled: true,
          createdAt: DateTime(2026, 11, 1, 18, 44),
        ),
      ]);
      final records = buildDay(day.add(const Duration(hours: 9, minutes: 3)), [
        ('Code', const Duration(minutes: 55)),
        ('Safari', const Duration(minutes: 17)),
      ]);
      await storage.saveAppUsage(records);

      final score =
          await service.calculateHealthScore(day, aggregate(records));

      expect(score.adherenceToLimits, isNull);
    });

    test('an applicable limit produces a measured value', () async {
      final day = DateTime(2026, 12, 18);
      await storage.saveAppLimits([
        AppLimit(
          appName: 'YouTube',
          dailyLimit: const Duration(minutes: 30),
          isEnabled: true,
          createdAt: DateTime(2026, 11, 1, 18, 44),
        ),
      ]);
      final records = buildDay(day.add(const Duration(hours: 20, minutes: 6)), [
        ('YouTube', const Duration(minutes: 38)),
        ('Safari', const Duration(minutes: 11)),
        ('YouTube', const Duration(minutes: 22)),
      ]);
      await storage.saveAppUsage(records);

      final score =
          await service.calculateHealthScore(day, aggregate(records));

      // 60 minutes used against a 30-minute limit: adherence 0.5.
      expect(score.adherenceToLimits, closeTo(0.5, 0.0001));
      expect(score.toJson()['adherenceToLimits'], closeTo(0.5, 0.0001));
    });
  });

  group('older records still load', () {
    test('a record with adherenceToLimits 0.75 loads as stored', () async {
      // Exactly what older versions wrote.
      final oldJson = {
        'date': DateTime(2025, 7, 14).millisecondsSinceEpoch,
        'score': 71,
        'mood': 'content',
        'factors': ['Normal usage patterns'],
        'totalScreenTime': const Duration(minutes: 233).inMilliseconds,
        'productiveTime': 0,
        'distractingTime': const Duration(minutes: 97).inMilliseconds,
        'appSwitches': 48,
        'adherenceToLimits': 0.75,
      };
      await storage.saveHealthScores([oldJson]);

      final scores = await CalendarService.instance.getHealthScores();

      expect(scores, hasLength(1));
      expect(scores.single.adherenceToLimits, 0.75);
      expect(scores.single.appSwitches, 48);
      expect(scores.single.score, 71);
    });

    test('a record without adherenceToLimits round-trips as null', () async {
      final score = HealthScore(
        date: DateTime(2026, 12, 18),
        score: 74,
        mood: 'content',
        factors: const ['Normal usage patterns'],
        totalScreenTime: const Duration(minutes: 120),
        productiveTime: const Duration(minutes: 40),
        distractingTime: const Duration(minutes: 60),
        appSwitches: 10,
      );
      await CalendarService.instance.addOrUpdateHealthScore(score);

      final reloaded = await storedScoreOf(DateTime(2026, 12, 18));

      expect(reloaded, isNotNull);
      expect(reloaded!.adherenceToLimits, isNull);
      expect(reloaded.appSwitches, 10);
    });
  });
}
