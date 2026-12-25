@TestOn('mac-os')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// macos/Runner/ScreenOff.swift runs the command that turns the screen off,
/// and has the last word on whether it may. It has no Flutter in it, so it
/// is compiled here with a few lines around it and run as a program of its
/// own, with other programs in the place of pmset: one that works, one that
/// fails, one that is not there and one that never ends.
///
/// Nothing here runs `pmset displaysleepnow`. The harness only prints what
/// the app would run, and one test reads that.
///
/// What only a real Mac can show is said in the pull request: that the
/// screen really goes off and the Mac keeps running. A Mac that is set to
/// sleep after a time does so once its screen is off, also on power; that
/// is macOS, not this command.
const String harness = r'''
import Foundation

// command
// run <limit> <program> [arguments]
// <how> <program> [arguments]
let arguments = CommandLine.arguments

func say(_ outcome: ScreenOff.Outcome) {
  let data = try! JSONSerialization.data(
    withJSONObject: outcome.message, options: [.sortedKeys])
  print(String(data: data, encoding: .utf8)!)
}

func stand(from index: Int) -> ScreenOff.Command {
  ScreenOff.Command(
    path: arguments[index], arguments: Array(arguments.dropFirst(index + 1)))
}

switch arguments[1] {
case "command":
  // What the app runs. Printed, never run.
  print(([ScreenOff.pmset.path] + ScreenOff.pmset.arguments)
    .joined(separator: " "))
case "run":
  say(ScreenOff.run(stand(from: 3), limit: Double(arguments[2])!))
default:
  // The countdown with the number 7 has run out.
  var environment: [String: String] = [:]
  switch arguments[1] {
  case "cancelled": ScreenOff.cancel(7)
  case "another": ScreenOff.cancel(6)
  case "quitting": ScreenOff.stayOnForQuitting()
  case "skip", "fail": environment[ScreenOff.trialVariable] = arguments[1]
  default: break
  }
  ScreenOff.turnOff(
    countdown: 7, command: stand(from: 2), limit: 5, environment: environment
  ) { outcome in
    say(outcome)
    exit(0)
  }
  dispatchMain()
}
''';

void main() {
  final folder = Directory.systemTemp.createTempSync('screen_off_test');
  tearDownAll(() => folder.deleteSync(recursive: true));

  /// Compiling takes its time on a runner, so each test that runs the
  /// program has minutes.
  const patient = Timeout(Duration(minutes: 3));

  /// The program; compiled once, by the first test that needs it.
  late final Future<String> built = () async {
    File('${folder.path}/main.swift').writeAsStringSync(harness);
    final compiled = await Process.run('/usr/bin/swiftc', [
      'macos/Runner/ScreenOff.swift',
      '${folder.path}/main.swift',
      '-o',
      '${folder.path}/screen_off',
    ]);
    expect(compiled.exitCode, 0, reason: '${compiled.stderr}');
    return '${folder.path}/screen_off';
  }();

  /// Runs the harness and says what it printed and how long it took.
  Future<({Map<String, dynamic> said, String text, Duration took})> run(
    List<String> arguments,
  ) async {
    final program = await built;
    final watch = Stopwatch()..start();
    final process = await Process.start(program, arguments);
    final output = process.stdout.transform(utf8.decoder).join();
    final code = await process.exitCode.timeout(
      const Duration(seconds: 60),
      onTimeout: () {
        process.kill(ProcessSignal.sigkill);
        return -1;
      },
    );
    final took = watch.elapsed;
    final text = (await output).trim();
    expect(code, 0, reason: text);
    return (
      said: text.startsWith('{')
          ? jsonDecode(text) as Map<String, dynamic>
          : <String, dynamic>{},
      text: text,
      took: took,
    );
  }

  /// A stand-in for pmset that leaves a file behind when it has run.
  ({List<String> command, File mark}) marker(String name) {
    final mark = File('${folder.path}/$name.ran');
    return (command: ['/usr/bin/touch', mark.path], mark: mark);
  }

  test(
    'the app runs pmset itself, with displaysleepnow and nothing else',
    () async {
      final printed = await run(['command']);
      expect(printed.text, '/usr/bin/pmset displaysleepnow');
    },
    timeout: patient,
  );

  test('no shell is anywhere near the command', () {
    final source = File('macos/Runner/ScreenOff.swift').readAsStringSync();
    final code = source
        .split('\n')
        .where((line) => !line.trimLeft().startsWith('//'))
        .join('\n');
    for (final shell in ['/bin/sh', '/bin/bash', '/bin/zsh', '/usr/bin/env']) {
      expect(code, isNot(contains(shell)));
    }
    expect(code, isNot(contains('"-c"')));
    expect(code, isNot(contains('NSAppleScript')));
    // One way to start a program, with the path and the words as they are.
    expect('Process()'.allMatches(code), hasLength(1));
    expect(
      code,
      contains('process.executableURL = URL(fileURLWithPath: command.path)'),
    );
    expect(code, contains('process.arguments = command.arguments'));
  });

  group('a stand-in for pmset', () {
    test('that works counts as done', () async {
      final ended = await run(['run', '5', '/usr/bin/true']);
      expect(ended.said, {'outcome': 'done'});
    }, timeout: patient);

    test('that ends with an error counts as failed, with its code', () async {
      final ended = await run(['run', '5', '/usr/bin/false']);
      expect(ended.said['outcome'], 'failed');
      expect(ended.said['detail'], 'false ended with 1');
    }, timeout: patient);

    test('that complains is failed, with what it wrote', () async {
      final ended = await run([
        'run',
        '5',
        '/bin/sh',
        '-c',
        'echo "no such thing" >&2; exit 3',
      ]);
      expect(ended.said['outcome'], 'failed');
      expect(ended.said['detail'], 'sh ended with 3: no such thing');
    }, timeout: patient);

    test('that is not there counts as failed', () async {
      final ended = await run([
        'run',
        '5',
        '${folder.path}/nowhere/pmset',
        'displaysleepnow',
      ]);
      expect(ended.said['outcome'], 'failed');
      expect(ended.said['detail'], startsWith('pmset did not start'));
    }, timeout: patient);

    test('that is stopped from outside counts as failed', () async {
      final ended = await run(['run', '5', '/bin/sh', '-c', r'kill -TERM $$']);
      expect(ended.said['outcome'], 'failed');
      expect(ended.said['detail'], 'sh was stopped by signal 15');
    }, timeout: patient);

    test(
      'that never ends is given up after its time, and is failed',
      () async {
        final ended = await run(['run', '1.5', '/bin/sleep', '120']);
        expect(ended.said['outcome'], 'failed');
        expect(
          ended.said['detail'],
          startsWith('sleep did not end within 1.5'),
        );
        expect(
          ended.took,
          greaterThanOrEqualTo(const Duration(milliseconds: 1450)),
        );
        expect(ended.took, lessThan(const Duration(seconds: 30)));
      },
      timeout: patient,
    );
  });

  group('when the five seconds are over', () {
    test('the command runs', () async {
      final (:command, :mark) = marker('plain');
      final ended = await run(['plain', ...command]);
      expect(ended.said, {'outcome': 'done'});
      expect(mark.existsSync(), isTrue);
    }, timeout: patient);

    test('but not for a countdown that a click has cancelled', () async {
      final (:command, :mark) = marker('cancelled');
      final ended = await run(['cancelled', ...command]);
      expect(ended.said, {'outcome': 'held', 'detail': 'cancelled'});
      expect(mark.existsSync(), isFalse, reason: 'the screen stays on');
    }, timeout: patient);

    test('a cancelled one does not stop the next', () async {
      final (:command, :mark) = marker('another');
      final ended = await run(['another', ...command]);
      expect(ended.said, {'outcome': 'done'});
      expect(mark.existsSync(), isTrue);
    }, timeout: patient);

    test('and not once the app is quitting', () async {
      final (:command, :mark) = marker('quitting');
      final ended = await run(['quitting', ...command]);
      expect(ended.said, {'outcome': 'held', 'detail': 'quitting'});
      expect(mark.existsSync(), isFalse, reason: 'the screen stays on');
    }, timeout: patient);
  });

  group('a trial of the app that must leave the screen on', () {
    test('BRAINROT_SCREEN_OFF=skip runs nothing and counts as done', () async {
      final (:command, :mark) = marker('skip');
      final ended = await run(['skip', ...command]);
      expect(ended.said, {'outcome': 'done'});
      expect(mark.existsSync(), isFalse);
    }, timeout: patient);

    test(
      'BRAINROT_SCREEN_OFF=fail runs nothing and counts as failed',
      () async {
        final (:command, :mark) = marker('fail');
        final ended = await run(['fail', ...command]);
        expect(ended.said['outcome'], 'failed');
        expect(mark.existsSync(), isFalse);
      },
      timeout: patient,
    );
  });

  group('the native side is wired to it', () {
    final item = File(
      'macos/Runner/StatusItemController.swift',
    ).readAsStringSync();
    final delegate = File('macos/Runner/AppDelegate.swift').readAsStringSync();

    test('Dart asks for the screen to go off with the number of its '
        'countdown', () {
      expect(
        item,
        contains(
          RegExp(
            r'case "turnScreenOff":[^}]*?'
            r'ScreenOff\.turnOff\(countdown: call\.arguments as\? Int \?\? -1\)',
          ),
        ),
      );
      // Nowhere else, and never with another command than the one of the app.
      expect('ScreenOff.turnOff('.allMatches(item), hasLength(1));
      expect(item, isNot(contains('command:')));
      expect(delegate, isNot(contains('ScreenOff.turnOff(')));
    });

    test('a click on the item in the five seconds is noted here before Dart '
        'hears of it', () {
      expect(
        item,
        contains(
          RegExp(
            r'else if let countdown = state\.screenOffCountdown \{[^}]*?'
            r'ScreenOff\.cancel\(countdown\)\s+'
            r'send\("cancelScreenOff"\)',
          ),
        ),
      );
    });

    test('the button of the panel sends the action that Dart knows', () {
      final panel = File(
        'macos/Runner/MenuBarPanelView.swift',
      ).readAsStringSync();
      expect(panel, contains('static let screenOffAction = "screenOff"'));
      expect(
        panel,
        contains('self?.onAction?(PanelViewController.screenOffAction)'),
      );
      // A sign has no words: it needs a tooltip and a name for screen readers.
      // That the button gets both, and only when the words change, is run
      // in test/menu_bar_panel_words_test.dart.
      expect(panel, contains('screenOff.words = state.screenOff'));
      final dart = File(
        'lib/services/menu_bar_service.dart',
      ).readAsStringSync();
      expect(dart, contains("case 'screenOff':"));
      expect(dart, contains("case 'cancelScreenOff':"));
    });

    test('both ways of quitting keep the screen on before anything else', () {
      // macOS's own way: the first thing applicationShouldTerminate does.
      expect(
        delegate,
        contains(
          RegExp(
            r'-> NSApplication\.TerminateReply \{\s+'
            r'ScreenOff\.stayOnForQuitting\(\)',
          ),
        ),
      );
      // The button of the panel: before the clock of QuitDeadline starts.
      expect(
        item,
        contains(
          RegExp(
            r'case "quitting":[^}]*?ScreenOff\.stayOnForQuitting\(\)\s+'
            r'QuitDeadline\.start\(\)',
          ),
        ),
      );
    });

    test('Xcode compiles the file', () {
      final project = File(
        'macos/Runner.xcodeproj/project.pbxproj',
      ).readAsStringSync();
      expect(
        project,
        contains('/* ScreenOff.swift in Sources */ = {isa = PBXBuildFile;'),
      );
      expect(
        RegExp(r'/\* ScreenOff\.swift in Sources \*/,').allMatches(project),
        hasLength(1),
      );
    });
  });
}
