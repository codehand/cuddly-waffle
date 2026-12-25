import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/services/background_apps_service.dart';
import 'package:cuddly_waffle/ui/background_model.dart';
import 'package:cuddly_waffle/ui/background_strings.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/rules_strings.dart';
import 'package:cuddly_waffle/ui/tabular_text.dart';
import 'package:cuddly_waffle/ui/temperature_model.dart';
import 'package:cuddly_waffle/ui/temperature_strip.dart';
import 'package:cuddly_waffle/ui/ui_strings.dart';

import '../support/whole_app.dart';
import 'support/harness.dart';

const minute = Duration(minutes: 1);

ProcessSample orbstackHelper({required Duration cpu}) => ProcessSample(
  pid: 860,
  start: 1000,
  path:
      '/Applications/OrbStack.app/Contents/Frameworks/OrbStack Helper.app'
      '/Contents/MacOS/OrbStack Helper',
  cpu: cpu,
  memory: 6500000000,
  bundlePath: '/Applications/OrbStack.app',
  bundleId: 'dev.kdrag0n.MacVirt',
  bundleName: 'OrbStack',
);

ProcessSample orca() => ProcessSample(
  pid: 300,
  start: 1000,
  path: '/Applications/Orca.app/Contents/MacOS/Orca',
  cpu: const Duration(minutes: 2),
  memory: 400000000,
  bundlePath: '/Applications/Orca.app',
  bundleId: 'ai.orca.app',
  bundleName: 'Orca',
);

/// The performance cores at [celsius], and what macOS says about the heat.
TemperatureReading cores(
  double celsius, [
  HeatLevel level = HeatLevel.normal,
]) => TemperatureReading(
  sensors: [
    SensorReading('pACC MTR Temp Sensor2', celsius - 1),
    SensorReading('pACC MTR Temp Sensor3', celsius + 1),
    const SensorReading('PMU tdev4', -21.88),
  ],
  level: level,
);

void main() {
  setUpAll(loadFonts);

  testWidgets('what runs unseen is one line in the day, and a place of its '
      'own', (tester) async {
    final folder = Directory.systemTemp.createTempSync('background_whole_app');
    addTearDown(() => folder.deleteSync(recursive: true));
    var vmCpu = const Duration(minutes: 151);
    var heat = 38.0;
    final service = BackgroundAppsService.forTesting(
      sampler: () async => [orbstackHelper(cpu: vmCpu), orca()],
      temperature: () async => cores(heat),
      folder: folder,
    );
    BackgroundAppsService.useForTesting(service);
    addTearDown(() => BackgroundAppsService.useForTesting(null));

    final app = await WholeApp.start(tester, at: DateTime(2027, 1, 6, 9, 0, 7));

    // Ten minutes in Orca, with the virtual machine grinding away unseen.
    // The processor warms up with it, and cools down for the last minutes.
    for (var i = 0; i < 10; i++) {
      await app.pass(minute, app: 'Orca');
      vmCpu += const Duration(seconds: 30);
      heat = const <double>[44, 52, 61, 67, 70.6, 69, 66, 58, 49, 43][i];
      await service.sampleNow();
    }
    await app.refresh();

    // The day names what runs in the background; Orca is in front.
    final line = find.textContaining('app chạy ngầm');
    expect(line, findsOneWidget);
    expect(tester.widget<Text>(line).data, '1 app chạy ngầm, OrbStack 6,5 GB');
    expect(folder.listSync(), isNotEmpty, reason: 'the day is on disk');

    // The line opens the place: OrbStack ran ten minutes without being in
    // front and used five minutes of CPU, and a screen reader hears all of
    // that in one breath.
    await app.tap(line);
    expect(find.text(BackgroundStrings.notOpenedToday), findsOneWidget);
    // Only the virtual machine runs, not OrbStack itself, and the reader
    // hears that too.
    expect(
      find.bySemanticsLabel(
        'OrbStack, chạy ngầm 10 phút hôm nay, CPU 5 phút, bộ nhớ 6,5 GB, '
        'Hôm nay chưa mở, Chỉ có tiến trình phụ',
      ),
      findsOneWidget,
    );
    expect(find.text(BackgroundStrings.onlyHelpers), findsOneWidget);

    // Above the table: how hot the processor is now, the highest it was
    // measured today, and today as a strip. The app counts from 9:00.
    final block = find.byType(TemperatureBlock);
    expect(
      tester
          .widget<TabularText>(
            find.descendant(of: block, matching: find.byType(TabularText)),
          )
          .text,
      BackgroundStrings.celsius(43),
    );
    expect(
      find.bySemanticsLabel(
        'Bộ xử lý, 43\u00A0°C, cao nhất hôm nay 71\u00A0°C lúc 09:05',
      ),
      findsOneWidget,
    );
    final strip = tester.widget<TemperatureStrip>(
      find.byType(TemperatureStrip),
    );
    expect(
      strip.range,
      app.shell.today.data!.summary.hours.on(DateTime(2027, 1, 6)),
      reason: 'the hours of the day strip',
    );
    expect(
      [for (final cell in strip.cells) (cell.start.hour, cell.start.minute)],
      [(9, 0), (9, 5), (9, 10)],
    );
    expect(
      folder.listSync().map((file) => file.path.split('/').last),
      unorderedEquals(['2027-01-06.json', '2027-01-06.heat.json']),
    );

    // Deleting everything takes the background days with it.
    await app.go(UiStrings.rules);
    await app.tap(find.text(RulesStrings.deleteAll));
    await app.tap(find.text(RulesStrings.delete));
    await app.go('Ngày');
    expect(find.textContaining('app chạy ngầm'), findsNothing);
    expect(folder.listSync(), isEmpty, reason: 'the temperatures too');
    expect(service.temperaturesOf(app.now), isEmpty);

    await app.close();
  });

  testWidgets('how hot the Mac is changes nothing about the day: not the '
      'health score, not the groups, not the day strip', (tester) async {
    int ofDay(DateTime time) =>
        time.hour * 3600 + time.minute * 60 + time.second;

    /// The same morning, with whatever the sensors say.
    Future<
      ({
        int? score,
        List<Duration> groups,
        List<(int, int, AppGroup)> blocks,
        List<(String, Duration, AppGroup)> apps,
        HourRange hours,
      })
    >
    morning(DateTime at, TemperatureReader? temperature) async {
      final service = BackgroundAppsService.forTesting(
        sampler: () async => [orca()],
        temperature: temperature,
      );
      BackgroundAppsService.useForTesting(service);
      final app = await WholeApp.start(tester, at: at);
      for (final (name, minutes) in [
        ('Orca', 12),
        ('Telegram', 6),
        ('Orca', 9),
        ('Google Chrome', 4),
      ]) {
        for (var i = 0; i < minutes; i++) {
          await app.pass(minute, app: name);
          await service.sampleNow();
        }
      }
      await app.refresh();
      final day = app.day;
      final facts = (
        score: day.healthScore,
        groups: [
          for (final group in AppGroup.values) day.summary.timeIn(group),
        ],
        blocks: [
          for (final block in day.summary.blocks)
            (ofDay(block.start), ofDay(block.end), block.group),
        ],
        apps: [
          for (final total in day.summary.apps)
            (total.appName, total.time, total.group),
        ],
        hours: day.summary.hours,
      );
      await app.close();
      BackgroundAppsService.useForTesting(null);
      return facts;
    }

    final withoutSensors = await morning(DateTime(2027, 1, 7, 9, 0, 7), null);
    expect(withoutSensors.score, isNotNull);
    expect(withoutSensors.blocks, isNotEmpty);

    var asked = 0;
    final veryHot = await morning(DateTime(2027, 1, 8, 9, 0, 7), () async {
      asked++;
      return cores(104, HeatLevel.veryHot);
    });
    expect(asked, greaterThan(30), reason: 'it was read with every sample');

    expect(veryHot.score, withoutSensors.score);
    expect(veryHot.groups, withoutSensors.groups);
    expect(veryHot.blocks, withoutSensors.blocks);
    expect(veryHot.apps, withoutSensors.apps);
    expect(veryHot.hours, withoutSensors.hours);
  });
}
