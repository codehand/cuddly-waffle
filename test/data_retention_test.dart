import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/models/health_score.dart';
import 'package:cuddly_waffle/services/daily_reset_service.dart';
import 'package:cuddly_waffle/services/macos_app_tracker.dart';
import 'package:cuddly_waffle/services/storage_service.dart';

AppUsage usageRecord(String app, DateTime start, Duration length) {
  final end = start.add(length);
  return AppUsage(
    appName: app,
    executablePath: '/Applications/$app.app',
    startTime: start,
    endTime: end,
    duration: length,
    date: start,
  );
}

HealthScore scoreFor(DateTime date) {
  return HealthScore(
    date: date,
    score: 82,
    mood: 'happy',
    factors: const ['Normal usage patterns'],
    totalScreenTime: const Duration(hours: 3, minutes: 7),
    productiveTime: const Duration(hours: 1, minutes: 41),
    distractingTime: const Duration(minutes: 55),
    appSwitches: 23,
    adherenceToLimits: 0.9,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final storage = StorageService.instance;
  late DateTime now;
  late DateTime earlyToday;
  late String todayStreakKey;

  Future<void> seedStoredData() async {
    // Usage recorded between midnight and the first reset check, with
    // uneven lengths like real sessions.
    await storage.saveAppUsage([
      usageRecord('Safari', earlyToday, const Duration(minutes: 7, seconds: 13)),
      usageRecord('Google Chrome', earlyToday.add(const Duration(minutes: 8)),
          const Duration(minutes: 22, seconds: 41)),
    ]);
    await storage.saveHealthScores([scoreFor(earlyToday).toJson()]);
    await storage.saveData(
      todayStreakKey,
      FocusStreak(
        date: earlyToday,
        currentStreak: 2,
        longestStreak: 4,
        totalFocusTime: const Duration(minutes: 50),
        sessionsCompleted: 2,
        averageProductivity: 0.8,
      ).toJson(),
    );
  }

  Future<void> expectStoredDataIntact() async {
    final usage = await storage.getAppUsage();
    expect(usage, hasLength(2));
    expect(usage.map((u) => u.appName), containsAll(['Safari', 'Google Chrome']));
    final scores = await storage.getHealthScores();
    expect(scores, hasLength(1));
    expect(await storage.getData(todayStreakKey), isNotNull);
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    DailyResetService.resetInstanceForTesting();
    now = DateTime.now();
    earlyToday = DateTime(now.year, now.month, now.day, 0, 11, 27);
    todayStreakKey = 'focus_streak_${now.year}-${now.month}-${now.day}';
    // The storage singleton caches its SharedPreferences instance across
    // tests, so clear the keys this file uses explicitly.
    await storage.saveAppUsage([]);
    await storage.saveHealthScores([]);
    await storage.removeData(todayStreakKey);
    await storage.removeData('last_reset_date');
    await storage.removeData('last_interaction_date');
  });

  tearDown(() {
    DailyResetService.resetInstanceForTesting();
  });

  group('daily reset', () {
    test('a new day keeps usage, health score and focus streak records',
        () async {
      await seedStoredData();
      final yesterday = DateTime(now.year, now.month, now.day - 1, 9, 30);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_reset_date', yesterday.toIso8601String());

      final wasReset =
          await DailyResetService.instance.checkAndResetIfNeeded();

      expect(wasReset, isTrue);
      await expectStoredDataIntact();
    });

    test('the first launch with no stored reset date deletes nothing',
        () async {
      await seedStoredData();

      final wasReset =
          await DailyResetService.instance.checkAndResetIfNeeded();

      expect(wasReset, isTrue);
      await expectStoredDataIntact();
    });

    test('a second check on the same day does not reset again', () async {
      await seedStoredData();
      await DailyResetService.instance.checkAndResetIfNeeded();

      final secondCheck =
          await DailyResetService.instance.checkAndResetIfNeeded();

      expect(secondCheck, isFalse);
      await expectStoredDataIntact();
    });
  });

  group('16-hour cleanup removal', () {
    test('a day with more than 16 hours of usage keeps all its records',
        () async {
      final morning = DateTime(now.year, now.month, now.day, 0, 3, 12);
      await storage.saveAppUsage([
        usageRecord('Safari', morning, const Duration(hours: 6, minutes: 12)),
        usageRecord('Google Chrome',
            morning.add(const Duration(hours: 6, minutes: 20)),
            const Duration(hours: 7, minutes: 3, seconds: 29)),
        usageRecord('Mail', morning.add(const Duration(hours: 13, minutes: 30)),
            const Duration(hours: 5, minutes: 48)),
      ]);

      final stored = await storage.getAppUsage();
      expect(stored, hasLength(3));
      expect(stored.fold<int>(0, (sum, r) => sum + r.duration.inMinutes),
          greaterThan(16 * 60));
    });
  });

  group('write-time validation', () {
    test('refuses a record whose end is before its start', () async {
      final start = DateTime(now.year, now.month, now.day, 10, 0, 3);
      await storage.addAppUsage(AppUsage(
        appName: 'Safari',
        executablePath: '/Applications/Safari.app',
        startTime: start,
        endTime: start.subtract(const Duration(minutes: 3)),
        duration: const Duration(minutes: -3),
        date: start,
      ));

      expect(await storage.getAppUsage(), isEmpty);
    });

    test('keeps a long but valid record', () async {
      final start = DateTime(now.year, now.month, now.day - 2, 1, 14, 9);
      await storage.addAppUsage(
          usageRecord('Google Chrome', start, const Duration(hours: 20)));

      final stored = await storage.getAppUsage();
      expect(stored, hasLength(1));
      expect(stored.single.duration, const Duration(hours: 20));
    });
  });

  group('retention limit', () {
    test('clearOldData removes only records older than 30 days', () async {
      await storage.saveAppUsage([
        usageRecord('Safari', now.subtract(const Duration(days: 31)),
            const Duration(minutes: 14, seconds: 2)),
        usageRecord('Mail', now.subtract(const Duration(days: 5)),
            const Duration(minutes: 9, seconds: 44)),
      ]);

      final tracker = MacOSAppTracker.forTesting(
        runProcess: (_, __) async => throw UnsupportedError('no process'),
      );
      await tracker.clearOldData();

      final remaining = await storage.getAppUsage();
      expect(remaining, hasLength(1));
      expect(remaining.single.appName, 'Mail');
    });

    test('retention and a new record do not overwrite each other', () async {
      await storage.saveAppUsage([
        usageRecord('Safari', now.subtract(const Duration(days: 31)),
            const Duration(minutes: 12, seconds: 9)),
        usageRecord('Mail', now.subtract(const Duration(days: 2)),
            const Duration(minutes: 7, seconds: 21)),
      ]);
      final tracker = MacOSAppTracker.forTesting(
        runProcess: (_, __) async => throw UnsupportedError('no process'),
      );

      // The retention pass and a new session saved at the same moment must
      // both apply: neither write may overwrite the other.
      final retention = tracker.clearOldData();
      final write = storage.addAppUsage(usageRecord(
          'Google Chrome',
          now.subtract(const Duration(hours: 1)),
          const Duration(minutes: 23, seconds: 5)));
      await Future.wait([retention, write]);

      final remaining = await storage.getAppUsage();
      expect(remaining.map((u) => u.appName),
          containsAll(['Mail', 'Google Chrome']));
      expect(remaining.map((u) => u.appName), isNot(contains('Safari')));
      expect(remaining, hasLength(2));
    });
  });
}
