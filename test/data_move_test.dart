@TestOn('mac-os')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// DataMove.swift copies the data of the old bundle id to the new one at the
/// first start. macos/data_move_check compiles it with a program around it
/// that tries it on made-up folders and preferences; see main.swift there for
/// the cases, and guards.py for what they notice.
void main() {
  test(
    'the data of the old version is moved, whole or not at all',
    () async {
      final run = await Process.run('macos/data_move_check/check.sh', const []);
      printOnFailure('${run.stdout}\n${run.stderr}');
      expect(run.exitCode, 0);
      expect(run.stdout, contains('all right'));
    },
    timeout: const Timeout(Duration(minutes: 6)),
  );
}
