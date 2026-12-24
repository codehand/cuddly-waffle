/// What the Day, Week and Month views know about a day.
///
/// Pure functions and values, without Flutter imports. The strip draws
/// [DayBlock]s, which are an approximation; every total comes from the exact
/// records instead.
library;

import '../models/app_usage.dart';
import '../models/focus_streak.dart';

/// The three groups an app can belong to.
enum AppGroup { work, distracting, other }

/// Looks up the group of an app by the name it has in the usage records.
typedef GroupOf = AppGroup Function(String appName);

/// The strip shows time in steps of this length.
const Duration blockLength = Duration(minutes: 5);

/// A stretch of time from [start] up to, but not including, [end].
class TimeSpan {
  const TimeSpan(this.start, this.end);

  final DateTime start;
  final DateTime end;

  Duration get duration => end.difference(start);

  bool contains(DateTime time) => !time.isBefore(start) && time.isBefore(end);

  /// How much of [other] lies inside this span.
  Duration overlapWith(TimeSpan other) {
    final from = other.start.isAfter(start) ? other.start : start;
    final to = other.end.isBefore(end) ? other.end : end;
    return to.isAfter(from) ? to.difference(from) : Duration.zero;
  }

  @override
  bool operator ==(Object other) =>
      other is TimeSpan &&
      other.runtimeType == runtimeType &&
      other.start == start &&
      other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}

/// One coloured piece of the strip.
class DayBlock extends TimeSpan {
  const DayBlock(super.start, super.end, this.group);

  final AppGroup group;

  @override
  bool operator ==(Object other) =>
      super == other && other is DayBlock && other.group == group;

  @override
  int get hashCode => Object.hash(super.hashCode, group);

  @override
  String toString() => 'DayBlock(${group.name}, $start, $end)';
}

/// A focus session, finished, running or planned, as the strip shows it.
class StripSession extends TimeSpan {
  const StripSession(super.start, super.end, {required this.type, this.score});

  final FocusType type;

  /// 0 to 100, or null when the session has no score.
  final int? score;

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is StripSession &&
      other.type == type &&
      other.score == score;

  @override
  int get hashCode => Object.hash(super.hashCode, type, score);
}

/// The exact time spent in one app.
class AppTotal {
  const AppTotal({
    required this.appName,
    required this.group,
    required this.time,
    required this.sessions,
  });

  final String appName;
  final AppGroup group;
  final Duration time;

  /// Number of usage records behind [time].
  final int sessions;
}

/// Whole hours of a day, for example 7 to 20.
class HourRange {
  const HourRange(this.start, this.end)
    : assert(0 <= start && start < end && end <= 24);

  /// What a strip shows on an ordinary day.
  static const HourRange standard = HourRange(7, 20);

  final int start;
  final int end;

  /// The smallest range that covers both, so that several days can share one
  /// axis.
  HourRange union(HourRange other) => HourRange(
    start < other.start ? start : other.start,
    end > other.end ? end : other.end,
  );

  /// These hours on one particular [day].
  TimeSpan on(DateTime day) => TimeSpan(
    DateTime(day.year, day.month, day.day, start),
    DateTime(day.year, day.month, day.day, end),
  );

  @override
  bool operator ==(Object other) =>
      other is HourRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'HourRange($start, $end)';
}

DateTime startOfDay(DateTime time) => DateTime(time.year, time.month, time.day);

/// Built from calendar fields instead of adding 24 hours, which would be
/// wrong on days when the clock changes.
DateTime startOfNextDay(DateTime time) =>
    DateTime(time.year, time.month, time.day + 1);

/// Groups the use in [records] on [day] into blocks for the strip.
///
/// The day is cut into steps of [blockLength]. A step takes the group with
/// the most time in it and is left empty when less than a third of it was
/// used. Neighbouring steps of the same group become one block.
///
/// When [now] falls inside the last block, the block ends there rather than
/// reaching into the future.
List<DayBlock> buildBlocks(
  Iterable<AppUsage> records, {
  required DateTime day,
  required GroupOf groupOf,
  DateTime? now,
}) {
  final dayStart = startOfDay(day);
  final wholeDay = TimeSpan(dayStart, startOfNextDay(day));
  final step = blockLength.inMicroseconds;
  final stepCount = (wholeDay.duration.inMicroseconds / step).ceil();
  final groupCount = AppGroup.values.length;
  final used = List<int>.filled(stepCount * groupCount, 0);

  for (final record in records) {
    final group = groupOf(record.appName).index;
    var from = record.startTime.difference(dayStart).inMicroseconds;
    var to = record.endTime.difference(dayStart).inMicroseconds;
    if (from < 0) from = 0;
    if (to > stepCount * step) to = stepCount * step;
    while (from < to) {
      final index = from ~/ step;
      final stepEnd = (index + 1) * step;
      final pieceEnd = to < stepEnd ? to : stepEnd;
      used[index * groupCount + group] += pieceEnd - from;
      from = pieceEnd;
    }
  }

  final blocks = <DayBlock>[];
  for (var index = 0; index < stepCount; index++) {
    var total = 0;
    var most = 0;
    for (var group = 0; group < groupCount; group++) {
      final time = used[index * groupCount + group];
      total += time;
      if (time > used[index * groupCount + most]) most = group;
    }
    if (total * 3 < step) continue;

    final group = AppGroup.values[most];
    final start = dayStart.add(blockLength * index);
    final end = start.add(blockLength);
    if (blocks.isNotEmpty &&
        blocks.last.group == group &&
        blocks.last.end == start) {
      blocks.last = DayBlock(blocks.last.start, end, group);
    } else {
      blocks.add(DayBlock(start, end, group));
    }
  }

  if (now != null && blocks.isNotEmpty) {
    final last = blocks.last;
    if (now.isAfter(last.start) && now.isBefore(last.end)) {
      blocks.last = DayBlock(last.start, now, last.group);
    }
  }
  return blocks;
}

/// The hours the strip has to show: 07:00 to 20:00, extended in whole hours
/// when there is use outside them, or when it is currently later or earlier.
HourRange visibleHours(
  Iterable<AppUsage> records, {
  required DateTime day,
  DateTime? now,
}) {
  final wholeDay = TimeSpan(startOfDay(day), startOfNextDay(day));
  var first = HourRange.standard.start;
  var last = HourRange.standard.end;

  void cover(DateTime from, DateTime to) {
    if (from.hour < first) first = from.hour;
    final wholeHour =
        to.minute == 0 &&
        to.second == 0 &&
        to.millisecond == 0 &&
        to.microsecond == 0;
    final hour = !to.isBefore(wholeDay.end)
        ? 24
        : (wholeHour ? to.hour : to.hour + 1);
    if (hour > last) last = hour;
  }

  for (final record in records) {
    final used = TimeSpan(record.startTime, record.endTime);
    if (wholeDay.overlapWith(used) == Duration.zero) continue;
    cover(
      used.start.isBefore(wholeDay.start) ? wholeDay.start : used.start,
      used.end,
    );
  }
  if (now != null && wholeDay.contains(now)) cover(now, now);
  return HourRange(first, last);
}

/// Exact time per app, longest first.
///
/// With [within], only the part of each record inside that span counts.
List<AppTotal> appTotals(
  Iterable<AppUsage> records, {
  required GroupOf groupOf,
  TimeSpan? within,
}) {
  final times = <String, Duration>{};
  final sessions = <String, int>{};
  for (final record in records) {
    final time = within == null
        ? record.duration
        : within.overlapWith(TimeSpan(record.startTime, record.endTime));
    if (time <= Duration.zero) continue;
    times[record.appName] = (times[record.appName] ?? Duration.zero) + time;
    sessions[record.appName] = (sessions[record.appName] ?? 0) + 1;
  }
  final totals = [
    for (final entry in times.entries)
      AppTotal(
        appName: entry.key,
        group: groupOf(entry.key),
        time: entry.value,
        sessions: sessions[entry.key]!,
      ),
  ];
  // The name decides between equal times, so the order never jumps around.
  totals.sort((a, b) {
    final byTime = b.time.compareTo(a.time);
    return byTime != 0 ? byTime : a.appName.compareTo(b.appName);
  });
  return totals;
}

/// How many times each app came to the front, from [records] in time order.
///
/// Consecutive records of the same app are one turn: records are split at
/// midnight, after sleep and on refresh, and none of that brings an app to
/// the front again. With [startingIn], only turns whose first record starts
/// inside that span count.
Map<String, int> appOpens(List<AppUsage> records, {TimeSpan? startingIn}) {
  final opens = <String, int>{};
  String? previous;
  for (final record in records) {
    if (record.appName != previous &&
        (startingIn == null || startingIn.contains(record.startTime))) {
      opens[record.appName] = (opens[record.appName] ?? 0) + 1;
    }
    previous = record.appName;
  }
  return opens;
}

/// Adds up [totals], optionally only those of one [group].
Duration sumOf(Iterable<AppTotal> totals, [AppGroup? group]) => totals
    .where((total) => group == null || total.group == group)
    .fold(Duration.zero, (sum, total) => sum + total.time);

/// Gaps of at least [minimum] between neighbouring blocks: time away from the
/// computer in the middle of the day.
List<TimeSpan> awayGaps(
  List<DayBlock> blocks, {
  Duration minimum = const Duration(minutes: 30),
}) => [
  for (var i = 1; i < blocks.length; i++)
    if (blocks[i].start.difference(blocks[i - 1].end) >= minimum)
      TimeSpan(blocks[i - 1].end, blocks[i].start),
];

/// Everything a view needs about the use on one day.
class DaySummary {
  DaySummary._({
    required this.day,
    required this.records,
    required this.blocks,
    required this.apps,
    required this.hours,
    required this.groupOf,
  });

  /// Picks the records of [day] out of [records] and works out the rest. Pass
  /// [now] when the day is today.
  factory DaySummary.of({
    required DateTime day,
    required Iterable<AppUsage> records,
    required GroupOf groupOf,
    DateTime? now,
  }) {
    final date = startOfDay(day);
    // A record belongs to the day in its date field, as everywhere else in
    // the app.
    final ofDay = [
      for (final record in records)
        if (startOfDay(record.date) == date) record,
    ]..sort((a, b) => a.startTime.compareTo(b.startTime));
    return DaySummary._(
      day: date,
      records: ofDay,
      blocks: buildBlocks(ofDay, day: date, groupOf: groupOf, now: now),
      apps: appTotals(ofDay, groupOf: groupOf),
      hours: visibleHours(ofDay, day: date, now: now),
      groupOf: groupOf,
    );
  }

  /// Midnight at the start of the day.
  final DateTime day;

  /// The day's records in time order.
  final List<AppUsage> records;

  /// For drawing only; see [timeIn] and [total] for real numbers.
  final List<DayBlock> blocks;

  /// Exact time per app, longest first.
  final List<AppTotal> apps;

  final HourRange hours;
  final GroupOf groupOf;

  bool get isEmpty => records.isEmpty;

  /// Exact time over all apps.
  Duration get total => sumOf(apps);

  /// Exact time in one group.
  Duration timeIn(AppGroup group) => sumOf(apps, group);

  /// Exact time per app inside [span], longest first.
  List<AppTotal> appsWithin(TimeSpan span) =>
      appTotals(records, groupOf: groupOf, within: span);
}
