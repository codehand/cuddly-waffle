import 'dart:io';
import 'package:flutter/foundation.dart';

/// Opens pages of the System Settings of macOS.
abstract final class SystemSettings {
  /// As in macos/Runner/Configs/AppInfo.xcconfig.
  static const String _bundleId = kReleaseMode
      ? 'io.github.codehand.brainrot'
      : 'io.github.codehand.brainrot.debug';

  static Future<void> _openUrl(String url) async {
    await Process.run('open', [url]);
  }

  /// Tests put their own here, so that nothing opens on the screen.
  @visibleForTesting
  static Future<void> Function(String url) opener = _openUrl;

  /// The page for the notifications of this app, or the list of all apps when
  /// macOS does not know the app yet.
  static Future<void> openNotifications() async {
    try {
      await opener(
        'x-apple.systempreferences:'
        'com.apple.Notifications-Settings.extension?id=$_bundleId',
      );
    } catch (e) {
      debugPrint('Opening System Settings failed: $e');
    }
  }

  /// The page with the switch of Apple Intelligence, which macOS 15 calls
  /// "Apple Intelligence & Siri". It is the page of Siri on a Mac without
  /// Apple Intelligence.
  static Future<void> openAppleIntelligence() async {
    try {
      await opener(
        'x-apple.systempreferences:com.apple.Siri-Settings.extension',
      );
    } catch (e) {
      debugPrint('Opening System Settings failed: $e');
    }
  }
}
