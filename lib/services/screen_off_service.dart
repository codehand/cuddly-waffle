import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'app_clock.dart';
import 'macos_app_tracker.dart';

/// What became of asking macOS to turn the screen off.
enum ScreenOffOutcome {
  /// macOS took the command.
  done,

  /// The native side left the screen on, because a click had cancelled or
  /// the app is quitting. Nothing went wrong and nothing is to be said.
  held,

  /// The command did not start, ended with an error, or gave no answer.
  failed,
}

/// The third button of the menu bar panel: five seconds after the click the
/// screen goes off, and only the screen. The Mac keeps running, and so does
/// a focus session, unless macOS puts the Mac to sleep afterwards: on
/// battery, with the lid closed, or, also on power, when it is set to sleep
/// after a time. macOS holds that sleep back only while the screen is on.
///
/// The seconds are counted here, so that they end with the app: whoever
/// quits or cancels keeps the screen on. The menu bar item shows them
/// ([MenuBarService] listens), and a click on it calls [cancel].
///
/// The command itself, `/usr/bin/pmset displaysleepnow`, is run by the
/// native side (macos/Runner/ScreenOff.swift), which also has the last word
/// on whether the screen may still go off: a click that cancels arrives
/// there first.
class ScreenOffService extends ChangeNotifier {
  ScreenOffService._();
  static final ScreenOffService instance = ScreenOffService._();

  /// How long the user has to let go of the mouse, and to change their mind.
  static const int seconds = 5;

  /// How long the native side may take to answer. It gives the command five
  /// seconds itself.
  static const Duration answerLimit = Duration(seconds: 10);

  /// A countdown that ends this much later than it should was held up: the
  /// Mac slept in between. Whoever wakes it then did not ask for a dark
  /// screen, so it is dropped.
  static const Duration heldUpLimit = Duration(seconds: 10);

  /// How long the panel says that the screen could not be turned off.
  static const Duration noticeTime = Duration(seconds: 30);

  /// Asks macOS to turn the screen off when the countdown with this number
  /// has run out. Tests put their own here; none ever runs the real command.
  @visibleForTesting
  Future<ScreenOffOutcome> Function(int countdown) command = askNative;

  /// What happens once macOS has taken the command: [tellTracker].
  @visibleForTesting
  void Function() onTurnedOff = tellTracker;

  Timer? _ticker;
  Timer? _noticeTimer;
  int? _left;
  DateTime? _startedAt;
  bool _isAsking = false;
  bool _hasFailed = false;

  // Numbers go on from the time the app started, so that one from before a
  // restart of the Dart side is never met again by the native side.
  int _number = AppClock.now().millisecondsSinceEpoch ~/ 1000;

  /// The seconds until the screen goes off, or null when it is not about to.
  int? get secondsLeft => _left;

  /// The number of the countdown that is running, or null. The native side
  /// needs it to tell a cancelled countdown from the next one.
  int? get countdown => _left == null ? null : _number;

  /// Whether the last attempt failed and that still has to be said.
  bool get hasFailed => _hasFailed;

  /// The click on the button. Another one while the seconds run, or while
  /// macOS is being asked, starts nothing.
  void start() {
    if (_left != null || _isAsking) return;
    _noticeTimer?.cancel();
    _hasFailed = false;
    _number++;
    _left = seconds;
    _startedAt = AppClock.now();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    notifyListeners();
  }

  /// Leaves the screen on: the click on the menu bar item, and quitting.
  void cancel() {
    if (_left == null) return;
    _stop();
    notifyListeners();
  }

  /// Forgets everything that is under way or still to be said, without
  /// asking macOS for anything. For the end of the window, and for tests.
  void reset() {
    _stop();
    _noticeTimer?.cancel();
    _noticeTimer = null;
    _hasFailed = false;
    notifyListeners();
  }

  void _stop() {
    _ticker?.cancel();
    _ticker = null;
    _left = null;
    _startedAt = null;
  }

  void _tick() {
    final left = _left;
    final startedAt = _startedAt;
    if (left == null || startedAt == null) return;
    if (left > 1) {
      _left = left - 1;
      notifyListeners();
      return;
    }
    final number = _number;
    final took = AppClock.now().difference(startedAt);
    _stop();
    notifyListeners();
    if (took > const Duration(seconds: seconds) + heldUpLimit) {
      debugPrint('The screen stays on: the countdown took $took');
      return;
    }
    unawaited(_turnOff(number));
  }

  Future<void> _turnOff(int number) async {
    _isAsking = true;
    ScreenOffOutcome outcome;
    try {
      outcome = await command(number).timeout(answerLimit);
    } catch (e) {
      debugPrint('Turning the screen off failed: $e');
      outcome = ScreenOffOutcome.failed;
    } finally {
      _isAsking = false;
    }
    switch (outcome) {
      case ScreenOffOutcome.done:
        onTurnedOff();
      case ScreenOffOutcome.held:
        break;
      case ScreenOffOutcome.failed:
        _hasFailed = true;
        _noticeTimer?.cancel();
        _noticeTimer = Timer(noticeTime, () {
          _hasFailed = false;
          notifyListeners();
        });
        notifyListeners();
    }
  }

  /// The channel of the menu bar item; StatusItemController.swift answers.
  static const MethodChannel _channel = MethodChannel('brainrot/menu_bar');

  /// The real [command]: the native side runs pmset, unless it knows better.
  @visibleForTesting
  static Future<ScreenOffOutcome> askNative(int countdown) async {
    final answer = await _channel.invokeMethod<Map<Object?, Object?>>(
      'turnScreenOff',
      countdown,
    );
    return fromNative(answer);
  }

  /// Reads the answer of ScreenOff.Outcome.message in Swift. Anything that
  /// is not understood counts as failed: better said once too often.
  @visibleForTesting
  static ScreenOffOutcome fromNative(Map<Object?, Object?>? answer) {
    switch (answer?['outcome']) {
      case 'done':
        return ScreenOffOutcome.done;
      case 'held':
        debugPrint('The screen stays on: ${answer?['detail']}');
        return ScreenOffOutcome.held;
      default:
        debugPrint('Turning the screen off failed: ${answer?['detail']}');
        return ScreenOffOutcome.failed;
    }
  }

  /// The time from here on is not use of the app in front.
  @visibleForTesting
  static void tellTracker() => MacOSAppTracker.instance.screenTurnedOff();
}
