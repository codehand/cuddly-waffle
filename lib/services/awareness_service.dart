import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../models/focus_streak.dart';
import 'app_clock.dart';
import 'storage_service.dart';
import 'macos_app_tracker.dart';

/// Service for real-time awareness and pattern detection
class AwarenessService {
  static AwarenessService? _instance;
  static AwarenessService get instance => _instance ??= AwarenessService._();
  AwarenessService._()
      : _now = AppClock.now,
        _currentApp = _readTrackerApp;

  /// Lets tests stand in for the clock and the foreground-app reading, so
  /// behaviour is checkable without timers or macOS permissions.
  @visibleForTesting
  AwarenessService.forTesting({
    DateTime Function()? now,
    String? Function()? currentApp,
  })  : _now = now ?? AppClock.now,
        _currentApp = currentApp ?? _readTrackerApp;

  static String? _readTrackerApp() => MacOSAppTracker.instance.currentApp;

  final DateTime Function() _now;
  final String? Function() _currentApp;

  final StorageService _storage = StorageService.instance;

  /// App switches count within this sliding window, so the count falls
  /// again once switching stops instead of growing forever.
  static const Duration switchWindow = Duration(minutes: 5);

  /// At most one pattern per app and type is stored within this period.
  /// Detection runs every 15 seconds and keeps matching while the behaviour
  /// lasts, so without a cooldown one episode would be stored dozens of
  /// times.
  static const Duration patternCooldown = Duration(minutes: 15);

  /// The longest gap between two detection ticks that still counts as
  /// continuous observation. Ticks run every 15 seconds, so a gap this long
  /// means the machine slept or monitoring stalled and nothing saw the
  /// foreground app meanwhile: every app session starts over. A merely late
  /// timer stays well under this. (Same approach as
  /// MindfulnessService.maxCheckGap.)
  static const Duration maxTickGap = Duration(minutes: 2);

  final List<ContextData> _contextHistory = [];
  final Map<String, DateTime> _appStartTimes = {};
  final Map<String, int> _appSwitchCounts = {};
  final List<DateTime> _switchTimes = [];
  DateTime? _lastTickTime;
  final Set<String> _triggeredAchievements = {}; // Track triggered achievements
  Timer? _awarenessTimer;
  bool _isMonitoring = false;

  // Callbacks
  Function(FocusStreak)? onFocusStreakUpdated;
  Function(String)? onAchievementUnlocked;

  // Storage keys
  static const String _focusStreakKey = 'focus_streak';
  static const String _usagePatternsKey = 'usage_patterns';

  /// Start awareness monitoring
  Future<void> startMonitoring() async {
    if (_isMonitoring) return;

    _isMonitoring = true;

    // Reset achievements for new day
    _resetDailyAchievements();

    // Monitor every 15 seconds for pattern detection
    _awarenessTimer = Timer.periodic(const Duration(seconds: 15), (timer) {
      _updateAwareness();
    });

    print('Awareness monitoring started');
  }

  /// Stop awareness monitoring
  void stopMonitoring() {
    _isMonitoring = false;
    _awarenessTimer?.cancel();
    _awarenessTimer = null;
    print('Awareness monitoring stopped');
  }

  /// Runs one detection tick, as the 15-second timer would.
  @visibleForTesting
  Future<void> tickOnce() => _updateAwareness();

  /// Update awareness data
  Future<void> _updateAwareness() async {
    final currentApp = _currentApp();
    if (currentApp == null) {
      print('🧠 Awareness: No current app detected');
      return;
    }

    final now = _now();

    // Update app start times and record actual switches
    String? previousApp;
    if (_contextHistory.isNotEmpty) {
      previousApp = _contextHistory.last.currentApp;
    }

    // A gap far beyond the tick interval is sleep or a stall, not app
    // usage: no app session may span it, and crossing it is no switch.
    final lastTick = _lastTickTime;
    _lastTickTime = now;
    if (lastTick != null && now.difference(lastTick) > maxTickGap) {
      _appStartTimes.clear();
      previousApp = null;
    }

    if (!_appStartTimes.containsKey(currentApp) || previousApp != currentApp) {
      _appStartTimes[currentApp] = now;
    }

    // Only a change from one observed app to another is a switch; the first
    // observation of the day is not.
    if (previousApp != null && previousApp != currentApp) {
      _switchTimes.add(now);
      print('🧠 App Switch: $previousApp → $currentApp');
    }
    _pruneSwitchTimes(now);

    // Create context data
    final contextData = ContextData(
      timestamp: now,
      currentApp: currentApp,
      sessionDuration: now.difference(_appStartTimes[currentApp]!),
      appSwitchCount: _switchTimes.length,
      isWorkHours: _isWorkHours(now),
      isWeekend: _isWeekend(now),
      recentApps: _getRecentApps(),
    );

    _contextHistory.add(contextData);

    // Keep only last 100 context entries
    if (_contextHistory.length > 100) {
      _contextHistory.removeAt(0);
    }

    // Detect patterns
    await _detectUsagePatterns(contextData);
  }

  /// Drop switches that fell out of the sliding window.
  void _pruneSwitchTimes(DateTime now) {
    final cutoff = now.subtract(switchWindow);
    _switchTimes.removeWhere((time) => !time.isAfter(cutoff));
  }

  /// Number of recorded switches after [cutoff].
  int _switchesSince(DateTime cutoff) {
    return _switchTimes.where((time) => time.isAfter(cutoff)).length;
  }

  /// Number of app switches currently inside the sliding window.
  @visibleForTesting
  int get recentSwitchCount {
    final cutoff = _now().subtract(switchWindow);
    return _switchesSince(cutoff);
  }

  /// Detect usage patterns
  Future<void> _detectUsagePatterns(ContextData context) async {
    // Detect mindless scrolling
    if (_detectMindlessScrolling(context)) {
      final pattern = UsagePattern(
        appName: context.currentApp,
        detectedAt: context.timestamp,
        type: PatternType.mindlessScrolling,
        duration: context.sessionDuration,
        frequency: context.appSwitchCount,
        confidence: 0.8,
        description: 'Rapid app switching detected - possible mindless scrolling',
      );

      await _saveUsagePattern(pattern);
    }

    // Detect deep focus
    if (_detectDeepFocus(context)) {
      final pattern = UsagePattern(
        appName: context.currentApp,
        detectedAt: context.timestamp,
        type: PatternType.deepFocus,
        duration: context.sessionDuration,
        frequency: 1,
        confidence: 0.9,
        description: 'Extended focused session detected',
      );

      await _saveUsagePattern(pattern);
    }

    // Detect procrastination
    if (_detectProcrastination(context)) {
      final pattern = UsagePattern(
        appName: context.currentApp,
        detectedAt: context.timestamp,
        type: PatternType.procrastination,
        duration: context.sessionDuration,
        frequency: context.appSwitchCount,
        confidence: 0.7,
        description: 'Possible procrastination pattern during work hours',
      );

      await _saveUsagePattern(pattern);
    }
  }

  /// Detect mindless scrolling: five or more app switches within the last
  /// 75 seconds (five detection ticks of constant switching).
  bool _detectMindlessScrolling(ContextData context) {
    final cutoff = context.timestamp.subtract(const Duration(seconds: 75));
    return _switchesSince(cutoff) >= 5;
  }

  /// Detect deep focus: at least 25 uninterrupted minutes in the same app
  /// with almost no recent switches.
  bool _detectDeepFocus(ContextData context) {
    return context.isInDeepFocus;
  }

  /// Detect procrastination pattern
  bool _detectProcrastination(ContextData context) {
    if (!context.isWorkHours || context.isWeekend) return false;

    // Check if switching between non-productive apps frequently
    final distractingApps = ['Chrome', 'Safari', 'YouTube', 'Instagram', 'Twitter'];
    final isDistractingApp = distractingApps.any((app) =>
        context.currentApp.toLowerCase().contains(app.toLowerCase()));

    return isDistractingApp &&
           context.appSwitchCount > 8 &&
           context.sessionDuration < const Duration(minutes: 10);
  }

  /// Rebuild today's focus streak from the day's focus sessions and store
  /// it. FocusSessionService calls this whenever a session completes;
  /// nothing else creates or changes streaks. Because every value is
  /// derived from the sessions instead of added to the stored record, a
  /// wrong record written by an older version is replaced, never added to.
  Future<FocusStreak?> updateFocusStreakFromSessions(
      List<FocusSession> todaySessions) async {
    final ended = todaySessions
        .where((s) =>
            s.state == FocusSessionState.completed ||
            s.state == FocusSessionState.interrupted ||
            s.state == FocusSessionState.cancelled)
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    final completed = ended.where((s) => s.isCompleted).toList();
    if (completed.isEmpty) return null;

    // Current streak: completed sessions since the last interrupted or
    // cancelled one today. Longest: the longest such run today.
    var current = 0;
    var longest = 0;
    for (final session in ended) {
      if (session.isCompleted) {
        current++;
        longest = max(longest, current);
      } else {
        current = 0;
      }
    }

    final totalFocusTime = completed.fold<Duration>(
        Duration.zero, (sum, s) => sum + s.actualFocusTime);
    // Scores exist only for sessions whose distractions were tracked;
    // sessions without tracking carry no meaningful score.
    final scored = completed.where((s) => s.distractionsTracked).toList();
    final averageProductivity = scored.isEmpty
        ? 0.0
        : scored.map((s) => s.productivityScore).reduce((a, b) => a + b) /
            scored.length /
            100.0;

    final today = _now();
    final todayKey = '${today.year}-${today.month}-${today.day}';
    final streak = FocusStreak(
      date: today,
      currentStreak: current,
      longestStreak: longest,
      totalFocusTime: totalFocusTime,
      sessionsCompleted: completed.length,
      averageProductivity: averageProductivity,
    );

    await _saveFocusStreak(todayKey, streak);
    onFocusStreakUpdated?.call(streak);
    _checkAchievements(streak, todayKey);
    return streak;
  }

  /// Check for achievements for completed sessions (with duplicate
  /// prevention). Only called after a focus session completed.
  void _checkAchievements(FocusStreak streak, String todayKey) {
    _checkAndTriggerAchievement(
      'focus_starter_5_$todayKey',
      streak.currentStreak == 5,
      'Focus Starter: 5 focus sessions!',
    );

    _checkAndTriggerAchievement(
      'focus_master_10_$todayKey',
      streak.currentStreak == 10,
      'Focus Master: 10 focus sessions!',
    );

    _checkAndTriggerAchievement(
      'deep_worker_2h_$todayKey',
      streak.totalFocusTime >= const Duration(hours: 2),
      'Deep Worker: 2 hours of focus today!',
    );

    _checkAndTriggerAchievement(
      'focus_legend_20_$todayKey',
      streak.longestStreak >= 20,
      'Focus Legend: 20+ session streak!',
    );
  }

  /// Helper method to check and trigger achievement only once
  void _checkAndTriggerAchievement(String achievementId, bool condition, String message) {
    if (condition && !_triggeredAchievements.contains(achievementId)) {
      _triggeredAchievements.add(achievementId);
      onAchievementUnlocked?.call(message);
      print('🏆 Achievement unlocked: $message');
    }
  }

  /// Reset daily achievements (called on new day or service start)
  void _resetDailyAchievements() {
    final today = _now();
    final todayKey = '${today.year}-${today.month}-${today.day}';

    // Remove achievements that don't belong to today
    _triggeredAchievements.removeWhere((achievementId) =>
      !achievementId.endsWith(todayKey));

    print('🔄 Daily achievements reset for $todayKey');
  }

  /// Helper methods
  bool _isWorkHours(DateTime dateTime) {
    final hour = dateTime.hour;
    final weekday = dateTime.weekday;
    return weekday <= 5 && hour >= 9 && hour <= 17;
  }

  bool _isWeekend(DateTime dateTime) {
    return dateTime.weekday > 5;
  }

  List<String> _getRecentApps() {
    if (_contextHistory.length < 5) return [];
    final recentContexts = _contextHistory.length >= 5
        ? _contextHistory.sublist(_contextHistory.length - 5)
        : _contextHistory;

    return recentContexts
        .map((c) => c.currentApp)
        .toSet()
        .toList();
  }

  /// Storage methods

  /// Stores [pattern] unless one with the same app and type was already
  /// stored within [patternCooldown]. Returns whether it was stored.
  Future<bool> _saveUsagePattern(UsagePattern pattern) async {
    final patterns = await _getUsagePatterns();

    final alreadyStored = patterns.any((existing) =>
        existing.appName == pattern.appName &&
        existing.type == pattern.type &&
        pattern.detectedAt.difference(existing.detectedAt).abs() <
            patternCooldown);
    if (alreadyStored) {
      return false;
    }

    patterns.add(pattern);

    // Keep only last 50 patterns
    if (patterns.length > 50) {
      patterns.removeRange(0, patterns.length - 50);
    }

    final jsonList = patterns.map((p) => p.toJson()).toList();
    await _storage.saveData(_usagePatternsKey, jsonList);
    return true;
  }

  Future<List<UsagePattern>> _getUsagePatterns() async {
    final data = await _storage.getData(_usagePatternsKey);
    if (data == null) return [];

    final jsonList = List<Map<String, dynamic>>.from(data);
    return jsonList.map((json) => UsagePattern.fromJson(json)).toList();
  }

  Future<void> _saveFocusStreak(String key, FocusStreak streak) async {
    await _storage.saveData('${_focusStreakKey}_$key', streak.toJson());
  }

  Future<FocusStreak?> _getFocusStreak(String key) async {
    final data = await _storage.getData('${_focusStreakKey}_$key');
    if (data == null) return null;
    return FocusStreak.fromJson(data);
  }

  Future<FocusStreak?> _getCurrentFocusStreak() async {
    final today = _now();
    final todayKey = '${today.year}-${today.month}-${today.day}';
    return await _getFocusStreak(todayKey);
  }

  /// Public API methods
  @visibleForTesting
  Future<FocusStreak?> getCurrentFocusStreak() async {
    return await _getCurrentFocusStreak();
  }

  @visibleForTesting
  Future<List<UsagePattern>> getTodayPatterns() async {
    final patterns = await _getUsagePatterns();
    final today = _now();
    final todayStart = DateTime(today.year, today.month, today.day);

    return patterns.where((pattern) =>
        pattern.detectedAt.isAfter(todayStart)).toList();
  }

  /// Check if monitoring is active
  bool get isMonitoring => _isMonitoring;

  /// Reset awareness service for new day.
  ///
  /// Only clears in-memory state; focus streaks are stored per date and
  /// must never be deleted by a day change (see issue #5).
  Future<void> resetForNewDay() async {
    try {
      print('🏆 Awareness Service: Resetting for new day');

      // Reset daily achievements
      _resetDailyAchievements();

      // Clear cached context data
      _contextHistory.clear();
      _appStartTimes.clear();
      _appSwitchCounts.clear();

      final today = AppClock.now();
      print('🏆 Awareness Service: In-memory state reset for ${today.day}/${today.month}/${today.year}');

    } catch (e) {
      print('❌ Error resetting Awareness Service: $e');
    }
  }
}
