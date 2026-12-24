import '../models/app_usage.dart';
import '../models/health_score.dart';
import 'day_model.dart';

/// [scores] with the working and distracting time of past days taken from
/// their records, so that the interface shows the same once the records are
/// removed. Null when nothing differs.
///
/// Only days with all of their records are touched. For a day whose times were
/// taken before, that is known from [HealthScore.recordedTime]. Any other day
/// must not be before [firstDay], the first one of which no record can have
/// been removed, and its records must add up to its stored total.
///
/// Nothing but the two times and `recordedTime` changes, except for the days
/// in [rescored]: those get a new score.
List<HealthScore>? withExactTimes(
  List<HealthScore> scores, {
  required Map<DateTime, List<AppUsage>> records,
  required GroupOf groupOf,
  required DateTime firstDay,
  required DateTime today,
  List<HealthScore> rescored = const [],
}) {
  final totals = <DateTime, List<AppTotal>>{};
  List<AppTotal> totalsOf(DateTime day) =>
      totals[day] ??= appTotals(records[day] ?? const [], groupOf: groupOf);

  bool isWhole(HealthScore stored) {
    final day = startOfDay(stored.date);
    return records.containsKey(day) &&
        _isWhole(
          day,
          sumOf(totalsOf(day)),
          stored: stored,
          firstDay: firstDay,
          today: today,
        );
  }

  HealthScore exact(HealthScore stored) {
    final apps = totalsOf(startOfDay(stored.date));
    final recorded = sumOf(apps);
    final work = sumOf(apps, AppGroup.work);
    final distracting = sumOf(apps, AppGroup.distracting);
    return stored.recordedTime == recorded &&
            stored.productiveTime == work &&
            stored.distractingTime == distracting
        ? stored
        : stored.copyWith(
            productiveTime: work,
            distractingTime: distracting,
            recordedTime: recorded,
          );
  }

  final newScores = {
    for (final score in rescored) startOfDay(score.date): score,
  };
  var isSame = true;
  final result = <HealthScore>[];
  for (final stored in scores) {
    var score = stored;
    if (isWhole(stored)) {
      // The old score decides whether the day is whole; the new one was made
      // from whatever records there are.
      score = exact(newScores.remove(startOfDay(stored.date)) ?? stored);
    }
    isSame = isSame && identical(score, stored);
    result.add(score);
  }

  // Days with records that had no score yet.
  final known = {for (final score in scores) startOfDay(score.date)};
  for (final MapEntry(key: day, value: score) in newScores.entries) {
    if (known.contains(day) || day.isBefore(firstDay) || !isWhole(score)) {
      continue;
    }
    isSame = false;
    result.add(exact(score));
  }
  if (isSame) return null;
  return result..sort((a, b) => a.date.compareTo(b.date));
}

/// The past days whose score lacks a part of the day, or that have none.
///
/// A score is made from the stored records while its day lasts. The session
/// that is open when the app quits is stored after that, so when the app is
/// next opened on another day, the records add up to more than the score knew.
/// Once such a day has a new score, both are the same.
///
/// Only days with all of their records count, as in [withExactTimes]. Scores
/// of versions before December 2026 stay: those followed other rules.
Set<DateTime> daysToScore(
  List<HealthScore> scores, {
  required Map<DateTime, List<AppUsage>> records,
  required GroupOf groupOf,
  required DateTime firstDay,
  required DateTime today,
}) {
  final known = {for (final score in scores) startOfDay(score.date): score};
  final days = <DateTime>{};
  for (final MapEntry(key: day, value: ofDay) in records.entries) {
    final stored = known[day];
    final recorded = sumOf(appTotals(ofDay, groupOf: groupOf));
    if (recorded > (stored?.totalScreenTime ?? Duration.zero) &&
        _isWhole(
          day,
          recorded,
          stored: stored,
          firstDay: firstDay,
          today: today,
        ) &&
        (stored == null || !_isOldDay(ofDay))) {
      days.add(day);
    }
  }
  return days;
}

/// Whether the past [day] still has all of its records, which add up to
/// [recorded]. [stored] is its score, if it has one.
bool _isWhole(
  DateTime day,
  Duration recorded, {
  required HealthScore? stored,
  required DateTime firstDay,
  required DateTime today,
}) {
  if (!day.isBefore(today)) return false;
  // All of these were added up from the same milliseconds, so a complete day
  // never has less.
  if (stored != null && recorded < stored.totalScreenTime) return false;
  final before = stored?.recordedTime;
  return before == null ? !day.isBefore(firstDay) : recorded >= before;
}

/// Whether only versions before December 2026 ran on the day of [records].
///
/// They dated a record by its end, later ones do so by its start. A later
/// version makes the score of the day anew as soon as it starts.
bool _isOldDay(List<AppUsage> records) =>
    !records.any((record) => record.date.isAtSameMomentAs(record.startTime));
