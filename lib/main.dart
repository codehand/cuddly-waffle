import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:window_manager/window_manager.dart';
import 'i18n/language.dart';
import 'services/menu_bar_service.dart';
import 'services/storage_service.dart';
import 'services/tray_service.dart';
import 'services/window_monitor_service.dart';
import 'ui/shell.dart';
import 'ui/ui_app.dart';

/// Enough for the header with all its controls in every language, also while a
/// session of two hours counts down in it.
const Size smallestWindow = Size(620, 480);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // Initialize services with error handling
    await StorageService.instance.init();
    // Before anything is said, also by the menu bar item, and before anything
    // is stored: an empty store tells it that the app is new on this Mac.
    await Language.instance.load();
    // Notifications wait on purpose: NotificationService touches macOS only
    // the first time there is something to show, so nothing can crash or
    // prompt here at start.

    // Initialize window and menu bar services on desktop
    if (!kIsWeb) {
      await TrayService.instance.init();
      await MenuBarService.instance.init();

      // Start window monitoring to ensure prevent close stays enabled
      await WindowMonitorService.instance.startMonitoring();
    }

    // Configure window options
    if (!kIsWeb) {
      WindowOptions windowOptions = const WindowOptions(
        size: Size(1000, 700),
        minimumSize: smallestWindow,
        center: true,
        backgroundColor: Colors.transparent,
        skipTaskbar: false,
        // The header of the interface is the title bar; MainFlutterWindow.swift
        // puts the window buttons inside it.
        titleBarStyle: TitleBarStyle.hidden,
        windowButtonVisibility: true,
      );

      windowManager.waitUntilReadyToShow(windowOptions, () async {
        await windowManager.show();
        await windowManager.focus();
      });
    }

    print('Services initialized with tray support');
  } catch (e) {
    // Continue even if services fail to initialize
    print('Service initialization error: $e');
  }

  runApp(const CuddlyWaffleApp());
}

class CuddlyWaffleApp extends StatelessWidget {
  const CuddlyWaffleApp({super.key});

  @override
  Widget build(BuildContext context) => const UiApp(home: AppShell());
}
