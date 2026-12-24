import 'package:flutter/foundation.dart';
import '../models/app_limit.dart';
import '../models/mindful_rule.dart';
import '../services/app_classification_service.dart';
import '../services/current_usage.dart';
import '../services/app_clock.dart';
import '../services/macos_app_tracker.dart';
import '../services/mindfulness_service.dart';
import '../services/storage_service.dart';
import 'day_controller.dart';
import 'day_model.dart';
import 'recorded_data.dart';
import 'rules_model.dart';

/// Loads the Apps and rules view and carries out its changes.
///
/// Every change is saved at once; the rows are then built again, so the
/// table always shows what is stored.
class RulesController extends ChangeNotifier {
  RulesController({
    DateTime Function()? now,
    MacOSAppTracker? tracker,
    MindfulnessService? mindfulness,
    this.today,
  }) : _now = now ?? AppClock.now,
       tracker = tracker ?? MacOSAppTracker.instance,
       _mindfulness = mindfulness ?? MindfulnessService.instance;

  final DateTime Function() _now;

  /// The view listens to [MacOSAppTracker.trackingActive] on it, and turns
  /// tracking on and off through it.
  final MacOSAppTracker tracker;

  final MindfulnessService _mindfulness;

  /// The other views, which have to notice when everything is deleted.
  final DayController? today;

  final StorageService _storage = StorageService.instance;

  /// Null until the first load is done.
  List<AppRule>? get rows => _rows;
  List<AppRule>? _rows;

  /// How long without activity counts as being away.
  Duration get idleThreshold => tracker.idleThreshold;

  List<String>? _order;
  int _turn = 0;

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> load() async {
    // So the choice shows even while tracking is off.
    await tracker.loadIdleThreshold();
    await _reload();
  }

  Future<void> _reload() async {
    final turn = ++_turn;
    final usage = await CurrentUsage.read(tracker);
    final limits = await _storage.getAppLimits();
    final rules = await _mindfulness.getMindfulRules();
    final overrides = await _mindfulness.getReminderOverrides();
    final groupOf = await loadGroups();
    // A later load knows more.
    if (_disposed || turn != _turn) return;
    final rows = buildAppRules(
      records: usage.all,
      limits: limits,
      rules: rules,
      reminderOverrides: overrides,
      groupOf: groupOf,
      now: _now(),
    );
    // The app in front gains time while the table is open. Rows keep their
    // places all the same: none may move away under the pointer.
    final order = _order ??= [];
    order.addAll([
      for (final row in rows)
        if (!order.contains(row.appName)) row.appName,
    ]);
    rows.sort(
      (a, b) => order.indexOf(a.appName).compareTo(order.indexOf(b.appName)),
    );
    _rows = rows;
    notifyListeners();
  }

  /// Puts [appName] into [group]; the Day view and the health score follow
  /// the same choice.
  Future<void> setGroup(String appName, AppGroup group) async {
    await AppClassificationService.instance.setOverride(
      appName,
      switch (group) {
        AppGroup.work => AppClassification.productive,
        AppGroup.distracting => AppClassification.distracting,
        AppGroup.other => AppClassification.neutral,
      },
    );
    await _reload();
  }

  /// Sets the daily limit of [appName]; null turns the limit off and keeps
  /// it stored, so nothing is lost.
  Future<void> setLimit(String appName, Duration? limit) async {
    final existing = _rowOf(appName)?.limit;
    if (limit == null) {
      if (existing == null) return;
      await _storage.addOrUpdateAppLimit(
        existing.copyWith(isEnabled: false, lastModified: _now()),
      );
    } else {
      await _storage.addOrUpdateAppLimit(
        AppLimit(
          appName: appName,
          dailyLimit: limit,
          isEnabled: true,
          createdAt: existing?.createdAt ?? _now(),
          lastModified: existing == null ? null : _now(),
        ),
      );
    }
    await _reload();
  }

  /// Sets when [appName] reminds, keeping whether it is bound to working
  /// hours. Only this app changes; the saved rules stay as they are.
  Future<void> setReminder(String appName, Duration? after) async {
    final current = _rowOf(appName)?.reminder;
    await _mindfulness.setReminderOverride(
      appName,
      ReminderOverride(
        after: after,
        workHoursOnly: after != null && (current?.workHoursOnly ?? false),
      ),
    );
    await _reload();
  }

  /// Binds the reminder of [appName] to working hours, or frees it.
  Future<void> setReminderWorkHours(String appName, bool workHoursOnly) async {
    final current = _rowOf(appName)?.reminder;
    await _mindfulness.setReminderOverride(
      appName,
      ReminderOverride(after: current?.after, workHoursOnly: workHoursOnly),
    );
    await _reload();
  }

  Future<void> setIdleThreshold(Duration value) async {
    await tracker.setIdleThreshold(value);
    if (!_disposed) notifyListeners();
  }

  Future<void> setTracking(bool enabled) async {
    if (enabled) {
      await tracker.startTracking();
    } else {
      tracker.stopTracking();
    }
    if (!_disposed) notifyListeners();
  }

  /// Deletes everything that was recorded. What the user has set stays:
  /// groups, limits, reminders, settings.
  Future<void> deleteAllData() async {
    Future<void> delete() => RecordedData.delete(tracker);
    final today = this.today;
    today == null ? await delete() : await today.whileIdle(delete);
    _order = null;
    await _reload();
  }

  AppRule? _rowOf(String appName) {
    final rows = _rows;
    if (rows == null) return null;
    for (final row in rows) {
      if (row.appName == appName) return row;
    }
    return null;
  }
}
