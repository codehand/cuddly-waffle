@TestOn('mac-os')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// scripts/install.sh asks scripts/stored_data.py whether anything of a
/// backup is missing or changed: for the new backup, and again after the new
/// version has started. Run here as the script runs it, on made-up data in a
/// folder of its own.
void main() {
  late Directory folder;
  late Directory saved;
  late Directory current;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('stored_data_test');
    saved = Directory(
      '${folder.path}/backup/Application Support/background_apps',
    )..createSync(recursive: true);
    current = Directory('${folder.path}/support/background_apps')
      ..createSync(recursive: true);
  });
  tearDown(() => folder.deleteSync(recursive: true));

  /// The name of the day [ago] days before today, as the app writes it.
  String day(int ago) {
    final now = DateTime.now();
    return DateTime(
      now.year,
      now.month,
      now.day - ago,
    ).toIso8601String().substring(0, 10);
  }

  /// Puts [name] in the backup, and in the folder of the app with [now] in
  /// it; null leaves it out there.
  void file(String name, {String? now = '{}'}) {
    File('${saved.path}/$name').writeAsStringSync('{}');
    if (now != null) File('${current.path}/$name').writeAsStringSync(now);
  }

  String records(Map<String, String> values) =>
      '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict>'
      '${[for (final MapEntry(:key, :value) in values.entries) '<key>$key</key><string>$value</string>'].join()}'
      '</dict></plist>';

  /// Compares, and gives back what is reported as missing or changed.
  Future<List<String>> reported({
    Map<String, String> before = const {},
    Map<String, String> now = const {},
  }) async {
    File('${folder.path}/backup/data.plist').writeAsStringSync(records(before));
    final process = await Process.start('python3', [
      '-I',
      'scripts/stored_data.py',
      'compare',
      '${folder.path}/backup',
      '${folder.path}/support',
    ]);
    final output = process.stdout.transform(utf8.decoder).join();
    final errors = process.stderr.transform(utf8.decoder).join();
    process.stdin.write(records(now));
    await process.stdin.close();
    final code = await process.exitCode;
    expect(await errors, isEmpty);
    final names = [
      for (final line in (await output).split('\n'))
        if (line.startsWith('missing or changed: '))
          line.substring('missing or changed: '.length).split('/').last,
    ];
    expect(code, names.isEmpty ? 0 : 1);
    return names;
  }

  // The file of a day and the one with its temperatures: one rule for both.
  for (final kind in ['.json', '.heat.json']) {
    group('<date>$kind', () {
      test('is fine unchanged, today and on every day before', () async {
        for (final ago in [0, 1, 29, 31]) {
          file('${day(ago)}$kind');
        }
        expect(await reported(), isEmpty);
      });

      test('of a finished day is reported when it changed', () async {
        file('${day(1)}$kind', now: '{"changed": true}');
        file('${day(29)}$kind', now: '{"changed": true}');
        expect(await reported(), ['${day(29)}$kind', '${day(1)}$kind']);
      });

      test('of a finished day is reported when it is missing', () async {
        file('${day(1)}$kind', now: null);
        expect(await reported(), ['${day(1)}$kind']);
      });

      test('of today may change', () async {
        file('${day(0)}$kind', now: '{"changed": true}');
        expect(await reported(), isEmpty);
      });

      test('may be gone after 30 days, when the app deletes it', () async {
        file('${day(31)}$kind', now: null);
        expect(await reported(), isEmpty);
      });
    });
  }

  group('a name without a day', () {
    const odd = ['.heat.json', '2026-13-45.json', 'notes.json'];

    test('is fine while the file is there, also changed', () async {
      for (final name in odd) {
        file(name, now: '{"changed": true}');
      }
      expect(await reported(), isEmpty);
    });

    test('is reported when the file is missing', () async {
      for (final name in odd) {
        file(name, now: null);
      }
      expect(await reported(), odd);
    });

    test('hides nothing of the files after it', () async {
      file('.heat.json');
      file('${day(1)}.json', now: null);
      expect(await reported(), ['${day(1)}.json']);
    });

    test('among the counts of keys and clicks counts the same way', () async {
      const key = 'flutter.input_activity_notes';
      expect(await reported(before: {key: 'a'}, now: {key: 'b'}), isEmpty);
      expect(await reported(before: {key: 'a'}), [key]);
    });
  });

  test(
    'the counts of a finished day may not change, those of today may',
    () async {
      final yesterday = 'flutter.input_activity_${day(1)}';
      final today = 'flutter.input_activity_${day(0)}';
      expect(
        await reported(
          before: {yesterday: 'a', today: 'a'},
          now: {yesterday: 'b', today: 'b'},
        ),
        [yesterday],
      );
    },
  );
}
