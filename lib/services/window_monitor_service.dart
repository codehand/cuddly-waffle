import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:window_manager/window_manager.dart';

class WindowMonitorService {
  static WindowMonitorService? _instance;
  static WindowMonitorService get instance => _instance ??= WindowMonitorService._();
  WindowMonitorService._();

  bool _isMonitoring = false;

  Future<void> startMonitoring() async {
    if (_isMonitoring || kIsWeb) return;

    _isMonitoring = true;
    print('Starting window monitor service...');

    // Monitor prevent close status every 3 seconds
    Timer.periodic(Duration(seconds: 3), (timer) async {
      try {
        bool preventClose = await windowManager.isPreventClose();
        
        if (!preventClose) {
          print('WARNING: Prevent close was disabled! Re-enabling...');
          await windowManager.setPreventClose(true);
          
          // Verify it was set
          bool newStatus = await windowManager.isPreventClose();
          print('Prevent close re-enabled: $newStatus');
        }
      } catch (e) {
        print('Error in window monitor: $e');
      }
    });

    print('Window monitor service started');
  }
}
