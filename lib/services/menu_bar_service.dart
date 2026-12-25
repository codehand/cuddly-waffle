import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../i18n/language.dart';
import '../models/focus_streak.dart';
import '../ui/day_controller.dart';
import '../ui/day_model.dart';
import '../ui/focus_controller.dart';
import '../ui/menu_bar_strings.dart';
import '../ui/ui_strings.dart';
import 'app_clock.dart';
import 'before_quit.dart';
import 'focus_session_service.dart';
import 'screen_off_service.dart';
import 'tray_service.dart';

/// The menu bar item: today's working time beside the brain icon, and a
/// panel with the day strip.
///
/// The native side (macos/Runner/StatusItemController.swift) only draws.
/// Every block, fraction and string crosses the channel ready-made, so the
/// block rules stay in Dart, and the strip in the panel is the same one the
/// window shows.
///
/// The third button of the panel turns the screen off after five seconds,
/// which [ScreenOffService] counts. In those seconds the item shows them in
/// the place of the time, and a click on it cancels.
class MenuBarService {
  MenuBarService._();
  static MenuBarService? _instance;
  static MenuBarService get instance => _instance ??= MenuBarService._();

  @visibleForTesting
  static const MethodChannel channel = MethodChannel('brainrot/menu_bar');

  DayController? _today;
  Timer? _ticker;
  String? _lastSent;
  bool _initialized = false;
  bool _saidFailure = false;

  /// Replaces what each panel action does; for tests only.
  @visibleForTesting
  Map<String, Future<void> Function()>? debugActions;

  /// Puts the item into the menu bar right away, before any data is loaded.
  Future<void> init() async {
    if (_initialized || kIsWeb || !Platform.isMacOS) return;
    _initialized = true;
    channel.setMethodCallHandler(_onCall);
    Language.instance.addListener(_push);
    ScreenOffService.instance.addListener(_onScreenOff);
    await _push(force: true);
  }

  /// Every second of the countdown, its end, and a failure. A failure cannot
  /// wait until somebody opens the panel, so the panel opens to say it: no
  /// notification, which macOS may not let through, and nothing in a window
  /// that may be hidden.
  Future<void> _onScreenOff() async {
    final failed = ScreenOffService.instance.hasFailed;
    final isNew = failed && !_saidFailure;
    _saidFailure = failed;
    await _push();
    if (!isNew) return;
    try {
      await channel.invokeMethod<void>('showPanel');
    } catch (e) {
      debugPrint('Opening the panel failed: ${e.runtimeType}');
    }
  }

  /// Follows [today]; the shell calls this once it exists.
  void attach(DayController today) {
    _today?.removeListener(_push);
    _today = today;
    today.addListener(_push);
    // One cheap check per second covers the session countdown and sessions
    // started anywhere in the app; the channel only hears about changes.
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => _push());
    _push();
  }

  void detach() {
    _today?.removeListener(_push);
    _today = null;
    _ticker?.cancel();
    _ticker = null;
    // Nobody is left to see the seconds or to cancel them.
    ScreenOffService.instance.reset();
  }

  /// How long [announceEnd] waits for the native side at most. Its answer
  /// takes no time; without one the app ends just the same.
  static const Duration announceLimit = Duration(milliseconds: 100);

  /// Starts the clock of QuitDeadline.swift: from now on the process ends
  /// within a few seconds, whatever holds it up. Only for whoever has stored
  /// everything and ends the process next; macOS's own way of quitting
  /// starts that clock natively.
  static Future<void> announceEnd() async {
    if (kIsWeb || !Platform.isMacOS) return;
    try {
      await channel.invokeMethod<void>('quitting').timeout(announceLimit);
    } catch (e) {
      debugPrint('Announcing the end failed: ${e.runtimeType}');
    }
  }

  Future<void> _onCall(MethodCall call) async {
    switch (call.method) {
      case 'action':
        await handleAction(call.arguments as String? ?? '');
      case 'panelWillOpen':
        // The panel is about to be looked at: fetch what the tracker has
        // stored in the meantime.
        _today?.refreshSoon();
        await _push(force: true);
      case 'flush':
        // macOS is about to end the app (Cmd+Q, logout, the menu) and waits
        // for the answer.
        await storeBeforeQuit();
    }
  }

  @visibleForTesting
  Future<void> handleAction(String action) async {
    final custom = debugActions?[action];
    if (custom != null) {
      await custom();
    } else {
      final sessions = FocusSessionService.instance;
      switch (action) {
        case 'open':
          await TrayService.instance.showFromBackground();
        case 'quit':
          await TrayService.instance.quitApp();
        case 'start':
          await _startFromPanel();
        case 'pause':
          await sessions.pauseCurrentSession();
        case 'resume':
          await sessions.resumeCurrentSession();
        case 'end':
          await sessions.endCurrentSession();
          _today?.refreshSoon();
        case 'screenOff':
          ScreenOffService.instance.start();
        case 'cancelScreenOff':
          ScreenOffService.instance.cancel();
      }
    }
    await _push();
  }

  /// Starts 25 minutes with the apps chosen last, so that the session gets a
  /// score like one started in the window. A second click on the way there
  /// does not start another one.
  Future<void> _startFromPanel() async {
    if (_isStarting || FocusSessionService.instance.currentSession != null) {
      return;
    }
    _isStarting = true;
    try {
      await startFocusWithLastChoice(FocusType.pomodoro);
    } finally {
      _isStarting = false;
    }
  }

  bool _isStarting = false;

  Future<void> _push({bool force = false}) async {
    if (!_initialized) return;
    final screenOff = ScreenOffService.instance;
    final payload = menuBarPayload(
      summary: _today?.data?.summary,
      now: AppClock.now(),
      session: FocusSessionService.instance.currentSession,
      screenOffIn: screenOff.secondsLeft,
      screenOffCountdown: screenOff.countdown,
      screenOffFailed: screenOff.hasFailed,
    );
    final encoded = jsonEncode(payload);
    if (!force && encoded == _lastSent) return;
    _lastSent = encoded;
    try {
      await channel.invokeMethod('update', payload);
    } catch (e) {
      // No native side: tests, or another platform. Nothing to show then.
    }
  }
}

/// How much of the 25 minutes is left; frozen while the session is paused.
Duration sessionRemaining(FocusSession session, DateTime now) {
  final target = session.targetDuration;
  if (target == null) return Duration.zero;
  final reference = session.isPaused ? (session.pausedAt ?? now) : now;
  final focused =
      reference.difference(session.startTime) - session.pausedDuration;
  final left = target - focused;
  return left.isNegative ? Duration.zero : left;
}

/// Everything the native menu bar item draws, as channel-safe values.
///
/// Block fractions use the same wall-clock mapping as the strip in the
/// window, so both show a block at the same place even on days when the
/// clock changes.
///
/// While the screen is about to go off, [screenOffIn] has the seconds that
/// are left and [screenOffCountdown] the number of that countdown: the item
/// then shows the seconds, whatever else runs, and a click on it cancels.
/// [screenOffFailed] puts a line into the panel that says so.
Map<String, Object?> menuBarPayload({
  required DaySummary? summary,
  required DateTime now,
  FocusSession? session,
  int? screenOffIn,
  int? screenOffCountdown,
  bool screenOffFailed = false,
}) {
  final day = summary?.day ?? startOfDay(now);
  final hours = summary?.hours ?? HourRange.standard;
  final range = hours.on(day);
  final rangeStart = _wallClock(range.start);
  final length = _wallClock(range.end) - rangeStart;
  double fraction(DateTime time) =>
      ((_wallClock(time) - rangeStart) / length).clamp(0.0, 1.0);

  final work = summary?.timeIn(AppGroup.work) ?? Duration.zero;
  final total = summary?.total ?? Duration.zero;

  final running =
      session != null &&
      (session.isActive || session.isPaused) &&
      session.targetDuration != null;
  final paused = running && session.isPaused;
  final left = running ? sessionRemaining(session, now) : Duration.zero;

  return {
    // For the fonts of the panel.
    'language': Language.instance.current.name,
    'title': screenOffIn != null
        ? MenuBarStrings.screenOffSeconds(screenOffIn)
        : running
        ? MenuBarStrings.countdown(left)
        : (work == Duration.zero ? '' : UiStrings.durationShort(work)),
    'itemLabel': screenOffIn != null
        ? MenuBarStrings.screenOffIn(screenOffIn)
        : running
        ? MenuBarStrings.runningItemLabel(
            UiStrings.focusType(session.type),
            left,
          )
        : MenuBarStrings.itemLabel(work),
    'heading': running
        ? (paused
              ? MenuBarStrings.pausedRemaining(left)
              : MenuBarStrings.remaining(left))
        : (work == Duration.zero
              ? MenuBarStrings.nothingYet
              : MenuBarStrings.working(work)),
    'running': running,
    'primary': running
        ? (paused ? MenuBarStrings.resume : MenuBarStrings.pause)
        : MenuBarStrings.start25,
    'primaryAction': running ? (paused ? 'resume' : 'pause') : 'start',
    'secondary': running ? MenuBarStrings.end : MenuBarStrings.openApp,
    'secondaryAction': running ? 'end' : 'open',
    'open': MenuBarStrings.open,
    'quit': MenuBarStrings.quit,
    // The button with the sign: its tooltip and its name for screen readers.
    'screenOff': MenuBarStrings.screenOff,
    'screenOffCountdown': screenOffIn == null ? null : screenOffCountdown,
    'notice': screenOffFailed ? MenuBarStrings.screenOffFailed : '',
    'axisStart': UiStrings.clock(range.start),
    'axisEnd': UiStrings.clock(range.end),
    'stripLabel': MenuBarStrings.stripLabel(work, total),
    'now': range.contains(now) ? fraction(now) : null,
    'blocks': [
      for (final block in summary?.blocks ?? const <DayBlock>[])
        {
          'from': fraction(block.start),
          'to': fraction(block.end),
          'group': block.group.index,
        },
    ],
  };
}

/// The time a clock on the wall shows; keep in step with _Scale in
/// lib/ui/day_strip.dart.
int _wallClock(DateTime time) => DateTime.utc(
  time.year,
  time.month,
  time.day,
  time.hour,
  time.minute,
  time.second,
  time.millisecond,
).millisecondsSinceEpoch;
