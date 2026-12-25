@TestOn('mac-os')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// macos/Runner/TemperatureSensors.swift reads the temperature sensors through
/// functions that Apple does not document. It has no Flutter in it, so it is
/// compiled here with a few lines around it and run as a program of its own:
/// on whatever Mac runs the tests, with whatever sensors that Mac has, and
/// once more with one of the functions taken away.
///
/// What only a Mac with known sensors can show is said in the pull request:
/// that the numbers are those of the processor and follow its load.
const String harness = r'''
import Foundation

// <how>: "missing" takes one function away, as a macOS without it would.
if CommandLine.arguments.dropFirst().first == "missing" {
  let real = TemperatureSensors.lookUp
  TemperatureSensors.lookUp = { name in
    name == "IOHIDServiceClientCopyEvent" ? nil : real(name)
  }
}
let first = TemperatureSensors.read()
// The second reading uses the client the first one made.
let second = TemperatureSensors.read()
print("sensors \(first.count) \(second.count)")
for sensor in first {
  print("\(sensor["name"] as! String)\t\(sensor["celsius"] as! Double)")
}
''';

void main() {
  final folder = Directory.systemTemp.createTempSync('temperature_sensors');
  tearDownAll(() => folder.deleteSync(recursive: true));

  /// Compiling takes its time on a runner.
  const patient = Timeout(Duration(minutes: 3));

  /// Compiled once, by the first test that needs it, for the macOS the app
  /// itself is built for.
  late final Future<String> built = () async {
    File('${folder.path}/main.swift').writeAsStringSync(harness);
    final compiled = await Process.run('/usr/bin/swiftc', [
      '-target',
      'arm64-apple-macos12.0',
      'macos/Runner/TemperatureSensors.swift',
      '${folder.path}/main.swift',
      '-o',
      '${folder.path}/sensors',
    ]);
    expect(compiled.exitCode, 0, reason: '${compiled.stderr}');
    return '${folder.path}/sensors';
  }();

  Future<List<String>> run([String? how]) async {
    final result = await Process.run(await built, [?how]);
    expect(result.exitCode, 0, reason: 'it must never crash\n${result.stderr}');
    return (result.stdout as String).trim().split('\n');
  }

  final isArm = Process.runSync('/usr/bin/uname', [
    '-m',
  ]).stdout.toString().contains('arm64');

  group(
    'on this Mac, whatever sensors it has',
    () {
      test('reading ends, twice, and every sensor has a name and a '
          'number', () async {
        final lines = await run();
        final counts = RegExp(r'^sensors (\d+) (\d+)$').firstMatch(lines.first);
        expect(counts, isNotNull, reason: lines.first);
        final count = int.parse(counts!.group(1)!);
        expect(lines.skip(1), hasLength(count));
        for (final line in lines.skip(1)) {
          final parts = line.split('\t');
          expect(parts, hasLength(2), reason: line);
          expect(parts.first, isNotEmpty, reason: line);
          expect(double.tryParse(parts.last), isNotNull, reason: line);
        }
        // A virtual Mac, as the runners are, may well have none.
        printOnFailure(lines.join('\n'));
      }, timeout: patient);

      test('with one function missing it reads nothing and still ends '
          'well', () async {
        expect(await run('missing'), ['sensors 0 0']);
      }, timeout: patient);

      test(
        'the functions are looked up while it runs, none is linked',
        () async {
          // A program that links a function macOS does not have never starts.
          final program = await built;
          final wanted = Process.runSync('/usr/bin/nm', ['-u', program]);
          expect(wanted.exitCode, 0, reason: '${wanted.stderr}');
          expect(wanted.stdout as String, contains('_dlsym'));
          expect(wanted.stdout as String, isNot(contains('IOHID')));
        },
        timeout: patient,
      );
    },
    skip: isArm ? null : 'the app is built for Apple silicon only',
  );

  test('the reader links nothing by name and has no Flutter in it', () {
    final source = File(
      'macos/Runner/TemperatureSensors.swift',
    ).readAsStringSync();
    expect(source, isNot(contains('@_silgen_name')));
    expect(source, isNot(contains('import IOKit')));
    expect(source, isNot(contains('FlutterMacOS')));
    for (final function in [
      'IOHIDEventSystemClientCreate',
      'IOHIDEventSystemClientSetMatching',
      'IOHIDEventSystemClientCopyServices',
      'IOHIDServiceClientCopyProperty',
      'IOHIDServiceClientCopyEvent',
      'IOHIDEventGetFloatValue',
    ]) {
      expect(
        '"$function"'.allMatches(source),
        hasLength(1),
        reason: '$function is only ever named as a text to look up',
      );
      expect(
        RegExp('(?<!")$function\\(').hasMatch(source),
        isFalse,
        reason: '$function is never called by its name',
      );
    }
  });

  test('the channel reads the sensors on a queue of their own, answers at '
      'once while a reading is out, and is part of the app', () {
    final channel = File(
      'macos/Runner/BackgroundSampler.swift',
    ).readAsStringSync();
    expect(
      channel,
      contains(RegExp(r'case "temperature":\s+self\?\.readTemperature')),
    );
    final method = channel.substring(
      channel.indexOf('private func readTemperature('),
    );
    // What macOS says is read before anything can wait.
    expect(
      method.indexOf('ProcessInfo.processInfo.thermalState'),
      lessThan(method.indexOf('guard !isReadingSensors')),
    );
    expect(
      method,
      contains(
        RegExp(
          r'guard !isReadingSensors else \{\s+'
          r'result\(\["level": level\]\)\s+return',
        ),
      ),
    );
    expect(
      method,
      contains(
        RegExp(r'sensorQueue\.async \{\s+let sensors = TemperatureSensors'),
      ),
    );
    // The queue of the processes never reads sensors.
    expect(
      RegExp(r'\.queue\.async \{[^}]*TemperatureSensors').hasMatch(channel),
      isFalse,
    );

    // A Swift file that the project does not list is not in the app.
    final project = File(
      'macos/Runner.xcodeproj/project.pbxproj',
    ).readAsStringSync();
    expect(
      'TemperatureSensors.swift in Sources'.allMatches(project),
      hasLength(2),
    );
    expect(
      project,
      contains('path = TemperatureSensors.swift; sourceTree = "<group>"'),
    );
  });
}
