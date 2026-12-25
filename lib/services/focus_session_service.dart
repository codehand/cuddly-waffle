import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../models/focus_streak.dart';
import 'app_clock.dart';
import 'storage_service.dart';
import 'macos_app_tracker.dart';
import 'awareness_service.dart';

/// Service for managing focus sessions and Pomodoro technique
class FocusSessionService {
  static FocusSessionService? _instance;
  static FocusSessionService get instance => _instance ??= FocusSessionService._();
  FocusSessionService._()
      : _now = AppClock.now,
        _currentApp = _readTrackerApp,
        _awarenessOverride = null;

  /// Lets tests stand in for the clock, the foreground-app reading and the
  /// awareness service, so session behaviour is checkable without real
  /// timers or macOS permissions.
  @visibleForTesting
  FocusSessionService.forTesting({
    DateTime Function()? now,
    String? Function()? currentApp,
    AwarenessService? awareness,
  })  : _now = now ?? AppClock.now,
        _currentApp = currentApp ?? _readTrackerApp,
        _awarenessOverride = awareness;

  static String? _readTrackerApp() => MacOSAppTracker.instance.currentApp;

  /// This app's own name (PRODUCT_NAME); never counts as a distraction.
  static const String ownAppName = 'brainrot';

  final DateTime Function() _now;
  final String? Function() _currentApp;
  final AwarenessService? _awarenessOverride;

  final StorageService _storage = StorageService.instance;
  AwarenessService get _awareness =>
      _awarenessOverride ?? AwarenessService.instance;

  /// The longest gap between two metric ticks that still counts as time
  /// worked. Ticks run every 10 seconds, so a gap this long means the
  /// machine slept or the timer stalled; a merely late timer stays well
  /// under this.
  static const Duration maxTickGap = Duration(minutes: 2);

  /// A tick gap longer than [maxTickGap] but at most this long is added to
  /// the paused time and the session continues, like a short nap of the
  /// machine or a closed lid over a coffee break. A longer gap ends the
  /// session as interrupted at the last tick.
  static const Duration maxSleepPause = Duration(minutes: 30);

  /// How long after its start a planned session is still offered. Past
  /// that, it quietly disappears.
  static const Duration plannedSessionGrace = Duration(minutes: 30);

  // Current session state
  FocusSession? _currentSession;
  Timer? _sessionTimer;
  Timer? _pomodoroTimer;
  bool _isMonitoring = false;
  DateTime? _lastTickAt;
  final List<FocusBreak> _breaks = [];

  // Planned sessions
  Timer? _plannedWatchTimer;
  final Set<String> _offeredPlannedIds = {};

  // Foreground observations for the current session. Only readings the
  // tracker actually made are used; while the foreground app is unknown,
  // nothing is counted.
  String? _lastObservedApp;
  bool _lastTickHadKnownApp = false;
  bool _observedAnyApp = false;

  // Callbacks
  Function(FocusSession)? onSessionStarted;
  Function(FocusSession)? onSessionUpdated;
  Function(FocusSession)? onSessionCompleted;
  Function(FocusSession)? onSessionPaused;
  Function(FocusSession)? onSessionResumed;

  /// Called once when a planned session reaches its start time. The session
  /// is only offered; it never starts on its own.
  Function(FocusSession)? onPlannedSessionDue;

  // Storage keys
  static const String _sessionsKey = 'focus_sessions';

  /// Start a new focus session
  Future<FocusSession> startFocusSession({
    required FocusType type,
    Duration? targetDuration,
    String? goal,
    List<String>? allowedApps,
    List<String>? blockedApps,
  }) async {
    // End current session if exists
    if (_currentSession != null && _currentSession!.isActive) {
      // The new session follows at once, so held plans stay held.
      await _endCurrentSession(
        FocusSessionState.interrupted,
        offerHeldPlans: false,
      );
    }

    final chosenAllowed = allowedApps ?? [];
    final chosenBlocked = blockedApps ?? [];

    final session = FocusSession(
      id: _generateSessionId(),
      type: type,
      state: FocusSessionState.active,
      startTime: _now(),
      targetDuration: targetDuration ?? _getDefaultDuration(type),
      goal: goal,
      allowedApps: chosenAllowed,
      blockedApps: chosenBlocked,
      // Distractions can only be tracked when the user chose apps; a
      // session without lists runs untracked and gets no score.
      distractionsTracked:
          chosenAllowed.isNotEmpty || chosenBlocked.isNotEmpty,
      pomodoroPhase: type == FocusType.pomodoro ? PomodoroPhase.focus : null,
      pomodoroRound: type == FocusType.pomodoro ? 1 : 0,
    );

    _currentSession = session;
    _lastTickAt = session.startTime;
    _lastObservedApp = null;
    _lastTickHadKnownApp = false;
    _observedAnyApp = false;
    _breaks.clear();
    await _saveSession(session);

    // Start monitoring
    _startSessionMonitoring();
    
    // Setup Pomodoro timer if needed
    if (type == FocusType.pomodoro) {
      _startPomodoroTimer();
    }

    onSessionStarted?.call(session);
    print('🎯 Focus session started: ${type.name} for ${targetDuration?.inMinutes ?? 25} minutes');
    
    return session;
  }

  /// Pause current session
  Future<FocusSession?> pauseCurrentSession() async {
    if (_currentSession == null || !_currentSession!.isActive) return null;

    final pausedSession = _currentSession!.copyWith(
      state: FocusSessionState.paused,
      pausedAt: _now(),
    );

    _currentSession = pausedSession;
    await _saveSession(pausedSession);
    
    _sessionTimer?.cancel();
    _pomodoroTimer?.cancel();

    onSessionPaused?.call(pausedSession);
    print('⏸️ Focus session paused');
    
    return pausedSession;
  }

  /// Resume paused session
  Future<FocusSession?> resumeCurrentSession() async {
    if (_currentSession == null || !_currentSession!.isPaused) return null;

    _breaks.add(
      FocusBreak(start: _currentSession!.pausedAt!, end: _now()),
    );
    final pausedDuration = _currentSession!.pausedDuration +
        _now().difference(_currentSession!.pausedAt!);

    final resumedSession = _currentSession!.copyWith(
      state: FocusSessionState.active,
      isResumed: true,
      pausedDuration: pausedDuration,
    );

    _currentSession = resumedSession;
    // The pause is already counted through pausedAt; measuring the next
    // tick gap from the resume keeps it from being counted twice, and
    // clearing the known-reading flag keeps the pause gap from being
    // attributed to a distracting app.
    _lastTickAt = _now();
    _lastTickHadKnownApp = false;
    await _saveSession(resumedSession);

    _startSessionMonitoring();
    
    if (resumedSession.type == FocusType.pomodoro) {
      _startPomodoroTimer();
    }

    onSessionResumed?.call(resumedSession);
    print('▶️ Focus session resumed');
    
    return resumedSession;
  }

  /// End current session
  Future<FocusSession?> endCurrentSession({FocusSessionState? finalState}) async {
    if (_currentSession == null) return null;
    
    return await _endCurrentSession(finalState ?? FocusSessionState.completed);
  }

  /// Internal method to end session. [endTime] defaults to now; a session
  /// interrupted by a long gap ends at its last tick instead, so the gap
  /// never counts as focus. A normal end keeps counting the time between
  /// the last tick and the end itself. Plans that came due during the
  /// session are offered now, unless another session follows at once.
  Future<FocusSession> _endCurrentSession(FocusSessionState finalState,
      {DateTime? endTime, bool offerHeldPlans = true}) async {
    final session = _currentSession!;
    endTime ??= _now();

    // Calculate final metrics
    final totalDuration = endTime.difference(session.startTime);
    final effectiveFocusTime = totalDuration - session.pausedDuration;

    // Distractions count as tracked only when the user chose app lists AND
    // the foreground app could actually be read at least once; otherwise
    // the session gets no score rather than a constant one.
    final distractionsTracked = session.distractionsTracked && _observedAnyApp;
    final productivityScore = distractionsTracked
        ? _calculateProductivityScore(session, effectiveFocusTime)
        : 0.0;

    final completedSession = session.copyWith(
      state: finalState,
      endTime: endTime,
      actualFocusTime: effectiveFocusTime,
      distractionsTracked: distractionsTracked,
      productivityScore: productivityScore,
      achievements: _calculateAchievements(
          session, effectiveFocusTime, distractionsTracked),
    );

    _currentSession = null;
    await _saveSession(completedSession);
    
    // Stop monitoring
    _sessionTimer?.cancel();
    _pomodoroTimer?.cancel();
    _isMonitoring = false;

    if (finalState == FocusSessionState.completed ||
        finalState == FocusSessionState.interrupted ||
        finalState == FocusSessionState.cancelled) {
      // Focus streaks follow completed sessions only; an interrupted or
      // cancelled session breaks the current run. The streak is rebuilt
      // from the day's sessions each time one ends.
      await _awareness.updateFocusStreakFromSessions(
          await getTodayFocusSessions());
    }

    onSessionCompleted?.call(completedSession);
    if (offerHeldPlans) await checkPlannedSessions();
    print('✅ Focus session completed: ${effectiveFocusTime.inMinutes} minutes');

    return completedSession;
  }

  /// Start session monitoring
  void _startSessionMonitoring() {
    _isMonitoring = true;
    
    _sessionTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (_currentSession == null || !_currentSession!.isActive) {
        timer.cancel();
        return;
      }
      
      _updateSessionMetrics();
    });
  }

  /// Runs one metrics update, as the 10-second session timer would.
  @visibleForTesting
  Future<void> runMetricsTick() => _updateSessionMetrics();

  /// Update session metrics
  Future<void> _updateSessionMetrics() async {
    if (_currentSession == null || !_currentSession!.isActive) return;

    final now = _now();
    final previousTickAt = _lastTickAt;
    final previousTickHadKnownApp = _lastTickHadKnownApp;
    _lastTickAt = now;

    // A gap far beyond the 10-second tick interval means the machine slept
    // or the timer stalled: that time was neither worked nor distracted. A
    // moderate gap counts as a pause and the session continues; a long one
    // ended the session at the last tick, where work demonstrably stopped.
    var crossedGap = false;
    if (previousTickAt != null) {
      final gap = now.difference(previousTickAt);
      if (gap > maxTickGap) {
        crossedGap = true;
        if (gap <= maxSleepPause) {
          _breaks.add(
            FocusBreak(start: previousTickAt, end: now, machineSlept: true),
          );
          _currentSession = _currentSession!.copyWith(
              pausedDuration: _currentSession!.pausedDuration + gap);
          await _saveSession(_currentSession!);
        } else {
          await _endCurrentSession(FocusSessionState.interrupted,
              endTime: previousTickAt);
          return;
        }
      }
    }

    _observeForegroundApp(
      now,
      previousTickAt: previousTickAt,
      // An interval counts toward distracted time only when it began with
      // a known reading and did not span a sleep gap.
      attributeInterval: previousTickHadKnownApp && !crossedGap,
    );

    final effectiveFocusTime = now.difference(_currentSession!.startTime) -
                              _currentSession!.pausedDuration;

    // Check if target duration reached
    if (_currentSession!.targetDuration != null &&
        effectiveFocusTime >= _currentSession!.targetDuration!) {
      await _endCurrentSession(FocusSessionState.completed);
      return;
    }

    // Update session with current metrics
    final updatedSession = _currentSession!.copyWith(
      actualFocusTime: effectiveFocusTime,
      productivityScore: _calculateProductivityScore(_currentSession!, effectiveFocusTime),
    );

    _currentSession = updatedSession;
    onSessionUpdated?.call(updatedSession);
  }

  /// Compares the foreground app with the session's chosen lists. Each
  /// change to a distracting app counts as one distraction; staying in it
  /// does not count again. Time between two known readings is attributed
  /// to the app seen at the end of the interval. While the foreground app
  /// cannot be read, nothing is counted at all, and no visit is drawn over
  /// that time: with the screen off, nobody is in any app.
  void _observeForegroundApp(DateTime now,
      {required DateTime? previousTickAt, required bool attributeInterval}) {
    final session = _currentSession!;
    if (!session.distractionsTracked) return;

    final foregroundApp = _currentApp();
    if (foregroundApp == null) {
      _lastTickHadKnownApp = false;
      return;
    }

    _lastTickHadKnownApp = true;
    _observedAnyApp = true;

    var updated = session;
    if (_isDistraction(session, foregroundApp)) {
      final visits = [...updated.distractions];
      if (_lastObservedApp != foregroundApp) {
        // A new visit, at its real time. It begins where the counted
        // interval begins; a visit seen by a single tick still gets the
        // interval before it, so it does not disappear from the strip.
        visits.add(FocusDistraction(
          appName: foregroundApp,
          start: previousTickAt != null && attributeInterval
              ? previousTickAt
              : now,
          end: now,
        ));
        updated = updated.copyWith(
            distractionCount: updated.distractionCount + 1);
      } else if (!attributeInterval) {
        // The same app as before a stretch in which nobody could say what
        // was in front: the screen was off or locked, the Mac slept, or the
        // session was paused. That is no new distraction, but the visit
        // does not reach across the stretch either: it goes on as a piece
        // of its own, from here.
        visits.add(
          FocusDistraction(appName: foregroundApp, start: now, end: now),
        );
      } else if (visits.isNotEmpty) {
        // Still the same visit: it now reaches this tick.
        visits.last = FocusDistraction(
          appName: visits.last.appName,
          start: visits.last.start,
          end: now,
        );
      }
      updated = updated.copyWith(distractions: visits);
      // An interval whose start was an unknown reading, or that spanned a
      // sleep gap, stays uncounted.
      if (previousTickAt != null && attributeInterval) {
        final elapsed = now.difference(previousTickAt);
        if (!elapsed.isNegative) {
          updated = updated.copyWith(
              distractedTime: updated.distractedTime + elapsed);
        }
      }
    }

    _lastObservedApp = foregroundApp;
    _currentSession = updated;
  }

  /// Whether [appName] counts as a distraction for [session]. "Blocked"
  /// only means "counts as a distraction"; nothing is actually prevented
  /// from opening. This app itself never counts.
  bool _isDistraction(FocusSession session, String appName) {
    final normalized = appName.toLowerCase();
    if (normalized == ownAppName.toLowerCase()) return false;

    bool listed(List<String> apps) =>
        apps.any((app) => app.toLowerCase() == normalized);

    if (listed(session.blockedApps)) return true;
    if (session.allowedApps.isNotEmpty && !listed(session.allowedApps)) {
      return true;
    }
    return false;
  }

  /// Start Pomodoro timer
  void _startPomodoroTimer() {
    if (_currentSession?.type != FocusType.pomodoro) return;

    final phaseDuration = _getPomodoroPhaseDuration(_currentSession!.pomodoroPhase!);
    
    _pomodoroTimer = Timer(phaseDuration, () {
      _handlePomodoroPhaseComplete();
    });
  }

  /// Handle Pomodoro phase completion
  void _handlePomodoroPhaseComplete() {
    if (_currentSession == null) return;

    final currentPhase = _currentSession!.pomodoroPhase!;
    final currentRound = _currentSession!.pomodoroRound;
    
    PomodoroPhase nextPhase;
    int nextRound = currentRound;

    switch (currentPhase) {
      case PomodoroPhase.focus:
        // After focus, take a break
        nextPhase = (currentRound % 4 == 0) ? PomodoroPhase.longBreak : PomodoroPhase.shortBreak;
        break;
      case PomodoroPhase.shortBreak:
      case PomodoroPhase.longBreak:
        // After break, start next focus round
        nextPhase = PomodoroPhase.focus;
        nextRound = currentRound + 1;
        break;
    }

    final updatedSession = _currentSession!.copyWith(
      pomodoroPhase: nextPhase,
      pomodoroRound: nextRound,
    );

    _currentSession = updatedSession;
    
    // Start timer for next phase
    _startPomodoroTimer();
  }

  /// Get Pomodoro phase duration
  Duration _getPomodoroPhaseDuration(PomodoroPhase phase) {
    switch (phase) {
      case PomodoroPhase.focus:
        return const Duration(minutes: 25);
      case PomodoroPhase.shortBreak:
        return const Duration(minutes: 5);
      case PomodoroPhase.longBreak:
        return const Duration(minutes: 15);
    }
  }

  /// Calculate productivity score.
  ///
  /// A session that reaches its target without distractions scores 100,
  /// whatever its type. The base scales with progress toward the target;
  /// each switch into a distracting app subtracts 5, and the share of the
  /// session spent in distracting apps subtracts proportionally from the
  /// whole score, so a session spent entirely in them scores 0.
  double _calculateProductivityScore(FocusSession session, Duration effectiveFocusTime) {
    double score;

    if (session.targetDuration != null &&
        session.targetDuration!.inSeconds > 0) {
      score = 100.0 *
          (effectiveFocusTime.inSeconds / session.targetDuration!.inSeconds)
              .clamp(0.0, 1.0);
    } else {
      // Without a target there is nothing to reach: grow with time, two
      // points per minute, full after 50 focused minutes.
      score = min(effectiveFocusTime.inMinutes * 2.0, 100.0);
    }

    // Penalty per switch into a distracting app
    score -= session.distractionCount * 5;

    // Penalty for the share of the session spent in distracting apps:
    // proportional to the whole score, so spending the entire session in
    // them scores 0 rather than a passing grade.
    if (effectiveFocusTime.inSeconds > 0) {
      final distractedShare = (session.distractedTime.inSeconds /
              effectiveFocusTime.inSeconds)
          .clamp(0.0, 1.0);
      score -= distractedShare * 100;
    }

    return score.clamp(0, 100);
  }

  /// Calculate achievements
  List<String> _calculateAchievements(FocusSession session,
      Duration effectiveFocusTime, bool distractionsTracked) {
    final achievements = <String>[];

    if (effectiveFocusTime.inMinutes >= 25) {
      achievements.add('Focused Mind');
    }

    if (effectiveFocusTime.inHours >= 1) {
      achievements.add('Deep Focus');
    }

    if (effectiveFocusTime.inHours >= 2) {
      achievements.add('Flow State');
    }

    // Only meaningful when distractions were actually tracked.
    if (distractionsTracked && session.distractionCount == 0) {
      achievements.add('Distraction Free');
    }
    
    if (session.type == FocusType.pomodoro && session.pomodoroRound >= 4) {
      achievements.add('Pomodoro Master');
    }
    
    return achievements;
  }

  /// Get default duration for focus type
  Duration _getDefaultDuration(FocusType type) {
    switch (type) {
      case FocusType.pomodoro:
        return const Duration(minutes: 25);
      case FocusType.deepWork:
        return const Duration(hours: 2);
      case FocusType.meeting:
        return const Duration(minutes: 60);
      case FocusType.activeBreak:
        return const Duration(minutes: 15);
      default:
        return const Duration(minutes: 30);
    }
  }

  /// Generate unique session ID
  String _generateSessionId() {
    return 'session_${_now().millisecondsSinceEpoch}_${Random().nextInt(1000)}';
  }

  /// Save session to storage
  Future<void> _saveSession(FocusSession session) async {
    final sessions = await getFocusSessions();
    final existingIndex = sessions.indexWhere((s) => s.id == session.id);
    
    if (existingIndex != -1) {
      sessions[existingIndex] = session;
    } else {
      sessions.add(session);
    }
    
    // Keep only last 100 sessions
    if (sessions.length > 100) {
      sessions.removeRange(0, sessions.length - 100);
    }
    
    final jsonList = sessions.map((s) => s.toJson()).toList();
    await _storage.saveData(_sessionsKey, jsonList);
  }

  /// Get all focus sessions
  Future<List<FocusSession>> getFocusSessions() async {
    final data = await _storage.getData(_sessionsKey);
    if (data == null) return [];
    
    final jsonList = List<Map<String, dynamic>>.from(data);
    return jsonList.map((json) => FocusSession.fromJson(json)).toList();
  }

  /// Get today's focus sessions
  Future<List<FocusSession>> getTodayFocusSessions() async {
    final sessions = await getFocusSessions();
    final today = _now();
    final todayStart = DateTime(today.year, today.month, today.day);
    
    return sessions.where((session) {
      final sessionDate = DateTime(
        session.startTime.year,
        session.startTime.month,
        session.startTime.day,
      );
      return sessionDate.isAtSameMomentAs(todayStart);
    }).toList();
  }

  // Planned sessions. They are stored with the ordinary sessions, in state
  // planned, and never start on their own: at their time they are offered
  // through [onPlannedSessionDue], once each.

  /// Plans a session for [startAt], later today or tomorrow.
  Future<FocusSession> planFocusSession({
    required FocusType type,
    required Duration targetDuration,
    required DateTime startAt,
    String? goal,
  }) async {
    final planned = FocusSession(
      id: 'planned_${_now().millisecondsSinceEpoch}_${Random().nextInt(1000)}',
      type: type,
      state: FocusSessionState.planned,
      startTime: startAt,
      targetDuration: targetDuration,
      goal: goal,
    );
    await _saveSession(planned);
    return planned;
  }

  /// Saves a changed planned session. A moved one is offered again at its
  /// new time.
  Future<void> updatePlannedSession(FocusSession session) async {
    _offeredPlannedIds.remove(session.id);
    await _saveSession(session);
  }

  /// Removes a session, planned or stored, by its id.
  Future<void> deleteSession(String id) async {
    final sessions = await getFocusSessions();
    sessions.removeWhere((session) => session.id == id);
    await _storage.saveData(
      _sessionsKey,
      [for (final session in sessions) session.toJson()],
    );
  }

  /// The planned sessions that are still worth showing: not yet further
  /// past their time than [plannedSessionGrace], soonest first.
  Future<List<FocusSession>> getPlannedSessions() async {
    final now = _now();
    return (await getFocusSessions())
        .where((session) =>
            session.state == FocusSessionState.planned &&
            !_isExpired(session, now))
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
  }

  /// Starts a planned session now and removes the plan. The app lists are
  /// chosen at start, like for any other session.
  Future<FocusSession> startPlannedSession(
    FocusSession planned, {
    List<String>? allowedApps,
    List<String>? blockedApps,
  }) async {
    await deleteSession(planned.id);
    _offeredPlannedIds.remove(planned.id);
    return startFocusSession(
      type: planned.type,
      targetDuration: planned.targetDuration,
      goal: planned.goal,
      allowedApps: allowedApps,
      blockedApps: blockedApps,
    );
  }

  /// Watches for planned sessions coming due. The shell starts this once.
  void startPlannedSessionWatch() {
    _plannedWatchTimer ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) => checkPlannedSessions(),
    );
    checkPlannedSessions();
  }

  void stopPlannedSessionWatch() {
    _plannedWatchTimer?.cancel();
    _plannedWatchTimer = null;
  }

  /// Offers every planned session whose time has come, once, and quietly
  /// drops those whose time has been past for longer than
  /// [plannedSessionGrace].
  ///
  /// While a session is running or paused nothing is offered — an offer
  /// would interrupt the very focus it is meant to protect. The plan is
  /// held and offered once the session has ended, if its time has not been
  /// past for longer than the grace by then.
  Future<void> checkPlannedSessions() async {
    final now = _now();
    final sessions = await getFocusSessions();
    final expired = [
      for (final session in sessions)
        if (session.state == FocusSessionState.planned &&
            _isExpired(session, now))
          session.id,
    ];
    if (expired.isNotEmpty) {
      sessions.removeWhere((session) => expired.contains(session.id));
      _offeredPlannedIds.removeAll(expired);
      await _storage.saveData(
        _sessionsKey,
        [for (final session in sessions) session.toJson()],
      );
    }
    if (_currentSession != null) return;
    for (final session in sessions) {
      if (session.state != FocusSessionState.planned) continue;
      if (now.isBefore(session.startTime)) continue;
      if (!_offeredPlannedIds.add(session.id)) continue;
      onPlannedSessionDue?.call(session);
    }
  }

  /// Stores the running session as far as it was counted; for quitting. It
  /// gets no end and no result, because nobody ended it: the strip shows a
  /// session without an end for the time that was counted.
  Future<void> flushBeforeQuit() async {
    final session = _currentSession;
    if (session != null) await _saveSession(session);
  }

  /// Forgets the running session and every offer without storing anything.
  /// For deleting everything that was recorded.
  void discardAll() {
    _sessionTimer?.cancel();
    _pomodoroTimer?.cancel();
    _isMonitoring = false;
    _currentSession = null;
    _breaks.clear();
    _offeredPlannedIds.clear();
  }

  bool _isExpired(FocusSession planned, DateTime now) =>
      now.isAfter(planned.startTime.add(plannedSessionGrace));

  /// Public getters
  FocusSession? get currentSession => _currentSession;
  @visibleForTesting
  bool get hasActiveSession => _currentSession?.isActive ?? false;
  bool get isMonitoring => _isMonitoring;

  /// Pauses and sleep gaps of the running session, for its strip. In
  /// memory only; a pause that is still going on is not in it yet.
  List<FocusBreak> get currentSessionBreaks => List.unmodifiable(_breaks);
}
