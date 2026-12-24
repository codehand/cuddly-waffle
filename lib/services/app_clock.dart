import 'package:flutter/foundation.dart';

/// The current time, for the whole app.
///
/// Everything asks this instead of [DateTime.now], so that a test can let a
/// day pass or show the app at a fixed moment.
abstract final class AppClock {
  static DateTime Function() _source = DateTime.now;

  static DateTime now() => _source();

  /// Null brings the real time back.
  @visibleForTesting
  static void use(DateTime Function()? source) =>
      _source = source ?? DateTime.now;
}
