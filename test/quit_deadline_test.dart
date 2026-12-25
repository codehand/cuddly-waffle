@TestOn('mac-os')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// macos/Runner/QuitDeadline.swift ends the app when the rest of quitting
/// hangs. It has no Flutter in it, so it is compiled here with a few lines
/// around it and run as a program of its own, whose main thread does what
/// the app's did (issue #7): it stays in a system call that never returns.
///
/// What only a real build can show is said in the pull request: that the
/// engine really hangs there, and that the app is gone afterwards.
const String harness = r'''
import Foundation

// <how> <seconds> <pipe> <file>
let arguments = CommandLine.arguments
// What was in memory is stored before anybody lets the app end.
FileManager.default.createFile(
  atPath: arguments[4], contents: Data("stored".utf8))
QuitDeadline.start(after: Double(arguments[2])!)
switch arguments[1] {
case "twice":
  // Neither sooner nor later than the first one said.
  QuitDeadline.start(after: 0)
case "ends":
  // Quitting that comes to its end by itself.
  exit(3)
default:
  break
}
// The main thread, held for good: nobody ever opens the other end.
_ = open(arguments[3], O_RDONLY)
exit(7)
''';

void main() {
  final folder = Directory.systemTemp.createTempSync('quit_deadline_test');
  tearDownAll(() => folder.deleteSync(recursive: true));

  /// Compiling takes its time on a runner, so each test that runs the
  /// program has minutes.
  const patient = Timeout(Duration(minutes: 3));

  /// The program and a pipe that nobody ever writes to; compiled once, by
  /// the first test that needs it.
  late final Future<({String program, String pipe})> built = () async {
    File('${folder.path}/main.swift').writeAsStringSync(harness);
    final compiled = await Process.run('/usr/bin/swiftc', [
      'macos/Runner/QuitDeadline.swift',
      '${folder.path}/main.swift',
      '-o',
      '${folder.path}/quitting',
    ]);
    expect(compiled.exitCode, 0, reason: '${compiled.stderr}');
    final pipe = '${folder.path}/never';
    expect(Process.runSync('/usr/bin/mkfifo', [pipe]).exitCode, 0);
    return (program: '${folder.path}/quitting', pipe: pipe);
  }();

  /// Runs the program and says how it ended, how long that took, and what
  /// it had stored.
  Future<({int code, Duration took, String stored})> run(
    String how, {
    required double seconds,
  }) async {
    final (:program, :pipe) = await built;
    final file = File('${folder.path}/$how.stored');
    final watch = Stopwatch()..start();
    final process = await Process.start(program, [
      how,
      '$seconds',
      pipe,
      file.path,
    ]);
    final code = await process.exitCode.timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        process.kill(ProcessSignal.sigkill);
        return -1;
      },
    );
    return (
      code: code,
      took: watch.elapsed,
      stored: file.existsSync() ? file.readAsStringSync() : '',
    );
  }

  group('a process whose main thread is held in a system call', () {
    test('ends when the time is up, as an app that has quit, and not '
        'before', () async {
      final end = await run('hangs', seconds: 1.5);
      expect(end.code, 0, reason: 'not killed, and not through the pipe');
      expect(
        end.took,
        greaterThanOrEqualTo(const Duration(milliseconds: 1450)),
      );
      expect(end.took, lessThan(const Duration(seconds: 15)));
      expect(end.stored, 'stored', reason: 'what was stored before stays');
    }, timeout: patient);

    test('a second start does not bring the end forward', () async {
      final end = await run('twice', seconds: 1.5);
      expect(end.code, 0);
      expect(
        end.took,
        greaterThanOrEqualTo(const Duration(milliseconds: 1450)),
      );
      expect(end.took, lessThan(const Duration(seconds: 15)));
    }, timeout: patient);
  });

  test('quitting that ends by itself is left alone', () async {
    final end = await run('ends', seconds: 60);
    expect(end.code, 3, reason: 'its own way out');
    expect(end.took, lessThan(const Duration(seconds: 15)));
  }, timeout: patient);

  test('AppDelegate starts the clock at both of its ways out, each time '
      'after Dart was asked to store or had nothing to store', () {
    final source = File('macos/Runner/AppDelegate.swift').readAsStringSync();
    final method = source.substring(
      source.indexOf('override func applicationShouldTerminate('),
    );
    expect('QuitDeadline.start()'.allMatches(method), hasLength(2));
    // Nothing to store, or stored already.
    expect(
      method,
      contains(RegExp(r'QuitDeadline\.start\(\)\s+return \.terminateNow')),
    );
    // The answer of Dart, or two seconds without one.
    expect(
      method,
      contains(
        RegExp(
          r'QuitDeadline\.start\(\)\s+'
          r'sender\.reply\(toApplicationShouldTerminate: true\)',
        ),
      ),
    );
    expect(
      method.indexOf('QuitDeadline.start()\n        sender.reply'),
      lessThan(method.indexOf('flush(proceed)')),
      reason: 'inside what runs when the answer is there, not after asking',
    );
    // What the comment used to promise.
    expect(source, isNot(contains('never hangs')));
  });

  test('the button of the panel has its own way to start the clock', () {
    final source = File(
      'macos/Runner/StatusItemController.swift',
    ).readAsStringSync();
    expect(
      source,
      contains(RegExp(r'case "quitting":[^}]*?QuitDeadline\.start\(\)')),
    );
  });
}
