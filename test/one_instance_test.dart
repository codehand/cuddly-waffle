@TestOn('mac-os')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// OneInstance.swift decides which copy of the app runs when two are open.
/// macos/one_instance_check compiles it with a program around it that starts
/// itself as the copies; see main.swift there for the cases, and guards.py
/// for what they notice.
void main() {
  test(
    'of two copies of the app exactly one runs',
    () async {
      final run = await Process.run(
        'macos/one_instance_check/check.sh',
        const [],
      );
      printOnFailure('${run.stdout}\n${run.stderr}');
      expect(run.exitCode, 0);
      expect(run.stdout, contains('all right'));
    },
    timeout: const Timeout(Duration(minutes: 6)),
  );

  String source(String name) => File('macos/Runner/$name').readAsStringSync();

  test('it is decided before anything touches the data', () {
    final window = source('MainFlutterWindow.swift');
    final order = [
      'OneInstanceAtStart.run()',
      'DataMoveAtStart.run()',
      'FlutterViewController()',
    ].map(window.indexOf).toList();
    expect(order, isNot(contains(-1)));
    expect(order, [...order]..sort());
  });

  test('Debug and Profile take no part', () {
    final start = source('OneInstanceAtStart.swift');
    final run = start.substring(start.indexOf('static func run()'));
    expect(
      run.indexOf('if DataMoveAtStart.isSandboxed { return }'),
      inExclusiveRange(0, run.indexOf('OneInstance(')),
    );
  });

  test('every way of quitting stops answering', () {
    expect(
      source('AppDelegate.swift'),
      contains(
        RegExp(
          r'stayOnForQuitting\(\)\s+OneInstanceAtStart\.stopAnswering\(\)',
        ),
      ),
    );
    expect(
      source('StatusItemController.swift'),
      contains(
        RegExp(r'case "quitting":[^}]*?OneInstanceAtStart\.stopAnswering\(\)'),
      ),
    );
  });
}
