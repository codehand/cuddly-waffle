import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/ui/history_model.dart';
import 'package:cuddly_waffle/ui/month_view.dart';
import 'package:cuddly_waffle/ui/places.dart';
import 'package:cuddly_waffle/ui/week_view.dart';

import 'support/harness.dart';
import 'support/sample_days.dart';
import 'support/sample_history.dart';

void main() {
  setUpAll(loadFonts);

  late DateTime? opened;
  setUp(() => opened = null);

  final past = history(
    records: [
      usage('Orca', DateTime(2026, 12, 15, 9), DateTime(2026, 12, 15, 11)),
      usage('Orca', DateTime(2026, 12, 16, 9), DateTime(2026, 12, 16, 11, 30)),
      usage('Orca', DateTime(2026, 12, 22, 9), DateTime(2026, 12, 22, 10)),
    ],
    scores: [
      storedScore(DateTime(2026, 12, 22, 20), score: 71),
      storedScore(DateTime(2026, 10, 5, 20), score: 44),
    ],
  );

  Future<void> pumpWeek(WidgetTester tester, History history) => pumpInWindow(
    tester,
    WeekView(history: history, onOpenDay: (day) => opened = day),
    place: AppPlace.week,
  );
  Future<void> pumpMonth(WidgetTester tester, History history) => pumpInWindow(
    tester,
    MonthView(history: history, onOpenDay: (day) => opened = day),
    place: AppPlace.month,
  );

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  testWidgets('the week reads out what each row shows', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpWeek(tester, past);
    expect(
      tester.getSemantics(
        find.bySemanticsLabel(
          'Thứ Ba, 22 tháng 12, Làm việc 1 giờ, Dùng máy 1 giờ, '
          'Điểm sức khoẻ 71',
        ),
      ),
      containsSemantics(isButton: true, hasTapAction: true, isFocusable: true),
    );
    expect(
      tester.getSemantics(
        find.bySemanticsLabel('Thứ Hai, 21 tháng 12, Không có dữ liệu'),
      ),
      containsSemantics(isButton: false, hasTapAction: false),
    );
    // Blocks inside a row are part of it, not further stops.
    expect(find.bySemanticsLabel(RegExp('09:00 đến')), findsNothing);
    semantics.dispose();
  });

  testWidgets('days without data do not open, today always does', (
    tester,
  ) async {
    await pumpWeek(tester, history());
    await tester.tap(find.text('T2 21'));
    expect(opened, isNull);
    await tester.tap(find.text('Hôm nay'));
    expect(opened, DateTime(2026, 12, 23));

    opened = null;
    await pumpMonth(tester, history());
    await tester.tap(find.text('21'));
    await tester.tap(find.text('28'));
    expect(opened, isNull);
    await tester.tap(find.text('23'));
    expect(opened, DateTime(2026, 12, 23));
  });

  testWidgets('arrow keys move through the month, Enter opens', (tester) async {
    await pumpMonth(tester, past);
    Focus.of(tester.element(find.text('15'))).requestFocus();
    await tester.pump();
    await press(tester, LogicalKeyboardKey.arrowRight);
    await press(tester, LogicalKeyboardKey.enter);
    expect(opened, DateTime(2026, 12, 16));
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.space);
    expect(opened, DateTime(2026, 12, 23));
  });

  testWidgets('months go back to the first data and no further', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpMonth(tester, past);
    final previous = find.bySemanticsLabel('Tháng trước');
    final next = find.bySemanticsLabel('Tháng sau');
    expect(tester.getSemantics(next), containsSemantics(isEnabled: false));

    await tester.tap(previous);
    await tester.pumpAndSettle();
    expect(find.text('Tháng 11, 2026'), findsOneWidget);
    expect(find.text('Tháng này không có dữ liệu.'), findsOneWidget);
    await tester.tap(previous);
    await tester.pumpAndSettle();
    expect(find.text('Tháng 10, 2026'), findsOneWidget);
    expect(find.text('Điểm 44'), findsOneWidget);
    expect(tester.getSemantics(previous), containsSemantics(isEnabled: false));

    await tester.tap(find.text('Tháng này'));
    await tester.pumpAndSettle();
    expect(find.text('Tháng 12, 2026'), findsOneWidget);
    expect(find.text('Tháng này'), findsNothing);
    semantics.dispose();
  });
}
