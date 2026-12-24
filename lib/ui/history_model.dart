/// What the Week and Month views and past days know about days other than
/// today.
///
/// Pure functions and values, without Flutter imports, like day_model.dart.
library;

import '../models/app_usage.dart';
import 'day_model.dart';

/// Usage records are kept for this many days. Scores stay for good.
const int recordDays = 30;

/// The numbers that stay stored about a day after its records are gone.
class StoredDay {
  const StoredDay({
    required this.score,
    this.work,
    this.total,
    this.distracting,
    this.isExact = false,
  });

  /// Turns what was stored into what is known.
  ///
  /// With [recorded], the times were taken from the records, which added up to
  /// that much. They are what the interface showed, even when there was hardly
  /// any work or none.
  ///
  /// Before December 2026 the app knew few work apps, so on many days it
  /// stored no working time, or just the few minutes somebody spent in Finder.
  /// Neither says how much was worked, and both count as unknown.
  /// [mayBeOld] tells whether such an old version may have written the day.
  factory StoredDay.fromStorage({
    required int score,
    required Duration work,
    required Duration total,
    required Duration distracting,
    required bool mayBeOld,
    Duration? recorded,
  }) {
    if (recorded != null) {
      return StoredDay(
        score: score,
        work: work,
        // Not the stored total: that was saved for the last time before the
        // day was over and can lack the last session.
        total: recorded,
        distracting: distracting,
        isExact: true,
      );
    }

    Duration? possible(Duration time) =>
        time > Duration.zero && time <= const Duration(days: 1) ? time : null;

    final knownTotal = possible(total);
    var knownWork = possible(work);
    if (knownWork != null && mayBeOld && knownWork * 10 < total) {
      knownWork = null;
    }
    return StoredDay(
      score: score,
      work: knownWork,
      total: knownTotal,
      distracting: possible(distracting),
    );
  }

  final int score;

  /// Null when unknown, which is not the same as none.
  final Duration? work;
  final Duration? total;
  final Duration? distracting;

  /// Whether all times come from the complete records.
  final bool isExact;

  @override
  bool operator ==(Object other) =>
      other is StoredDay &&
      other.score == score &&
      other.work == work &&
      other.total == total &&
      other.distracting == distracting &&
      other.isExact == isExact;

  @override
  int get hashCode => Object.hash(score, work, total, distracting, isExact);
}

/// The first day that still has all of its records when old ones were last
/// removed on [lastRemoval].
///
/// They are removed by the hour, thirty times 24 hours back, so the day before
/// this one may have lost its morning.
DateTime firstWholeDay(DateTime lastRemoval) {
  final latest = startOfNextDay(
    lastRemoval,
  ).subtract(const Duration(days: recordDays));
  final day = startOfDay(latest);
  return day.isBefore(latest) ? startOfNextDay(day) : day;
}

/// What is known about one day.
class DayFacts {
  const DayFacts({required this.day, this.summary, this.stored});

  /// Midnight at the start of the day.
  final DateTime day;

  /// Null when there are no records of the day, or not all of them any more.
  final DaySummary? summary;

  /// Null when no score was stored.
  final StoredDay? stored;

  bool get hasData => summary != null || stored != null;

  int? get score => stored?.score;

  /// Exact while there are records, then as stored. Null when unknown.
  Duration? get work =>
      summary != null ? summary!.timeIn(AppGroup.work) : stored?.work;

  Duration? get total => summary != null ? summary!.total : stored?.total;
}

/// Everything known about today and the days before.
class History {
  /// [today] has to be the summary of today. With [reuse], days that have not
  /// changed keep their finished summaries; pass it only when the groups are
  /// the same as before.
  History({
    required DaySummary today,
    required Map<DateTime, List<AppUsage>> records,
    required Map<DateTime, StoredDay> stored,
    required GroupOf groupOf,
    History? reuse,
  }) : today = today.day,
       _records = records,
       _stored = stored,
       _groupOf = groupOf {
    _facts[this.today] = DayFacts(
      day: this.today,
      summary: today.isEmpty ? null : today,
      stored: stored[this.today],
    );
    if (reuse != null) {
      for (final MapEntry(key: day, value: facts) in reuse._facts.entries) {
        if (day != reuse.today && day != this.today && _sameDay(reuse, day)) {
          _facts[day] = facts;
        }
      }
    }
    _days = {
      ..._records.keys,
      ..._stored.keys,
    }.where((day) => day.isBefore(this.today)).toList()..sort();
  }

  final DateTime today;
  final Map<DateTime, List<AppUsage>> _records;
  final Map<DateTime, StoredDay> _stored;
  final GroupOf _groupOf;
  final Map<DateTime, DayFacts> _facts = {};

  /// Days before today with any data, oldest first.
  late final List<DateTime> _days;

  /// The oldest day with any data, or today.
  DateTime get firstDay => _days.isEmpty ? today : _days.first;

  DayFacts of(DateTime day) {
    final date = startOfDay(day);
    return _facts.putIfAbsent(date, () {
      final records = _records[date];
      final stored = _stored[date];
      return DayFacts(
        day: date,
        summary: records == null || !_isComplete(date, records, stored)
            ? null
            : DaySummary.of(day: date, records: records, groupOf: _groupOf),
        stored: stored,
      );
    });
  }

  /// The last [count] days, today at the end.
  List<DayFacts> lastDays(int count) => [
    for (var ago = count - 1; ago >= 0; ago--)
      of(DateTime(today.year, today.month, today.day - ago)),
  ];

  /// The nearest day with data before [day], or null.
  DateTime? before(DateTime day) {
    final date = startOfDay(day);
    for (final other in _days.reversed) {
      if (other.isBefore(date)) return other;
    }
    return null;
  }

  /// The nearest day with data after [day]. Today always counts as one.
  DateTime? after(DateTime day) {
    final date = startOfDay(day);
    if (!date.isBefore(today)) return null;
    for (final other in _days) {
      if (other.isAfter(date)) return other;
    }
    return today;
  }

  /// Whether the days before today are the same in [other]. Says nothing
  /// about groups.
  bool samePastAs(History other) =>
      today == other.today &&
      _days.length == other._days.length &&
      _days.every((day) => _sameDay(other, day));

  /// Records never change once stored, so their number and total are enough.
  bool _sameDay(History other, DateTime day) {
    final mine = _records[day] ?? const [];
    final theirs = other._records[day] ?? const [];
    return _stored[day] == other._stored[day] &&
        mine.length == theirs.length &&
        _sum(mine) == _sum(theirs);
  }

  /// Of the day whose records are being removed only the later ones are left.
  /// The stored numbers are better then.
  bool _isComplete(DateTime day, List<AppUsage> records, StoredDay? stored) {
    final total = stored?.total;
    if (total == null || !day.isBefore(firstWholeDay(today))) return true;
    if (stored!.isExact) return _sum(records) >= total;
    return _sum(records) + const Duration(minutes: 2) >= total;
  }

  static Duration _sum(List<AppUsage> records) =>
      records.fold(Duration.zero, (sum, record) => sum + record.duration);
}

/// Sorts [records] by the day they belong to.
Map<DateTime, List<AppUsage>> recordsByDay(Iterable<AppUsage> records) {
  final days = <DateTime, List<AppUsage>>{};
  for (final record in records) {
    (days[startOfDay(record.date)] ??= []).add(record);
  }
  return days;
}

/// Two hours in a row, and how much of all work falls into them.
class PeakHours {
  const PeakHours(this.start, this.share);

  static const int length = 2;

  final int start;
  int get end => start + length;

  /// From 0 to 1.
  final double share;
}

/// The two hours with the most work over [days], from the exact records.
///
/// Null with less than three days of work or five hours in total. One busy
/// morning would otherwise pass for a habit.
PeakHours? peakHours(Iterable<DayFacts> days) {
  final perHour = List<int>.filled(24, 0);
  var workDays = 0;
  for (final facts in days) {
    final summary = facts.summary;
    if (summary == null) continue;
    final wholeDay = TimeSpan(summary.day, startOfNextDay(summary.day));
    var worked = false;
    for (final record in summary.records) {
      if (summary.groupOf(record.appName) != AppGroup.work) continue;
      var from = record.startTime.isBefore(wholeDay.start)
          ? wholeDay.start
          : record.startTime;
      final to = record.endTime.isAfter(wholeDay.end)
          ? wholeDay.end
          : record.endTime;
      while (from.isBefore(to)) {
        final nextHour = DateTime(
          from.year,
          from.month,
          from.day,
          from.hour + 1,
        );
        final end = nextHour.isBefore(to) ? nextHour : to;
        perHour[from.hour] += end.difference(from).inMicroseconds;
        from = end;
        worked = true;
      }
    }
    if (worked) workDays++;
  }

  final total = perHour.fold(0, (sum, time) => sum + time);
  if (workDays < 3 || total < const Duration(hours: 5).inMicroseconds) {
    return null;
  }
  var best = 0;
  var most = 0;
  for (var hour = 0; hour + PeakHours.length <= 24; hour++) {
    final time = perHour[hour] + perHour[hour + 1];
    if (time > most) {
      most = time;
      best = hour;
    }
  }
  return PeakHours(best, most / total);
}

/// Totals over several days.
class DaysTotal {
  DaysTotal(Iterable<DayFacts> days) {
    var scores = 0;
    var scoreSum = 0;
    for (final facts in days) {
      if (!facts.hasData) continue;
      if (facts.work case final time?) {
        work += time;
        daysWithWorkTime++;
      } else {
        daysWithScoreOnly++;
      }
      total += facts.total ?? Duration.zero;
      if (facts.score case final score?) {
        scores++;
        scoreSum += score;
      }
    }
    averageScore = scores == 0 ? null : (scoreSum / scores).round();
  }

  Duration work = Duration.zero;
  Duration total = Duration.zero;

  /// Days whose working time is known, even if there was none.
  int daysWithWorkTime = 0;

  /// Days of which only the score is known.
  int daysWithScoreOnly = 0;

  late final int? averageScore;
}

/// The days of [month] for a calendar that starts on Monday, with null in the
/// places before the first.
List<DateTime?> monthCells(DateTime month) {
  final first = DateTime(month.year, month.month);
  final length = DateTime(month.year, month.month + 1, 0).day;
  return [
    for (var i = 1; i < first.weekday; i++) null,
    for (var day = 1; day <= length; day++)
      DateTime(month.year, month.month, day),
  ];
}
