import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:window_manager/window_manager.dart';
import 'before_quit.dart';
import 'menu_bar_service.dart';

/// Keeps the app alive behind its window.
///
/// Closing the window hides it; the app stays in the menu bar, from which it
/// can always be reopened and quit. The menu bar item itself is native
/// (macos/Runner/StatusItemController.swift), driven by MenuBarService, so
/// this service only looks after the window.
class TrayService with WindowListener {
  static TrayService? _instance;
  static TrayService get instance => _instance ??= TrayService._();
  TrayService._();

  bool _isInitialized = false;

  Future<void> init() async {
    if (_isInitialized || kIsWeb) return;

    try {
      await windowManager.ensureInitialized();

      // The close button must hide the window instead of ending the app,
      // which keeps recording.
      await windowManager.setPreventClose(true);
      var preventClose = await windowManager.isPreventClose();
      for (var retry = 0; retry < 5 && !preventClose; retry++) {
        await Future.delayed(const Duration(milliseconds: 200));
        await windowManager.setPreventClose(true);
        preventClose = await windowManager.isPreventClose();
      }

      windowManager.addListener(this);
      _isInitialized = true;
      print('Window service ready, prevent close: $preventClose');
    } catch (e) {
      print('Error initializing window service: $e');
    }
  }

  // Handle window close button (red X)
  @override
  void onWindowClose() async {
    print('Window close intercepted - hiding to background');
    await hideToBackground();
  }

  @override
  void onWindowEvent(String eventName) {
    if (eventName == 'close') hideToBackground();
  }

  Future<void> hideToBackground() async {
    try {
      final preventClose = await windowManager.isPreventClose();
      if (!preventClose) await windowManager.setPreventClose(true);

      await windowManager.hide();
      // Out of the Dock and the app switcher: the menu bar item is the way
      // back in.
      await windowManager.setSkipTaskbar(true);
      print('App hidden to background');
    } catch (e) {
      print('Error hiding to background: $e');
    }
  }

  /// Also when Swift has already shown the window: all three calls are needed
  /// again, see notifyOpened in macos/Runner/StatusItemController.swift.
  Future<void> showFromBackground() async {
    try {
      await windowManager.setSkipTaskbar(false);
      await windowManager.show();
      await windowManager.focus();
      print('App shown from background');
    } catch (e) {
      print('Error showing from background: $e');
    }
  }

  /// Brings the window back from anywhere, also before init has run.
  static void showWindow() {
    if (kIsWeb || !Platform.isMacOS) return;
    instance.showFromBackground();
  }

  /// Ends the process; replaceable, or a test of [quitApp] would end itself.
  @visibleForTesting
  void Function(int code) endProcess = exit;

  /// Tells the native side that everything is stored and the process is
  /// about to end; replaceable for tests. See [quitApp].
  @visibleForTesting
  Future<void> Function() announceEnd = MenuBarService.announceEnd;

  /// The button of the panel. Everything is stored first. Then the native
  /// side is told, so that the process ends within seconds even if ending it
  /// from here should hang: an isolate of the Volume tab may be held where
  /// macOS waits for an answer of its owner, see QuitDeadline.swift.
  Future<void> quitApp() async {
    print('Quitting app completely...');
    windowManager.removeListener(this);
    await storeBeforeQuit();
    await announceEnd();
    endProcess(0);
  }

  bool get isInitialized => _isInitialized;
}
