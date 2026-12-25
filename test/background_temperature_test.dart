import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/services/background_apps_service.dart';
import 'package:cuddly_waffle/ui/background_model.dart';
import 'package:cuddly_waffle/ui/temperature_model.dart';

/// How hot the Mac is, as BackgroundAppsService reads and keeps it with
/// every sample: what it does with sensors it knows, with none, with
/// impossible values and with a native side that gives nothing or hangs.
ProcessSample orbstack() => const ProcessSample(
  pid: 860,
  start: 1000,
  path:
      '/Applications/OrbStack.app/Contents/Frameworks/OrbStack Helper.app'
      '/Contents/MacOS/OrbStack Helper',
  cpu: Duration(minutes: 151),
  memory: 6500000000,
  bundlePath: '/Applications/OrbStack.app',
  bundleId: 'dev.kdrag0n.MacVirt',
  bundleName: 'OrbStack',
);

/// The performance cores at [celsius], among sensors that must not count.
TemperatureReading cores(double celsius, {HeatLevel? level}) =>
    TemperatureReading(
      sensors: [
        SensorReading('pACC MTR Temp Sensor2', celsius - 1),
        SensorReading('pACC MTR Temp Sensor3', celsius + 1),
        const SensorReading('eACC MTR Temp Sensor0', 35),
        const SensorReading('PMU tdev4', -21.88),
        const SensorReading('PMU tcal', 51.85),
        const SensorReading('GPU MTR Temp Sensor1', 30),
      ],
      level: level ?? HeatLevel.normal,
    );

void main() {
  late Directory folder;
  late DateTime now;
  late TemperatureReading? Function() read;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('background_temperature');
    now = DateTime(2026, 12, 23, 9, 15);
    read = () => cores(38);
  });

  tearDown(() => folder.deleteSync(recursive: true));

  BackgroundAppsService service({
    TemperatureReader? temperature,
    bool withFolder = true,
  }) => BackgroundAppsService.forTesting(
    sampler: () async => [orbstack()],
    temperature: temperature ?? () async => read(),
    now: () => now,
    folder: withFolder ? folder : null,
  );

  File fileOf(String day) => File('${folder.path}/$day.heat.json');
  File appsOf(String day) => File('${folder.path}/$day.json');
  List<Object?> storedIn(String day) =>
      (jsonDecode(fileOf(day).readAsStringSync())
              as Map<String, dynamic>)['samples']
          as List;

  Future<void> minute(BackgroundAppsService background) {
    now = now.add(const Duration(minutes: 1));
    return background.sampleNow();
  }

  test('every sample reads the temperature and leaves it on disk, in a file '
      'of its own beside the day', () async {
    final background = service();
    await background.start();
    expect(background.temperatureNow!.celsius, 38);
    expect(background.temperatureNow!.level, HeatLevel.normal);
    expect(background.temperatureNow!.time, DateTime(2026, 12, 23, 9, 15));

    read = () => cores(56.26, level: HeatLevel.warm);
    await minute(background);
    expect(background.temperatureNow!.celsius, closeTo(56.26, 1e-9));
    expect(storedIn('2026-12-23'), [
      [DateTime(2026, 12, 23, 9, 15).millisecondsSinceEpoch, 380, 0],
      [DateTime(2026, 12, 23, 9, 16).millisecondsSinceEpoch, 563, 1],
    ]);
    expect(background.temperaturesOf(now), hasLength(2));

    // The day of the processes is what it was before there was any
    // temperature, key for key: a version before this one reads it as ever.
    final apps =
        jsonDecode(appsOf('2026-12-23').readAsStringSync())
            as Map<String, dynamic>;
    expect(apps.keys, unorderedEquals(['day', 'since', 'apps']));
    expect(apps['apps']['/Applications/OrbStack.app']['running'], 60000);
    expect(BackgroundDay.fromJson(apps).apps.keys, [
      '/Applications/OrbStack.app',
    ]);
  });

  test('under load the number rises, and it falls again afterwards', () async {
    final background = service();
    await background.start();
    final shown = <double>[background.temperatureNow!.celsius!];
    for (final celsius in <double>[57, 70, 71, 54, 42, 40]) {
      read = () => cores(celsius);
      await minute(background);
      shown.add(background.temperatureNow!.celsius!);
    }
    expect(shown, [38, 57, 70, 71, 54, 42, 40]);

    final hottest = hottestOf(background.temperaturesOf(now))!;
    expect(hottest.celsius, 71);
    expect(hottest.time, DateTime(2026, 12, 23, 9, 18));
  });

  group('never a guessed number', () {
    test('no sensors at all: only what macOS says', () async {
      read = () => const TemperatureReading(level: HeatLevel.warm);
      final background = service();
      await background.start();
      expect(background.temperatureNow!.celsius, isNull);
      expect(background.temperatureNow!.level, HeatLevel.warm);
      expect(storedIn('2026-12-23').single, [
        DateTime(2026, 12, 23, 9, 15).millisecondsSinceEpoch,
        null,
        1,
      ]);
      // Everything else works as before.
      expect(background.available, isTrue);
      expect(background.current!.apps.single.name, 'OrbStack');
    });

    test('sensors with names the app does not know', () async {
      read = () => const TemperatureReading(
        sensors: [
          SensorReading('PMU tdie1', 48.6),
          SensorReading('PMU2 tdie4', 47.1),
          SensorReading('SOC MTR Temp Sensor0', 39.5),
          SensorReading('Thermal Zone 3', 61),
        ],
        level: HeatLevel.normal,
      );
      final background = service();
      await background.start();
      expect(background.temperatureNow!.celsius, isNull);
      expect(background.temperatureNow!.level, HeatLevel.normal);
    });

    test('impossible values', () async {
      read = () => const TemperatureReading(
        sensors: [
          SensorReading('pACC MTR Temp Sensor2', -21.88),
          SensorReading('pACC MTR Temp Sensor3', double.nan),
          SensorReading('eACC MTR Temp Sensor0', 4000),
          SensorReading('eACC MTR Temp Sensor3', double.infinity),
        ],
        level: HeatLevel.hot,
      );
      final background = service();
      await background.start();
      expect(background.temperatureNow!.celsius, isNull);
      expect(background.temperatureNow!.level, HeatLevel.hot);
      expect(storedIn('2026-12-23').single, [
        DateTime(2026, 12, 23, 9, 15).millisecondsSinceEpoch,
        null,
        2,
      ]);

      // One possible value among them is enough for a number again.
      read = () => const TemperatureReading(
        sensors: [
          SensorReading('pACC MTR Temp Sensor2', -21.88),
          SensorReading('pACC MTR Temp Sensor3', 44),
        ],
      );
      await minute(background);
      expect(background.temperatureNow!.celsius, 44);
      expect(background.temperatureNow!.level, isNull);
    });

    test('an old number is not shown as the present when a reading '
        'fails', () async {
      final background = service();
      await background.start();
      expect(background.temperatureNow!.celsius, 38);

      var told = 0;
      background.addListener(() => told++);
      read = () => null;
      await minute(background);
      expect(background.temperatureNow, isNull);
      expect(told, greaterThan(0), reason: 'the view hears about it');
      expect(
        background.temperaturesOf(now),
        hasLength(1),
        reason: 'the minute without a reading is a gap, not a sample',
      );
    });
  });

  group('the app samples as before', () {
    Future<void> expectSampling(BackgroundAppsService background) async {
      await background.start();
      await minute(background);
      expect(background.available, isTrue);
      expect(background.failed, isFalse);
      expect(
        background.dayData(now)!.apps['/Applications/OrbStack.app']!.running,
        const Duration(minutes: 1),
      );
      expect(background.temperatureNow, isNull);
      expect(background.temperaturesOf(now), isEmpty);
      expect(fileOf('2026-12-23').existsSync(), isFalse);
    }

    test(
      'when the native side knows no temperature, as a build before '
      'this one',
      () => expectSampling(service(temperature: () async => null)),
    );

    test('when reading throws', () {
      return expectSampling(
        service(temperature: () async => throw StateError('no such function')),
      );
    });

    test('when the answer has neither sensors nor a level', () {
      return expectSampling(
        service(temperature: () async => const TemperatureReading()),
      );
    });

    test('when reading never comes back: the processes are counted at once, '
        'and the reading is given up when the next one is due', () async {
      final asked = <Completer<TemperatureReading?>>[];
      final background = service(
        temperature: () {
          asked.add(Completer());
          return asked.last.future;
        },
      );
      // Not awaited: what it gives back is done when both readings are.
      unawaited(background.start());
      await pumpEventQueue();
      expect(
        background.available,
        isTrue,
        reason: 'the processes do not wait for the sensors',
      );
      expect(appsOf('2026-12-23').existsSync(), isTrue);
      expect(asked, hasLength(1));

      // Opening the view five seconds later reads the processes again and
      // shares the reading that is out.
      now = now.add(const Duration(seconds: 5));
      unawaited(background.sampleNow());
      await pumpEventQueue();
      expect(background.current!.time, now);
      expect(asked, hasLength(1), reason: 'no second reading behind it');

      // A minute later the sample is on time, the old reading is given up
      // and a new one is asked for.
      now = now.add(const Duration(minutes: 1));
      unawaited(background.sampleNow());
      await pumpEventQueue();
      expect(
        background.dayData(now)!.apps['/Applications/OrbStack.app']!.running,
        const Duration(seconds: 65),
      );
      expect(asked, hasLength(2));
      expect(background.temperatureNow, isNull);
      expect(fileOf('2026-12-23').existsSync(), isFalse);

      // Whatever the first one still says is void. The second one counts.
      asked[0].complete(cores(99));
      await pumpEventQueue();
      expect(background.temperatureNow, isNull);
      expect(background.temperaturesOf(now), isEmpty);
      asked[1].complete(cores(41));
      await pumpEventQueue();
      expect(background.temperatureNow!.celsius, 41);
      expect(storedIn('2026-12-23'), hasLength(1));
    });

    test('the number from before a reading hung goes when that reading is '
        'given up', () async {
      var hangs = false;
      final never = Completer<TemperatureReading?>();
      final background = service(
        temperature: () => hangs ? never.future : Future.value(read()),
      );
      await background.start();
      expect(background.temperatureNow!.celsius, 38);

      hangs = true;
      now = now.add(const Duration(minutes: 1));
      unawaited(background.sampleNow());
      await pumpEventQueue();
      expect(
        background.temperatureNow!.celsius,
        38,
        reason: 'asked a moment ago; the view leaves out what is too old',
      );

      var told = 0;
      background.addListener(() => told++);
      now = now.add(const Duration(minutes: 1));
      unawaited(background.sampleNow());
      await pumpEventQueue();
      expect(background.temperatureNow, isNull);
      expect(told, greaterThan(0));
      expect(background.temperaturesOf(now), hasLength(1));
      expect(
        background.dayData(now)!.apps['/Applications/OrbStack.app']!.running,
        const Duration(minutes: 2),
        reason: 'the processes were counted every minute',
      );
    });

    test('quitting does not wait for a temperature', () async {
      final never = Completer<TemperatureReading?>();
      var asked = 0;
      final background = service(
        temperature: () {
          asked++;
          return never.future;
        },
      );
      // Not awaited: its reading is out for good.
      unawaited(background.start());
      await pumpEventQueue();
      expect(asked, 1);

      now = now.add(const Duration(minutes: 1));
      final watch = Stopwatch()..start();
      await background.flushBeforeQuit();
      expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
      expect(asked, 1, reason: 'quitting asks for no temperature');
      expect(
        jsonDecode(
          appsOf('2026-12-23').readAsStringSync(),
        )['apps']['/Applications/OrbStack.app']['running'],
        60000,
        reason: 'the time up to quitting is stored',
      );
    });
  });

  test('a restart picks the day up instead of writing over it', () async {
    final before = service();
    await before.start();
    read = () => cores(70);
    await minute(before);

    // The app starts afresh two minutes later.
    now = now.add(const Duration(minutes: 2));
    read = () => cores(42);
    final after = service();
    expect(after.temperaturesOf(now), isEmpty, reason: 'no folder yet');
    await after.start();
    expect(
      [for (final sample in after.temperaturesOf(now)) sample.celsius],
      [38, 70, 42],
    );
    expect(storedIn('2026-12-23'), hasLength(3));
    expect(hottestOf(after.temperaturesOf(now))!.celsius, 70);
  });

  test('a reading taken before the folder is known stays, behind what the '
      'day already has', () async {
    final before = service();
    await before.start();

    now = now.add(const Duration(minutes: 3));
    read = () => cores(50);
    final after = service();
    // As when the view opens before the folder has been found.
    await after.sampleNow();
    expect(after.temperaturesOf(now), hasLength(1));

    now = now.add(const Duration(minutes: 1));
    read = () => cores(51);
    await after.start();
    expect(
      [for (final sample in after.temperaturesOf(now)) sample.celsius],
      [38, 50, 51],
    );
    expect(storedIn('2026-12-23'), hasLength(3));
  });

  test('midnight: the highest of today starts anew, and yesterday keeps '
      'its own', () async {
    now = DateTime(2026, 12, 23, 23, 58);
    read = () => cores(80);
    final background = service();
    await background.start();
    read = () => cores(84);
    await minute(background); // 23:59
    read = () => cores(52);
    await minute(background); // 00:00
    read = () => cores(47);
    await minute(background); // 00:01

    expect(now, DateTime(2026, 12, 24, 0, 1));
    expect(
      [for (final sample in background.temperaturesOf(now)) sample.celsius],
      [52, 47],
    );
    expect(hottestOf(background.temperaturesOf(now))!.celsius, 52);
    expect(
      hottestOf(background.temperaturesOf(DateTime(2026, 12, 23)))!.celsius,
      84,
    );
    expect(storedIn('2026-12-23'), hasLength(2));
    expect(storedIn('2026-12-24'), hasLength(2));
  });

  test('a gap in the day stays a gap', () async {
    final background = service();
    await background.start();
    await minute(background);
    // Asleep from 9:16 to 13:30.
    now = DateTime(2026, 12, 23, 13, 30);
    await background.sampleNow();
    await minute(background);

    final cells = temperatureCells(
      background.temperaturesOf(now),
      day: DateTime(2026, 12, 23),
    );
    expect(
      [for (final cell in cells) (cell.start.hour, cell.start.minute)],
      [(9, 15), (13, 30)],
    );
  });

  group('kept for 30 days, like the other days of the place', () {
    test('older files go at the start', () async {
      fileOf('2026-11-22').writeAsStringSync('{}');
      fileOf('2026-11-24').writeAsStringSync('{}');
      appsOf('2026-11-22').writeAsStringSync('{}');
      File('${folder.path}/notes.heat.json').writeAsStringSync('{}');
      final background = service();
      await background.start();
      expect(fileOf('2026-11-22').existsSync(), isFalse);
      expect(appsOf('2026-11-22').existsSync(), isFalse);
      expect(fileOf('2026-11-24').existsSync(), isTrue);
      expect(
        File('${folder.path}/notes.heat.json').existsSync(),
        isTrue,
        reason: 'only day files belong to the service',
      );
    });

    test('and at the first sample of a new day, from memory as well', () async {
      final background = service();
      await background.start();
      expect(background.temperaturesOf(DateTime(2026, 12, 23)), hasLength(1));

      now = DateTime(2027, 1, 23, 0, 1);
      await background.sampleNow();
      expect(fileOf('2026-12-23').existsSync(), isFalse);
      expect(background.temperaturesOf(DateTime(2026, 12, 23)), isEmpty);
      expect(fileOf('2027-01-23').existsSync(), isTrue);
    });

    test('without a folder the days in memory go the same way', () async {
      final background = service(withFolder: false);
      await background.start();
      expect(background.temperaturesOf(DateTime(2026, 12, 23)), hasLength(1));
      now = DateTime(2027, 1, 23, 0, 1);
      await background.sampleNow();
      expect(background.temperaturesOf(DateTime(2026, 12, 23)), isEmpty);
    });
  });

  test('deleting everything takes the temperatures too, from disk and from '
      'memory', () async {
    final background = service();
    await background.start();
    await minute(background);
    expect(fileOf('2026-12-23').existsSync(), isTrue);

    await background.deleteRecorded();
    expect(folder.listSync(), isEmpty);
    expect(background.temperatureNow, isNull);
    expect(background.temperaturesOf(now), isEmpty);

    // The next reading starts a new day.
    read = () => cores(45);
    await minute(background);
    expect(
      [for (final sample in background.temperaturesOf(now)) sample.celsius],
      [45],
    );
  });

  test('a damaged file is no data, and the next reading writes it '
      'anew', () async {
    fileOf('2026-12-23').writeAsStringSync('{"day": "2026-12-23", "samp');
    fileOf('2026-12-22').writeAsStringSync('[]');
    File('${folder.path}/2026-12-21.heat.json.tmp').writeAsStringSync('{"ha');
    final background = service();
    await background.start();
    expect(background.temperaturesOf(DateTime(2026, 12, 22)), isEmpty);
    expect(storedIn('2026-12-23'), hasLength(1));
    expect(
      File('${folder.path}/2026-12-21.heat.json.tmp').existsSync(),
      isFalse,
      reason: 'the leftover of a cut-short write is swept at start',
    );
    final names = [
      for (final file in folder.listSync())
        file.path.substring(file.path.lastIndexOf('/') + 1),
    ];
    expect(names, isNot(contains(endsWith('.tmp'))));
  });

  group('versions before this one', () {
    test('their days still load, and get temperatures beside them', () async {
      // A day as the version before stored it.
      appsOf('2026-12-22').writeAsStringSync(
        '{"day":"2026-12-22","since":1798000000000,"apps":{"/Applications/'
        'OrbStack.app":{"name":"OrbStack","running":3600000,"cpu":120000,'
        '"maxMemory":6500000000,"approx":false}},"tools":{"name":"tools",'
        '"running":3600000,"cpu":1000,"maxMemory":1000,"approx":true}}',
      );
      final background = service();
      await background.start();
      final old = background.dayData(DateTime(2026, 12, 22))!;
      expect(old.apps['/Applications/OrbStack.app']!.running.inHours, 1);
      expect(old.tools!.memoryIsApproximate, isTrue);
      expect(
        background.temperaturesOf(DateTime(2026, 12, 22)),
        isEmpty,
        reason: 'a day from before has no temperature, and says so',
      );
      expect(background.temperaturesOf(now), hasLength(1));
    });

    test('do not take a file of temperatures for a day of theirs', () async {
      final background = service();
      await background.start();
      // How they tell a day from other files when they clean up, and what
      // they then read. Neither meets the new file.
      for (final file in folder.listSync().whereType<File>()) {
        final name = file.path.substring(file.path.lastIndexOf('/') + 1);
        final theirDay = DateTime.tryParse(name.replaceAll('.json', ''));
        if (name.contains('.heat')) {
          expect(theirDay, isNull, reason: name);
        } else {
          expect(theirDay, DateTime(2026, 12, 23), reason: name);
        }
      }
      // What they do delete with "Xoá toàn bộ dữ liệu": every .json there.
      expect(
        folder.listSync().every((file) => file.path.endsWith('.json')),
        isTrue,
      );
    });
  });
}
