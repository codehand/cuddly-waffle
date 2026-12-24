import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/history_model.dart';
import 'package:cuddly_waffle/ui/history_strings.dart';

import 'support/sample_days.dart';
import 'support/sample_history.dart';

void main() {
  /// Midnight [days] before 23 December 2026, plus a time.
  DateTime ago(int days, [int hour = 0, int minute = 0]) =>
      DateTime(2026, 12, 23 - days, hour, minute);

  String text(List<dynamic> parts) =>
      parts.map((part) => part.text as String).join();

  group('stored working time', () {
    StoredDay stored(Duration work, {bool mayBeOld = true, int hours = 8}) =>
        StoredDay.fromStorage(
          score: 60,
          work: work,
          total: Duration(hours: hours),
          distracting: Duration.zero,
          mayBeOld: mayBeOld,
        );

    test('of zero is unknown, not none', () {
      expect(stored(Duration.zero).work, isNull);
      expect(stored(Duration.zero, mayBeOld: false).work, isNull);
      expect(stored(Duration.zero).total, const Duration(hours: 8));
    });

    test('of a few minutes is unknown when an old version wrote it', () {
      const finder = Duration(minutes: 4);
      expect(stored(finder).work, isNull);
      expect(stored(finder, mayBeOld: false).work, finder);
      expect(stored(const Duration(hours: 2)).work, const Duration(hours: 2));
    });

    test('of more than a day is impossible', () {
      expect(stored(const Duration(hours: 30), hours: 31).work, isNull);
      expect(stored(const Duration(hours: 30), hours: 31).total, isNull);
    });
  });

  group('history', () {
    test('takes the records while they are complete', () {
      final past = history(
        records: [usage('Orca', ago(3, 9), ago(3, 12))],
        scores: [storedScore(ago(3, 18), score: 61)],
      );
      final facts = past.of(ago(3, 23));
      expect(facts.work, const Duration(hours: 3));
      expect(facts.score, 61);
    });

    test('does not trust a day whose morning was removed', () {
      final stored = storedScore(
        ago(30, 18),
        score: 61,
        work: const Duration(hours: 5),
        total: const Duration(hours: 7),
      );
      final evening = usage('Orca', ago(30, 16), ago(30, 17));
      final cut = history(records: [evening], scores: [stored]).of(ago(30));
      expect(cut.summary, isNull);
      expect(cut.work, const Duration(hours: 5));

      // All of it is still there when nothing was removed yet.
      final whole = history(
        records: [usage('Orca', ago(30, 9), ago(30, 16)), evening],
        scores: [stored],
      ).of(ago(30));
      expect(whole.work, const Duration(hours: 8));

      // Without a stored total there is nothing better than the records.
      expect(history(records: [evening]).of(ago(30)).summary, isNotNull);

      // An inflated total from an old version changes nothing within 30 days.
      final recent = history(
        records: [usage('Orca', ago(29, 16), ago(29, 17))],
        scores: [storedScore(ago(29, 18), score: 61)],
      ).of(ago(29));
      expect(recent.summary, isNotNull);
    });

    test('steps over days without data', () {
      final past = history(
        records: [usage('Orca', ago(5, 9), ago(5, 12))],
        scores: [storedScore(ago(40, 18), score: 61)],
      );
      expect(past.firstDay, ago(40));
      expect(past.before(ago(0)), ago(5));
      expect(past.before(ago(5)), ago(40));
      expect(past.before(ago(40)), isNull);
      expect(past.after(ago(40)), ago(5));
      expect(past.after(ago(5)), ago(0), reason: 'today, even when empty');
      expect(past.after(ago(0)), isNull);
      expect(history().firstDay, ago(0));
    });

    test('ignores days in the future', () {
      final past = history(records: [usage('Orca', ago(-2, 9), ago(-2, 12))]);
      expect(past.before(ago(0)), isNull);
      expect(past.after(ago(0)), isNull);
      expect(past.firstDay, ago(0));
    });

    test('keeps finished summaries of days that did not change', () {
      History build(List<AppUsage> records, {History? reuse}) {
        final days = recordsByDay(records);
        return History(
          today: DaySummary.of(
            day: ago(0),
            records: const [],
            groupOf: defaultGroup,
          ),
          records: days,
          stored: const {},
          groupOf: defaultGroup,
          reuse: reuse,
        );
      }

      final one = usage('Orca', ago(1, 9), ago(1, 10));
      final two = usage('Orca', ago(2, 9), ago(2, 10));
      final first = build([one, two]);
      final summaries = [first.of(ago(1)).summary, first.of(ago(2)).summary];
      final more = build([
        one,
        two,
        usage('Orca', ago(2, 11), ago(2, 12)),
      ], reuse: first);
      expect(more.samePastAs(first), isFalse);
      expect(more.of(ago(1)).summary, same(summaries[0]));
      expect(more.of(ago(2)).summary, isNot(same(summaries[1])));
      expect(more.of(ago(2)).work, const Duration(hours: 2));
      expect(build([one, two]).samePastAs(first), isTrue);
    });
  });

  group('peak hours', () {
    PeakHours? peak(List<AppUsage> records) =>
        peakHours(history(records: records).lastDays(7));

    test('come from the exact records', () {
      final result = peak([
        for (final days in [1, 2, 3]) ...[
          // 40 minutes before eleven, an hour and 10 minutes after.
          usage('Orca', ago(days, 10, 20), ago(days, 12, 10)),
          usage('Orca', ago(days, 16), ago(days, 16, 50)),
          // Does not count, however long.
          usage('Safari', ago(days, 13), ago(days, 16)),
        ],
      ])!;
      expect((result.start, result.end), (10, 12));
      expect(result.share, closeTo(100 / 160, 0.0001));
      expect(
        text(HistoryStrings.weekSentence(result, DaysTotal(const []))),
        'Bạn làm việc nhiều nhất từ 10 đến 12 giờ, chiếm 63% cả tuần.',
      );
    });

    test('need three days and five hours of work', () {
      List<AppUsage> days(int count, int minutes) => [
        for (var i = 1; i <= count; i++)
          usage('Orca', ago(i, 9), ago(i, 9, minutes)),
      ];
      expect(peak(days(2, 300)), isNull);
      expect(peak(days(3, 90)), isNull);
      expect(peak(days(3, 100)), isNotNull);
      expect(peak([]), isNull);
    });

    test('agree with the totals on realistic days', () {
      final days = sampleHistory().lastDays(7);
      final result = peakHours(days)!;
      final total = DaysTotal(days).work;
      final inside = days
          .map(
            (facts) =>
                facts.summary
                    ?.appsWithin(
                      TimeSpan(
                        facts.day.add(Duration(hours: result.start)),
                        facts.day.add(Duration(hours: result.end)),
                      ),
                    )
                    .where((app) => app.group == AppGroup.work)
                    .fold(Duration.zero, (sum, app) => sum + app.time) ??
                Duration.zero,
          )
          .fold(Duration.zero, (sum, time) => sum + time);
      expect(result.share, closeTo(inside.inSeconds / total.inSeconds, 0.001));
    });

    test('count use around midnight on its own day', () {
      // Old versions stored a session under the day on which it ended.
      final overMidnight = AppUsage(
        appName: 'Orca',
        executablePath: '',
        startTime: ago(2, 22),
        endTime: ago(1, 1),
        duration: const Duration(hours: 3),
        date: ago(1, 1),
      );
      final result = peak([
        overMidnight,
        for (final days in [3, 4, 5])
          usage('Orca', ago(days, 9), ago(days, 11)),
      ])!;
      expect((result.start, result.end), (9, 11));
      expect(result.share, closeTo(6 / 7, 0.0001));
    });
  });

  group('totals', () {
    test('leave out what is unknown, and say how much that is', () {
      final past = history(
        records: [usage('Orca', ago(1, 9), ago(1, 12))],
        scores: [
          storedScore(ago(1, 18), score: 80),
          storedScore(ago(40, 18), score: 50),
          storedScore(ago(41, 18), score: 60, work: const Duration(hours: 4)),
        ],
      );
      final total = DaysTotal([
        for (final days in [1, 2, 40, 41]) past.of(ago(days)),
      ]);
      expect(total.work, const Duration(hours: 7));
      expect(total.daysWithWorkTime, 2);
      expect(total.daysWithScoreOnly, 1);
      expect(total.averageScore, 63);
      expect(
        text(HistoryStrings.monthSentence(total, isThisMonth: false)),
        '7 giờ làm việc trong 2 ngày.',
      );
      expect(
        HistoryStrings.olderDays(total),
        contains('Có 1 ngày không rõ giờ làm việc.'),
      );
    });

    test('of a month with scores only do not mention work', () {
      final past = history(scores: [storedScore(ago(40, 18), score: 50)]);
      final total = DaysTotal([past.of(ago(40))]);
      expect(
        text(HistoryStrings.monthSentence(total, isThisMonth: false)),
        'Điểm sức khoẻ trung bình là 50.',
      );
      expect(HistoryStrings.facts(past.of(ago(40))), [
        'Dùng máy 7 giờ',
        'Điểm sức khoẻ 50',
      ]);
    });
  });

  test('sentences for past days', () {
    String sentence(int days, Duration? work, Duration? total) => text(
      HistoryStrings.pastDaySentence(
        ago(days),
        ago(0),
        work: work,
        total: total,
      ),
    );
    const hour = Duration(hours: 1);
    expect(
      sentence(1, hour, hour * 3),
      'Hôm qua bạn dành 1 giờ cho công việc, trong 3 giờ dùng máy.',
    );
    expect(
      sentence(2, Duration.zero, hour * 3),
      'Hôm đó bạn không dành thời gian cho công việc, trong 3 giờ dùng máy.',
    );
    expect(sentence(2, null, hour * 3), 'Hôm đó bạn dùng máy 3 giờ.');
    expect(sentence(2, null, null), 'Ngày này chỉ còn điểm sức khoẻ.');
  });

  test('calendar months start on Monday', () {
    final december = monthCells(DateTime(2026, 12, 23));
    expect(december.take(2), [null, DateTime(2026, 12)]);
    expect(december.last, DateTime(2026, 12, 31));
    expect(monthCells(DateTime(2026, 8)), hasLength(5 + 31));
    expect(monthCells(DateTime(2027, 2)).first, DateTime(2027, 2));
    expect(monthCells(DateTime(2028, 2)).last, DateTime(2028, 2, 29));
  });
}
