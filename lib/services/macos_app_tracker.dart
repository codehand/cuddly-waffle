import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/app_usage.dart';
import 'app_clock.dart';
import 'input_activity_service.dart';
import 'storage_service.dart';

/// Signature of [Process.run]; replaceable in tests.
typedef ProcessRunner = Future<ProcessResult> Function(
    String executable, List<String> arguments);

/// Snapshot of system input activity reported by the macOS side.
class ActivityState {
  const ActivityState({
    required this.idle,
    required this.displaySleepPrevented,
    this.screenLocked = false,
    this.displayAsleep = false,
  });

  /// Time since the last keyboard, mouse or scroll input.
  final Duration idle;

  /// Whether some process holds a power assertion that keeps the display
  /// awake, as video players and call apps do.
  final bool displaySleepPrevented;

  /// Whether the session's screen is locked right now.
  final bool screenLocked;

  /// Whether the main display is asleep right now.
  final bool displayAsleep;
}

/// Reads the current [ActivityState]; null when no information is
/// available (old native build, or the channel failed). Replaceable in
/// tests.
typedef ActivityStateReader = Future<ActivityState?> Function();

/// One attempt to read the frontmost app.
class _FrontmostAppReading {
  const _FrontmostAppReading._(this.appName, this.permissionDenied);
  const _FrontmostAppReading.detected(String appName) : this._(appName, false);
  const _FrontmostAppReading.transientFailure() : this._(null, false);
  const _FrontmostAppReading.permissionDenied() : this._(null, true);

  final String? appName;
  final bool permissionDenied;
}

class MacOSAppTracker {
  static MacOSAppTracker? _instance;
  static MacOSAppTracker get instance => _instance ??= MacOSAppTracker._();

  /// Puts [tracker] in the place of the real one; null brings a new real one.
  @visibleForTesting
  static void useForTesting(MacOSAppTracker? tracker) => _instance = tracker;

  MacOSAppTracker._()
      : _runProcess = Process.run,
        _now = AppClock.now,
        _appleScriptTimeout = const Duration(seconds: 2),
        _readActivityState = _readActivityStateFromChannel,
        _collectInput = _collectIntoService,
        _pollOnTimer = true;

  /// Lets tests stand in for the osascript call, the clock, the timeout and
  /// the system activity information, so behaviour is checkable without
  /// macOS permissions.
  @visibleForTesting
  MacOSAppTracker.forTesting({
    ProcessRunner? runProcess,
    DateTime Function()? now,
    Duration? appleScriptTimeout,
    ActivityStateReader? activityReader,
    Future<void> Function({FrontApp? front})? inputCollector,
  })  : _runProcess = runProcess ?? Process.run,
        _now = now ?? AppClock.now,
        _appleScriptTimeout = appleScriptTimeout ?? const Duration(seconds: 2),
        _readActivityState = activityReader ?? _noActivityInformation,
        _collectInput = inputCollector ?? _collectNowhere,
        // With an injected clock, polls come from the test; a wall-clock
        // timer next to a frozen clock would only add noise.
        _pollOnTimer = now == null;

  final ProcessRunner _runProcess;
  final DateTime Function() _now;
  final Duration _appleScriptTimeout;
  final ActivityStateReader _readActivityState;

  /// Where the keyboard and mouse samples go after every poll; the real
  /// service in the app, a stand-in or nothing in tests.
  final Future<void> Function({FrontApp? front}) _collectInput;
  final bool _pollOnTimer;

  static Future<void> _collectIntoService({FrontApp? front}) =>
      InputActivityService.instance.collect(front: front);

  static Future<void> _collectNowhere({FrontApp? front}) async {}

  /// Channel served by macos/Runner/MainFlutterWindow.swift.
  @visibleForTesting
  static const MethodChannel systemActivityChannel =
      MethodChannel('brainrot/system_activity');

  static Future<ActivityState?> _noActivityInformation() async => null;

  static Future<ActivityState?> _readActivityStateFromChannel() async {
    try {
      final result = await systemActivityChannel
          .invokeMethod<Map<Object?, Object?>>('getActivityState');
      if (result == null) return null;
      final idleSeconds = (result['idleSeconds'] as num?)?.toDouble() ?? 0;
      return ActivityState(
        idle: Duration(milliseconds: (idleSeconds * 1000).round()),
        displaySleepPrevented: result['displaySleepPrevented'] == true,
        screenLocked: result['screenLocked'] == true,
        displayAsleep: result['displayAsleep'] == true,
      );
    } catch (e) {
      // Old native build or channel failure: behave as before #7 and rely
      // on the Dart-side safety net alone.
      return null;
    }
  }

  /// How long a session may stay open while the frontmost app cannot be
  /// read. Three missed 5-second polls in a row means detection is broken
  /// rather than momentarily slow; closing at the last confirmed time then
  /// caps wrongly attributed time at this value.
  static const Duration maxUnconfirmedGap = Duration(seconds: 15);

  /// A session closing right after a successful poll ends at the closing
  /// moment itself, so that stored sessions stay contiguous across ordinary
  /// app switches. That only applies while the last confirmation is at most
  /// this old: one poll interval plus the osascript timeout, the normal gap
  /// between two successful polls. Anything older means a poll failed or the
  /// timer stalled (for example during system sleep), and the session ends
  /// at the last confirmed time instead.
  static const Duration maxContiguousGap = Duration(seconds: 8);

  /// After [idleThreshold] without any activity, the user is considered
  /// away: the session ends at the last activity and nothing is recorded
  /// until activity resumes. Activity means input, or a power assertion
  /// keeping the display awake (video, calls), whichever is later.
  ///
  /// The user picks the threshold in the rules view; it is stored under
  /// [idleThresholdKey] in whole minutes and loaded when tracking starts.
  static const Duration defaultIdleThreshold = Duration(minutes: 5);

  /// Storage key of the chosen [idleThreshold].
  static const String idleThresholdKey = 'idle_threshold_minutes';

  Duration _idleThreshold = defaultIdleThreshold;
  Duration get idleThreshold => _idleThreshold;

  /// True while tracking runs. The rules view listens to it so the shown
  /// state is the real one (#30).
  final ValueNotifier<bool> trackingActive = ValueNotifier(false);

  /// Reads the stored away threshold; without one the default applies.
  Future<void> loadIdleThreshold() async {
    final stored = await _storage.getData(idleThresholdKey);
    if (stored is int && stored > 0) {
      _idleThreshold = Duration(minutes: stored);
    }
  }

  /// Sets how long without activity counts as away, and remembers it.
  Future<void> setIdleThreshold(Duration value) async {
    _idleThreshold = value;
    await _storage.saveData(idleThresholdKey, value.inMinutes);
  }

  Timer? _trackingTimer;
  String? _currentAppName;
  String? _currentAppPath;
  DateTime? _currentAppStartTime;
  DateTime? _lastConfirmedTime;
  bool _isTracking = false;
  bool _isPolling = false;
  bool _permissionMissing = false;

  /// The last poll at which something kept the display awake. Watching a
  /// film produces no input, so after playback stops this marks when the
  /// user was last certainly there.
  DateTime? _lastDisplayAwakeTime;

  final StorageService _storage = StorageService.instance;

  // Start tracking app usage
  Future<void> startTracking() async {
    if (_isTracking) return;

    _isTracking = true;
    trackingActive.value = true;
    await _storage.init();
    await loadIdleThreshold();
    // Turned off again in the meantime.
    if (!_isTracking) return;

    // Receive sleep, wake, lock and unlock notifications from the native
    // side; on builds without the channel nothing arrives and the Dart-side
    // safety net still applies.
    systemActivityChannel.setMethodCallHandler((call) async {
      if (call.method == 'systemEvent') {
        handleSystemEvent(call.arguments as String? ?? '');
      }
    });

    // Track every 5 seconds
    if (_pollOnTimer) {
      _trackingTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
        _trackCurrentApp();
      });
    }

    // Start with current app
    _trackCurrentApp();
  }

  /// Handles a sleep, wake, lock or unlock notification from macOS.
  ///
  /// A start event only closes the running session early, at the precise
  /// moment use stopped. Whether recording stays paused is decided by the
  /// state each poll reads, never by waiting for the matching end event:
  /// macOS may hold distributed notifications back while the app is not
  /// active, and a cancelled sleep may send no wake event at all.
  @visibleForTesting
  void handleSystemEvent(String event) {
    switch (event) {
      case 'willSleep':
      case 'screensDidSleep':
      case 'screenLocked':
        final now = _now();
        _closeCurrentSession(_sessionEndFor(now) ?? now);
        print('Recording stopped ($event)');
      case 'didWake':
      case 'screensDidWake':
      case 'screenUnlocked':
        // The next poll reads the real state and resumes by itself.
        break;
    }
  }

  /// The app itself has just turned the screen off, with the button of the
  /// menu bar panel (ScreenOffService). Use stops here, at the moment macOS
  /// took the command, also when its own word of it comes late or never.
  /// From then on the polls decide as always: a screen that is on again, or
  /// never went off, is recorded again by the next one.
  void screenTurnedOff() => handleSystemEvent('screensDidSleep');

  // Stop tracking
  void stopTracking() {
    if (!_isTracking) return;
    
    _isTracking = false;
    trackingActive.value = false;
    _trackingTimer?.cancel();
    _trackingTimer = null;

    final now = _now();
    _closeCurrentSession(_sessionEndFor(now) ?? now);
  }

  /// Runs one poll, as the tracking timer would.
  @visibleForTesting
  Future<void> pollOnce() => _trackCurrentApp();

  /// The session that is still open, as records up to the last confirmed
  /// moment, split at midnight like stored ones.
  ///
  /// Storage always lags by one session, because a session is stored when
  /// it ends; limits, the Day view and the menu bar add this on top of
  /// [StorageService.getAppUsage] to see the present. Empty while the user
  /// is away, the screen is locked, permission is missing or tracking is
  /// off: then nothing is certain. Nothing about storing changes.
  List<AppUsage> get runningUsage {
    final name = _currentAppName;
    final path = _currentAppPath;
    final start = _currentAppStartTime;
    final end = _lastConfirmedTime;
    if (!_isTracking ||
        _permissionMissing ||
        name == null ||
        path == null ||
        start == null ||
        end == null ||
        !end.isAfter(start)) {
      return const [];
    }

    final records = <AppUsage>[];
    var segmentStart = start;
    while (true) {
      final nextMidnight = DateTime(
          segmentStart.year, segmentStart.month, segmentStart.day + 1);
      final crossesMidnight = end.isAfter(nextMidnight);
      final segmentEnd = crossesMidnight ? nextMidnight : end;
      if (segmentEnd.isAfter(segmentStart)) {
        records.add(AppUsage(
          appName: name,
          executablePath: path,
          startTime: segmentStart,
          endTime: segmentEnd,
          duration: segmentEnd.difference(segmentStart),
          date: segmentStart,
        ));
      }
      if (!crossesMidnight) break;
      segmentStart = nextMidnight;
    }
    return records;
  }

  /// Forgets the open session without storing it. For deleting everything
  /// that was recorded; the next poll starts a new one.
  void discardOpenSession() {
    _currentAppName = null;
    _currentAppPath = null;
    _currentAppStartTime = null;
    _lastConfirmedTime = null;
  }

  /// Stores the open session and waits until it is written; for quitting,
  /// so that the time in the current app is not lost. Callers put a time
  /// limit on it, quitting must never hang.
  Future<void> flushBeforeQuit() async {
    stopTracking();
    // The storage queue runs writes in order, so an empty change resolves
    // only once the session above is on disk.
    await _storage.updateAppUsage((records) => records);
  }

  // Get current foreground app on macOS
  Future<void> _trackCurrentApp() async {
    // The timer fires every 5 seconds but a poll may take longer than that
    // (osascript timeout plus the path lookup); never run two at once.
    if (_isPolling) return;
    _isPolling = true;
    try {
      final activity = await _readActivityState();

      // Read the real screen state on every poll instead of trusting that
      // every lock or sleep event gets a matching end event. With no state
      // available, never stay paused on the strength of an old event.
      if (activity != null && (activity.screenLocked || activity.displayAsleep)) {
        if (_currentAppName != null) {
          // The screen went dark or locked somewhere in the last poll gap;
          // never extend a session into it.
          _closeCurrentSession(_lastConfirmedTime ?? _now());
          print('Screen locked or asleep: session closed');
        }
        return;
      }

      if (activity != null) {
        final stateTime = _now();
        if (activity.displaySleepPrevented) {
          _lastDisplayAwakeTime = stateTime;
        }
        // The user was last certainly there at the later of the last input
        // and the last poll where something kept the display awake.
        final lastInput = stateTime.subtract(activity.idle);
        final displayAwake = _lastDisplayAwakeTime;
        final lastActivity =
            (displayAwake != null && displayAwake.isAfter(lastInput))
                ? displayAwake
                : lastInput;
        if (stateTime.difference(lastActivity) >= idleThreshold) {
          // Away: the session ends at the last activity (last input, or the
          // moment playback stopped), not at the poll that noticed, and
          // nothing is recorded until activity resumes.
          if (_currentAppName != null && _currentAppStartTime != null) {
            _closeCurrentSession(lastActivity.isBefore(_currentAppStartTime!)
                ? _currentAppStartTime!
                : lastActivity);
            print('Away for ${stateTime.difference(lastActivity).inMinutes}'
                'min: session closed at last activity');
          }
          return;
        }
      }

      final reading = await _getFrontmostApp();
      final now = _now();

      final appName = reading.appName;
      if (appName != null) {
        _permissionMissing = false;
        if (appName == _currentAppName) {
          final lastConfirmed = _lastConfirmedTime;
          if (lastConfirmed != null &&
              now.difference(lastConfirmed) > maxUnconfirmedGap) {
            // Safety net: the timer did not run for much longer than its
            // interval (sleep without a notification, for example). The gap
            // cannot be attributed even though the same app is in front
            // again, so close at the last confirmed time and start fresh.
            final path = _currentAppPath;
            _closeCurrentSession(lastConfirmed);
            _currentAppName = appName;
            _currentAppPath = path;
            _currentAppStartTime = now;
            _lastConfirmedTime = now;
            return;
          }
          _lastConfirmedTime = now;
          return;
        }

        // Foreground app changed. After an ordinary run of successful polls
        // the old session ends right where the new one starts, keeping
        // stored sessions contiguous; after failed polls it ends at the
        // last confirmed time instead.
        _closeCurrentSession(_sessionEndFor(now) ?? now);
        _currentAppName = appName;
        _currentAppPath = await _getAppPath(appName);
        _currentAppStartTime = now;
        _lastConfirmedTime = now;
        print('Tracking: $appName'); // Debug log
        return;
      }

      if (reading.permissionDenied) {
        _permissionMissing = true;
        // Permission does not come back on its own, and the app may have
        // lost access any time since the last confirmation, so close at the
        // last confirmed time right away.
        _closeCurrentSession(_lastConfirmedTime ?? now);
        return;
      }

      // Slow or failed call: keep the session open, unless the app has been
      // unconfirmed for longer than the grace period.
      final lastConfirmed = _lastConfirmedTime;
      if (lastConfirmed != null &&
          now.difference(lastConfirmed) > maxUnconfirmedGap) {
        _closeCurrentSession(lastConfirmed);
      }
    } catch (e) {
      // print('Error getting current app: $e'); // Debug log
    } finally {
      try {
        // After every poll, whatever it found: the input service counts the
        // gathered keyboard and mouse samples only while an app is being
        // recorded, and takes new baselines otherwise.
        await _collectInput(front: recordedFront);
      } catch (e) {
        // Counting input must never break the tracking itself.
      }
      _isPolling = false;
    }
  }

  /// The app whose use is being recorded right now, or null while nothing
  /// may be counted: locked, asleep, away, unknown, permission missing or
  /// tracking off.
  FrontApp? get recordedFront {
    final name = _currentAppName;
    if (!_isTracking || _permissionMissing || name == null) return null;
    return (name: name, path: _currentAppPath);
  }

  /// Reads the frontmost app via AppleScript (requires Accessibility and
  /// Automation permission). Never guesses: when the app cannot be read,
  /// the reading says why and nothing gets recorded.
  Future<_FrontmostAppReading> _getFrontmostApp() async {
    try {
      final result = await _runProcess('osascript', [
        '-e',
        'tell application "System Events" to get name of first application process whose frontmost is true'
      ]).timeout(_appleScriptTimeout);

      if (result.exitCode == 0) {
        final appName = result.stdout.toString().trim();
        if (appName.isNotEmpty) {
          return _FrontmostAppReading.detected(appName);
        }
        return const _FrontmostAppReading.transientFailure();
      }

      if (isPermissionError(result.stderr.toString())) {
        return const _FrontmostAppReading.permissionDenied();
      }
      return const _FrontmostAppReading.transientFailure();
    } catch (e) {
      // Timeouts and process errors are transient; the next poll retries.
      return const _FrontmostAppReading.transientFailure();
    }
  }

  /// Whether osascript failed because macOS permission is missing, as
  /// opposed to being slow or failing for another reason: -1743 is a denied
  /// Apple Events (Automation) request, -25211 and the assistive-access
  /// wording mean Accessibility access is not granted.
  @visibleForTesting
  static bool isPermissionError(String stderr) {
    final text = stderr.toLowerCase();
    return text.contains('-1743') ||
        text.contains('-25211') ||
        text.contains('not authorized to send apple events') ||
        text.contains('not authorised to send apple events') ||
        text.contains('assistive access');
  }

  /// Whether the last poll failed because the app lacks macOS permission.
  bool get isPermissionMissing => _permissionMissing;

  // Get app bundle path
  Future<String> _getAppPath(String appName) async {
    try {
      final result = await _runProcess('osascript', [
        '-e',
        'tell application "System Events" to get POSIX path of (file of application process "$appName")'
      ]).timeout(_appleScriptTimeout);

      if (result.exitCode == 0) {
        final path = result.stdout.toString().trim();
        if (path.isNotEmpty) {
          return path;
        }
      }
    } catch (e) {
      // Error getting app path
    }

    return '/Applications/$appName.app';
  }

  /// Where the current session ends if it is closed at [now]: at [now]
  /// itself while the app was confirmed within [maxContiguousGap] (the
  /// previous poll succeeded and the timer has not stalled), otherwise at
  /// the last confirmed time. Null when there is nothing confirmed at all.
  DateTime? _sessionEndFor(DateTime now) {
    final lastConfirmed = _lastConfirmedTime;
    if (lastConfirmed == null) return null;
    if (now.difference(lastConfirmed) <= maxContiguousGap) return now;
    return lastConfirmed;
  }

  /// Saves the current session (if any) ending at [endTime] and clears the
  /// session state.
  void _closeCurrentSession(DateTime endTime) {
    if (_currentAppName != null && _currentAppStartTime != null) {
      _saveCurrentSession(endTime);
    }
    _currentAppName = null;
    _currentAppPath = null;
    _currentAppStartTime = null;
    _lastConfirmedTime = null;
  }

  // Save current app session
  void _saveCurrentSession(DateTime endTime) {
    if (_currentAppName == null ||
        _currentAppStartTime == null ||
        _currentAppPath == null) {
      return;
    }

    // Split at local midnight so every stored record lies within one day.
    // Constructing the next date directly (instead of adding 24 hours)
    // keeps the boundary right on days when the clock changes.
    var segmentStart = _currentAppStartTime!;
    while (true) {
      final nextMidnight = DateTime(
          segmentStart.year, segmentStart.month, segmentStart.day + 1);
      final crossesMidnight = endTime.isAfter(nextMidnight);
      _storeSegment(segmentStart, crossesMidnight ? nextMidnight : endTime);
      if (!crossesMidnight) break;
      segmentStart = nextMidnight;
    }
  }

  void _storeSegment(DateTime start, DateTime end) {
    final duration = end.difference(start);

    print('Session duration: ${duration.inSeconds} seconds');

    // Only save sessions longer than 5 seconds (reduced from 10)
    if (duration.inSeconds < 5) {
      print('Session too short, not saving');
      return;
    }

    final usage = AppUsage(
      appName: _currentAppName!,
      executablePath: _currentAppPath!,
      startTime: start,
      endTime: end,
      duration: duration,
      // The record's day is the day the time was spent, not the day it was
      // saved, so a segment ending after midnight stays on its own day.
      date: start,
    );

    print('Saving session: $_currentAppName - ${duration.inMinutes} minutes ${duration.inSeconds % 60} seconds');
    _storage.addAppUsage(usage);
  }

  @visibleForTesting
  bool get isTracking => _isTracking;
  String? get currentApp => _currentAppName;

  /// Bundle path of the app in front, as stored in its usage records; the
  /// background view matches by it, because names need not agree.
  String? get currentAppPath => _currentAppPath;

  // Clear old data (older than 30 days)
  Future<void> clearOldData() async {
    final thirtyDaysAgo = AppClock.now().subtract(const Duration(days: 30));

    await _storage.updateAppUsage((allUsage) {
      final recentUsage = allUsage.where((usage) {
        return usage.date.isAfter(thirtyDaysAgo);
      }).toList();

      if (recentUsage.length != allUsage.length) {
        print('🧹 Clearing old data: ${allUsage.length - recentUsage.length} records removed');
      }
      return recentUsage;
    });
  }

  // Force refresh today's data
  Future<void> refreshTodayData() async {
    print('🔄 Force refreshing today\'s data...');
    await clearOldData();

    // Save current session if active
    if (_currentAppName != null && _currentAppStartTime != null) {
      final now = _now();
      final end = _sessionEndFor(now) ?? now;
      _saveCurrentSession(end);
      // Restart tracking for current app from where the saved part ended,
      // so refreshing loses no time and attributes none twice.
      _currentAppStartTime = end;
      _lastConfirmedTime = end;
    }
  }
}
