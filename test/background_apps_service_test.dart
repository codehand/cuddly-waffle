import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/services/background_apps_service.dart';
import 'package:cuddly_waffle/ui/background_model.dart';

ProcessSample orbstack({Duration? cpu, int? memory}) => ProcessSample(
  pid: 860,
  start: 1000,
  path:
      '/Applications/OrbStack.app/Contents/Frameworks/OrbStack Helper.app'
      '/Contents/MacOS/OrbStack Helper',
  cpu: cpu ?? const Duration(minutes: 151),
  memory: memory ?? 6500000000,
  bundlePath: '/Applications/OrbStack.app',
  bundleId: 'dev.kdrag0n.MacVirt',
  bundleName: 'OrbStack',
);

void main() {
  late Directory folder;
  late DateTime now;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('background_apps_test');
    now = DateTime(2026, 12, 23, 9, 15);
  });

  tearDown(() => folder.deleteSync(recursive: true));

  BackgroundAppsService service({List<ProcessSample>? Function()? sample}) =>
      BackgroundAppsService.forTesting(
        sampler: () async => sample == null ? [orbstack()] : sample(),
        now: () => now,
        folder: folder,
      );

  File fileOf(String day) => File('${folder.path}/$day.json');

  test('every sample leaves the day on disk', () async {
    final background = service();
    await background.start();
    now = now.add(const Duration(minutes: 1));
    await background.sampleNow();

    final stored = jsonDecode(fileOf('2026-12-23').readAsStringSync());
    expect(stored['apps']['/Applications/OrbStack.app']['running'], 60000);
    expect(background.available, isTrue);
    expect(background.failed, isFalse);
  });

  test('a restart picks the day up instead of counting it again', () async {
    final before = service();
    await before.start();
    now = now.add(const Duration(minutes: 1));
    await before.sampleNow();

    // The app starts afresh two minutes later: the hour so far stays, and
    // the gap while it was closed is not running time.
    now = now.add(const Duration(minutes: 2));
    final after = service();
    await after.start();
    final day = after.dayData(now)!;
    expect(
      day.apps['/Applications/OrbStack.app']!.running,
      const Duration(minutes: 1),
    );
    expect(day.since, DateTime(2026, 12, 23, 9, 15));

    now = now.add(const Duration(minutes: 1));
    await after.sampleNow();
    expect(
      after.dayData(now)!.apps['/Applications/OrbStack.app']!.running,
      const Duration(minutes: 2),
    );
  });

  test(
    'a damaged file is no data, and the next sample writes it anew',
    () async {
      fileOf('2026-12-23').writeAsStringSync('{"day": tuesday?');
      fileOf('2026-12-22').writeAsStringSync('[]');
      final background = service();
      await background.start();
      expect(background.dayData(DateTime(2026, 12, 22)), isNull);

      now = now.add(const Duration(minutes: 1));
      await background.sampleNow();
      final stored = jsonDecode(fileOf('2026-12-23').readAsStringSync());
      expect(stored['apps'], contains('/Applications/OrbStack.app'));
    },
  );

  test('days older than 30 days go, like the usage records', () async {
    fileOf('2026-11-22').writeAsStringSync('{}');
    fileOf('2026-11-24').writeAsStringSync('{}');
    fileOf('not-a-day').writeAsStringSync('{}');
    final background = service();
    await background.start();
    expect(fileOf('2026-11-22').existsSync(), isFalse);
    expect(fileOf('2026-11-24').existsSync(), isTrue);
    expect(
      fileOf('not-a-day').existsSync(),
      isTrue,
      reason: 'only day files belong to the service',
    );
  });

  test('the clean-up also runs at the first sample of a new day', () async {
    final background = service();
    await background.start();
    now = DateTime(2027, 1, 23, 0, 1);
    await background.sampleNow();
    expect(fileOf('2026-12-23').existsSync(), isFalse);
  });

  test('deleting everything empties disk and memory', () async {
    final background = service();
    await background.start();
    now = now.add(const Duration(minutes: 1));
    await background.sampleNow();
    expect(background.current, isNotNull);

    await background.deleteRecorded();
    expect(background.current, isNull);
    expect(background.dayData(now), isNull);
    expect(fileOf('2026-12-23').existsSync(), isFalse);

    // Counting starts afresh: the next sample is a baseline again.
    now = now.add(const Duration(minutes: 1));
    await background.sampleNow();
    expect(
      background.dayData(now)!.apps['/Applications/OrbStack.app']!.running,
      Duration.zero,
    );
  });

  test('a day is written beside itself and renamed, never in place', () async {
    // A crash in the middle of a write in place would damage the day. The
    // leftover of such a crash is ignored as data and swept away.
    fileOf('2026-12-23').writeAsStringSync('{"day": tuesda');
    File('${folder.path}/2026-12-22.json.tmp').writeAsStringSync('{"half');
    final background = service();
    await background.start();
    expect(
      File('${folder.path}/2026-12-22.json.tmp').existsSync(),
      isFalse,
      reason: 'the leftover of a cut-short write is swept at start',
    );

    now = now.add(const Duration(minutes: 1));
    await background.sampleNow();
    final names = [
      for (final file in folder.listSync())
        file.path.substring(file.path.lastIndexOf('/') + 1),
    ];
    expect(names, isNot(contains(endsWith('.tmp'))));
    final written = jsonDecode(fileOf('2026-12-23').readAsStringSync());
    expect(written['apps'], contains('/Applications/OrbStack.app'));
  });

  test('without a native side the service stays quiet', () async {
    final background = BackgroundAppsService.forTesting(
      sampler: () async => null,
      now: () => now,
    );
    await background.start();
    expect(background.available, isFalse);
    expect(background.failed, isTrue);
    expect(background.current, isNull);
    expect(background.dayData(now), isNull);
  });
}
