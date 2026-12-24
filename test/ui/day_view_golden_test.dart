import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/ui/day_controller.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/day_strip.dart';
import 'package:cuddly_waffle/ui/day_view.dart';

import 'support/harness.dart';
import 'support/sample_days.dart';
import 'support/sample_input.dart';

DateTime at(int hour, int minute) => DateTime(2026, 12, 23, hour, minute);

final pomodoro = StripSession(
  at(8, 35),
  at(9, 0),
  type: FocusType.pomodoro,
  score: 100,
);
final deepWork = StripSession(
  at(13, 30),
  at(14, 50),
  type: FocusType.deepWork,
  score: 95,
);

DayData dayData(
  List<AppUsage> records, {
  required DateTime now,
  List<StripSession> sessions = const [],
  int? score,
  bool permissionMissing = false,
}) => DayData(
  summary: DaySummary.of(
    day: sampleDate,
    records: records,
    groupOf: defaultGroup,
    now: now,
  ),
  focusSessions: sessions,
  healthScore: score,
  permissionMissing: permissionMissing,
  input: records.isEmpty ? null : sampleInput(records, groupOf: defaultGroup),
);

Widget view(DayData data, DateTime now) => DayView(
  data: data,
  clock: ValueNotifier(now),
  onChangeGroup: (_, _) {},
  onSetLimit: () {},
);

void main() {
  setUpAll(() async {
    await loadFonts();
    useTolerantGoldens();
  });

  final states = <String, (DayData, DateTime)>{
    'normal': (
      dayData(
        normalDay(),
        now: at(15, 20),
        sessions: [pomodoro, deepWork],
        score: 78,
      ),
      at(15, 20),
    ),
    'busy': (
      dayData(
        busyDay(),
        now: at(18, 54),
        sessions: [
          for (final hour in [8, 9, 10, 14, 15])
            StripSession(at(hour, 10), at(hour, 35), type: FocusType.pomodoro),
          StripSession(at(10, 40), at(10, 55), type: FocusType.activeBreak),
        ],
        score: 41,
      ),
      at(18, 54),
    ),
    'late': (dayData(lateDay(), now: at(23, 31), score: 52), at(23, 31)),
    'empty': (dayData(const [], now: at(8, 5)), at(8, 5)),
    'permission': (
      dayData(const [], now: at(9, 12), permissionMissing: true),
      at(9, 12),
    ),
    'permission_later': (
      dayData(normalDay(), now: at(15, 20), score: 78, permissionMissing: true),
      at(15, 20),
    ),
  };

  for (final width in [1000, 700]) {
    final size = Size(width.toDouble(), 700);
    group('$width wide', () {
      for (final MapEntry(key: name, value: (data, now)) in states.entries) {
        goldenTest(name, (tester) async {
          await pumpInWindow(tester, view(data, now), size: size);
          await expectGolden('day_${name}_$width');
        });
      }

      goldenTest('selected', (tester) async {
        final (data, now) = states['normal']!;
        await pumpInWindow(tester, view(data, now), size: size);
        await clickAt(tester, at(13, 40), data.summary.hours);
        await expectGolden('day_selected_$width');
      });

      goldenTest('open app row', (tester) async {
        final (data, now) = states['normal']!;
        await pumpInWindow(tester, view(data, now), size: size);
        await tester.tap(find.text('Orca'));
        await tester.pumpAndSettle();
        await expectGolden('day_app_open_$width');
      });
    });
  }

  goldenTest('one column in a narrow window', (tester) async {
    final (data, now) = states['normal']!;
    await pumpInWindow(tester, view(data, now), size: const Size(600, 900));
    await clickAt(tester, at(13, 40), data.summary.hours);
    await expectGolden('day_selected_600');
  });

  goldenTest('all apps', (tester) async {
    final (data, now) = states['normal']!;
    await pumpInWindow(tester, view(data, now), size: const Size(700, 1200));
    await tester.tap(find.textContaining('Xem thêm'));
    await tester.pumpAndSettle();
    await expectGolden('day_all_apps_700');
  });

  goldenTest('menu for the group of an app', (tester) async {
    final (data, now) = states['normal']!;
    await pumpInWindow(tester, view(data, now));
    await clickAt(tester, at(13, 40), data.summary.hours);
    await tester.tap(find.text('Đổi nhóm').first);
    await tester.pumpAndSettle();
    await expectGolden('day_change_group_1000');
  });

  goldenTest('tooltip on a block', (tester) async {
    final (data, now) = states['normal']!;
    await pumpInWindow(tester, view(data, now));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(stripPoint(tester, at(13, 40), data.summary.hours));
    await tester.pumpAndSettle();
    await expectGolden('day_tooltip_1000');
  });
}

/// Where [time] is on the strip, in the middle of its height.
Offset stripPoint(WidgetTester tester, DateTime time, HourRange hours) {
  final strip = tester.getRect(find.byType(DayStrip));
  final range = hours.on(sampleDate);
  final share =
      time.difference(range.start).inSeconds / range.duration.inSeconds;
  // Above the middle: the axis is part of the strip.
  return Offset(strip.left + share * strip.width, strip.bottom - 25 - 48);
}

Future<void> clickAt(
  WidgetTester tester,
  DateTime time,
  HourRange hours,
) async {
  await tester.tapAt(stripPoint(tester, time, hours));
  await tester.pumpAndSettle();
}
