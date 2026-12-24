import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/models/input_activity.dart';
import 'package:cuddly_waffle/ui/day_controller.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/day_strip.dart';
import 'package:cuddly_waffle/ui/day_view.dart';
import 'package:cuddly_waffle/ui/input_strings.dart';

import 'support/harness.dart';
import 'support/sample_days.dart';
import 'support/sample_input.dart';

void main() {
  setUpAll(loadFonts);

  final records = normalDay();
  final summary = DaySummary.of(
    day: sampleDate,
    records: records,
    groupOf: defaultGroup,
    now: DateTime(2026, 12, 23, 15, 20),
  );
  final input = sampleInput(records, groupOf: defaultGroup);
  final opens = appOpens(summary.records);

  Future<void> pump(
    WidgetTester tester, {
    DayInput? input,
    DateTime? now,
  }) => pumpInWindow(
    tester,
    DayView(
      data: DayData(summary: summary, input: input),
      clock: ValueNotifier(now ?? DateTime(2026, 12, 23, 15, 20)),
      onChangeGroup: (_, _) {},
      onSetLimit: () {},
    ),
  );

  testWidgets('every row shows that it opens, and the sign turns', (
    tester,
  ) async {
    await pump(tester, input: input);
    // The shortened list shows six rows, each with the open-and-close sign.
    expect(find.byIcon(Icons.expand_more), findsNWidgets(6));

    await tester.tap(find.text('Orca'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.expand_less), findsOneWidget);
    expect(find.byIcon(Icons.expand_more), findsNWidgets(5));
  });

  testWidgets('a row opens and closes the figures of its app', (tester) async {
    await pump(tester, input: input);
    final details = InputStrings.appDetails(
      opens['Orca']!,
      input.ofApp('Orca'),
    );
    expect(find.text(details), findsNothing);

    await tester.tap(find.text('Orca'));
    await tester.pumpAndSettle();
    expect(find.text(details), findsOneWidget);

    await tester.tap(find.text('Orca'));
    await tester.pumpAndSettle();
    expect(find.text(details), findsNothing);
  });

  testWidgets('a row works by keyboard and tells its state', (tester) async {
    await pump(tester, input: input);
    SemanticsNode row() =>
        tester.getSemantics(find.bySemanticsLabel(RegExp('^Orca, ')));
    expect(row().flagsCollection.isButton, isTrue);
    expect(row().flagsCollection.isExpanded, Tristate.isFalse);

    for (var presses = 0; presses < 60; presses++) {
      if (row().flagsCollection.isFocused == Tristate.isTrue) break;
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(row().flagsCollection.isFocused, Tristate.isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(row().flagsCollection.isExpanded, Tristate.isTrue);
    expect(
      find.text(InputStrings.appDetails(opens['Orca']!, input.ofApp('Orca'))),
      findsOneWidget,
    );
  });

  testWidgets('the whole day panel carries the day totals', (tester) async {
    await pump(tester, input: input);
    final opened = opens.values.fold(0, (sum, times) => sum + times);
    expect(
      find.text(InputStrings.dayCounts(opened, input.total)),
      findsOneWidget,
    );
    expect(find.text(InputStrings.dayTimes(input.total)), findsOneWidget);
  });

  testWidgets('a chosen block shows the same figures, short', (tester) async {
    await pump(tester, input: input);
    final strip = tester.getRect(find.byType(DayStrip));
    final range = summary.hours.on(sampleDate);
    final time = DateTime(2026, 12, 23, 13, 40);
    final share =
        time.difference(range.start).inSeconds / range.duration.inSeconds;
    await tester.tapAt(
      Offset(strip.left + share * strip.width, strip.bottom - 25 - 48),
    );
    await tester.pumpAndSettle();

    final block = summary.blocks.firstWhere((block) => block.contains(time));
    final opened = appOpens(
      summary.records,
      startingIn: block,
    ).values.fold(0, (sum, times) => sum + times);
    expect(
      find.text(
        InputStrings.blockDetails(
          opened,
          input.within(block.start, block.end),
        ),
      ),
      findsOneWidget,
    );
  });

  group('a day from before the figures were recorded', () {
    final later = DateTime(2026, 12, 24, 10, 0);

    testWidgets('says that there is no data, never zero', (tester) async {
      await pump(tester, input: null, now: later);
      final opened = opens.values.fold(0, (sum, times) => sum + times);
      expect(
        find.text(InputStrings.dayCountsUnknown(opened)),
        findsOneWidget,
      );

      await tester.tap(find.text('Orca'));
      await tester.pumpAndSettle();
      expect(
        find.text(InputStrings.appDetailsUnknown(opens['Orca']!)),
        findsOneWidget,
      );
      expect(find.textContaining('0 phím'), findsNothing);
      expect(find.textContaining('0 lần bấm'), findsNothing);
    });
  });
}
