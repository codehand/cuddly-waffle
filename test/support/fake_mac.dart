import 'dart:async';
import 'dart:io';
import 'package:cuddly_waffle/services/app_clock.dart';
import 'package:cuddly_waffle/services/input_activity_service.dart';
import 'package:cuddly_waffle/services/macos_app_tracker.dart';

import 'fake_input.dart';

/// What the tracker sees of the Mac: the app in front, whether anybody is
/// there, and the input event counters. No test ever asks the real one.
class FakeMac {
  FakeMac({String? front}) {
    this.front = front;
  }

  /// The keyboard and mouse the input service watches.
  final FakeInputSampler input = FakeInputSampler();

  /// Null when macOS does not answer. The native sampler sees the same app.
  String? get front => _front;
  set front(String? app) {
    _front = app;
    input.front(AppClock.now(), app == null ? null : '/Applications/$app.app');
  }

  String? _front;

  /// Whether the native side of the input counters gives no answer.
  bool isSamplerStuck = false;

  /// Whether the app may see what is in front.
  bool isAllowed = true;
  bool isLocked = false;

  /// Whether the display sleeps, as after `pmset displaysleepnow`.
  bool isScreenOff = false;

  /// Time since the last key or mouse move.
  Duration idle = Duration.zero;

  /// Puts a tracker that watches this Mac in the place of the real one, and
  /// an input service that counts this Mac's keyboard and mouse.
  MacOSAppTracker install() {
    final service = InputActivityService.forTesting(
      source: () => isSamplerStuck
          ? Completer<List<InputSample>>().future
          : input.take(),
    );
    InputActivityService.useForTesting(service);
    final tracker = MacOSAppTracker.forTesting(
      runProcess: _run,
      inputCollector: service.collect,
      activityReader: () async => ActivityState(
        idle: idle,
        displaySleepPrevented: false,
        screenLocked: isLocked,
        displayAsleep: isScreenOff,
      ),
    );
    MacOSAppTracker.useForTesting(tracker);
    return tracker;
  }

  Future<ProcessResult> _run(String executable, List<String> arguments) async {
    if (!isAllowed) {
      return ProcessResult(
        0,
        1,
        '',
        'Not authorized to send Apple events to System Events. (-1743)',
      );
    }
    final app = front;
    if (app == null) return ProcessResult(0, 1, '', 'busy');
    final asksForPath = arguments.join(' ').contains('POSIX path');
    return ProcessResult(0, 0, asksForPath ? '/Applications/$app.app' : app, '');
  }
}
