import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/models/health_score.dart';
import 'package:cuddly_waffle/ui/day_controller.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/exact_times.dart';
import 'package:cuddly_waffle/ui/history_model.dart';

import 'support/sample_days.dart';
import 'support/sample_history.dart';

void main() {
  final today = DateTime(2026, 12, 23);
  DateTime ago(int days, [int hour = 0, int minute = 0, int second = 0]) =>
      DateTime(2026, 12, 23 - days, hour, minute, second);

  /// Stores and reads again, as between two launches.
  HealthScore reload(HealthScore score) =>
      HealthScore.fromJson(jsonDecode(jsonEncode(score.toJson())));

  List<HealthScore>? update(
    List<HealthScore> scores,
    List<AppUsage> records, {
    GroupOf groupOf = defaultGroup,
    DateTime? firstDay,
    List<HealthScore> rescored = const [],
  }) => withExactTimes(
    scores,
    records: recordsByDay(records),
    groupOf: groupOf,
    firstDay: firstDay ?? firstWholeDay(today),
    today: today,
    rescored: rescored,
  )?.map(reload).toList();

  // Three hours in Orca, which old versions did not know, a little Finder,
  // which they did, and Chrome.
  final records = [
    oldUsage('Orca', ago(5, 9), ago(5, 12, 0, 7)),
    oldUsage('Finder', ago(5, 12, 0, 7), ago(5, 12, 4)),
    oldUsage('Google Chrome', ago(5, 13), ago(5, 13, 48)),
  ];
  const work = Duration(hours: 3, minutes: 4);
  const total = Duration(hours: 3, minutes: 52);
  final oldJson = oldStoredScore(
    ago(5, 13, 48),
    total: total,
    work: const Duration(minutes: 3, seconds: 53),
  );
  HealthScore old() => HealthScore.fromJson(oldJson);

  test('only the two times and their mark change', () {
    final json = update([old()], records)!.single.toJson();
    expect(json.remove('productiveTime'), work.inMilliseconds);
    expect(
      json.remove('distractingTime'),
      const Duration(minutes: 48).inMilliseconds,
    );
    expect(json.remove('recordedTime'), total.inMilliseconds);
    expect(
      json,
      {...oldJson}
        ..remove('productiveTime')
        ..remove('distractingTime'),
    );
  });

  test('scores of old versions still load and store the same', () {
    expect(old().recordedTime, isNull);
    expect(old().toJson(), oldJson);
  });

  test('nothing is written when nothing differs', () {
    final updated = update([old()], records)!;
    expect(update(updated, records), isNull);
    expect(update([], records), isNull);
    expect(update([old()], []), isNull);
  });

  test('all days come in one list, the others untouched', () {
    final others = [
      storedScore(ago(80, 20), score: 40),
      storedScore(today.add(const Duration(hours: 9)), score: 90),
    ];
    final second = oldUsage('Orca', ago(4, 9), ago(4, 10));
    final result = update(
      [
        others.first,
        old(),
        HealthScore.fromJson(
          oldStoredScore(ago(4, 10), total: const Duration(hours: 1)),
        ),
        others.last,
      ],
      [...records, second, usage('Orca', ago(0, 8), ago(0, 9))],
    )!;
    expect(result.map((score) => score.productiveTime), [
      Duration.zero,
      work,
      const Duration(hours: 1),
      Duration.zero,
    ]);
    expect(result.first.toJson(), others.first.toJson());
    expect(result.last.toJson(), others.last.toJson());
  });

  group('a day is left alone when', () {
    test('its records add up to less than the stored total', () {
      final more = HealthScore.fromJson(
        oldStoredScore(
          ago(5, 20),
          total: total + const Duration(seconds: 1),
          work: const Duration(hours: 5),
        ),
      );
      expect(update([more], records), isNull);
    });

    test('records can have been removed from it', () {
      expect(update([old()], records, firstDay: ago(4)), isNull);
      expect(update([old()], records, firstDay: ago(5)), isNotNull);
    });

    test('some were removed after its times were taken', () {
      // The stored total missed the last session of the day, so it says
      // nothing about the missing morning.
      final evening = usage('Orca', ago(5, 14), ago(5, 23));
      final stored = HealthScore.fromJson(
        oldStoredScore(ago(5, 14), total: total),
      );
      final exact = update([stored], [...records, evening])!;
      expect(exact.single.productiveTime, work + const Duration(hours: 9));
      expect(update(exact, [records.last, evening]), isNull);
    });
  });

  test('a new group can lower a time, also right before the records go', () {
    AppGroup groupOf(String app) =>
        app == 'Orca' ? AppGroup.other : defaultGroup(app);
    final exact = update([old()], records)!;
    // The day is already before the first whole one, but its records still add
    // up to what they did.
    final changed = update(exact, records, groupOf: groupOf, firstDay: ago(4))!;
    expect(
      changed.single.productiveTime,
      const Duration(minutes: 3, seconds: 53),
    );
    expect(changed.single.score, 57);
  });

  test('little or no work is known once it comes from the records', () {
    StoredDay known(HealthScore score) => storedDays([score]).values.single;

    final chrome = usage('Google Chrome', ago(5, 9), ago(5, 16));
    final finder = usage('Finder', ago(5, 17), ago(5, 17, 2));
    HealthScore stored(Duration total, Duration work) => HealthScore.fromJson(
      oldStoredScore(ago(5, 18), total: total, work: work),
    );

    const minutes = Duration(minutes: 2);
    final little = stored(const Duration(hours: 7, minutes: 2), minutes);
    expect(known(little).work, isNull);
    expect(known(update([little], [chrome, finder])!.single).work, minutes);

    final none = stored(const Duration(hours: 7), Duration.zero);
    expect(known(none).work, isNull);
    expect(known(update([none], [chrome])!.single).work, Duration.zero);
  });

  test('a new score goes only to a whole day', () {
    final better = storedScore(
      ago(5, 12),
      score: 88,
      total: total,
      adherence: null,
    );
    final result = update([old()], records, rescored: [better])!.single;
    expect(result.score, 88);
    expect(result.productiveTime, work);
    expect(result.recordedTime, total);
    expect(
      update([old()], records, rescored: [better], firstDay: ago(4)),
      isNull,
    );
    // A day with records but without a score gets its first one.
    expect(update([], records, rescored: [better])!.single.score, 88);
  });

  test('a whole month looks the same after its records are gone', () {
    // An app the user moved, and one session that the last score of a day did
    // not see any more.
    AppGroup groupOf(String app) => switch (app) {
      'Slack' => AppGroup.work,
      'Finder' => AppGroup.other,
      _ => defaultGroup(app),
    };
    final records = sampleRecords()
        .where((record) => record.startTime.isAfter(ago(29)))
        .toList();
    final byDay = recordsByDay(records);
    final scores = [
      for (final MapEntry(key: day, value: ofDay) in byDay.entries)
        if (day != today)
          HealthScore.fromJson(
            oldStoredScore(
              day.add(const Duration(hours: 17)),
              total: sumOf(
                appTotals(ofDay.take(ofDay.length - 1), groupOf: defaultGroup),
              ),
            ),
          ),
    ];
    final updated = update(scores, records, groupOf: groupOf)!;
    final before = history(records: records, scores: updated, groupOf: groupOf);
    final after = history(scores: updated, groupOf: groupOf);
    var days = 0;
    for (final day in byDay.keys.where((day) => day != today)) {
      final shown = before.of(day);
      final left = after.of(day);
      expect(shown.summary, isNotNull);
      expect(left.summary, isNull);
      expect(left.work, shown.work, reason: '$day');
      expect(left.total, shown.total, reason: '$day');
      expect(
        left.stored!.distracting,
        shown.summary!.timeIn(AppGroup.distracting),
      );
      expect(left.score, shown.score);
      days++;
    }
    expect(days, greaterThan(20));
  });

  test('the first whole day follows the last removal', () {
    expect(firstWholeDay(today), ago(29));
    expect(firstWholeDay(ago(4, 23, 59)), ago(33));
  });
}
