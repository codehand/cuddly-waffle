import 'dart:math';
import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/models/health_score.dart';
import 'package:cuddly_waffle/ui/day_controller.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/history_model.dart';

import 'sample_days.dart';

/// Made-up months of use in the form in which they are stored on [sampleDate],
/// 23 December 2026: records of the last 30 days, scores since June, and
/// different versions of the app behind them.

/// Working days with 150 to 441 records, short or missing weekends, one late
/// evening, and the first day already half removed.
List<AppUsage> sampleRecords() {
  final records = <AppUsage>[];
  for (var ago = recordDays; ago > 0; ago--) {
    final day = DateTime(2026, 12, 23 - ago);
    final random = Random(ago * 31);
    if (day.weekday == DateTime.sunday && ago % 2 == 0) continue;
    final isWeekend = day.weekday >= DateTime.saturday;
    final ofDay = isWeekend
        ? sampleDay(
            day,
            seed: ago,
            count: 40 + random.nextInt(50),
            from: 9.4 + random.nextDouble(),
            to: 13.6 + random.nextDouble() * 2,
          )
        : sampleDay(
            day,
            seed: ago,
            count: 150 + random.nextInt(291),
            from: 7.6 + random.nextDouble() * 1.6,
            to: 16.8 + random.nextDouble() * 2.6,
          );
    // Records are removed by the hour: today at 15:20, the ones from before
    // 15:20 thirty days ago are gone.
    records.addAll(
      ago == recordDays
          ? ofDay.where((record) => record.startTime.hour >= 15)
          : ofDay,
    );
  }
  return records..addAll(normalDay());
}

/// A score for every day of use since 9 June. Until 22 December they come
/// from the old version, which knew few work apps.
List<HealthScore> sampleScores() {
  final scores = <HealthScore>[];
  final random = Random(4);
  for (
    var day = DateTime(2026, 6, 9);
    day.isBefore(sampleDate);
    day = startOfNextDay(day)
  ) {
    final isWeekend = day.weekday >= DateTime.saturday;
    if (isWeekend && random.nextDouble() < 0.5) continue;
    final total = Duration(
      minutes: (isWeekend ? 60 : 320) + random.nextInt(260),
      seconds: random.nextInt(60),
    );
    // Nothing recognised, a few minutes of Finder, or a day in Xcode.
    final kind = random.nextInt(10);
    final work = kind < 4
        ? Duration.zero
        : kind < 6
        ? Duration(seconds: 40 + random.nextInt(400))
        : total * (0.35 + random.nextDouble() * 0.4);
    scores.add(
      storedScore(
        day.add(Duration(hours: 17, minutes: random.nextInt(300))),
        score: 38 + random.nextInt(55),
        total: total,
        work: work,
        distracting: (total - work) * 0.4,
      ),
    );
  }
  return scores;
}

/// A score exactly as versions before December 2026 stored it.
Map<String, dynamic> oldStoredScore(
  DateTime date, {
  required Duration total,
  Duration work = Duration.zero,
  Duration distracting = Duration.zero,
}) => {
  'date': date.millisecondsSinceEpoch,
  'score': 57,
  'mood': 'neutral',
  'factors': ['High screen time', 'Frequent app switching'],
  'totalScreenTime': total.inMilliseconds,
  'productiveTime': work.inMilliseconds,
  'distractingTime': distracting.inMilliseconds,
  'appSwitches': 212,
  'adherenceToLimits': 0.75,
};

/// Use as those versions stored it: dated by its end, not by its start.
AppUsage oldUsage(String app, DateTime start, DateTime end) => AppUsage(
  appName: app,
  executablePath: '/Applications/$app.app',
  startTime: start,
  endTime: end,
  duration: end.difference(start),
  date: end,
);

HealthScore storedScore(
  DateTime date, {
  required int score,
  Duration total = const Duration(hours: 7),
  Duration work = Duration.zero,
  Duration distracting = Duration.zero,
  double? adherence = 0.75,
}) => HealthScore(
  date: date,
  score: score,
  mood: 'content',
  factors: const ['Normal usage patterns'],
  totalScreenTime: total,
  productiveTime: work,
  distractingTime: distracting,
  appSwitches: 100,
  adherenceToLimits: adherence,
);

History history({
  List<AppUsage> records = const [],
  List<HealthScore> scores = const [],
  DateTime? now,
  GroupOf groupOf = defaultGroup,
}) {
  final time = now ?? DateTime(2026, 12, 23, 15, 20);
  final days = recordsByDay(records);
  return History(
    today: DaySummary.of(
      day: time,
      records: days[startOfDay(time)] ?? const [],
      groupOf: groupOf,
      now: time,
    ),
    records: days,
    stored: storedDays(scores),
    groupOf: groupOf,
  );
}

History sampleHistory() => history(
  records: sampleRecords(),
  scores: [
    ...sampleScores(),
    storedScore(DateTime(2026, 12, 23, 15), score: 78, adherence: null),
  ],
);
