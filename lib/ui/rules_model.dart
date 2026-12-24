/// What the Apps and rules table knows about each app.
///
/// Pure functions and values, without Flutter imports; RulesController does
/// the loading and saving.
library;

import '../models/app_limit.dart';
import '../models/app_usage.dart';
import '../models/mindful_rule.dart';
import 'day_model.dart';

/// The table sorts by the time in the last days, today included.
const int recentDays = 7;

/// What the reminder column shows for one app: the user's own choice when
/// there is one, otherwise what the saved rules do.
///
/// Several rules may name the same app; the first reminder then comes from
/// the one with the shortest time, so that is the time shown. The reminder
/// counts as bound to working hours only when every rule that names the app
/// is, because otherwise the others still fire outside them.
class EffectiveReminder {
  const EffectiveReminder({
    this.after,
    this.workHoursOnly = false,
    this.fromOverride = false,
  });

  /// Time in an app before the first reminder; null means no reminder.
  final Duration? after;

  /// Whether the reminder applies only from 9:00 to 17:00 on weekdays.
  final bool workHoursOnly;

  /// Whether this comes from the user's own choice instead of the rules.
  final bool fromOverride;

  @override
  bool operator ==(Object other) =>
      other is EffectiveReminder &&
      other.after == after &&
      other.workHoursOnly == workHoursOnly &&
      other.fromOverride == fromOverride;

  @override
  int get hashCode => Object.hash(after, workHoursOnly, fromOverride);

  @override
  String toString() =>
      'EffectiveReminder(after: $after, workHoursOnly: $workHoursOnly, '
      'fromOverride: $fromOverride)';
}

/// What really happens now for [appName]: the user's choice when present,
/// otherwise the enabled rules that name the app.
EffectiveReminder effectiveReminder(
  String appName, {
  required List<MindfulRule> rules,
  required Map<String, ReminderOverride> overrides,
}) {
  final override = overrides[appName];
  if (override != null) {
    return EffectiveReminder(
      after: override.after,
      workHoursOnly: override.after != null && override.workHoursOnly,
      fromOverride: true,
    );
  }
  final matching = [
    for (final rule in rules)
      if (rule.isEnabled && rule.matchesApp(appName)) rule,
  ];
  if (matching.isEmpty) return const EffectiveReminder();
  var after = matching.first.warningThreshold;
  for (final rule in matching) {
    if (rule.warningThreshold < after) after = rule.warningThreshold;
  }
  return EffectiveReminder(
    after: after,
    workHoursOnly: matching.every(
      (rule) => rule.scheduleType == ScheduleType.workHours,
    ),
  );
}

/// One row of the table.
class AppRule {
  const AppRule({
    required this.appName,
    required this.group,
    required this.limit,
    required this.reminder,
    required this.today,
    required this.recent,
  });

  final String appName;
  final AppGroup group;

  /// The stored limit, enabled or not; null when none was ever set.
  final AppLimit? limit;

  final EffectiveReminder reminder;

  /// Exact time today.
  final Duration today;

  /// Exact time in the last [recentDays] days, for the order of the table.
  final Duration recent;

  /// The limit that applies, or null when none does.
  Duration? get activeLimit =>
      limit != null && limit!.isEnabled ? limit!.dailyLimit : null;
}

/// One row per app: every app in [records], plus apps that only have a limit
/// or a reminder choice, so nothing with a rule can hide. Most recently used
/// first; equal times go alphabetically.
List<AppRule> buildAppRules({
  required Iterable<AppUsage> records,
  required List<AppLimit> limits,
  required List<MindfulRule> rules,
  required Map<String, ReminderOverride> reminderOverrides,
  required GroupOf groupOf,
  required DateTime now,
}) {
  final today = startOfDay(now);
  final recentStart = DateTime(now.year, now.month, now.day - recentDays + 1);

  final todayTime = <String, Duration>{};
  final recentTime = <String, Duration>{};
  final names = <String>{};
  for (final record in records) {
    names.add(record.appName);
    final day = startOfDay(record.date);
    if (day == today) {
      todayTime[record.appName] =
          (todayTime[record.appName] ?? Duration.zero) + record.duration;
    }
    if (!day.isBefore(recentStart)) {
      recentTime[record.appName] =
          (recentTime[record.appName] ?? Duration.zero) + record.duration;
    }
  }
  final limitOf = {for (final limit in limits) limit.appName: limit};
  names.addAll(limitOf.keys);
  names.addAll(reminderOverrides.keys);

  final rows = [
    for (final name in names)
      AppRule(
        appName: name,
        group: groupOf(name),
        limit: limitOf[name],
        reminder: effectiveReminder(
          name,
          rules: rules,
          overrides: reminderOverrides,
        ),
        today: todayTime[name] ?? Duration.zero,
        recent: recentTime[name] ?? Duration.zero,
      ),
  ];
  rows.sort((a, b) {
    final byTime = b.recent.compareTo(a.recent);
    if (byTime != 0) return byTime;
    return a.appName.toLowerCase().compareTo(b.appName.toLowerCase());
  });
  return rows;
}

/// The rows whose app name contains [query], without regard to case.
List<AppRule> searchAppRules(List<AppRule> rows, String query) {
  final wanted = query.trim().toLowerCase();
  if (wanted.isEmpty) return rows;
  return [
    for (final row in rows)
      if (row.appName.toLowerCase().contains(wanted)) row,
  ];
}
