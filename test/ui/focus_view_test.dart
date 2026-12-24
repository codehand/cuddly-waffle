import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/services/awareness_service.dart';
import 'package:cuddly_waffle/services/focus_session_service.dart';
import 'package:cuddly_waffle/services/notification_service.dart';
import 'package:cuddly_waffle/services/storage_service.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/focus_controller.dart';
import 'package:cuddly_waffle/ui/focus_plan_dialog.dart';
import 'package:cuddly_waffle/ui/focus_upcoming.dart';
import 'package:cuddly_waffle/ui/focus_view.dart';
import 'package:cuddly_waffle/ui/ui_theme.dart';

import '../support/fake_notifications.dart';
import 'support/sample_days.dart';

class FakeClock {
  FakeClock(this.current);
  DateTime current;
  void advance(Duration d) => current = current.add(d);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final base = DateTime(2026, 12, 23, 15, 0);

  late FakeClock clock;
  late FocusSessionService service;
  late FocusUiController controller;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService.instance;
    await storage.removeData('focus_sessions');
    await storage.removeData('last_session_app_choice');
    await storage.removeData('last_focus_setup');
    await storage.removeData('app_classification_overrides');
    await storage.removeData('focus_streak_2026-12-23');
    await storage.saveAppUsage([]);
    clock = FakeClock(base);
    service = FocusSessionService.forTesting(
      now: () => clock.current,
      currentApp: () => 'Orca',
      awareness: AwarenessService.forTesting(
        now: () => clock.current,
        currentApp: () => null,
      ),
    );
    controller = FocusUiController.forTesting(
      service: service,
      now: () => clock.current,
      frontAppOf: () => 'Orca',
    );
  });

  final setup = FocusSetup(
    type: FocusType.pomodoro,
    chosenApps: const ['Google Chrome', 'Safari'],
    appOptions: const ['Orca', 'Google Chrome', 'Safari', 'Claude'],
  );

  Future<void> pumpView(
    WidgetTester tester, {
    FocusSetup? withSetup,
    VoidCallback? onBackToDay,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: uiTheme(),
        home: Scaffold(
          body: FocusView(
            controller: controller,
            onBackToDay: onBackToDay ?? () {},
            loadSetup: () async => withSetup ?? setup,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('one click to start', () {
    testWidgets('starts with the preselected kind and apps, and remembers '
        'the choice', (tester) async {
      await pumpView(tester);
      await tester.tap(find.text('Bắt đầu'));
      await tester.pumpAndSettle();

      final session = service.currentSession!;
      expect(session.isActive, isTrue);
      expect(session.type, FocusType.pomodoro);
      expect(session.targetDuration, const Duration(minutes: 25));
      expect(session.blockedApps, ['Google Chrome', 'Safari']);
      expect(session.allowedApps, isEmpty);

      // The running screen replaced the chooser.
      expect(find.text('Tạm dừng'), findsOneWidget);
      expect(find.textContaining('còn lại'), findsOneWidget);

      // The choice was saved for the next time.
      final saved =
          await StorageService.instance.getData('last_session_app_choice');
      expect(saved['apps'], ['Google Chrome', 'Safari']);

      await service.endCurrentSession(
          finalState: FocusSessionState.cancelled);
    });

    testWidgets('pause, resume and end from the running screen',
        (tester) async {
      await pumpView(tester);
      await tester.tap(find.text('Bắt đầu'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tạm dừng'));
      await tester.pumpAndSettle();
      expect(service.currentSession!.isPaused, isTrue);
      expect(find.text('Đang tạm dừng.'), findsOneWidget);

      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();
      expect(service.currentSession!.isActive, isTrue);

      // A few minutes of work pass, with the foreground app readable.
      clock.advance(const Duration(minutes: 3, seconds: 17));
      await service.runMetricsTick();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Kết thúc'));
      await tester.pumpAndSettle();
      expect(service.currentSession, isNull);
      // The result screen shows, with its score for a tracked session.
      expect(find.textContaining('Điểm:'), findsOneWidget);
    });

    testWidgets('the result leads back to the day', (tester) async {
      var wentBack = false;
      await pumpView(tester, onBackToDay: () => wentBack = true);
      await tester.tap(find.text('Bắt đầu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kết thúc'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Về màn hình Ngày'));
      await tester.pumpAndSettle();
      expect(wentBack, isTrue);
      expect(controller.lastEnded, isNull);
      // Back at focus later, the chooser is there again.
      expect(find.text('Bắt đầu'), findsOneWidget);
    });
  });

  group('due planned sessions', () {
    testWidgets('starting from the banner consumes the plan',
        (tester) async {
      final plan = await service.planFocusSession(
        type: FocusType.creative,
        targetDuration: const Duration(hours: 1),
        startAt: base.subtract(const Duration(minutes: 1)),
      );
      await pumpView(tester,
          withSetup: setup.copyWith(duePlans: [plan]));

      expect(find.textContaining('Đến giờ Sáng tạo'), findsOneWidget);
      await tester.tap(find.text('Bắt đầu Sáng tạo'));
      await tester.pumpAndSettle();

      final session = service.currentSession!;
      expect(session.type, FocusType.creative);
      expect(session.targetDuration, const Duration(hours: 1));
      expect(session.blockedApps, ['Google Chrome', 'Safari']);
      expect(await service.getPlannedSessions(), isEmpty);

      await service.endCurrentSession(
          finalState: FocusSessionState.cancelled);
    });

    testWidgets('skipping removes the plan quietly', (tester) async {
      final plan = await service.planFocusSession(
        type: FocusType.pomodoro,
        targetDuration: const Duration(minutes: 25),
        startAt: base.subtract(const Duration(minutes: 1)),
      );
      await pumpView(tester,
          withSetup: setup.copyWith(duePlans: [plan]));

      await tester.tap(find.text('Bỏ qua'));
      await tester.pumpAndSettle();
      expect(await service.getPlannedSessions(), isEmpty);
      expect(service.currentSession, isNull);
    });

    testWidgets('a plan coming due while the chooser is open appears',
        (tester) async {
      await pumpView(tester);
      expect(find.textContaining('Đến giờ'), findsNothing);

      final plan = await service.planFocusSession(
        type: FocusType.study,
        targetDuration: const Duration(minutes: 45),
        startAt: base.add(const Duration(minutes: 1)),
      );
      clock.advance(const Duration(minutes: 2));
      final notices = <AppNotice>[];
      offerPlannedSession(
        plan,
        controller: controller,
        notifications: NotificationService.forTesting(
          system: FakeSystem(),
        )..attach(
            showInWindow: (say) => notices.add(say()),
            openPlace: (_) {},
            windowInFront: () => true,
          ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Đến giờ Học'), findsOneWidget);
      expect(notices.single.title, 'Đến giờ Học');
      expect(notices.single.opens, 'focus');
    });
  });

  group('the setup is loaded from what is stored', () {
    test('without an earlier choice the distracting group is suggested',
        () async {
      final day = DateTime(2026, 12, 22);
      await StorageService.instance.saveAppUsage([
        usage('Orca', day.add(const Duration(hours: 9)),
            day.add(const Duration(hours: 12))),
        usage('Google Chrome', day.add(const Duration(hours: 13)),
            day.add(const Duration(hours: 14))),
        usage('Safari', day.add(const Duration(hours: 14)),
            day.add(const Duration(minutes: 14 * 60 + 30))),
      ]);

      final loaded =
          await FocusSetup.load(service: service, now: () => clock.current);
      expect(loaded.chosenApps, ['Google Chrome', 'Safari']);
      expect(loaded.appOptions.first, 'Orca',
          reason: 'the most used app comes first');
    });

    test('a saved choice carries over, with apps outside the top eight',
        () async {
      await StorageService.instance.saveData('last_session_app_choice', {
        'allowMode': false,
        'apps': ['Zalo'],
      });
      await StorageService.instance.saveData('last_focus_setup', {
        'type': 'deepWork',
        'minutes': 90,
      });

      final loaded =
          await FocusSetup.load(service: service, now: () => clock.current);
      expect(loaded.type, FocusType.deepWork);
      expect(loaded.freeMinutes, 90);
      expect(loaded.chosenApps, ['Zalo']);
      expect(loaded.appOptions, contains('Zalo'));
    });
  });

  group('one function to start with the last choice', () {
    test('starts a scored session from the remembered apps', () async {
      await StorageService.instance.saveData('last_session_app_choice', {
        'allowMode': false,
        'apps': ['Google Chrome', 'Safari'],
      });

      final session = await startFocusWithLastChoice(
        FocusType.pomodoro,
        service: service,
        now: () => clock.current,
      );

      expect(session.isActive, isTrue);
      expect(session.type, FocusType.pomodoro);
      expect(session.targetDuration, const Duration(minutes: 25));
      expect(session.blockedApps, ['Google Chrome', 'Safari']);
      expect(session.distractionsTracked, isTrue,
          reason: 'a session started this way gets a score');
      await service.endCurrentSession(
          finalState: FocusSessionState.cancelled);
    });

    test('with no earlier choice the suggested apps are used', () async {
      final day = DateTime(2026, 12, 22);
      await StorageService.instance.saveAppUsage([
        usage('Orca', day.add(const Duration(hours: 9)),
            day.add(const Duration(hours: 12))),
        usage('Google Chrome', day.add(const Duration(hours: 13)),
            day.add(const Duration(hours: 14))),
      ]);

      final session = await startFocusWithLastChoice(
        FocusType.creative,
        service: service,
        now: () => clock.current,
      );

      expect(session.type, FocusType.creative);
      expect(session.targetDuration, const Duration(hours: 1));
      expect(session.blockedApps, ['Google Chrome']);
      expect(session.distractionsTracked, isTrue);
      await service.endCurrentSession(
          finalState: FocusSessionState.cancelled);
    });
  });

  group('typing the time of a plan', () {
    test('reads the usual ways of writing a time', () {
      expect(PlanSessionDialog.parseTime('16:00'), 16 * 60);
      expect(PlanSessionDialog.parseTime(' 9:30 '), 9 * 60 + 30);
      expect(PlanSessionDialog.parseTime('2000'), 20 * 60);
      expect(PlanSessionDialog.parseTime('8'), 8 * 60);
      expect(PlanSessionDialog.parseTime('24:00'), isNull);
      expect(PlanSessionDialog.parseTime('9:75'), isNull);
      expect(PlanSessionDialog.parseTime('sớm'), isNull);
    });
  });

  group('the strip of a session', () {
    test('cuts holes for breaks and shows visits at their times', () {
      DateTime at(int minute, [int second = 0]) =>
          DateTime(2026, 12, 23, 15, minute, second);
      final session = FocusSession(
        id: 's',
        type: FocusType.work,
        state: FocusSessionState.active,
        startTime: at(0),
        targetDuration: const Duration(minutes: 30),
        blockedApps: const ['Google Chrome'],
        distractionsTracked: true,
        distractions: [
          FocusDistraction(
            appName: 'Google Chrome',
            start: at(4, 30),
            end: at(5, 40),
          ),
        ],
      );
      final blocks = sessionStripBlocks(
        session,
        until: at(12),
        breaks: [FocusBreak(start: at(8), end: at(10), machineSlept: true)],
      );

      expect(blocks, [
        DayBlock(at(0), at(4, 30), AppGroup.work),
        DayBlock(at(4, 30), at(5, 40), AppGroup.distracting),
        DayBlock(at(5, 40), at(8), AppGroup.work),
        DayBlock(at(10), at(12), AppGroup.work),
      ]);
    });
  });

  group('upcoming sessions in the Day view', () {
    Future<FocusSession> plan(DateTime startAt) => service.planFocusSession(
      type: FocusType.creative,
      targetDuration: const Duration(hours: 1),
      startAt: startAt,
    );

    Future<void> pumpUpcoming(
      WidgetTester tester,
      List<FocusSession> plans,
      VoidCallback onChanged,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: uiTheme(),
          home: Scaffold(
            body: UpcomingSessions(
              planned: PlannedSessions(plans),
              today: DateTime(2026, 12, 23),
              service: service,
              now: () => clock.current,
              onChanged: onChanged,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('deleting removes the plan', (tester) async {
      final planned = await plan(base.add(const Duration(hours: 1)));
      var changed = false;
      await pumpUpcoming(tester, [planned], () => changed = true);

      expect(find.textContaining('Sắp tới'), findsOneWidget);
      await tester.tap(find.text('Xoá'));
      await tester.pumpAndSettle();

      expect(changed, isTrue);
      expect(await service.getPlannedSessions(), isEmpty);
    });

    testWidgets('editing moves the plan', (tester) async {
      final planned = await plan(base.add(const Duration(hours: 1)));
      var changed = false;
      await pumpUpcoming(tester, [planned], () => changed = true);

      await tester.tap(find.text('Sửa'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('+ 15'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();

      expect(changed, isTrue);
      final moved = (await service.getPlannedSessions()).single;
      expect(moved.startTime, base.add(const Duration(hours: 1, minutes: 15)));
      expect(moved.id, planned.id);
    });

    testWidgets('typing a time moves the plan in one go', (tester) async {
      final planned = await plan(base.add(const Duration(hours: 1)));
      var changed = false;
      await pumpUpcoming(tester, [planned], () => changed = true);

      await tester.tap(find.text('Sửa'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '20:00');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();

      expect(changed, isTrue);
      final moved = (await service.getPlannedSessions()).single;
      expect(moved.startTime, DateTime(2026, 12, 23, 20, 0));
    });

    testWidgets('a past or senseless time cannot be saved', (tester) async {
      final planned = await plan(base.add(const Duration(hours: 1)));
      await pumpUpcoming(tester, [planned], () {});

      await tester.tap(find.text('Sửa'));
      await tester.pumpAndSettle();

      // Now is 15:00, so nine in the morning has passed.
      await tester.enterText(find.byType(TextField), '09:00');
      await tester.pumpAndSettle();
      expect(find.text('Giờ này đã qua.'), findsOneWidget);
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Lưu'))
            .onPressed,
        isNull,
      );

      await tester.enterText(find.byType(TextField), 'ba giờ');
      await tester.pumpAndSettle();
      expect(find.text('Giờ không hợp lệ.'), findsOneWidget);
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Lưu'))
            .onPressed,
        isNull,
      );
    });

    testWidgets('deleting from the dialog removes the plan', (tester) async {
      final planned = await plan(base.add(const Duration(hours: 2)));
      var changed = false;
      await pumpUpcoming(tester, [planned], () => changed = true);

      await tester.tap(find.text('Sửa'));
      await tester.pumpAndSettle();
      // Both the row and the dialog have a delete button; the dialog's one
      // comes later in the tree.
      await tester.tap(find.text('Xoá').last);
      await tester.pumpAndSettle();

      expect(changed, isTrue);
      expect(await service.getPlannedSessions(), isEmpty);
    });
  });

  group('what the Day view gets', () {
    test('PlannedSessions keeps today and tomorrow, in order', () {
      FocusSession planned(String id, DateTime startAt) => FocusSession(
        id: id,
        type: FocusType.pomodoro,
        state: FocusSessionState.planned,
        startTime: startAt,
        targetDuration: const Duration(minutes: 25),
      );

      final sessions = PlannedSessions.of([
        planned('tomorrow', DateTime(2026, 12, 24, 9, 0)),
        planned('later', base.add(const Duration(hours: 1))),
        planned('long_gone', base.subtract(const Duration(minutes: 40))),
        planned('day_after', DateTime(2026, 12, 25, 9, 0)),
        FocusSession(
          id: 'done',
          type: FocusType.work,
          state: FocusSessionState.completed,
          startTime: base.subtract(const Duration(hours: 2)),
        ),
      ], now: base);

      expect(
        [for (final plan in sessions.upcoming) plan.id],
        ['later', 'tomorrow'],
      );
      // Dashed outlines only on their own day.
      expect(sessions.onStrip(DateTime(2026, 12, 23)), hasLength(1));
      expect(sessions.onStrip(DateTime(2026, 12, 24)), hasLength(1));
      final outline = sessions.onStrip(DateTime(2026, 12, 23)).single;
      expect(outline.end.difference(outline.start),
          const Duration(minutes: 25));
    });
  });
}
