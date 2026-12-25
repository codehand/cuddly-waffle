import 'dart:async';
import 'package:flutter/foundation.dart';
import 'background_apps_service.dart';
import 'focus_session_service.dart';
import 'input_activity_service.dart';
import 'macos_app_tracker.dart';
import 'screen_off_service.dart';

/// How long each part of [storeBeforeQuit] may take. All of them run at the
/// same time, so this is also the limit for everything together. AppDelegate
/// waits two seconds at most.
const Duration quitLimit = Duration(milliseconds: 1500);

/// Stores what is only in memory. Every way the app ends goes through here:
/// Cmd+Q, the menu, logout and shutdown as the `flush` message of the menu
/// bar channel, the button of the panel as TrayService.quitApp. Whatever new
/// kind of data waits in memory belongs in this list.
///
/// One part that hangs or fails does not cost the others.
///
/// Left out on purpose:
/// - The last measurement of the Volume tab is stored with every answer.
/// - A running clearing ends with the app: files go one by one, what is gone
///   is gone, and its result is only ever shown.
/// - Settings, limits, plans and shown reminders are stored when they change.
/// - What the views and reminders derive from all this is made anew at the
///   next start.
Future<void> storeBeforeQuit() async {
  // Whoever quits wants the screen to stay on: storing and the end of the
  // process take seconds, in which the countdown of the panel's third button
  // could run out. The native side refuses from here on as well, see
  // ScreenOff.swift.
  ScreenOffService.instance.cancel();
  final tracker = MacOSAppTracker.instance;
  // Asked first: storing the open session ends it, and input counts only
  // while an app is being recorded.
  final front = tracker.recordedFront;
  await Future.wait([
    _store('the open session', tracker.flushBeforeQuit),
    _store(
      'input activity',
      () => InputActivityService.instance.flushBeforeQuit(front: front),
    ),
    _store('the focus session', FocusSessionService.instance.flushBeforeQuit),
    _store('background apps', BackgroundAppsService.instance.flushBeforeQuit),
  ]);
}

Future<void> _store(String what, Future<void> Function() write) async {
  try {
    await write().timeout(quitLimit);
  } catch (e) {
    debugPrint('Storing $what before quitting failed: $e');
  }
}
