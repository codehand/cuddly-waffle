import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/day_strip.dart';
import 'package:cuddly_waffle/ui/ui_theme.dart';

DateTime at(int hour, [int minute = 0]) => DateTime(2026, 12, 23, hour, minute);

final range = HourRange.standard.on(at(0));
final work = DayBlock(at(8), at(10), AppGroup.work);
final short = DayBlock(at(10), at(10, 5), AppGroup.distracting);
final other = DayBlock(at(14), at(15), AppGroup.other);
final all = [work, short, other];

/// A strip that is 780 pixels wide, so that a minute is one pixel.
class Host extends StatefulWidget {
  const Host({super.key, this.size = StripSize.large, this.interactive = true});

  final StripSize size;
  final bool interactive;

  @override
  State<Host> createState() => HostState();
}

class HostState extends State<Host> {
  DayBlock? selected;
  int tapsBehind = 0;

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: uiTheme(),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 780,
          child: GestureDetector(
            onTap: () => tapsBehind++,
            child: DayStrip(
              size: widget.size,
              range: range,
              blocks: all,
              focusSessions: [
                StripSession(at(8), at(9), type: FocusType.pomodoro, score: 90),
              ],
              plannedSessions: [
                StripSession(at(16), at(17), type: FocusType.creative),
              ],
              selected: selected,
              onSelected: widget.interactive
                  ? (block) => setState(() => selected = block)
                  : null,
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  Offset point(WidgetTester tester, DateTime time, {double fromTop = 60}) {
    final strip = tester.getTopLeft(find.byType(DayStrip));
    return strip +
        Offset(time.difference(range.start).inMinutes.toDouble(), fromTop);
  }

  HostState host(WidgetTester tester) => tester.state(find.byType(Host));

  testWidgets('a click selects, and a second one clears', (tester) async {
    await tester.pumpWidget(const Host());
    await tester.tapAt(point(tester, at(9)));
    await tester.pump();
    expect(host(tester).selected, work);
    await tester.tapAt(point(tester, at(12)));
    await tester.pump();
    expect(host(tester).selected, work, reason: 'nothing there to select');
    await tester.tapAt(point(tester, at(9)));
    await tester.pump();
    expect(host(tester).selected, isNull);
  });

  testWidgets('a click just beside a narrow block selects it', (tester) async {
    await tester.pumpWidget(const Host());
    await tester.tapAt(point(tester, at(10, 7)));
    await tester.pump();
    expect(host(tester).selected, short);
  });

  testWidgets('arrow keys, Home, End and Escape', (tester) async {
    await tester.pumpWidget(const Host());
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    Future<DayBlock?> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pump();
      return host(tester).selected;
    }

    expect(await press(LogicalKeyboardKey.arrowRight), work);
    expect(await press(LogicalKeyboardKey.arrowRight), short);
    expect(await press(LogicalKeyboardKey.arrowRight), other);
    expect(await press(LogicalKeyboardKey.arrowRight), other);
    expect(await press(LogicalKeyboardKey.arrowLeft), short);
    expect(await press(LogicalKeyboardKey.home), work);
    expect(await press(LogicalKeyboardKey.end), other);
    expect(await press(LogicalKeyboardKey.escape), isNull);
    expect(await press(LogicalKeyboardKey.arrowLeft), other);
  });

  testWidgets('tooltips on blocks, sessions and plans', (tester) async {
    await tester.pumpWidget(const Host());
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);

    Future<void> hover(Offset place, String? text) async {
      await mouse.moveTo(place);
      await tester.pump();
      if (text == null) {
        expect(find.textContaining('đến'), findsNothing);
      } else {
        expect(find.text(text), findsOneWidget);
      }
    }

    await hover(point(tester, at(9)), 'Làm việc: 08:00 đến 10:00');
    await hover(point(tester, at(10, 2)), 'Xao nhãng: 10:00 đến 10:05');
    await hover(point(tester, at(12)), null);
    await hover(
      point(tester, at(8, 30), fromTop: 5),
      'Phiên Pomodoro: 08:00 đến 09:00, 90 điểm',
    );
    await hover(
      point(tester, at(16, 30)),
      'Sắp tới, Sáng tạo: 16:00 đến 17:00',
    );
    await hover(Offset.zero, null);
  });

  testWidgets('screen readers can read and select blocks', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(const Host());
    expect(find.bySemanticsLabel('Dải ngày, 3 đoạn'), findsOneWidget);
    expect(
      find.semantics.byLabel('Phiên Pomodoro: 08:00 đến 09:00, 90 điểm'),
      findsOne,
    );
    final block = find.semantics.byLabel('Khác: 14:00 đến 15:00');
    expect(block, findsOne);
    tester.semantics.tap(block);
    await tester.pump();
    expect(host(tester).selected, other);
    semantics.dispose();
  });

  testWidgets('without onSelected, clicks go to what is behind', (
    tester,
  ) async {
    for (final size in StripSize.values) {
      await tester.pumpWidget(
        Host(key: ValueKey(size), size: size, interactive: false),
      );
      await tester.tapAt(tester.getCenter(find.byType(DayStrip)));
      expect(host(tester).tapsBehind, 1, reason: size.name);
    }
  });
}
