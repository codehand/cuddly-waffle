import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/models/mindful_prompt.dart';
import 'package:cuddly_waffle/services/app_clock.dart';
import 'package:cuddly_waffle/services/awareness_service.dart';
import 'package:cuddly_waffle/services/daily_reset_service.dart';
import 'package:cuddly_waffle/services/macos_app_tracker.dart';
import 'package:cuddly_waffle/services/mindfulness_service.dart';
import 'package:cuddly_waffle/services/storage_service.dart';
import 'package:cuddly_waffle/services/ui_health_monitor_service.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/day_strip.dart';
import 'package:cuddly_waffle/ui/day_view.dart';
import 'package:cuddly_waffle/ui/focus_view.dart';
import 'package:cuddly_waffle/ui/headline.dart';
import 'package:cuddly_waffle/ui/history_strings.dart';
import 'package:cuddly_waffle/ui/month_view.dart';
import 'package:cuddly_waffle/ui/places.dart';
import 'package:cuddly_waffle/ui/rules_view.dart';
import 'package:cuddly_waffle/ui/shell.dart';
import 'package:cuddly_waffle/ui/shell_header.dart';
import 'package:cuddly_waffle/ui/ui_strings.dart';
import 'package:cuddly_waffle/ui/ui_theme.dart';
import 'package:cuddly_waffle/ui/week_view.dart';

import 'support/harness.dart';
import 'support/sample_days.dart';

void main() {
  final mindfulness = MindfulnessService.instance;
  final awareness = AwarenessService.instance;
  final storage = StorageService.instance;

  // What the app takes for the time: from noon of one day on, never the real
  // time. The use stored below is in the first hour of the day, and in that
  // hour of a real day it would still lie ahead: the strip ends its last
  // block at the current time.
  final noon = DateTime(2026, 12, 24, 12);
  var nextStart = noon;

  setUpAll(loadFonts);

  setUp(() async {
    // The day counts as already reset: the reset goes through the write queue
    // of the storage, which does not finish in the fake time of these tests.
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_reset_date', noon.toIso8601String());
    DailyResetService.resetInstanceForTesting();
    await storage.saveHealthScores([]);
    await storage.removeData('app_classification_overrides');
    final midnight = startOfDay(noon);
    await storage.saveAppUsage([
      usage(
        'Google Chrome',
        midnight,
        midnight.add(const Duration(minutes: 9)),
      ),
      usage(
        'Orca',
        midnight.add(const Duration(minutes: 9)),
        midnight.add(const Duration(minutes: 50)),
      ),
    ]);
    // With the screen locked, the tracker does not look for the app in front,
    // so no test ever asks macOS for it.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          MacOSAppTracker.systemActivityChannel,
          (_) async => {'screenLocked': true},
        );
  });

  Future<void> pumpShell(WidgetTester tester) async {
    // The time passes with the time of the test, so that a new minute comes.
    // Each test starts later than the one before, because the services are
    // the same for all of them and remember when they did something.
    final start = nextStart;
    nextStart = start.add(const Duration(minutes: 10));
    final began = tester.binding.clock.now();
    AppClock.use(() => start.add(tester.binding.clock.now().difference(began)));
    addTearDown(() => AppClock.use(null));
    tester.view
      ..physicalSize = const Size(1000, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: uiTheme(), home: const AppShell()),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Closes the shell; the test fails afterwards if a timer is left.
  Future<void> close(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  Future<void> goTo(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(of: find.byType(ShellHeader), matching: find.text(label)),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('starts every service and stops them again', (tester) async {
    await pumpShell(tester);
    expect(MacOSAppTracker.instance.isTracking, isTrue);
    expect(mindfulness.isMonitoring, isTrue);
    expect(awareness.isMonitoring, isTrue);
    expect(DailyResetService.instance.isWatching, isTrue);
    expect(UIHealthMonitorService.instance.isMonitoring, isTrue);

    await close(tester);
    expect(MacOSAppTracker.instance.isTracking, isFalse);
    expect(mindfulness.isMonitoring, isFalse);
    expect(mindfulness.onPromptTriggered, isNull);
    expect(awareness.isMonitoring, isFalse);
    expect(DailyResetService.instance.isWatching, isFalse);
    expect(UIHealthMonitorService.instance.isMonitoring, isFalse);
    expect(awareness.onFocusStreakUpdated, isNull);
  });

  testWidgets('every place opens', (tester) async {
    await pumpShell(tester);
    expect(find.byType(DayView), findsOneWidget);
    await goTo(tester, 'Tuần');
    expect(find.byType(WeekView), findsOneWidget);
    expect(find.byType(DayView), findsNothing);
    await goTo(tester, 'Tháng');
    expect(find.byType(MonthView), findsOneWidget);
    await goTo(tester, 'Tập trung');
    expect(find.byType(FocusView), findsOneWidget);
    await goTo(tester, 'App và quy tắc');
    expect(find.byType(RulesView), findsOneWidget);
    expect(find.text('Google Chrome'), findsOneWidget);
    await goTo(tester, 'Ngày');
    expect(find.byType(DayView), findsOneWidget);
    // The focus screen stays alive: it listens to the running session.
    expect(find.byType(FocusView, skipOffstage: false), findsOneWidget);
    await close(tester);
  });

  testWidgets('the header shows which place is open', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpShell(tester);
    for (final place in ['Ngày', 'Tuần', 'Tháng', 'App và quy tắc', 'Tập trung']) {
      await goTo(tester, place);
      for (final other in [
        'Ngày',
        'Tuần',
        'Tháng',
        'App và quy tắc',
        'Tập trung',
      ]) {
        expect(
          tester.getSemantics(
            find.descendant(
              of: find.byType(ShellHeader),
              matching: find.text(other),
            ),
          ),
          containsSemantics(isSelected: other == place),
          reason: '$other while $place is open',
        );
      }
    }
    semantics.dispose();
    await close(tester);
  });

  testWidgets('reminders appear whichever view is open', (tester) async {
    await pumpShell(tester);
    for (final place in [
      'Ngày',
      'Tuần',
      'Tháng',
      'App và quy tắc',
      'Tập trung',
    ]) {
      await goTo(tester, place);

      final prompt = MindfulPromptTemplates.mindfulPrompts().first;
      mindfulness.onPromptTriggered!(
        prompt,
        'Google Chrome',
        const Duration(minutes: 15, seconds: 12),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        find.text('15 phút ở Google Chrome'),
        findsOneWidget,
        reason: place,
      );
      expect(find.text(UiStrings.reminder(prompt).message), findsOneWidget);
      await tester.tap(find.text('Đã hiểu'));
      await tester.pump();
      expect(find.text('15 phút ở Google Chrome'), findsNothing);
    }
    await close(tester);
  });

  testWidgets('cues, streaks and achievements', (tester) async {
    await pumpShell(tester);
    mindfulness.onVisualCueTriggered!('Safari', const Duration(minutes: 20));
    await tester.pump();
    expect(find.text('20 phút ở Safari'), findsOneWidget);

    // From one ended session, so they are one notice.
    awareness.onFocusStreakUpdated!(
      FocusStreak(
        date: noon,
        currentStreak: 5,
        longestStreak: 5,
        totalFocusTime: const Duration(minutes: 125),
        sessionsCompleted: 5,
        averageProductivity: 0.9,
      ),
    );
    awareness.onAchievementUnlocked!('Focus Starter: 5 focus sessions!');
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.text(
        '5 phiên tập trung liên tiếp hôm nay. '
        'Khởi đầu tốt: 5 phiên tập trung.',
      ),
      findsOneWidget,
    );
    expect(find.text('Đã hiểu'), findsOneWidget);

    // They all leave by themselves.
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Đã hiểu'), findsNothing);
    expect(find.text('20 phút ở Safari'), findsNothing);
    await close(tester);
  });

  testWidgets('a new minute touches only the strip', (tester) async {
    await pumpShell(tester);
    Widget headline() => tester.widget(find.byType(Headline));
    Widget strip() => tester.widget(find.byType(DayStrip));
    final headlineBefore = headline();
    final stripBefore = strip();
    await tester.pump(const Duration(minutes: 1));
    await tester.pump(const Duration(milliseconds: 100));
    expect(strip(), isNot(same(stripBefore)));
    expect(headline(), same(headlineBefore));
    await close(tester);
  });

  testWidgets('a chosen block stays open while an app changes its group', (
    tester,
  ) async {
    await pumpShell(tester);
    final strip = tester.widget<DayStrip>(find.byType(DayStrip));
    expect(strip.blocks.map((block) => block.group), [
      AppGroup.distracting,
      AppGroup.work,
    ]);
    strip.onSelected!(strip.blocks.first);
    await tester.pump();
    expect(find.textContaining('00:00 đến 00:10'), findsOneWidget);

    await tester.tap(find.text('Đổi nhóm').first);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Làm việc').last);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    // Both blocks are work now, so they are one.
    expect(find.textContaining('00:00 đến 00:50'), findsOneWidget);
    await close(tester);
  });

  testWidgets('sessions turn the header dark until one leaves', (tester) async {
    await pumpShell(tester);
    final shell = AppShell.of(tester.element(find.byType(DayView)));
    shell.go(AppPlace.focus);
    shell.sessionMode.value = true;
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Ngày'), findsNothing);
    shell.go(AppPlace.day);
    await tester.pump(const Duration(milliseconds: 100));
    expect(shell.sessionMode.value, isFalse);
    expect(find.text('Ngày'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a day opens from the week and from the month', (tester) async {
    final today = startOfDay(noon);
    DateTime ago(int days) =>
        DateTime(today.year, today.month, today.day - days);
    await storage.saveAppUsage([
      for (final day in [ago(3), ago(1)])
        usage(
          'Orca',
          day.add(const Duration(hours: 9)),
          day.add(const Duration(hours: 10)),
        ),
      usage('Orca', today, today.add(const Duration(minutes: 9))),
    ]);
    await pumpShell(tester);
    DayView shown() => tester.widget(find.byType(DayView));

    // By pointer from the week.
    await goTo(tester, 'Tuần');
    await tester.tap(find.text(HistoryStrings.weekRow(ago(3), today)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(shown().data!.summary.day, ago(3));
    expect(find.textContaining('Hôm đó bạn dành'), findsOneWidget);
    // No current time on a past day.
    expect(tester.widget<DayStrip>(find.byType(DayStrip)).now, isNull);

    // Days without data are skipped, and today is the last one.
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pump();
    expect(shown().data!.summary.day, ago(1));
    expect(find.textContaining('Hôm qua bạn dành'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pump();
    expect(shown().data!.summary.day, today);
    expect(shown().steps!.onNext, isNull);
    expect(find.text('Hôm nay'), findsNothing);

    // By keyboard from the week, and back through the button.
    await goTo(tester, 'Tuần');
    final row = find.text(HistoryStrings.weekRow(ago(1), today));
    Focus.of(tester.element(row)).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 100));
    expect(shown().data!.summary.day, ago(1));
    await tester.tap(find.text('Hôm nay'));
    await tester.pump();
    expect(shown().data!.summary.day, today);

    // From the month; the header leads back to today.
    await goTo(tester, 'Tháng');
    if (ago(1).month == today.month) {
      await tester.tap(find.text('${ago(1).day}').first);
      await tester.pump(const Duration(milliseconds: 100));
      expect(shown().data!.summary.day, ago(1));
      await goTo(tester, 'Ngày');
      expect(shown().data!.summary.day, today);
    }
    await close(tester);
  });
}
