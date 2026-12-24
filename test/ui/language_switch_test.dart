import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/i18n/language.dart';
import 'package:cuddly_waffle/main.dart';
import 'package:cuddly_waffle/models/app_limit.dart';
import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/services/focus_session_service.dart';
import 'package:cuddly_waffle/services/menu_bar_service.dart';
import 'package:cuddly_waffle/services/storage_service.dart';
import 'package:cuddly_waffle/ui/day_strip.dart';
import 'package:cuddly_waffle/ui/shell_header.dart';
import 'package:cuddly_waffle/ui/ui_strings.dart';

import '../support/whole_app.dart';
import 'support/harness.dart';
import 'support/sample_days.dart';
import 'support/texts.dart';

/// Changing the language in the running app.
void main() {
  const minute = Duration(minutes: 1);
  final language = Language.instance;
  // The Mac stays Vietnamese throughout, and so do the names of its things.
  final names = [...untranslated, ...madeUpNames, 'Cài đặt hệ thống'];

  /// What the menu bar item was told, for the whole file: the service stays
  /// connected once it is.
  final sent = <Map<Object?, Object?>>[];

  setUpAll(loadFonts);
  setUp(() {
    sent.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MenuBarService.channel, (call) async {
          if (call.method == 'update') sent.add(call.arguments as Map);
          return null;
        });
  });
  tearDown(() => language.reset());

  void expectAllIn(WidgetTester tester, UiLanguage language) {
    final wrong = {
      for (final text in textsOnScreen(tester))
        text: ?strangeIn(language, text, names: names),
    };
    expect(wrong, isEmpty);
  }

  testWidgets('a click changes every view, also those behind the open one', (
    tester,
  ) async {
    final app = await WholeApp.start(
      tester,
      at: DateTime(2027, 2, 2, 15, 20),
      records: [
        usage('Orca', DateTime(2027, 2, 2, 9), DateTime(2027, 2, 2, 11, 5)),
      ],
    );
    // All of them are alive now.
    for (final place in ['Tuần', 'Tháng', 'Tập trung', 'App và quy tắc']) {
      await app.go(place);
    }
    await app.tap(find.text('English'));
    expect(language.current, UiLanguage.en);
    expect(await StorageService.instance.getData(Language.storageKey), 'en');
    // textsOnScreen also reads what lies behind the open view.
    expect(find.text('Last 7 days', skipOffstage: false), findsOneWidget);
    expect(find.text('February 2027', skipOffstage: false), findsOneWidget);
    expect(
      find.text('Start a focus session.', skipOffstage: false),
      findsOneWidget,
    );
    expectAllIn(tester, UiLanguage.en);
    await app.go('Day');
    expect(find.text('Tuesday, February 2'), findsOneWidget);
    expectAllIn(tester, UiLanguage.en);

    await app.go('Apps and rules');
    await app.tap(find.text('Tiếng Việt'));
    expect(find.text('Mỗi app một dòng, chỉnh hết tại đây.'), findsOneWidget);
    await app.close();
  });

  testWidgets('the setting shows a choice that changes no text', (
    tester,
  ) async {
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    tester.platformDispatcher.localesTestValue = [const Locale('vi', 'VN')];
    final app = await WholeApp.start(tester, at: DateTime(2027, 2, 2, 17, 20));
    await app.go('App và quy tắc');
    bool isChosen(String label) => tester
        .getSemantics(find.widgetWithText(TextButton, label))
        .getSemanticsData()
        .flagsCollection
        .isSelected
        .toBoolOrNull()!;
    expect((isChosen('Theo máy'), isChosen('Tiếng Việt')), (false, true));
    await app.tap(find.text('Theo máy'));
    expect((isChosen('Theo máy'), isChosen('Tiếng Việt')), (true, false));
    expect(find.text('Ngôn ngữ'), findsOneWidget);
    await app.close();
  });

  testWidgets('Tab stays inside an open dialog', (tester) async {
    final app = await WholeApp.start(tester, at: DateTime(2027, 2, 3, 12, 7));
    await app.go('App và quy tắc');
    await app.tap(find.text('Xoá toàn bộ dữ liệu'));
    final dialog = find.byType(Dialog);
    for (var i = 0; i < 6; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        find.descendant(
          of: dialog,
          matching: find.byElementPredicate(
            (element) => element == primaryFocus!.context,
          ),
        ),
        findsOneWidget,
        reason: 'after $i more',
      );
    }
    await app.tap(find.text('Huỷ'));
    await app.close();
  });

  testWidgets('with a dialog open, which keeps what was typed', (tester) async {
    final app = await WholeApp.start(tester, at: DateTime(2027, 2, 3, 14, 7));
    await app.go('Tập trung');
    await app.tap(find.text('Lên lịch…'));
    await tester.enterText(find.byType(EditableText), '17:20');
    await app.settle();

    await language.choose(UiLanguage.en);
    await app.settle();
    expect(find.text('Plan a focus session'), findsOneWidget);
    expect(find.text('17:20'), findsOneWidget);
    expectAllIn(tester, UiLanguage.en);

    await app.tap(find.text('Save'));
    expect(find.text('Planned.'), findsOneWidget);
    await app.go('Day');
    expect(
      find.textContaining('Coming up: Pomodoro at 17:20, 25\u00A0minutes'),
      findsOneWidget,
    );
    await app.close();
  });

  testWidgets('during a focus session, which goes on', (tester) async {
    final app = await WholeApp.start(tester, at: DateTime(2027, 2, 4, 9, 3));
    await app.go('Tập trung');
    await app.tap(find.text('Bắt đầu'));
    await app.pass(minute * 4);
    final session = FocusSessionService.instance.currentSession!;

    await language.choose(UiLanguage.en);
    await app.settle();
    expect(find.text('Pause'), findsOneWidget);
    expect(find.textContaining("Time left · You're in Orca"), findsOneWidget);
    expect(FocusSessionService.instance.currentSession!.id, session.id);
    expectAllIn(tester, UiLanguage.en);

    // The strip of the day names the session, which began in Vietnamese.
    await app.pass(minute * 22);
    await app.tap(find.text('Back to Day'));
    final strip = tester.widget<DayStrip>(find.byType(DayStrip));
    expect(
      UiStrings.session(strip.focusSessions.single),
      startsWith('Pomodoro session: 09:03 to 09:28'),
    );
    await app.close();
  });

  testWidgets('the header fits the smallest window in every language, also '
      'while a session counts down in it', (tester) async {
    final app = await WholeApp.start(
      tester,
      at: DateTime(2027, 2, 4, 15, 3),
      size: smallestWindow,
    );
    await app.go('Tuần');
    for (final running in [false, true]) {
      if (running) {
        await FocusSessionService.instance.startFocusSession(
          type: FocusType.deepWork,
          targetDuration: minute * 120,
        );
      }
      for (final next in UiLanguage.values) {
        await language.choose(next);
        await app.pass(const Duration(seconds: 2));
        final header = find.byType(ShellHeader);
        // A row that is too full fails the test by itself.
        expect(tester.getSize(header).width, smallestWindow.width);
        expect(
          find.descendant(of: header, matching: find.textContaining(' · 1:5')),
          running ? findsOneWidget : findsNothing,
        );
        if (next != UiLanguage.vi) expectAllIn(tester, next);
      }
    }
    await language.choose(UiLanguage.vi);
    await app.settle();
    await app.close();
  });

  testWidgets('with the window hidden: the menu bar item at once, and every '
      'notification from then on', (tester) async {
    await MenuBarService.instance.init();
    final app = await WholeApp.start(tester, at: DateTime(2027, 2, 5, 9, 31));
    app.leaveWindow();
    await app.pass(minute * 16, app: 'Google Chrome');
    expect(app.notifications, ['15 phút ở Google Chrome']);
    expect(sent.last['quit'], 'Thoát');

    sent.clear();
    await language.choose(UiLanguage.en);
    // No time has passed: nothing waited for the next look at the clock.
    expect(sent.single['quit'], 'Quit');
    expect(sent.single['open'], 'Open brainrot');
    expect(sent.single['primary'], 'Focus for 25 minutes');

    await app.pass(minute * 15);
    expect(app.notifications.last, '30\u00A0minutes in Google Chrome');
    app.returnToWindow();
    await app.settle();
    expectAllIn(tester, UiLanguage.en);
    await app.close();
  });

  testWidgets('with a notice in the corner', (tester) async {
    final app = await WholeApp.start(tester, at: DateTime(2027, 2, 8, 9, 31));
    await app.pass(
      const Duration(minutes: 15, seconds: 1),
      app: 'Google Chrome',
    );
    for (var i = 0; i < 40 && find.text('Đã hiểu').evaluate().isEmpty; i++) {
      await app.pass(const Duration(seconds: 1));
    }
    expect(find.text('15 phút ở Google Chrome'), findsOneWidget);
    await language.choose(UiLanguage.en);
    await app.settle();
    expect(find.text('15\u00A0minutes in Google Chrome'), findsOneWidget);
    expect(find.text('Got it'), findsOneWidget);
    expectAllIn(tester, UiLanguage.en);
    await app.pass(minute);
    await app.close();
  });

  testWidgets('follows the Mac at once when that was chosen', (tester) async {
    final app = await WholeApp.start(
      tester,
      at: DateTime(2027, 2, 9, 9, 31),
      stored: {Language.storageKey: 'mac'},
    );
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    tester.platformDispatcher.localesTestValue = [const Locale('vi', 'VN')];
    await app.settle();
    expect(find.text('Tuần'), findsOneWidget);
    tester.platformDispatcher.localesTestValue = [const Locale('en', 'US')];
    await app.settle();
    expect(find.text('Week'), findsOneWidget);
    await app.close();
  });

  group('nothing that is stored depends on the language', () {
    final stored = <UiLanguage, Map<String, String>>{};
    for (final chosen in UiLanguage.values) {
      testWidgets('a day in ${chosen.ownName}', (tester) async {
        final app = await WholeApp.start(
          tester,
          // From Tuesday to Friday: the services remember the day before.
          at: DateTime(2027, 2, 16 + chosen.index, 9, 31),
          stored: {
            Language.storageKey: chosen.name,
            'app_limits_data': [
              AppLimit(
                appName: 'Google Chrome',
                dailyLimit: minute * 10,
                isEnabled: true,
                createdAt: DateTime(2027),
              ).toJson(),
            ],
          },
        );
        app.leaveWindow();
        await app.pass(minute * 40, app: 'Google Chrome');
        await MenuBarService.instance.handleAction('start');
        await app.pass(minute * 12, app: 'Orca');
        await app.pass(minute * 3, app: 'Google Chrome');
        await app.pass(minute * 12, app: 'Orca');
        await FocusSessionService.instance.planFocusSession(
          type: FocusType.creative,
          targetDuration: minute * 45,
          startAt: app.now.add(minute * 90),
        );
        await app.refresh();
        final storage = StorageService.instance;
        // Without the numbers, which are times and dates.
        stored[chosen] = {
          for (final key in await storage.getKeys())
            if (key != Language.storageKey)
              key.replaceAll(RegExp(r'\d+'), '#'): jsonEncode(
                await storage.getData(key),
              ).replaceAll(RegExp(r'\d+(\.\d+)?'), '#'),
        };
        expect(stored[chosen], contains('focus_sessions'));
        expect(stored[chosen], contains('health_scores_data'));
        expect(stored[chosen], contains('prompt_history'));
        expect(stored[chosen], stored[UiLanguage.vi]);
        await app.close();
      });
    }
  });
}
