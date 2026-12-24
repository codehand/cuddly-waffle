import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/ui/day_model.dart';

import 'support/sample_days.dart';

DateTime at(int hour, int minute, [int second = 0]) =>
    DateTime(2026, 12, 23, hour, minute, second);

AppUsage use(String app, DateTime start, int seconds) =>
    usage(app, start, start.add(Duration(seconds: seconds)));

AppGroup groupOf(String app) => switch (app[0]) {
  'w' => AppGroup.work,
  'd' => AppGroup.distracting,
  _ => AppGroup.other,
};

List<DayBlock> blocks(List<AppUsage> records, {DateTime? now}) =>
    buildBlocks(records, day: at(0, 0), groupOf: groupOf, now: now);

void main() {
  group('blocks', () {
    test('take the group with the most time, over several apps', () {
      // Distracting has the longest single record, work the most time.
      expect(
        blocks([
          use('work', at(9, 0), 70),
          use('distraction', at(9, 1, 10), 100),
          use('writing', at(9, 2, 50), 60),
        ]),
        [DayBlock(at(9, 0), at(9, 5), AppGroup.work)],
      );
    });

    test('are shown from a third of their length', () {
      expect(blocks([use('work', at(9, 0), 99)]), isEmpty);
      expect(blocks([use('work', at(9, 0), 100)]), hasLength(1));
      // A third of all use, not of the group that wins.
      expect(blocks([use('work', at(9, 0), 60), use('other', at(9, 2), 45)]), [
        DayBlock(at(9, 0), at(9, 5), AppGroup.work),
      ]);
    });

    test('of the same group are joined, unless there is a gap', () {
      expect(
        blocks([
          use('work', at(9, 0), 600),
          use('writing', at(9, 10), 300),
          use('work', at(9, 20), 300),
          use('distraction', at(9, 25), 300),
        ]),
        [
          DayBlock(at(9, 0), at(9, 15), AppGroup.work),
          DayBlock(at(9, 20), at(9, 25), AppGroup.work),
          DayBlock(at(9, 25), at(9, 30), AppGroup.distracting),
        ],
      );
    });

    test('split a record over the steps it covers', () {
      // Two minutes of the first step, all of the second, two of the third.
      expect(blocks([use('work', at(9, 3), 540)]), [
        DayBlock(at(9, 0), at(9, 15), AppGroup.work),
      ]);
      // Only one minute of the third.
      expect(blocks([use('work', at(9, 3), 480)]), [
        DayBlock(at(9, 0), at(9, 10), AppGroup.work),
      ]);
    });

    test('end at the current time instead of in the future', () {
      final records = [use('work', at(9, 0), 420)];
      expect(blocks(records, now: at(9, 7, 30)).single.end, at(9, 7, 30));
      expect(blocks(records, now: at(9, 40)).single.end, at(9, 10));
    });

    test('keep to the day', () {
      final overMidnight = usage(
        'work',
        DateTime(2026, 12, 22, 23, 50),
        at(0, 10),
      );
      expect(blocks([overMidnight]), [
        DayBlock(at(0, 0), at(0, 10), AppGroup.work),
      ]);
      expect(blocks([use('work', at(23, 50), 1200)]), [
        DayBlock(at(23, 50), DateTime(2026, 12, 24), AppGroup.work),
      ]);
    });

    test('make hundreds of records readable', () {
      final records = busyDay();
      expect(records, hasLength(441));
      expect(
        records.where((r) => r.duration.inSeconds < 30).length,
        greaterThan(441 ~/ 2),
      );
      final shown = buildBlocks(
        records,
        day: sampleDate,
        groupOf: defaultGroup,
      );
      expect(shown.length, inInclusiveRange(15, 50));
      for (var i = 1; i < shown.length; i++) {
        expect(shown[i].start.isBefore(shown[i - 1].end), isFalse);
      }
    });
  });

  group('visible hours', () {
    HourRange hours(List<AppUsage> records, {DateTime? now}) =>
        visibleHours(records, day: at(0, 0), now: now);

    test('are 7 to 20 on an ordinary day', () {
      expect(hours([]), HourRange.standard);
      expect(hours([use('w', at(7, 0), 3600 * 13)]), HourRange.standard);
    });

    test('grow in whole hours with use outside them', () {
      expect(hours([use('w', at(6, 59), 300)]), const HourRange(6, 20));
      expect(hours([use('w', at(19, 59), 61)]), const HourRange(7, 21));
      expect(hours([use('w', at(23, 10), 1200)]), const HourRange(7, 24));
      expect(hours([use('w', at(23, 50), 600)]), const HourRange(7, 24));
      expect(hours(lateDay()), const HourRange(7, 24));
    });

    test('include the current time', () {
      expect(hours([], now: at(21, 15)), const HourRange(7, 22));
      expect(hours([], now: at(5, 15)), const HourRange(5, 20));
      expect(hours([], now: DateTime(2026, 12, 24, 23)), HourRange.standard);
    });

    test('can be shared by several days', () {
      expect(
        const HourRange(6, 20).union(const HourRange(7, 23)),
        const HourRange(6, 23),
      );
    });
  });

  group('totals', () {
    test('come from the records, also from those no block shows', () {
      final summary = DaySummary.of(
        day: at(0, 0),
        records: [use('work', at(9, 0), 40), use('distraction', at(11, 0), 7)],
        groupOf: groupOf,
      );
      expect(summary.blocks, isEmpty);
      expect(summary.timeIn(AppGroup.work), const Duration(seconds: 40));
      expect(summary.timeIn(AppGroup.distracting), const Duration(seconds: 7));
      expect(summary.total, const Duration(seconds: 47));
    });

    test('add up on a realistic day', () {
      final records = busyDay();
      final summary = DaySummary.of(
        day: sampleDate,
        records: records,
        groupOf: defaultGroup,
      );
      final exact = records.fold(Duration.zero, (sum, r) => sum + r.duration);
      expect(summary.total, exact);
      expect(
        AppGroup.values.map(summary.timeIn).reduce((a, b) => a + b),
        exact,
      );
      // The blocks say something else; they must not be used for totals.
      expect(
        summary.blocks.fold(Duration.zero, (sum, b) => sum + b.duration),
        isNot(exact),
      );
    });

    test('list the longest app first, whatever the stored order', () {
      final apps = appTotals([
        use('b', at(9, 0), 10),
        use('a', at(9, 1), 600),
        use('c', at(9, 20), 10),
        use('b', at(9, 30), 900),
      ], groupOf: groupOf);
      expect(apps.map((app) => app.appName), ['b', 'a', 'c']);
      expect(apps.first.sessions, 2);
    });

    test('inside a block count only the part of a record in it', () {
      final summary = DaySummary.of(
        day: at(0, 0),
        records: [use('work', at(8, 58), 240), use('writing', at(9, 2), 60)],
        groupOf: groupOf,
      );
      final apps = summary.appsWithin(TimeSpan(at(9, 0), at(9, 5)));
      expect(apps.map((app) => (app.appName, app.time.inSeconds)), [
        ('work', 120),
        ('writing', 60),
      ]);
    });

    test('leave out other days', () {
      final summary = DaySummary.of(
        day: at(15, 0),
        records: [
          use('work', DateTime(2026, 12, 22, 9), 600),
          use('work', at(9, 0), 60),
          use('work', DateTime(2026, 12, 24), 600),
        ],
        groupOf: groupOf,
      );
      expect(summary.records, hasLength(1));
      expect(summary.total, const Duration(minutes: 1));
    });
  });

  test('time away is a long gap between blocks', () {
    final gaps = awayGaps(
      blocks([
        use('work', at(9, 0), 600),
        use('work', at(9, 35), 600),
        use('work', at(10, 15), 600),
      ]),
    );
    expect(gaps, [TimeSpan(at(9, 45), at(10, 15))]);
  });
}
