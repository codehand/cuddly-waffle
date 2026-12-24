import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/services/awareness_service.dart';
import 'package:cuddly_waffle/services/focus_session_service.dart';
import 'package:cuddly_waffle/services/storage_service.dart';
import 'package:cuddly_waffle/ui/day_controller.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/day_view.dart';
import 'package:cuddly_waffle/ui/focus_controller.dart';
import 'package:cuddly_waffle/ui/focus_header_button.dart';
import 'package:cuddly_waffle/ui/focus_plan_dialog.dart';
import 'package:cuddly_waffle/ui/focus_view.dart';
import 'package:cuddly_waffle/ui/places.dart';

import 'support/harness.dart';
import 'support/sample_days.dart';

/// Controllable clock injected into the services.
class FakeClock {
  FakeClock(this.current);
  DateTime current;
  void advance(Duration d) => current = current.add(d);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final base = DateTime(2026, 12, 23, 15, 0);

  late FakeClock clock;
  late String? frontApp;
  late FocusSessionService service;
  late FocusUiController controller;
  var jitterStep = 0;

  setUpAll(() async {
    await loadFonts();
    useTolerantGoldens();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.instance.removeData('focus_sessions');
    await StorageService.instance.removeData('focus_streak_2026-12-23');
    clock = FakeClock(base);
    frontApp = 'Orca';
    jitterStep = 0;
    service = FocusSessionService.forTesting(
      now: () => clock.current,
      currentApp: () => frontApp,
      awareness: AwarenessService.forTesting(
        now: () => clock.current,
        currentApp: () => null,
      ),
    );
    controller = FocusUiController.forTesting(
      service: service,
      now: () => clock.current,
      frontAppOf: () => frontApp,
    );
  });

  /// Uneven ~10-second ticks, like the real session timer.
  Future<void> ticks(String? app, int count) async {
    const jittersMs = [-412, 233, 611, -187, 352, -94, 518];
    for (var i = 0; i < count; i++) {
      frontApp = app;
      clock.advance(Duration(
          milliseconds: 10000 + jittersMs[jitterStep++ % jittersMs.length]));
      await service.runMetricsTick();
    }
  }

  final sampleSetup = FocusSetup(
    type: FocusType.pomodoro,
    freeMinutes: 40,
    chosenApps: const ['Google Chrome', 'Safari'],
    appOptions: const [
      'Orca',
      'Google Chrome',
      'Claude',
      'Signal',
      'Code',
      'Safari',
      'Terminal',
      'Slack',
    ],
  );

  Widget view({FocusSetup? setup}) => FocusView(
    controller: controller,
    onBackToDay: () {},
    loadSetup: () async => setup ?? sampleSetup,
  );

  group('choosing a session', () {
    for (final width in [1000, 700]) {
      goldenTest('chooser at $width', (tester) async {
        await pumpInWindow(
          tester,
          view(),
          size: Size(width.toDouble(), 700),
          place: AppPlace.focus,
        );
        await expectGolden('focus_chooser_$width');
      });
    }

    goldenTest('free length', (tester) async {
      await pumpInWindow(
        tester,
        view(setup: sampleSetup.copyWith(type: FocusType.general)),
        place: AppPlace.focus,
      );
      await expectGolden('focus_chooser_free_1000');
    });

    goldenTest('a planned session is due', (tester) async {
      final plan = await service.planFocusSession(
        type: FocusType.creative,
        targetDuration: const Duration(hours: 1),
        startAt: base.subtract(const Duration(minutes: 2)),
      );
      await pumpInWindow(
        tester,
        view(setup: sampleSetup.copyWith(duePlans: [plan])),
        place: AppPlace.focus,
      );
      await expectGolden('focus_chooser_due_1000');
    });
  });

  group('the running session', () {
    for (final width in [1000, 700]) {
      goldenTest('running at $width', (tester) async {
        // The moment of the design: a pomodoro, ten and a half minutes in,
        // with one visit to the browser behind it.
        await service.startFocusSession(
          type: FocusType.pomodoro,
          targetDuration: const Duration(minutes: 25),
          blockedApps: ['Google Chrome', 'Safari'],
        );
        await ticks('Orca', 31);
        await ticks('Google Chrome', 5);
        await ticks('Orca', 27);
        controller.clock.value = clock.current;

        await pumpInWindow(
          tester,
          view(),
          size: Size(width.toDouble(), 700),
          place: AppPlace.focus,
          isDark: true,
        );
        await expectGolden('focus_run_$width');
        await service.endCurrentSession(
          finalState: FocusSessionState.cancelled,
        );
      });
    }

    goldenTest('paused', (tester) async {
      await service.startFocusSession(
        type: FocusType.pomodoro,
        targetDuration: const Duration(minutes: 25),
        blockedApps: ['Google Chrome'],
      );
      await ticks('Orca', 49);
      await service.pauseCurrentSession();
      clock.advance(const Duration(minutes: 2, seconds: 13));
      controller.clock.value = clock.current;

      await pumpInWindow(tester, view(), place: AppPlace.focus, isDark: true);
      await expectGolden('focus_run_paused_1000');
      await service.endCurrentSession(
        finalState: FocusSessionState.cancelled,
      );
    });

    goldenTest('the machine slept during the session', (tester) async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 30),
        blockedApps: ['Google Chrome'],
      );
      await ticks('Orca', 18);
      clock.advance(const Duration(minutes: 18, seconds: 41));
      await service.runMetricsTick();
      await ticks('Orca', 12);
      controller.clock.value = clock.current;

      await pumpInWindow(tester, view(), place: AppPlace.focus, isDark: true);
      await expectGolden('focus_run_slept_1000');
      await service.endCurrentSession(
        finalState: FocusSessionState.cancelled,
      );
    });

    goldenTest('without chosen apps there is no tracking', (tester) async {
      await service.startFocusSession(
        type: FocusType.study,
        targetDuration: const Duration(minutes: 45),
      );
      await ticks('Orca', 24);
      controller.clock.value = clock.current;

      await pumpInWindow(
        tester,
        view(),
        size: const Size(700, 700),
        place: AppPlace.focus,
        isDark: true,
      );
      await expectGolden('focus_run_untracked_700');
      await service.endCurrentSession(
        finalState: FocusSessionState.cancelled,
      );
    });
  });

  group('after a session', () {
    for (final width in [1000, 700]) {
      goldenTest('completed at $width', (tester) async {
        await service.startFocusSession(
          type: FocusType.pomodoro,
          targetDuration: const Duration(minutes: 25),
          blockedApps: ['Google Chrome'],
        );
        await ticks('Orca', 60);
        await ticks('Google Chrome', 6);
        var guard = 0;
        while (service.hasActiveSession && guard++ < 400) {
          await ticks('Orca', 1);
        }

        await pumpInWindow(
          tester,
          view(),
          size: Size(width.toDouble(), 700),
          place: AppPlace.focus,
        );
        await expectGolden('focus_result_$width');
      });
    }

    goldenTest('ended by a sleeping machine', (tester) async {
      await service.startFocusSession(
        type: FocusType.pomodoro,
        targetDuration: const Duration(minutes: 25),
        blockedApps: ['Google Chrome'],
      );
      await ticks('Orca', 61);
      clock.advance(const Duration(hours: 8));
      await service.runMetricsTick();

      await pumpInWindow(tester, view(), place: AppPlace.focus);
      await expectGolden('focus_result_sleep_1000');
    });
  });

  goldenTest('the header button during a session', (tester) async {
    await service.startFocusSession(
      type: FocusType.pomodoro,
      targetDuration: const Duration(minutes: 25),
      blockedApps: ['Google Chrome'],
    );
    await ticks('Orca', 63);
    controller.clock.value = clock.current;

    await pumpInWindow(
      tester,
      Center(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FocusHeaderButton(onPressed: () {}, controller: controller),
          ],
        ),
      ),
      size: const Size(700, 200),
    );
    await expectGolden('focus_header_running');
    await service.endCurrentSession(finalState: FocusSessionState.cancelled);
  });

  group('planned sessions in the Day view', () {
    final now = DateTime(2026, 12, 23, 15, 20);
    final planned = PlannedSessions([
      FocusSession(
        id: 'planned_1',
        type: FocusType.creative,
        state: FocusSessionState.planned,
        startTime: DateTime(2026, 12, 23, 16, 0),
        targetDuration: const Duration(hours: 1),
      ),
      FocusSession(
        id: 'planned_2',
        type: FocusType.pomodoro,
        state: FocusSessionState.planned,
        startTime: DateTime(2026, 12, 24, 9, 30),
        targetDuration: const Duration(minutes: 25),
      ),
    ]);

    Future<void> pumpDay(
      WidgetTester tester, {
      required List<AppUsage> records,
      List<StripSession> focusSessions = const [],
      int? healthScore,
      Size size = const Size(1000, 700),
    }) => pumpInWindow(
      tester,
      DayView(
        data: DayData(
          summary: DaySummary.of(
            day: sampleDate,
            records: records,
            groupOf: defaultGroup,
            now: now,
          ),
          focusSessions: focusSessions,
          planned: planned,
          healthScore: healthScore,
        ),
        clock: ValueNotifier(now),
        onChangeGroup: (_, _) {},
        onSetLimit: () {},
      ),
      size: size,
    );

    goldenTest('dashed on the strip and under Sắp tới', (tester) async {
      await pumpDay(
        tester,
        records: normalDay(),
        focusSessions: [
          StripSession(
            DateTime(2026, 12, 23, 8, 35),
            DateTime(2026, 12, 23, 9, 0),
            type: FocusType.pomodoro,
            score: 100,
          ),
        ],
        healthScore: 78,
      );
      await expectGolden('focus_day_planned_1000');
    });

    goldenTest('before anything is recorded', (tester) async {
      await pumpDay(tester, records: [], size: const Size(700, 700));
      await expectGolden('focus_day_planned_empty_700');
    });

    goldenTest('the plan dialog', (tester) async {
      await pumpInWindow(
        tester,
        Center(
          child: PlanSessionDialog(
            now: base,
            initialType: FocusType.creative,
          ),
        ),
      );
      await expectGolden('focus_plan_dialog_1000');
    });
  });
}
