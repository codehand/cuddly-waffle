import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/services/app_clock.dart';
import 'package:cuddly_waffle/services/background_apps_service.dart';
import 'package:cuddly_waffle/ui/background_model.dart';
import 'package:cuddly_waffle/ui/background_strings.dart';
import 'package:cuddly_waffle/ui/background_view.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/day_strip.dart';
import 'package:cuddly_waffle/ui/tabular_text.dart';
import 'package:cuddly_waffle/ui/temperature_model.dart';
import 'package:cuddly_waffle/ui/temperature_strip.dart';

import 'background_view_golden_test.dart'
    show sampleData, sampleHotNight, sampleTemperature;
import 'support/harness.dart';
import 'support/texts.dart';

/// How hot the Mac is, on the "Chạy ngầm" view: what is drawn, what a screen
/// reader hears, and what happens where nothing or no number is known.
void main() {
  setUpAll(loadFonts);

  final day = DateTime(2026, 12, 23);

  /// What a screen reader hears of the hours of the strip, in order.
  List<String> hoursHeard(WidgetTester tester) {
    final strip = tester.getSemantics(find.byType(TemperatureStrip));
    final heard = <String>[];
    void listen(SemanticsNode node) {
      node.visitChildren((child) {
        if (child.label.isNotEmpty) {
          heard.add(child.label.replaceAll('\u00A0', ' '));
        }
        listen(child);
        return true;
      });
    }

    listen(strip);
    return heard;
  }

  String spoken(String label) => label.replaceAll(' °C', '\u00A0°C');

  testWidgets('the temperature now, the highest of today and the strip of '
      'today stand above the table', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpInWindow(tester, BackgroundView(data: sampleData()));

    expect(find.text('Bộ xử lý'), findsOneWidget);
    expect(
      tester
          .widget<TabularText>(
            find.descendant(
              of: find.byType(TemperatureBlock),
              matching: find.byType(TabularText),
            ),
          )
          .text,
      spoken('56 °C'),
    );
    expect(
      find.text(spoken('cao nhất hôm nay 71 °C lúc 14:20')),
      findsOneWidget,
    );
    // Above the table and below the headline.
    final block = tester.getRect(find.byType(TemperatureBlock));
    expect(block.bottom, lessThan(tester.getRect(find.text('Xếp theo')).top));
    expect(
      block.top,
      greaterThan(tester.getRect(find.textContaining('Thời gian CPU')).bottom),
    );

    // The strip has the hours of the Day view and the line of the present.
    final strip = tester.widget<TemperatureStrip>(
      find.byType(TemperatureStrip),
    );
    expect(strip.range, HourRange.standard.on(day));
    expect(strip.now, DateTime(2026, 12, 23, 15, 20));
    expect(tester.widget<StripAxis>(find.byType(StripAxis)).range, strip.range);
    expect(
      tester.getRect(find.byType(TemperatureStrip)).width,
      tester.getRect(find.byType(StripAxis)).width,
    );

    // One sentence for a screen reader, then the strip hour by hour.
    expect(
      find.bySemanticsLabel(
        spoken('Bộ xử lý, 56 °C, cao nhất hôm nay 71 °C lúc 14:20'),
      ),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(find.byType(TemperatureStrip)).label,
      'Nhiệt độ bộ xử lý hôm nay',
    );
    expect(
      hoursHeard(tester),
      [
        '7h, không đo',
        '8h, không đo',
        '9h, từ 39 °C đến 41 °C',
        '10h, từ 39 °C đến 62 °C',
        '11h, từ 39 °C đến 56 °C',
        '12h, từ 39 °C đến 41 °C',
        '13h, từ 39 °C đến 41 °C',
        '14h, từ 39 °C đến 71 °C',
        '15h, từ 39 °C đến 57 °C',
      ],
      reason: 'up to the hour of now, and not one step of five minutes',
    );
    semantics.dispose();
  });

  testWidgets('without a usable sensor the view says what macOS says, in '
      'words, and no number anywhere', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpInWindow(
      tester,
      BackgroundView(
        data: sampleData(temperature: sampleTemperature(inDegrees: false)),
      ),
    );

    expect(find.text('Nhiệt độ'), findsOneWidget);
    expect(find.text('Bộ xử lý'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(TemperatureBlock),
        matching: find.byType(TabularText),
      ),
      findsNothing,
    );
    expect(
      find.bySemanticsLabel(
        'Nhiệt độ, ấm, cao nhất hôm nay là nóng, lúc 14:17',
      ),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(find.byType(TemperatureStrip)).label,
      'Nhiệt độ của máy hôm nay',
    );
    expect(hoursHeard(tester), [
      '7h, không đo',
      '8h, không đo',
      '9h, bình thường',
      '10h, ấm',
      '11h, ấm',
      '12h, bình thường',
      '13h, bình thường',
      '14h, nóng',
      '15h, ấm',
    ]);
    // The legend names the four levels instead of degrees.
    for (final level in HeatLevel.values) {
      expect(
        find.descendant(
          of: find.byType(TemperatureBlock),
          matching: find.text(BackgroundStrings.heatLevel(level)),
        ),
        findsWidgets,
      );
    }
    // Not one degree: drawn, spoken, or in a tooltip.
    expect(textsOnScreen(tester).where((text) => text.contains('°')), isEmpty);

    // The rest of the view is what it was.
    expect(find.text('Xếp theo'), findsOneWidget);
    expect(find.text('OrbStack'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('where nothing is known about the heat the view is as it was '
      'before', (tester) async {
    await pumpInWindow(
      tester,
      const BackgroundView(
        data: BackgroundViewData(apps: [], tools: []),
      ),
    );
    expect(find.byType(TemperatureBlock), findsNothing);
    expect(find.byType(TemperatureStrip), findsNothing);
    expect(textsOnScreen(tester).where((text) => text.contains('°')), isEmpty);
    expect(find.text('Xếp theo'), findsOneWidget);
  });

  testWidgets('hours measured outside those of the Day view lie on the '
      'strip, and the hours without a reading say so', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpInWindow(
      tester,
      BackgroundView(data: sampleData(temperature: sampleHotNight())),
    );
    final strip = tester.widget<TemperatureStrip>(
      find.byType(TemperatureStrip),
    );
    expect(strip.range, const HourRange(0, 20).on(day));
    expect(
      find.text(spoken('cao nhất hôm nay 99 °C lúc 02:11')),
      findsOneWidget,
      reason: 'the highest of today lies on the strip',
    );
    final heard = hoursHeard(tester);
    expect(heard.first, '0h, từ 41 °C đến 43 °C');
    expect(heard[2], '2h, từ 41 °C đến 99 °C');
    expect(heard[8], '8h, từ 41 °C đến 43 °C', reason: 'measured until 8:10');
    expect(heard[9], '9h, không đo');
    expect(heard[10], '10h, từ 41 °C đến 43 °C');
    expect(heard, hasLength(16));

    // In the strip itself the closed hours have no step.
    expect(
      strip.cells.where(
        (cell) =>
            !cell.start.isBefore(DateTime(2026, 12, 23, 8, 10)) &&
            cell.start.isBefore(DateTime(2026, 12, 23, 10, 40)),
      ),
      isEmpty,
    );
    semantics.dispose();
  });

  testWidgets('a step of the strip under the pointer says when it was and '
      'how hot', (tester) async {
    await pumpInWindow(tester, BackgroundView(data: sampleData()));
    final strip = tester.getRect(find.byType(TemperatureStrip));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);

    // 14:22 of the hours from 7 to 20.
    await mouse.moveTo(
      Offset(strip.left + strip.width * 442 / 780, strip.center.dy),
    );
    await tester.pumpAndSettle();
    expect(find.text(spoken('14:20 đến 14:25, 71 °C')), findsOneWidget);

    // Over lunch nothing was measured, so there is nothing to say.
    await mouse.moveTo(
      Offset(strip.left + strip.width * 320 / 780, strip.center.dy),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('đến 14:25'), findsNothing);
    expect(find.textContaining('12:20'), findsNothing);
  });

  group('the place itself', () {
    late DateTime now;
    late TemperatureReading? Function() read;

    setUp(() {
      now = DateTime(2026, 12, 23, 9, 15);
      read = () => const TemperatureReading(
        sensors: [
          SensorReading('pACC MTR Temp Sensor2', 37),
          SensorReading('pACC MTR Temp Sensor3', 39),
          SensorReading('PMU tdev4', -21.88),
        ],
        level: HeatLevel.normal,
      );
    });

    Future<BackgroundAppsService> open(
      WidgetTester tester, {
      TemperatureReader? temperature,
    }) async {
      AppClock.use(() => now);
      addTearDown(() => AppClock.use(null));
      final service = BackgroundAppsService.forTesting(
        sampler: () async => const [
          ProcessSample(
            pid: 860,
            start: 1000,
            path: '/Applications/OrbStack.app/Contents/MacOS/OrbStack',
            cpu: Duration(minutes: 151),
            memory: 6500000000,
            bundlePath: '/Applications/OrbStack.app',
            bundleName: 'OrbStack',
          ),
        ],
        temperature: temperature ?? () async => read(),
        now: () => now,
      );
      BackgroundAppsService.useForTesting(service);
      addTearDown(() => BackgroundAppsService.useForTesting(null));
      await pumpInWindow(tester, const BackgroundPlace());
      return service;
    }

    String shown(WidgetTester tester) => tester
        .widget<TabularText>(
          find.descendant(
            of: find.byType(TemperatureBlock),
            matching: find.byType(TabularText),
          ),
        )
        .text
        .replaceAll('\u00A0', ' ');

    Future<void> minute(
      WidgetTester tester,
      BackgroundAppsService service,
      double celsius,
    ) async {
      now = now.add(const Duration(minutes: 1));
      read = () => TemperatureReading(
        sensors: [
          SensorReading('pACC MTR Temp Sensor2', celsius - 1),
          SensorReading('pACC MTR Temp Sensor3', celsius + 1),
        ],
        level: HeatLevel.normal,
      );
      await service.sampleNow();
      await tester.pump();
    }

    testWidgets('under load the number rises, and it falls again '
        'afterwards', (tester) async {
      final service = await open(tester);
      expect(shown(tester), '38 °C');
      expect(
        find.text(spoken('cao nhất hôm nay 38 °C lúc 09:15')),
        findsOneWidget,
      );

      await minute(tester, service, 57);
      expect(shown(tester), '57 °C');
      await minute(tester, service, 70.4);
      expect(shown(tester), '70 °C');
      await minute(tester, service, 44);
      expect(shown(tester), '44 °C');
      await minute(tester, service, 39);
      expect(shown(tester), '39 °C');
      expect(
        find.text(spoken('cao nhất hôm nay 70 °C lúc 09:17')),
        findsOneWidget,
        reason: 'the highest of today stays',
      );
    });

    testWidgets('a native side without temperature leaves the view as it '
        'was', (tester) async {
      await open(tester, temperature: () async => null);
      expect(find.text('OrbStack'), findsOneWidget);
      expect(find.byType(TemperatureBlock), findsNothing);
    });

    testWidgets('a reading that fails takes the number away, never keeps '
        'the old one', (tester) async {
      final service = await open(tester);
      expect(shown(tester), '38 °C');

      now = now.add(const Duration(minutes: 1));
      read = () => null;
      await service.sampleNow();
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(TemperatureBlock),
          matching: find.byType(TabularText),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(TemperatureBlock),
          matching: find.text('–'),
        ),
        findsOneWidget,
      );
      // What was measured stays on the strip and in the highest of today.
      expect(
        find.text(spoken('cao nhất hôm nay 38 °C lúc 09:15')),
        findsOneWidget,
      );
    });

    testWidgets('a reading from before the Mac slept is not shown as the '
        'present', (tester) async {
      final never = Completer<TemperatureReading?>();
      var hangs = false;
      final service = await open(
        tester,
        temperature: () => hangs ? never.future : Future.value(read()),
      );
      expect(shown(tester), '38 °C');

      // An hour later the processes are back at once, the sensors not yet.
      now = now.add(const Duration(hours: 1));
      hangs = true;
      unawaited(service.sampleNow());
      await tester.pump();
      await tester.pump();
      expect(service.current!.time, now);
      expect(
        find.descendant(
          of: find.byType(TemperatureBlock),
          matching: find.text('–'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(TemperatureBlock),
          matching: find.byType(TabularText),
        ),
        findsNothing,
      );
    });

    testWidgets('right after midnight the highest of yesterday is gone', (
      tester,
    ) async {
      now = DateTime(2026, 12, 23, 23, 58);
      final service = await open(tester);
      await minute(tester, service, 84); // 23:59
      expect(
        find.text(spoken('cao nhất hôm nay 84 °C lúc 23:59')),
        findsOneWidget,
      );
      await minute(tester, service, 52); // 00:00
      expect(shown(tester), '52 °C');
      expect(
        find.text(spoken('cao nhất hôm nay 52 °C lúc 00:00')),
        findsOneWidget,
      );
      expect(find.textContaining('84'), findsNothing);
      expect(
        tester.widget<TemperatureStrip>(find.byType(TemperatureStrip)).range,
        const HourRange(0, 20).on(DateTime(2026, 12, 24)),
      );
    });
  });
}
