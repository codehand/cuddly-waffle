import 'package:flutter_test/flutter_test.dart';

import 'package:cuddly_waffle/models/app_limit.dart';
import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/models/health_score.dart';
import 'package:cuddly_waffle/services/storage_service.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/history_model.dart';

import 'support/storage.dart';
import 'support/whole_app.dart';
import 'ui/support/harness.dart';
import 'ui/support/sample_days.dart';
import 'ui/support/sample_history.dart';

const minute = Duration(minutes: 1);
const hour = Duration(hours: 1);

/// The score of a day whose last session is stored after the last score of
/// the day was made, as it is with every quit.
void main() {
  setUpAll(loadFonts);

  final storage = StorageService.instance;

  Future<List<AppUsage>> recordsOf(DateTime day) async =>
      recordsByDay(await storage.getAppUsage())[startOfDay(day)] ?? const [];

  Duration sum(List<AppUsage> records) =>
      records.fold(Duration.zero, (sum, record) => sum + record.duration);

  /// Every view says the score of a day to screen readers.
  Finder scoreInView(int score) =>
      find.bySemanticsLabel(RegExp('Điểm sức khoẻ $score\\b'));

  /// An hour of work, then Chrome until the app quits. While the day lasts,
  /// the score only knows the work.
  Future<void> workThenChrome(WidgetTester tester, DateTime start) async {
    final app = await WholeApp.start(tester, at: start);
    await app.pass(hour, app: 'Orca');
    await app.pass(minute * 160, app: 'Google Chrome');
    await app.quit();
    final score = (await storedScoreOf(start))!;
    expect(score.score, 100);
    expect(score.totalScreenTime.inMinutes, closeTo(60, 1));
    expect(score.appSwitches, 0);
  }

  /// Screen time 80, a good quarter of it work 41, and hardly any switches
  /// 100, with the weights 40, 30 and 15.
  const wholeScore = 70;

  Future<void> expectWholeDay(DateTime day, {required Duration total}) async {
    final score = (await storedScoreOf(day))!;
    expect(score.score, wholeScore);
    expect(score.mood, 'content');
    expect(score.totalScreenTime, total);
    expect(score.recordedTime, total);
    expect(score.totalScreenTime.inMinutes, closeTo(220, 1));
    expect(score.distractingTime.inMinutes, closeTo(160, 1));
    expect(score.appSwitches, 1);
  }

  for (final (name, start, days) in [
    ('the next day', DateTime(2027, 3, 1, 9), 1),
    ('a week later', DateTime(2027, 3, 9, 9), 7),
  ]) {
    testWidgets('opened again $name, the last session is in the score', (
      tester,
    ) async {
      await workThenChrome(tester, start);

      final app = await WholeApp.reopen(
        tester,
        at: DateTime(2027, 3, start.day + days, 8, 30),
      );

      await expectWholeDay(start, total: sum(await recordsOf(start)));
      await app.go('Tháng');
      expect(scoreInView(wholeScore), findsWidgets);
      expect(scoreInView(100), findsNothing);
      await app.close();
    });
  }

  testWidgets('opened again after the records expired, it is as well', (
    tester,
  ) async {
    final start = DateTime(2027, 3, 20, 9);
    await workThenChrome(tester, start);
    final total = sum(await recordsOf(start));

    final app = await WholeApp.reopen(tester, at: DateTime(2027, 5, 1, 8, 30));

    expect(await recordsOf(start), isEmpty);
    await expectWholeDay(start, total: total);
    await app.close();
  });

  testWidgets('a session over midnight counts until midnight', (tester) async {
    final start = DateTime(2027, 5, 3, 20, 20);
    var app = await WholeApp.start(tester, at: start);
    await app.pass(hour, app: 'Orca');
    await app.pass(minute * 185, app: 'Google Chrome');
    await app.quit();
    app = await WholeApp.reopen(tester, at: DateTime(2027, 5, 4, 9));

    final records = await recordsOf(start);
    expect(records.last.endTime, DateTime(2027, 5, 4));
    await expectWholeDay(start, total: sum(records));
    final after = await recordsOf(DateTime(2027, 5, 4));
    expect(after.first.startTime, DateTime(2027, 5, 4));
    expect(sum(after).inMinutes, 25);
    await app.close();
  });

  testWidgets('the open week and month follow without a restart', (
    tester,
  ) async {
    final start = DateTime(2027, 5, 11, 20, 20);
    final app = await WholeApp.start(tester, at: start);
    await app.pass(hour, app: 'Orca');
    await app.pass(minute * 155, app: 'Google Chrome');
    for (final view in ['Tháng', 'Tuần']) {
      await app.go(view);
      expect(scoreInView(100), findsWidgets, reason: view);
      expect(scoreInView(wholeScore), findsNothing, reason: view);
    }

    await app.passUntil(DateTime(2027, 5, 12, 0, 1));

    // The week was open all the time. The new day has no score yet.
    expect(scoreInView(wholeScore), findsWidgets);
    expect(scoreInView(100), findsNothing);
    await app.go('Tháng');
    expect(scoreInView(wholeScore), findsWidgets);
    expect(scoreInView(100), findsNothing);
    await app.close();
  });

  testWidgets('a day of a single session gets its first score', (tester) async {
    final start = DateTime(2027, 5, 17, 22);
    var app = await WholeApp.start(tester, at: start);
    await app.pass(minute * 25, app: 'Orca');
    await app.quit();
    expect(await storedScoreOf(start), isNull);

    app = await WholeApp.reopen(tester, at: DateTime(2027, 5, 18, 9));
    final score = (await storedScoreOf(start))!;
    expect(score.score, 100);
    expect(score.totalScreenTime, sum(await recordsOf(start)));
    await app.close();
  });

  testWidgets(
    'all other days stay as they were, and nothing is written again',
    (tester) async {
      DateTime ago(int days, int hour) => DateTime(2027, 7, 31 - days, hour);
      final records = <AppUsage>[];
      final before = <int, Map<String, dynamic>>{};

      /// Records from 9 to 14 on the day [days] ago, dated the way the version
      /// did that stored them, and a score that knew [scored] of them.
      void addDay(
        int days, {
        Duration scored = const Duration(hours: 5),
        Duration? recorded = const Duration(hours: 5),
        double? adherence,
        AppUsage Function(String, DateTime, DateTime) usage = usage,
        List<(String, int, int)> left = const [
          ('Orca', 9, 11),
          ('Zalo', 11, 14),
        ],
      }) {
        records.addAll([
          for (final (app, from, to) in left)
            usage(app, ago(days, from), ago(days, to)),
        ]);
        final score = storedScore(
          ago(days, 14),
          score: 50 - days,
          total: scored,
          work: hour * 2,
          adherence: adherence,
        );
        before[days] = {
          ...score.toJson(),
          if (recorded != null) 'recordedTime': recorded.inMilliseconds,
        };
      }

      const late = [('Zalo', 11, 14)];
      addDay(2); // Complete. Since then, groups and limits have changed.
      addDay(3, scored: hour * 5, recorded: null); // The same, not yet marked.
      addDay(4, left: const []);
      addDay(5, scored: hour, left: const [], recorded: null);
      // Without the morning, but more than its score knew.
      addDay(6, scored: hour, left: late);
      addDay(30, scored: hour, left: late, recorded: null);
      // Versions before December 2026, without a limit and with one.
      addDay(7, scored: hour, adherence: 0.75, usage: oldUsage);
      addDay(8, scored: hour, adherence: 0.5, usage: oldUsage, recorded: null);
      // The only one with a wrong score, of this version with a limit.
      addDay(9, scored: hour, adherence: 0.5);

      final app = await WholeApp.start(
        tester,
        at: ago(0, 9),
        records: records..sort((a, b) => a.startTime.compareTo(b.startTime)),
        stored: {
          'health_scores_data': [
            for (final days in before.keys.toList()..sort((a, b) => b - a))
              before[days],
          ],
          'app_classification_overrides': {'Zalo': 'productive'},
          'app_limits_data': [
            AppLimit(
              appName: 'Orca',
              dailyLimit: minute * 10,
              isEnabled: true,
              createdAt: ago(1, 9),
            ).toJson(),
          ],
        },
      );

      Future<Map<int, Map<String, dynamic>>> stored() async => {
        for (final json in await storage.getHealthScores())
          31 - HealthScore.fromJson(json).date.day: json,
      };
      final after = await stored();
      expect(after.keys, unorderedEquals(before.keys));
      for (final days in [4, 5, 6, 30]) {
        expect(after[days], before[days], reason: '$days days ago');
      }
      // Only the times follow the records and the groups, as before.
      for (final days in [2, 3, 7, 8]) {
        expect(after[days], {
          ...before[days]!,
          'productiveTime': (hour * 5).inMilliseconds,
          'recordedTime': (hour * 5).inMilliseconds,
        }, reason: '$days days ago');
      }
      final corrected = HealthScore.fromJson(after[9]!);
      expect(corrected.score, isNot(before[9]!['score']));
      expect(corrected.totalScreenTime, hour * 5);
      expect(corrected.appSwitches, 1);

      // A field this version does not know disappears with any write.
      after[9]!['canary'] = true;
      final scores = [...after.values];
      await storage.saveHealthScores(scores);
      await app.refresh();
      await app.refresh();
      expect(await storage.getHealthScores(), scores);
      await app.close();
    },
  );
}
