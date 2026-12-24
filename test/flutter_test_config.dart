import 'dart:async';
import 'package:cuddly_waffle/i18n/language.dart';

/// Runs around every test file. The Mac of the tests speaks Vietnamese, as
/// the app does: what macOS calls its own things follows the Mac, and the
/// real one that runs the tests must not decide what they see.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Language.languagesOfMacForTesting = ['vi-VN'];
  await testMain();
}
