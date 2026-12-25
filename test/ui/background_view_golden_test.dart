import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/services/background_apps_service.dart';
import 'package:cuddly_waffle/ui/background_model.dart';
import 'package:cuddly_waffle/ui/background_view.dart';
import 'package:cuddly_waffle/ui/day_controller.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/day_strip.dart';
import 'package:cuddly_waffle/ui/day_view.dart';
import 'package:cuddly_waffle/ui/temperature_model.dart';
import 'package:cuddly_waffle/ui/temperature_strip.dart';
import 'package:cuddly_waffle/ui/ui_strings.dart';

import 'support/harness.dart';
import 'support/sample_days.dart';

/// Made-up processes: installation paths as they are, invented numbers. The
/// images never show anybody's real process list.
ProcessSample process(
  String path, {
  required int pid,
  Duration? cpu,
  int? memory,
  bool approx = false,
  bool root = false,
  String? bundle,
  String? bundleName,
}) => ProcessSample(
  pid: pid,
  start: 1000,
  path: path,
  cpu: cpu,
  memory: memory,
  memoryIsApproximate: approx,
  runsAsSystem: root,
  bundlePath: bundle,
  bundleId: null,
  bundleName: bundleName,
);

BackgroundRow row(
  String name, {
  required Duration background,
  required Duration cpu,
  required int memory,
  bool approx = false,
  bool opened = true,
  bool onlyHelpers = false,
  List<ProcessSample> processes = const [],
}) => BackgroundRow(
  key: '/Applications/$name.app',
  name: name,
  background: background,
  cpu: cpu,
  memory: memory,
  memoryIsApproximate: approx,
  openedToday: opened,
  onlyHelpers: onlyHelpers,
  processes: processes,
);

/// A made-up day of temperatures, one reading a minute from 9:15 to 15:20:
/// a long build in the morning, the Mac asleep over lunch, the highest of
/// the day at 14:20 and a new rise just now. The numbers are invented.
///
/// Without [inDegrees] it is the same day on a Mac whose sensors the app
/// does not know: only what macOS says, in three of its four levels.
List<TemperatureSample> sampleTemperatures({bool inDegrees = true}) {
  double celsiusAt(int minute) {
    double bump(int from, int peak, int to, double height) {
      if (minute <= from || minute >= to) return 0;
      return minute <= peak
          ? height * (minute - from) / (peak - from)
          : height * (to - minute) / (to - peak);
    }

    return 39 +
        (minute * 7 % 5) * 0.6 +
        bump(630, 655, 675, 22) +
        bump(845, 860, 880, 32) +
        bump(905, 920, 960, 17);
  }

  return [
    for (var minute = 9 * 60 + 15; minute <= 15 * 60 + 20; minute++)
      // Asleep from 12:05 to 12:50.
      if (minute < 12 * 60 + 5 || minute >= 12 * 60 + 50)
        TemperatureSample(
          time: DateTime(2026, 12, 23, minute ~/ 60, minute % 60),
          celsius: inDegrees ? celsiusAt(minute) : null,
          level: !inDegrees && celsiusAt(minute) >= 66
              ? HeatLevel.hot
              : !inDegrees && celsiusAt(minute) >= 50
              ? HeatLevel.warm
              : HeatLevel.normal,
        ),
  ];
}

TemperatureViewData sampleTemperature({bool inDegrees = true}) {
  final samples = sampleTemperatures(inDegrees: inDegrees);
  return TemperatureViewData(
    day: DateTime(2026, 12, 23),
    samples: samples,
    now: samples.last,
    clock: DateTime(2026, 12, 23, 15, 20),
  );
}

/// A day on a Mac that never sleeps and got very hot at night, when nobody
/// worked: measured from midnight on, with the app closed in the morning.
TemperatureViewData sampleHotNight() {
  final samples = [
    for (var minute = 0; minute <= 15 * 60 + 20; minute++)
      // The app was closed from 8:10 to 10:40.
      if (minute < 8 * 60 + 10 || minute >= 10 * 60 + 40)
        TemperatureSample(
          time: DateTime(2026, 12, 23, minute ~/ 60, minute % 60),
          celsius: minute >= 130 && minute < 215
              ? 97 + (minute % 4) * 0.5
              : 41 + (minute * 3 % 4) * 0.5,
          level: minute >= 130 && minute < 215
              ? HeatLevel.veryHot
              : HeatLevel.normal,
        ),
  ];
  return TemperatureViewData(
    day: DateTime(2026, 12, 23),
    samples: samples,
    now: samples.last,
    clock: DateTime(2026, 12, 23, 15, 20),
  );
}

BackgroundViewData sampleData({
  TemperatureViewData? temperature,
}) => BackgroundViewData(
  temperature: temperature ?? sampleTemperature(),
  apps: [
    row(
      'OrbStack',
      background: const Duration(hours: 6, minutes: 10),
      cpu: const Duration(hours: 2, minutes: 40),
      memory: 6200000000,
      opened: false,
      processes: [
        process(
          '/Applications/OrbStack.app/Contents/Frameworks/OrbStack Helper.app'
          '/Contents/MacOS/OrbStack Helper',
          pid: 302,
          cpu: const Duration(hours: 2, minutes: 38),
          memory: 6100000000,
        ),
        process(
          '/Applications/OrbStack.app/Contents/MacOS/OrbStack',
          pid: 301,
          cpu: const Duration(minutes: 2),
          memory: 100000000,
        ),
      ],
    ),
    row(
      'Tailscale',
      background: const Duration(hours: 7, minutes: 2),
      cpu: const Duration(minutes: 4),
      memory: 140000000,
      approx: true,
      opened: false,
      processes: [
        process(
          '/Applications/Tailscale.app/Contents/MacOS/Tailscale',
          pid: 311,
          cpu: const Duration(minutes: 2),
          memory: 80000000,
        ),
        process(
          '/Library/SystemExtensions/00000000-1111-2222-3333-444444444444'
          '/io.tailscale.ipn.macsys.network-extension.systemextension'
          '/Contents/MacOS/io.tailscale.ipn.macsys.network-extension',
          pid: 312,
          cpu: const Duration(minutes: 2),
          memory: 60000000,
          approx: true,
          root: true,
          bundle:
              '/Library/SystemExtensions/00000000-1111-2222-3333-444444444444'
              '/io.tailscale.ipn.macsys.network-extension.systemextension',
          bundleName: 'Tailscale Network Extension',
        ),
      ],
    ),
    row(
      'Telegram',
      background: const Duration(hours: 4, minutes: 45),
      cpu: const Duration(minutes: 35),
      memory: 620000000,
    ),
    row(
      'Google Chrome',
      background: const Duration(minutes: 50),
      cpu: const Duration(hours: 1, minutes: 2),
      memory: 2100000000,
    ),
    row(
      'QuilloAgent',
      background: const Duration(hours: 7),
      cpu: const Duration(minutes: 1),
      memory: 48000000,
      opened: false,
    ),
    // Closed hours ago; its helpers are still at work.
    row(
      'ChatGPT',
      background: const Duration(hours: 2, minutes: 5),
      cpu: const Duration(minutes: 22),
      memory: 540000000,
      onlyHelpers: true,
    ),
    row(
      'Signal',
      background: const Duration(hours: 3, minutes: 12),
      cpu: const Duration(minutes: 9),
      memory: 480000000,
    ),
    row(
      'brainrot',
      background: const Duration(minutes: 3),
      cpu: const Duration(minutes: 12),
      memory: 210000000,
    ),
  ],
  tools: [
    ProcessGroup(
      key: 'node',
      name: 'node',
      processes: [
        process(
          '/opt/homebrew/bin/node',
          pid: 7001,
          memory: 95000000,
          cpu: const Duration(minutes: 3),
        ),
        process(
          '/opt/homebrew/bin/node',
          pid: 7002,
          memory: 60000000,
          cpu: const Duration(minutes: 1),
        ),
      ],
    ),
    ProcessGroup(
      key: 'docker',
      name: 'docker',
      processes: [
        process(
          '/usr/local/bin/docker',
          pid: 7101,
          memory: 41000000,
          cpu: const Duration(seconds: 30),
        ),
      ],
    ),
  ],
  toolsToday: BackgroundAppDay(
    name: 'tools',
    running: const Duration(hours: 5, minutes: 40),
    cpu: const Duration(minutes: 4),
    maxMemory: 200000000,
  ),
  since: DateTime(2026, 12, 23, 9, 15),
  macOSCount: 500,
  frontName: 'brainrot',
);

void main() {
  setUpAll(() async {
    await loadFonts();
    useTolerantGoldens();
  });

  goldenTest('the list at both sizes', (tester) async {
    await pumpInWindow(tester, BackgroundView(data: sampleData()));
    await expectGolden('background_1000');

    await pumpInWindow(
      tester,
      BackgroundView(data: sampleData()),
      size: const Size(700, 700),
    );
    await expectGolden('background_700');
  });

  goldenTest('an opened row shows its processes', (tester) async {
    await pumpInWindow(tester, BackgroundView(data: sampleData()));
    await tester.tap(find.textContaining('Tailscale'));
    await tester.pumpAndSettle();
    await expectGolden('background_row_open_1000');
  });

  goldenTest('the opened tools row shows what runs without an app', (
    tester,
  ) async {
    await pumpInWindow(
      tester,
      BackgroundView(data: sampleData()),
      size: const Size(700, 700),
    );
    await tester.scrollUntilVisible(
      find.textContaining('Công cụ'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.textContaining('Công cụ'));
    await tester.pumpAndSettle();
    await expectGolden('background_tools_open_700');
  });

  goldenTest('sorted by memory', (tester) async {
    await pumpInWindow(tester, BackgroundView(data: sampleData()));
    await tester.tap(find.text('Bộ nhớ').first);
    await tester.pumpAndSettle();
    await expectGolden('background_by_memory_1000');
  });

  goldenTest('the line under the apps of the day', (tester) async {
    final now = DateTime(2026, 12, 23, 15, 20);
    final service = BackgroundAppsService.forTesting(
      sampler: () async => [
        process(
          '/Applications/OrbStack.app/Contents/Frameworks/OrbStack Helper.app'
          '/Contents/MacOS/OrbStack Helper',
          pid: 302,
          cpu: const Duration(hours: 2, minutes: 31),
          memory: 6500000000,
          bundle: '/Applications/OrbStack.app',
          bundleName: 'OrbStack',
        ),
        process(
          '/Applications/Telegram.app/Contents/MacOS/Telegram',
          pid: 321,
          cpu: const Duration(minutes: 35),
          memory: 620000000,
          bundle: '/Applications/Telegram.app',
          bundleName: 'Telegram',
        ),
        process(
          '/Applications/Tailscale.app/Contents/MacOS/Tailscale',
          pid: 311,
          cpu: const Duration(minutes: 4),
          memory: 80000000,
          bundle: '/Applications/Tailscale.app',
          bundleName: 'Tailscale',
        ),
      ],
      now: () => now,
    );
    BackgroundAppsService.useForTesting(service);
    addTearDown(() => BackgroundAppsService.useForTesting(null));
    await service.start();

    final data = DayData(
      summary: DaySummary.of(
        day: sampleDate,
        records: normalDay(),
        groupOf: defaultGroup,
        now: now,
      ),
      focusSessions: [
        StripSession(
          DateTime(2026, 12, 23, 13, 30),
          DateTime(2026, 12, 23, 14, 50),
          type: FocusType.deepWork,
          score: 95,
        ),
      ],
      healthScore: 78,
    );
    Widget view() => DayView(
      data: data,
      clock: ValueNotifier(now),
      onChangeGroup: (_, _) {},
      onSetLimit: () {},
    );

    // The line is the only way into its view, so at 1000x700 it has to be
    // whole on the screen without scrolling, with more of the day's 21
    // apps behind "Xem thêm".
    await pumpInWindow(tester, view());
    final button = find.textContaining('app chạy ngầm');
    expect(
      tester.getRect(button).bottom,
      lessThan(700),
      reason: 'the way into the view lies above the fold',
    );
    await expectGolden('day_background_line_1000');

    // Still whole while an app row above it shows its figures.
    await tester.tap(find.text('Google Chrome'));
    await tester.pumpAndSettle();
    expect(tester.getRect(button).bottom, lessThan(700));
    await expectGolden('day_background_line_row_open_1000');
    await tester.tap(find.text('Google Chrome'));
    await tester.pumpAndSettle();

    // Still whole with a block chosen, and so is "Đặt giới hạn" in the
    // panel, with a focus session on the block as well.
    final strip = tester.getRect(find.byType(DayStrip));
    final hours = data.summary.hours.on(sampleDate);
    final share =
        DateTime(2026, 12, 23, 13, 40).difference(hours.start).inSeconds /
        hours.duration.inSeconds;
    await tester.tapAt(
      Offset(strip.left + share * strip.width, strip.bottom - 25 - 48),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(button).bottom, lessThan(700));
    expect(
      tester.getRect(find.text(UiStrings.setLimit)).bottom,
      lessThan(700),
      reason: 'the panel with a session named stays whole too',
    );
    await expectGolden('day_background_line_selected_1000');

    // In a narrow window the line moves onto its own row.
    await pumpInWindow(tester, view(), size: const Size(700, 700));
    await expectGolden('day_background_line_700');
  });

  goldenTest('how hot the Mac is, in words where no sensor is usable', (
    tester,
  ) async {
    await pumpInWindow(
      tester,
      BackgroundView(
        data: sampleData(temperature: sampleTemperature(inDegrees: false)),
      ),
    );
    await expectGolden('background_heat_in_words_1000');

    await pumpInWindow(
      tester,
      BackgroundView(
        data: sampleData(temperature: sampleTemperature(inDegrees: false)),
      ),
      size: const Size(700, 700),
    );
    await expectGolden('background_heat_in_words_700');
  });

  goldenTest('a night that was hot lies on the strip, and the hours the app '
      'did not measure stay empty', (tester) async {
    await pumpInWindow(
      tester,
      BackgroundView(data: sampleData(temperature: sampleHotNight())),
      size: const Size(700, 700),
    );
    await expectGolden('background_heat_at_night_700');
  });

  goldenTest('a step of the strip under the pointer says what it was', (
    tester,
  ) async {
    await pumpInWindow(tester, BackgroundView(data: sampleData()));
    final strip = tester.getRect(find.byType(TemperatureStrip));
    final range = tester
        .widget<TemperatureStrip>(find.byType(TemperatureStrip))
        .range;
    final share =
        DateTime(2026, 12, 23, 14, 22).difference(range.start).inSeconds /
        range.duration.inSeconds;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(
      Offset(strip.left + share * strip.width, strip.center.dy),
    );
    await tester.pumpAndSettle();
    await expectGolden('background_heat_step_1000');
  });

  goldenTest('reading and failed states', (tester) async {
    await pumpInWindow(tester, const BackgroundView(data: null));
    await expectGolden('background_reading_1000');

    await pumpInWindow(
      tester,
      const BackgroundView(data: null, failed: true),
      size: const Size(700, 700),
    );
    await expectGolden('background_failed_700');
  });
}
