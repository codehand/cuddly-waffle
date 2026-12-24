import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/app_usage.dart';
import '../models/focus_streak.dart';
import '../models/health_score.dart';
import '../models/input_activity.dart';
import '../services/app_classification_service.dart';
import '../services/app_clock.dart';
import '../services/calendar_service.dart';
import '../services/current_usage.dart';
import '../services/daily_reset_service.dart';
import '../services/focus_session_service.dart';
import '../services/health_score_service.dart';
import '../services/input_activity_service.dart';
import '../services/macos_app_tracker.dart';
import '../services/storage_service.dart';
import 'day_model.dart';
import 'exact_times.dart';
import 'focus_controller.dart';
import 'history_model.dart';

/// Everything the Day view shows.
@immutable
class DayData {
  const DayData({
    required this.summary,
    this.focusSessions = const [],
    this.planned = PlannedSessions.none,
    this.healthScore,
    this.permissionMissing = false,
    this.stored,
    this.input,
  });

  final DaySummary summary;
  final List<StripSession> focusSessions;

  /// Key presses, mouse clicks and their time on this day. Null when there
  /// is no such data, as on days before it was recorded: not the same as
  /// zero, and shown as unknown.
  final DayInput? input;

  /// Planned sessions for today and tomorrow, for the strip and "Sắp tới".
  final PlannedSessions planned;

  /// Null until something was recorded.
  final int? healthScore;

  /// What is still known about a past day whose records are gone. Null for
  /// today and for days with records.
  final StoredDay? stored;

  /// Whether macOS does not let the app see which app is in front.
  final bool permissionMissing;

  /// Whether both would look the same. Records never change once stored, so
  /// the number of them and the time in them are enough.
  bool looksLike(DayData other) =>
      summary.day == other.summary.day &&
      summary.records.length == other.summary.records.length &&
      summary.total == other.summary.total &&
      summary.hours == other.summary.hours &&
      healthScore == other.healthScore &&
      permissionMissing == other.permissionMissing &&
      planned == other.planned &&
      (input == null
          ? other.input == null
          : other.input != null && input!.looksLike(other.input!)) &&
      listEquals(focusSessions, other.focusSessions) &&
      listEquals(summary.blocks, other.summary.blocks) &&
      listEquals(
        [for (final app in summary.apps) (app.appName, app.time, app.group)],
        [
          for (final app in other.summary.apps)
            (app.appName, app.time, app.group),
        ],
      );
}

/// Loads today and keeps it up to date, together with the days before.
///
/// Listeners are told only when something visible changed. The time of day is
/// separate, in [clock], so that a new minute does not rebuild whole views.
///
/// It also saves today's health score, which the calendar and the trend chart
/// rely on, and therefore runs whichever view is open.
class DayController extends ChangeNotifier {
  DayController({DateTime Function()? now}) : _now = now ?? AppClock.now {
    clock = ValueNotifier(_now());
  }

  static const Duration refreshInterval = Duration(seconds: 30);

  /// The tracker looks at the app in front every five seconds, so what
  /// happened just now is stored after at most this time.
  static const Duration trackerDelay = Duration(seconds: 6);

  final DateTime Function() _now;

  /// The current time, updated at the start of every minute.
  late final ValueNotifier<DateTime> clock;

  /// Null until the first load is done.
  DayData? get data => _data;
  DayData? _data;

  /// Today and all days before. Null until the first load is done.
  History? get history => _history;
  History? _history;

  Map<String, AppClassification> _choices = const {};
  List<FocusSession> _sessions = const [];

  /// The keyboard and mouse figures of every day that has them.
  Map<DateTime, DayInput> _inputDays = const {};

  /// Past days whose stored score has to follow a change of groups.
  final Set<DateTime> _daysToScore = {};

  /// The day the Day view shows. Null stands for today, also after midnight.
  DateTime? get shownDay => _shownDay;
  DateTime? _shownDay;

  /// Shows [day] in the Day view, or today with null.
  void show(DateTime? day) {
    final today = startOfDay(_now());
    final date = day == null ? null : startOfDay(day);
    final next = date != null && date.isBefore(today) ? date : null;
    if (next == _shownDay) return;
    _shownDay = next;
    notifyListeners();
  }

  /// Data of the shown day.
  DayData? get shown {
    final day = _shownDay;
    final history = _history;
    if (day == null || history == null) return _data;
    final facts = history.of(day);
    return DayData(
      summary:
          facts.summary ??
          DaySummary.of(
            day: day,
            records: const [],
            groupOf: (_) => AppGroup.other,
          ),
      focusSessions: stripSessions(_sessions, day: day, now: _now()),
      healthScore: facts.score,
      stored: facts.summary == null ? facts.stored : null,
      input: _inputDays[day],
    );
  }

  Timer? _refreshTimer;
  Timer? _clockTimer;
  Timer? _soonTimer;
  Future<void>? _running;
  bool _runAgain = false;
  bool _disposed = false;

  void start() {
    _refreshTimer ??= Timer.periodic(refreshInterval, (_) => refresh());
    if (_clockTimer == null) _scheduleClock();
    refreshSoon();
  }

  @override
  void dispose() {
    _disposed = true;
    _refreshTimer?.cancel();
    _clockTimer?.cancel();
    _soonTimer?.cancel();
    clock.dispose();
    super.dispose();
  }

  void _scheduleClock() {
    final now = _now();
    final nextMinute = DateTime(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute + 1,
    );
    _clockTimer = Timer(nextMinute.difference(now), () {
      clock.value = _now();
      final shown = _data?.summary.day;
      if (shown != null && shown != startOfDay(clock.value)) refresh();
      _scheduleClock();
    });
  }

  /// Loads now, and again once the tracker has stored the app that was in
  /// front until a moment ago. For when the window comes to the front.
  void refreshSoon() {
    refresh();
    _soonTimer?.cancel();
    _soonTimer = Timer(trackerDelay, refresh);
  }

  /// Loads everything again. Calls during a running load share one more load
  /// after it.
  Future<void> refresh() {
    final running = _running;
    if (running != null) {
      _runAgain = true;
      return running;
    }
    return _running = _refreshUntilCurrent().whenComplete(
      () => _running = null,
    );
  }

  /// Runs [change] while nothing is loading, then loads again and shows today.
  ///
  /// For deleting everything: a load that had already read the records would
  /// write back a score made from them.
  Future<void> whileIdle(Future<void> Function() change) async {
    while (_running != null) {
      await _running;
    }
    _running = () async {
      await change();
      _shownDay = null;
      await _refreshUntilCurrent();
    }().whenComplete(() => _running = null);
    await _running;
  }

  Future<void> _refreshUntilCurrent() async {
    do {
      _runAgain = false;
      try {
        // Stores the running session at the change of the day, so this comes
        // before reading the records.
        await DailyResetService.instance.checkAndResetIfNeeded();
      } catch (e) {
        debugPrint('Daily reset check failed: $e');
      }
      if (_disposed) return;
      try {
        final (loaded, history, choices) = await _load();
        if (_disposed) return;
        final shown = _data;
        final isNew =
            shown == null ||
            !shown.looksLike(loaded) ||
            !mapEquals(choices, _choices) ||
            !history.samePastAs(_history!);
        _choices = choices;
        if (isNew) {
          _data = loaded;
          _history = history;
          notifyListeners();
        }
      } catch (e) {
        debugPrint('Loading the day failed: $e');
      }
    } while (_runAgain && !_disposed);
  }

  Future<(DayData, History, Map<String, AppClassification>)> _load() async {
    final now = _now();
    final usage = await CurrentUsage.read();
    // What is written comes from the stored records alone. What is shown also
    // has the session that is still open.
    final stored = recordsByDay(usage.stored);
    final shown = usage.open.isEmpty ? stored : recordsByDay(usage.all);
    final choices = await AppClassificationService.instance.getOverrides();
    final groupOf = groupsFrom(choices);
    final summary = DaySummary.of(
      day: now,
      records: shown[startOfDay(now)] ?? const [],
      groupOf: groupOf,
      now: now,
    );
    final score = await HealthScoreService.instance.calculateAndSaveTodayScore(
      _dailyUsage(
        appTotals(stored[startOfDay(now)] ?? const [], groupOf: groupOf),
        now,
      ),
    );

    try {
      await saveExactTimes(records: stored, groupOf: groupOf);
    } catch (e) {
      // The past must not hold up today.
      debugPrint('Saving the times of past days failed: $e');
    }
    final history = History(
      today: summary,
      records: shown,
      stored: storedDays(await CalendarService.instance.getHealthScores()),
      groupOf: groupOf,
      reuse: mapEquals(choices, _choices) ? _history : null,
    );

    final service = FocusSessionService.instance;
    _sessions = await service.getFocusSessions();
    try {
      _inputDays = await InputActivityService.instance.readAll();
    } catch (e) {
      // Without the figures the day still has to load.
      debugPrint('Loading input activity failed: $e');
    }
    final data = DayData(
      summary: summary,
      focusSessions: stripSessions(
        _sessions,
        day: now,
        now: now,
        runningId: service.currentSession?.id,
      ),
      planned: PlannedSessions.of(_sessions, now: now),
      healthScore: score?.score,
      permissionMissing: MacOSAppTracker.instance.isPermissionMissing,
      input: _inputDays[startOfDay(now)],
    );
    return (data, history, choices);
  }

  static List<DailyAppUsage> _dailyUsage(List<AppTotal> apps, DateTime date) =>
      [
        for (final app in apps)
          DailyAppUsage(
            appName: app.appName,
            date: date,
            totalDuration: app.time,
            sessionCount: app.sessions,
          ),
      ];

  /// Brings the stored times of past days in line with their records, and
  /// gives a new score to those that were scored before their last session was
  /// stored ([daysToScore]) and to the days in [_daysToScore]. One write for
  /// everything, and none when nothing differs.
  ///
  /// Has to run before old records are removed; the shell hands it to
  /// [DailyResetService.beforeReset].
  Future<void> saveExactTimes({
    Map<DateTime, List<AppUsage>>? records,
    GroupOf? groupOf,
  }) async {
    final groups = groupOf ?? await loadGroups();
    final today = startOfDay(_now());
    final firstDay = firstWholeDay(
      _earlier(DailyResetService.instance.lastResetDate, today),
    );

    await CalendarService.instance.updateHealthScores((current) async {
      // Not read earlier: while this waited for its turn, everything may have
      // been deleted, and days without a score would get one again.
      final byDay =
          records ?? recordsByDay(await StorageService.instance.getAppUsage());
      final days = daysToScore(
        current,
        records: byDay,
        groupOf: groups,
        firstDay: firstDay,
        today: today,
      );
      final rescored = <HealthScore>[];
      for (final day in days.union(_daysToScore)) {
        _daysToScore.remove(day);
        final ofDay = byDay[day];
        if (ofDay == null) continue;
        final noon = day.add(const Duration(hours: 12));
        rescored.add(
          await HealthScoreService.instance.calculateHealthScore(
            noon,
            _dailyUsage(appTotals(ofDay, groupOf: groups), noon),
          ),
        );
      }
      return withExactTimes(
        current,
        records: byDay,
        groupOf: groups,
        firstDay: firstDay,
        today: today,
        rescored: rescored,
      );
    });
  }

  static DateTime _earlier(DateTime? a, DateTime b) =>
      a != null && a.isBefore(b) ? a : b;

  /// Puts [appName] into [group] and shows the result.
  ///
  /// Times follow the new group on every day with records, stored ones as
  /// well. Of the scores, those of today and of [day] do; the others stay as
  /// they were.
  Future<void> setGroup(String appName, AppGroup group, {DateTime? day}) async {
    await AppClassificationService.instance.setOverride(
      appName,
      switch (group) {
        AppGroup.work => AppClassification.productive,
        AppGroup.distracting => AppClassification.distracting,
        AppGroup.other => AppClassification.neutral,
      },
    );
    if (day != null && startOfDay(day).isBefore(startOfDay(_now()))) {
      _daysToScore.add(startOfDay(day));
    }
    await refresh();
  }
}

/// The stored scores as the history needs them.
Map<DateTime, StoredDay> storedDays(Iterable<HealthScore> scores) => {
  for (final score in scores)
    startOfDay(score.date): StoredDay.fromStorage(
      score: score.score,
      work: score.productiveTime,
      total: score.totalScreenTime,
      distracting: score.distractingTime,
      // Old versions always stored a value here, new ones only with a limit.
      mayBeOld: score.adherenceToLimits != null,
      recorded: score.recordedTime,
    ),
};

/// The group of every app, with the user's own choices.
Future<GroupOf> loadGroups() async =>
    groupsFrom(await AppClassificationService.instance.getOverrides());

/// The group of every app when these are the user's own choices.
GroupOf groupsFrom(Map<String, AppClassification> overrides) {
  final known = <String, AppGroup>{};
  return (appName) => known.putIfAbsent(
    appName,
    () => switch (HealthScoreService.classifyApp(appName, overrides)) {
      AppClassification.productive => AppGroup.work,
      AppClassification.distracting => AppGroup.distracting,
      AppClassification.neutral => AppGroup.other,
    },
  );
}

/// The sessions of [day] as the strip shows them, without those that lasted
/// less than a minute. [runningId] is the session that is going on right now.
List<StripSession> stripSessions(
  Iterable<FocusSession> sessions, {
  required DateTime day,
  required DateTime now,
  String? runningId,
}) {
  final result = <StripSession>[];
  for (final session in sessions) {
    if (startOfDay(session.startTime) != startOfDay(day)) continue;
    if (session.state == FocusSessionState.planned) continue;
    // Without an end the session is either running or was cut off when the
    // app quit; then only the time that was counted is certain.
    final end =
        session.endTime ??
        (session.id == runningId
            ? now
            : session.startTime
                  .add(session.actualFocusTime)
                  .add(session.pausedDuration));
    if (end.difference(session.startTime) < const Duration(minutes: 1)) {
      continue;
    }
    result.add(
      StripSession(
        session.startTime,
        end,
        type: session.type,
        score: session.endTime != null && session.distractionsTracked
            ? session.productivityScore.round()
            : null,
      ),
    );
  }
  return result..sort((a, b) => a.start.compareTo(b.start));
}
