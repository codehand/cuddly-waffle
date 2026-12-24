import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/focus_streak.dart';
import '../services/app_classification_service.dart';
import '../services/app_clock.dart';
import '../services/focus_session_service.dart';
import '../services/health_score_service.dart';
import '../services/macos_app_tracker.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import 'day_model.dart';
import 'focus_strings.dart';

/// What the focus screens know beyond the service: the running session with
/// a clock that ticks every second, and the session that has just ended.
///
/// It holds the callbacks of [FocusSessionService], which have room for one
/// listener; nothing else may take them.
class FocusUiController extends ChangeNotifier {
  FocusUiController._internal({
    required this.service,
    required DateTime Function() now,
    String? Function()? frontAppOf,
    required bool withTicker,
  })  : _now = now,
        _frontAppOf = frontAppOf ?? _readTracker,
        _withTicker = withTicker {
    clock = ValueNotifier(_now());
    _attach();
    if (service.currentSession != null) _startTicker();
  }

  /// Stands in for the real one in tests: no singleton, no real clock, and
  /// no ticker, so widget tests stay deterministic.
  @visibleForTesting
  FocusUiController.forTesting({
    required FocusSessionService service,
    DateTime Function()? now,
    String? Function()? frontAppOf,
  }) : this._internal(
          service: service,
          now: now ?? AppClock.now,
          frontAppOf: frontAppOf,
          withTicker: false,
        );

  static FocusUiController? _instance;
  static FocusUiController get instance => _instance ??= FocusUiController._internal(
        service: FocusSessionService.instance,
        now: AppClock.now,
        withTicker: true,
      );

  static String? _readTracker() => MacOSAppTracker.instance.currentApp;

  final FocusSessionService service;
  final DateTime Function() _now;
  final String? Function() _frontAppOf;
  final bool _withTicker;
  Timer? _ticker;

  /// The current time, once a second while a session runs. Listen to it
  /// only around what shows the time.
  late final ValueNotifier<DateTime> clock;

  /// The session that has just ended, until the result was seen.
  FocusSession? lastEnded;

  /// Whether [lastEnded] was cut short because the machine slept too long.
  bool lastEndedBySleep = false;

  /// Planned sessions whose time came while the app was open; the chooser
  /// offers them even when it was already built.
  final List<FocusSession> duePlans = [];

  FocusSession? get session => service.currentSession;
  bool get isInSession => session != null;

  /// The app in front right now, or null when it cannot be read.
  String? get frontApp => _frontAppOf();

  /// Pauses and sleep gaps of the running session so far.
  List<FocusBreak> get breaks => service.currentSessionBreaks;

  void _attach() {
    service.onSessionStarted = (_) {
      lastEnded = null;
      lastEndedBySleep = false;
      _startTicker();
      notifyListeners();
    };
    service.onSessionUpdated = (_) => notifyListeners();
    service.onSessionPaused = (_) => notifyListeners();
    service.onSessionResumed = (_) => notifyListeners();
    service.onSessionCompleted = (session) {
      _stopTicker();
      lastEnded = session;
      // A session interrupted at a tick far in the past was ended by the
      // gap handling, not by anyone's hand: the machine slept too long.
      lastEndedBySleep = session.state == FocusSessionState.interrupted &&
          session.endTime != null &&
          _now().difference(session.endTime!) >
              FocusSessionService.maxSleepPause;
      notifyListeners();
    };
  }

  /// Takes the result off the screen, back to the chooser.
  void clearResult() {
    if (lastEnded == null) return;
    lastEnded = null;
    lastEndedBySleep = false;
    notifyListeners();
  }

  /// Changes when everything was deleted; the chooser starts over then.
  int get generation => _generation;
  int _generation = 0;

  /// Everything recorded was deleted: no session, no result, no offers.
  void forgetAll() {
    _stopTicker();
    lastEnded = null;
    lastEndedBySleep = false;
    duePlans.clear();
    _generation++;
    notifyListeners();
  }

  /// A planned session has reached its time.
  void planCameDue(FocusSession plan) {
    duePlans.removeWhere((other) => other.id == plan.id);
    duePlans.add(plan);
    notifyListeners();
  }

  /// The chooser took care of the due plans; they leave the screen.
  void clearDuePlan() {
    if (duePlans.isEmpty) return;
    duePlans.clear();
    notifyListeners();
  }

  void _startTicker() {
    clock.value = _now();
    if (!_withTicker) return;
    _ticker ??= Timer.periodic(
      const Duration(seconds: 1),
      (_) => clock.value = _now(),
    );
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  /// What the big clock shows: time left to the target, or time focused so
  /// far when the session has no target. Frozen while paused.
  Duration remainingAt(DateTime now) {
    final running = session;
    if (running == null) return Duration.zero;
    var elapsed = now.difference(running.startTime) - running.pausedDuration;
    final pausedAt = running.pausedAt;
    if (pausedAt != null) elapsed -= now.difference(pausedAt);
    if (elapsed.isNegative) elapsed = Duration.zero;
    final target = running.targetDuration;
    if (target == null) return elapsed;
    final left = target - elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  @override
  void dispose() {
    _stopTicker();
    service
      ..onSessionStarted = null
      ..onSessionUpdated = null
      ..onSessionPaused = null
      ..onSessionResumed = null
      ..onSessionCompleted = null;
    clock.dispose();
    super.dispose();
  }
}

/// Offers to start a planned session whose time has come: as a notice, and in
/// the focus chooser.
void offerPlannedSession(
  FocusSession session, {
  FocusUiController? controller,
  NotificationService? notifications,
}) {
  (controller ?? FocusUiController.instance).planCameDue(session);
  (notifications ?? NotificationService.instance).plannedSessionDue(
    title: () => FocusStrings.planDueTitle(session.type),
    body: () => FocusStrings.planDueBody,
  );
}

/// The planned sessions the Day view shows: dashed on the strip and under
/// "Sắp tới".
@immutable
class PlannedSessions {
  const PlannedSessions(this.upcoming);

  static const PlannedSessions none = PlannedSessions([]);

  /// Today's and tomorrow's plans that are not yet quietly gone, soonest
  /// first.
  final List<FocusSession> upcoming;

  static PlannedSessions of(
    Iterable<FocusSession> sessions, {
    required DateTime now,
  }) {
    final horizon = startOfNextDay(startOfNextDay(now));
    final upcoming = [
      for (final session in sessions)
        if (session.state == FocusSessionState.planned &&
            !now.isAfter(
              session.startTime.add(FocusSessionService.plannedSessionGrace),
            ) &&
            session.startTime.isBefore(horizon))
          session,
    ]..sort((a, b) => a.startTime.compareTo(b.startTime));
    return PlannedSessions(upcoming);
  }

  bool get isEmpty => upcoming.isEmpty;

  /// The dashed outlines on the strip of [day].
  List<StripSession> onStrip(DateTime day) => [
    for (final session in upcoming)
      if (startOfDay(session.startTime) == startOfDay(day))
        StripSession(
          session.startTime,
          session.startTime.add(
            session.targetDuration ?? const Duration(minutes: 25),
          ),
          type: session.type,
        ),
  ];

  @override
  bool operator ==(Object other) =>
      other is PlannedSessions &&
      listEquals(
        [for (final s in upcoming) (s.id, s.startTime, s.type, s.targetDuration)],
        [
          for (final s in other.upcoming)
            (s.id, s.startTime, s.type, s.targetDuration),
        ],
      );

  @override
  int get hashCode => Object.hashAll(upcoming.map((s) => s.id));
}

/// The lengths of the named session kinds. The free kind takes any length.
const Map<FocusType, Duration> focusKindLengths = {
  FocusType.pomodoro: Duration(minutes: 25),
  FocusType.study: Duration(minutes: 45),
  FocusType.creative: Duration(hours: 1),
  FocusType.deepWork: Duration(hours: 2),
};

/// The kinds the chooser offers, in order.
const List<FocusType> focusKinds = [
  FocusType.pomodoro,
  FocusType.study,
  FocusType.creative,
  FocusType.deepWork,
  FocusType.general,
];

/// What the chooser starts from: the last choice, or suggestions.
@immutable
class FocusSetup {
  const FocusSetup({
    this.type = FocusType.pomodoro,
    this.freeMinutes = 30,
    this.allowMode = false,
    this.chosenApps = const [],
    this.appOptions = const [],
    this.duePlans = const [],
  });

  final FocusType type;

  /// Length of the free kind, in minutes.
  final int freeMinutes;

  /// False: the chosen apps count as distractions. True: every app apart
  /// from the chosen ones counts.
  final bool allowMode;

  final List<String> chosenApps;

  /// What to offer: the most used apps of the last two weeks, plus the
  /// chosen ones even when they are not among them.
  final List<String> appOptions;

  /// Planned sessions whose time has come; the chooser offers to start
  /// them.
  final List<FocusSession> duePlans;

  Duration get length => type == FocusType.general
      ? Duration(minutes: freeMinutes)
      : focusKindLengths[type]!;

  /// The app lists a session started from this setup gets.
  List<String> get allowedApps => allowMode ? chosenApps : const [];
  List<String> get blockedApps => allowMode ? const [] : chosenApps;

  FocusSetup copyWith({
    FocusType? type,
    int? freeMinutes,
    bool? allowMode,
    List<String>? chosenApps,
    List<String>? appOptions,
    List<FocusSession>? duePlans,
  }) => FocusSetup(
    type: type ?? this.type,
    freeMinutes: freeMinutes ?? this.freeMinutes,
    allowMode: allowMode ?? this.allowMode,
    chosenApps: chosenApps ?? this.chosenApps,
    appOptions: appOptions ?? this.appOptions,
    duePlans: duePlans ?? this.duePlans,
  );

  // The same keys the previous focus screen used, so an earlier choice
  // carries over.
  static const String _appChoiceKey = 'last_session_app_choice';
  static const String _setupKey = 'last_focus_setup';

  /// Loads the last choice. Without one, the apps of the distracting group
  /// among the recent apps are suggested.
  static Future<FocusSetup> load({
    FocusSessionService? service,
    DateTime Function()? now,
  }) async {
    final storage = StorageService.instance;
    final sessions = service ?? FocusSessionService.instance;
    final time = (now ?? AppClock.now)();

    final records = await storage.getAppUsage();
    // The same grouping the Day view uses, with the user's own choices.
    final overrides =
        await AppClassificationService.instance.getOverrides();
    bool isDistracting(String app) =>
        HealthScoreService.classifyApp(app, overrides) ==
        AppClassification.distracting;
    final cutoff = time.subtract(const Duration(days: 14));
    final totals = <String, Duration>{};
    for (final record in records) {
      if (record.date.isBefore(cutoff)) continue;
      if (record.appName.toLowerCase() ==
          FocusSessionService.ownAppName.toLowerCase()) {
        continue;
      }
      totals[record.appName] =
          (totals[record.appName] ?? Duration.zero) + record.duration;
    }
    final recent = totals.keys.toList()
      ..sort((a, b) => totals[b]!.compareTo(totals[a]!));
    final options = recent.take(8).toList();

    var allowMode = false;
    List<String> chosen;
    final savedApps = await storage.getData(_appChoiceKey);
    if (savedApps is Map && savedApps['apps'] is List) {
      allowMode = savedApps['allowMode'] == true;
      chosen = List<String>.from(savedApps['apps']);
    } else {
      chosen = [
        for (final app in options)
          if (isDistracting(app)) app,
      ];
    }
    for (final app in chosen) {
      if (!options.contains(app)) options.add(app);
    }

    var type = FocusType.pomodoro;
    var freeMinutes = 30;
    final savedSetup = await storage.getData(_setupKey);
    if (savedSetup is Map) {
      type = focusKinds.firstWhere(
        (kind) => kind.name == savedSetup['type'],
        orElse: () => FocusType.pomodoro,
      );
      if (savedSetup['minutes'] is int) {
        freeMinutes = (savedSetup['minutes'] as int).clamp(5, 240);
      }
    }

    final plans = await sessions.getPlannedSessions();
    return FocusSetup(
      type: type,
      freeMinutes: freeMinutes,
      allowMode: allowMode,
      chosenApps: chosen,
      appOptions: options,
      duePlans: [
        for (final plan in plans)
          if (!time.isBefore(plan.startTime)) plan,
      ],
    );
  }

  /// Remembers this setup for the next time.
  Future<void> save() async {
    final storage = StorageService.instance;
    await storage.saveData(_appChoiceKey, {
      'allowMode': allowMode,
      'apps': chosenApps,
    });
    await storage.saveData(_setupKey, {
      'type': type.name,
      'minutes': freeMinutes,
    });
  }

  /// Remembers this setup and starts a session from it. Every way of
  /// starting a session goes through here, so they all track distractions
  /// the same way.
  Future<FocusSession> start(FocusSessionService service) async {
    await save();
    return service.startFocusSession(
      type: type,
      targetDuration: length,
      allowedApps: allowedApps,
      blockedApps: blockedApps,
    );
  }
}

/// Starts a session of [kind] with the remembered apps, or with the
/// suggested ones when there is no earlier choice, so that the session is
/// scored like one started from the chooser. The menu bar panel calls this
/// to start focus without opening the window.
Future<FocusSession> startFocusWithLastChoice(
  FocusType kind, {
  FocusSessionService? service,
  DateTime Function()? now,
}) async {
  final sessions = service ?? FocusSessionService.instance;
  final setup = await FocusSetup.load(service: sessions, now: now);
  return setup.copyWith(type: kind).start(sessions);
}

/// The strip of a session: worked time in the work colour, the visits to
/// distracting apps at their real times, and holes where the session was
/// paused or the machine slept.
List<DayBlock> sessionStripBlocks(
  FocusSession session, {
  required DateTime until,
  List<FocusBreak> breaks = const [],
}) {
  if (!until.isAfter(session.startTime)) return const [];

  // The stretches in which time counted: everything minus the breaks and,
  // while paused, minus the open pause.
  var counted = [TimeSpan(session.startTime, until)];
  final holes = [
    for (final gap in breaks) TimeSpan(gap.start, gap.end),
    if (session.pausedAt != null) TimeSpan(session.pausedAt!, until),
  ];
  for (final hole in holes) {
    counted = [
      for (final span in counted) ..._cut(span, hole),
    ];
  }

  final visits = [...session.distractions]
    ..sort((a, b) => a.start.compareTo(b.start));
  final blocks = <DayBlock>[];
  for (final span in counted) {
    var cursor = span.start;
    for (final visit in visits) {
      final from = _latest(visit.start, cursor);
      final to = _earliest(visit.end, span.end);
      if (!to.isAfter(from) || !from.isBefore(span.end)) continue;
      if (from.isAfter(cursor)) {
        blocks.add(DayBlock(cursor, from, AppGroup.work));
      }
      blocks.add(DayBlock(from, to, AppGroup.distracting));
      cursor = to;
    }
    if (span.end.isAfter(cursor)) {
      blocks.add(DayBlock(cursor, span.end, AppGroup.work));
    }
  }
  return blocks;
}

List<TimeSpan> _cut(TimeSpan span, TimeSpan hole) => [
  if (hole.start.isAfter(span.start))
    TimeSpan(span.start, _earliest(hole.start, span.end)),
  if (hole.end.isBefore(span.end))
    TimeSpan(_latest(hole.end, span.start), span.end),
];

DateTime _latest(DateTime a, DateTime b) => a.isAfter(b) ? a : b;
DateTime _earliest(DateTime a, DateTime b) => a.isBefore(b) ? a : b;
