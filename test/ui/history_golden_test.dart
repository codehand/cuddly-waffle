import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/ui/day_controller.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/day_strip.dart';
import 'package:cuddly_waffle/ui/day_view.dart';
import 'package:cuddly_waffle/ui/history_model.dart';
import 'package:cuddly_waffle/ui/month_view.dart';
import 'package:cuddly_waffle/ui/places.dart';
import 'package:cuddly_waffle/ui/week_view.dart';

import 'support/harness.dart';
import 'support/sample_days.dart';
import 'support/sample_history.dart';

void main() {
  setUpAll(() async {
    await loadFonts();
    useTolerantGoldens();
  });

  final full = sampleHistory();

  Widget week(History history) => WeekView(history: history, onOpenDay: (_) {});
  Widget month(History history) =>
      MonthView(history: history, onOpenDay: (_) {});

  Widget pastDay(History history, DateTime day) {
    final facts = history.of(day);
    return DayView(
      data: DayData(
        summary:
            facts.summary ??
            DaySummary.of(day: day, records: const [], groupOf: defaultGroup),
        focusSessions: [
          if (facts.summary != null)
            StripSession(
              day.add(const Duration(hours: 9, minutes: 5)),
              day.add(const Duration(hours: 10, minutes: 1)),
              type: FocusType.deepWork,
              score: 88,
            ),
        ],
        healthScore: facts.score,
        stored: facts.summary == null ? facts.stored : null,
      ),
      clock: ValueNotifier(DateTime(2026, 12, 23, 15, 20)),
      steps: DaySteps(
        onPrevious: history.before(day) == null ? null : () {},
        onNext: () {},
        onToday: () {},
      ),
      onChangeGroup: (_, _) {},
      onSetLimit: () {},
    );
  }

  /// The first two days with the app, one of them short.
  final firstDays = history(
    records: [
      ...sampleDay(
        DateTime(2026, 12, 22),
        seed: 3,
        count: 60,
        from: 14.2,
        to: 15.9,
      ),
      ...normalDay(),
    ],
    scores: [storedScore(DateTime(2026, 12, 22, 20), score: 84)],
  );

  /// Late evenings, a day that lost its records, and days without use.
  final uneven = history(
    records: [
      ...sampleDay(
        DateTime(2026, 12, 18),
        seed: 9,
        count: 300,
        from: 5.7,
        to: 17.2,
      ),
      for (final record in lateDay())
        usage(
          record.appName,
          record.startTime.subtract(const Duration(days: 2)),
          record.endTime.subtract(const Duration(days: 2)),
        ),
      ...normalDay(),
    ],
    scores: [
      storedScore(
        DateTime(2026, 12, 17, 20),
        score: 100,
        work: const Duration(hours: 12, minutes: 44),
        total: const Duration(hours: 14, minutes: 2),
      ),
      storedScore(DateTime(2026, 12, 19, 20), score: 9),
      storedScore(DateTime(2026, 12, 21, 23), score: 52),
    ],
  );

  final lastWeek = DateTime(2026, 12, 16);
  final storedDay = DateTime(2026, 7, 7);

  final images = <String, (AppPlace, Widget Function())>{
    'week': (AppPlace.week, () => week(full)),
    'week_first_days': (AppPlace.week, () => week(firstDays)),
    'week_uneven': (AppPlace.week, () => week(uneven)),
    'week_empty': (AppPlace.week, () => week(history())),
    'month': (AppPlace.month, () => month(full)),
    'month_first_days': (AppPlace.month, () => month(firstDays)),
    'past_day': (AppPlace.day, () => pastDay(full, lastWeek)),
    'past_day_stored': (AppPlace.day, () => pastDay(full, storedDay)),
  };

  for (final width in [1000, 700]) {
    final size = Size(width.toDouble(), 700);
    for (final MapEntry(key: name, value: (place, build)) in images.entries) {
      goldenTest('$name $width', (tester) async {
        await pumpInWindow(tester, build(), size: size, place: place);
        await expectGolden('${name}_$width');
      });
    }

    goldenTest('earlier months $width', (tester) async {
      await pumpInWindow(
        tester,
        month(full),
        size: size,
        place: AppPlace.month,
      );
      final back = find.byIcon(Icons.chevron_left);
      await tester.tap(back);
      await tester.pumpAndSettle();
      // The month in which the records end.
      await expectGolden('month_previous_$width');
      for (var i = 0; i < 3; i++) {
        await tester.tap(back);
        await tester.pumpAndSettle();
      }
      // Six weeks high, without any records.
      await expectGolden('month_older_$width');
    });
  }

  // The widest date without a year, which decides where the buttons are.
  goldenTest('a past day with a chosen block, by keyboard', (tester) async {
    final sunday = DateTime(2026, 12, 20);
    await pumpInWindow(
      tester,
      pastDay(full, sunday),
      size: const Size(700, 700),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    while (primaryFocus?.context?.findAncestorWidgetOfExactType<DayStrip>() ==
        null) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await expectGolden('past_day_selected_700');
  });

  goldenTest('a day without known working time', (tester) async {
    final unknown = history(
      scores: [
        storedScore(
          DateTime(2025, 11, 4, 21),
          score: 47,
          total: const Duration(hours: 9, minutes: 12),
          distracting: const Duration(hours: 2, minutes: 5),
        ),
      ],
    );
    await pumpInWindow(tester, pastDay(unknown, DateTime(2025, 11, 4)));
    await expectGolden('past_day_unknown_1000');
  });

  goldenTest('pointer over a day', (tester) async {
    await pumpInWindow(tester, month(full), place: AppPlace.month);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('16')));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await expectGolden('month_tooltip_1000');
  });

  goldenTest('narrow window', (tester) async {
    const size = Size(600, 700);
    await pumpInWindow(tester, week(full), size: size, place: AppPlace.week);
    await expectGolden('week_600');
    await pumpInWindow(tester, month(full), size: size, place: AppPlace.month);
    await expectGolden('month_600');
  });
}
