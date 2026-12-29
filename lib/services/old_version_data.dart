import 'dart:io';

import 'package:flutter/foundation.dart';

/// The data that the version with the old bundle id left on this Mac.
///
/// At its first start the app copies it to its new place, before any Dart
/// runs (macos/Runner/DataMove.swift), and leaves the old one as it is. So
/// deleting everything recorded does not delete all there is, and has to say
/// so. The app itself never deletes it: the old version may still be in use.
abstract final class OldVersionData {
  /// The bundle id up to version 1.0.0.
  static const String bundleId = 'com.example.brainrot';

  static const List<String> _places = [
    'Library/Application Support/$bundleId',
    'Library/Preferences/$bundleId.plist',
  ];

  /// Under `flutter test` there is none, so that no test looks into the real
  /// home folder.
  @visibleForTesting
  static String? home = _realHome;

  static String? get _realHome =>
      Platform.environment.containsKey('FLUTTER_TEST')
      ? null
      : Platform.environment['HOME'];

  /// Which of them are there now, beginning with `~`.
  static List<String> places() => [
    if (home case final home?)
      for (final place in _places)
        if (FileSystemEntity.typeSync('$home/$place') !=
            FileSystemEntityType.notFound)
          '~/$place',
  ];
}
