import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuddly_waffle/models/app_limit.dart';
import 'package:cuddly_waffle/models/mindful_rule.dart';
import 'package:cuddly_waffle/services/app_classification_service.dart';
import 'package:cuddly_waffle/services/input_activity_service.dart';
import 'package:cuddly_waffle/services/macos_app_tracker.dart';
import 'package:cuddly_waffle/services/mindfulness_service.dart';
import 'package:cuddly_waffle/services/notification_service.dart';
import 'package:cuddly_waffle/services/storage_service.dart';
import 'package:cuddly_waffle/services/system_settings.dart';
import 'package:cuddly_waffle/ui/controls.dart';
import 'package:cuddly_waffle/ui/rules_controller.dart';
import 'package:cuddly_waffle/ui/rules_view.dart';
import 'package:cuddly_waffle/ui/ui_theme.dart';

import 'support/harness.dart';
import 'support/sample_days.dart';
import '../support/fake_notifications.dart';
import '../support/storage.dart';

void main() {
  final now = DateTime(2026, 12, 23, 15, 20);
  final storage = StorageService.instance;

  setUpAll(loadFonts);

  MacOSAppTracker tracker() => MacOSAppTracker.forTesting(
    runProcess: (_, _) async =>
        ProcessResult(0, 1, '', 'execution error: Connection is invalid.'),
    now: () => now,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await clearStorage();
    await storage.removeData('app_classification_overrides');
    await storage.removeData('mindful_rules');
    await storage.removeData('reminder_overrides');
    await storage.removeData(MacOSAppTracker.idleThresholdKey);
    // A new one for each test: deleting waits in its queue, and what the test
    // before left there never ends.
    InputActivityService.useForTesting(null);

    await storage.saveAppUsage([
      usage(
        'Orca',
        DateTime(2026, 12, 23, 9, 2, 11),
        DateTime(2026, 12, 23, 11, 13, 47),
      ),
      usage(
        'Google Chrome',
        DateTime(2026, 12, 23, 11, 13, 47),
        DateTime(2026, 12, 23, 11, 31, 2),
      ),
      usage(
        'Safari',
        DateTime(2026, 12, 23, 12, 0, 40),
        DateTime(2026, 12, 23, 12, 21, 5),
      ),
    ]);
  });

  late int savedCount;

  Future<RulesController> pumpRules(WidgetTester tester) async {
    savedCount = 0;
    final controller = RulesController(now: () => now, tracker: tracker());
    await controller.load();
    tester.view
      ..physicalSize = const Size(1000, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: uiTheme(),
        home: Scaffold(
          body: RulesView(
            controller: controller,
            onSaved: () => savedCount++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  testWidgets('changing the group saves at once and tells the host', (
    tester,
  ) async {
    await pumpRules(tester);

    await tester.tap(find.bySemanticsLabel(RegExp('^Nhóm của Google Chrome')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Khác').last);
    await tester.pumpAndSettle();

    final overrides = await AppClassificationService.instance.getOverrides();
    expect(overrides['Google Chrome'], AppClassification.neutral);
    expect(savedCount, 1);
    expect(
      find.bySemanticsLabel(RegExp('^Nhóm của Google Chrome: Khác')),
      findsOneWidget,
    );
  });

  testWidgets('choosing a limit stores it and the cell shows it', (
    tester,
  ) async {
    await pumpRules(tester);

    await tester.tap(find.bySemanticsLabel(RegExp('^Giới hạn mỗi ngày của Orca')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('30 phút').last);
    await tester.pumpAndSettle();

    final limits = await storage.getAppLimits();
    expect(limits.single.appName, 'Orca');
    expect(limits.single.dailyLimit, const Duration(minutes: 30));
    expect(
      find.bySemanticsLabel(RegExp('^Giới hạn mỗi ngày của Orca: 30 phút')),
      findsOneWidget,
    );
  });

  testWidgets('turning a reminder off leaves the other apps alone', (
    tester,
  ) async {
    await pumpRules(tester);

    // Both browsers start with the reminder of the Work Focus rule.
    expect(
      find.bySemanticsLabel(
        RegExp('^Nhắc nhở cho Safari: 15 phút · giờ làm'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.bySemanticsLabel(RegExp('^Nhắc nhở cho Google Chrome')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Không').last);
    await tester.pumpAndSettle();

    expect(
      find.bySemanticsLabel(RegExp('^Nhắc nhở cho Google Chrome: Không')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        RegExp('^Nhắc nhở cho Safari: 15 phút · giờ làm'),
      ),
      findsOneWidget,
    );
    final overrides = await MindfulnessService.instance.getReminderOverrides();
    expect(overrides.keys, ['Google Chrome']);
  });

  testWidgets('the working-hours bond can be taken off', (tester) async {
    await pumpRules(tester);

    await tester.tap(find.bySemanticsLabel(RegExp('^Nhắc nhở cho Safari')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chỉ trong giờ làm việc'));
    await tester.pumpAndSettle();

    expect(
      find.bySemanticsLabel(RegExp('^Nhắc nhở cho Safari: 15 phút\$')),
      findsOneWidget,
    );
    final overrides = await MindfulnessService.instance.getReminderOverrides();
    expect(
      overrides['Safari'],
      const ReminderOverride(after: Duration(minutes: 15)),
    );
  });

  testWidgets('the search appears with many apps and filters them', (
    tester,
  ) async {
    await storage.saveAppUsage([
      for (var i = 1; i <= 12; i++)
        usage(
          'App $i',
          DateTime(2026, 12, 23, 8).add(Duration(minutes: 13 * i)),
          DateTime(2026, 12, 23, 8).add(Duration(minutes: 13 * i + 7)),
        ),
    ]);
    await pumpRules(tester);

    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'app 1');
    await tester.pumpAndSettle();
    expect(find.text('App 1'), findsOneWidget);
    expect(find.text('App 12'), findsOneWidget);
    expect(find.text('App 2'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('Không có app nào khớp.'), findsOneWidget);
  });

  testWidgets('few apps need no search field', (tester) async {
    await pumpRules(tester);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets(
      'a long table shows ten apps, keeps rule rows visible and opens fully',
      (tester) async {
    await storage.saveAppUsage([
      // 26 apps with falling use, so the order is App 1 to App 26.
      for (var i = 1; i <= 26; i++)
        usage(
          'App $i',
          DateTime(2026, 12, 23, 8).add(Duration(minutes: 29 * i)),
          DateTime(2026, 12, 23, 8)
              .add(Duration(minutes: 29 * i + 27 - i, seconds: 60 - 2 * i)),
        ),
    ]);
    await storage.saveAppLimits([
      AppLimit(
        appName: 'App 20',
        dailyLimit: const Duration(hours: 1),
        isEnabled: true,
        createdAt: DateTime(2026, 11, 2, 19, 4),
      ),
    ]);
    await MindfulnessService.instance.setReminderOverride(
      'App 24',
      const ReminderOverride(after: Duration(minutes: 15)),
    );
    await pumpRules(tester);

    // The first ten, plus every app with a limit or a reminder; the
    // settings below stay in reach.
    expect(find.text('App 1'), findsOneWidget);
    expect(find.text('App 10'), findsOneWidget);
    expect(find.text('App 11'), findsNothing);
    expect(find.text('App 20'), findsOneWidget);
    expect(find.text('App 24'), findsOneWidget);
    expect(find.text('Theo dõi'), findsOneWidget);

    await tester.tap(find.text('Xem thêm 14 app'));
    await tester.pumpAndSettle();
    expect(find.text('App 11'), findsOneWidget);
    await tester.ensureVisible(find.text('Thu gọn'));
    await tester.tap(find.text('Thu gọn'));
    await tester.pumpAndSettle();
    expect(find.text('App 11'), findsNothing);

    // Searching looks through all of them, shown or not.
    await tester.enterText(find.byType(TextField), 'app 11');
    await tester.pumpAndSettle();
    expect(find.text('App 11'), findsOneWidget);
  });

  testWidgets('deleting asks first and says what goes', (tester) async {
    final controller = await pumpRules(tester);

    await tester.ensureVisible(find.text('Xoá toàn bộ dữ liệu'));
    await tester.tap(find.text('Xoá toàn bộ dữ liệu'));
    await tester.pumpAndSettle();
    expect(find.text('Xoá toàn bộ dữ liệu?'), findsOneWidget);
    // What cannot be undone is the deleting, not the keeping below it.
    expect(
        find.textContaining(
            RegExp(r'điểm sức khoẻ từng ngày.*Không hoàn tác được\.$')),
        findsOneWidget);
    expect(find.textContaining(RegExp(r'^Giữ lại.*cài đặt\.$')),
        findsOneWidget);

    await tester.tap(find.text('Huỷ'));
    await tester.pumpAndSettle();
    expect((await storage.getAppUsage()).length, 3);

    await tester.ensureVisible(find.text('Xoá toàn bộ dữ liệu'));
    await tester.tap(find.text('Xoá toàn bộ dữ liệu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xoá'));
    await tester.pumpAndSettle();
    expect(await storage.getAppUsage(), isEmpty);
    expect(controller.rows, isEmpty);
    expect(find.text('Chưa ghi lại app nào. Bảng sẽ đầy dần khi bạn dùng máy.'),
        findsOneWidget);
  });

  testWidgets('Enter and Escape close the question and delete nothing', (
    tester,
  ) async {
    await pumpRules(tester);
    final question = find.text('Xoá toàn bộ dữ liệu?');
    Future<void> ask() async {
      await tester.ensureVisible(find.text('Xoá toàn bộ dữ liệu'));
      await tester.tap(find.text('Xoá toàn bộ dữ liệu'));
      await tester.pumpAndSettle();
      expect(question, findsOneWidget);
    }

    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.escape]) {
      await ask();
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(question, findsNothing, reason: key.debugName);
      expect(await storage.getAppUsage(), hasLength(3), reason: key.debugName);
      expect(savedCount, 0, reason: key.debugName);
    }

    // The dark button is the safe one, on the left; deleting takes a click.
    await ask();
    final buttons = tester.widgetList<UiButton>(
      find.descendant(of: find.byType(Dialog), matching: find.byType(UiButton)),
    );
    expect(
      [for (final button in buttons) (button.label, button.autofocus)],
      [('Huỷ', true), ('Xoá', false)],
    );
    await tester.tap(find.text('Xoá'));
    await tester.pumpAndSettle();
    expect(question, findsNothing);
    expect(await storage.getAppUsage(), isEmpty);
  });

  testWidgets('notifications show their state and the way to change it', (
    tester,
  ) async {
    final opened = <String>[];
    final real = SystemSettings.opener;
    SystemSettings.opener = (url) async => opened.add(url);
    final system = FakeSystem();
    final service = NotificationService.forTesting(system: system);
    NotificationService.useForTesting(service);
    addTearDown(() {
      SystemSettings.opener = real;
      NotificationService.useForTesting(null);
    });

    // Nobody was asked yet, and looking does not ask.
    await pumpRules(tester);
    expect(find.text('Chưa bật'), findsOneWidget);
    expect(system.prompts, 0);

    // The user refuses: from now on only System Settings helps.
    await tester.ensureVisible(find.text('Bật thông báo'));
    await tester.tap(find.text('Bật thông báo'));
    await tester.pumpAndSettle();
    expect(system.prompts, 1);
    expect(find.text('Đang tắt'), findsOneWidget);
    await tester.tap(find.text('Mở Cài đặt hệ thống'));
    await tester.pumpAndSettle();
    expect(opened.single, startsWith('x-apple.systempreferences:'));
    expect(opened.single, contains('Notifications'));

    // Allowed there, and back in the app.
    system.enabled = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Đang tắt'), findsNothing);
    expect(service.permission.value, NotificationPermission.granted);
    expect(system.prompts, 1);
  });

  testWidgets('tracking state follows the tracker, not a stale build', (
    tester,
  ) async {
    final controller = await pumpRules(tester);

    bool? shown() => tester
        .widget<SegmentedControl<bool>>(find.byType(SegmentedControl<bool>))
        .selected;

    // The control shows the real state the moment it changes, without any
    // user action (#30).
    expect(shown(), isFalse);
    await controller.tracker.startTracking();
    await tester.pumpAndSettle();
    expect(shown(), isTrue);

    controller.tracker.stopTracking();
    await tester.pumpAndSettle();
    expect(shown(), isFalse);
  });

  testWidgets('the away threshold is changed and kept', (tester) async {
    final controller = await pumpRules(tester);
    await tester.tap(find.text('10 phút'));
    await tester.pumpAndSettle();
    expect(controller.idleThreshold, const Duration(minutes: 10));
    final stored = await storage.getData(MacOSAppTracker.idleThresholdKey);
    expect(stored, 10);
  });

  testWidgets('the table can be worked with the keyboard', (tester) async {
    await pumpRules(tester);

    // Tab reaches a select of the table; Enter opens its menu.
    var reached = false;
    for (var i = 0; i < 40 && !reached; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final context = tester.binding.focusManager.primaryFocus?.context;
      reached =
          context != null &&
          context.findAncestorWidgetOfExactType<MenuAnchor>() != null;
    }
    expect(reached, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsWidgets);
  });
}
