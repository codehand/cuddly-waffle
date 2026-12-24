import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/services/awareness_service.dart';
import 'package:cuddly_waffle/services/focus_session_service.dart';
import 'package:cuddly_waffle/services/storage_service.dart';

/// Controllable clock injected into the services.
class FakeClock {
  FakeClock(this.current);
  DateTime current;
  void advance(Duration d) => current = current.add(d);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final base = DateTime(2026, 12, 23, 9, 3, 12);

  late FakeClock clock;
  late String? foregroundApp;
  late FocusSessionService service;
  var jitterStep = 0;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    // StorageService caches its SharedPreferences object, so the mock reset
    // above is not enough: clear the used keys through the same path the
    // code under test uses.
    await StorageService.instance.removeData('focus_sessions');
    await StorageService.instance
        .removeData('focus_streak_${base.year}-${base.month}-${base.day}');
    clock = FakeClock(base);
    foregroundApp = null;
    jitterStep = 0;
    service = FocusSessionService.forTesting(
      now: () => clock.current,
      currentApp: () => foregroundApp,
      awareness: AwarenessService.forTesting(
        now: () => clock.current,
        currentApp: () => null,
      ),
    );
  });

  /// Advances the clock unevenly, like the real 10-second session timer
  /// with jitter, and runs one metrics tick with [app] in the foreground.
  Future<void> tick(String? app, {int times = 1}) async {
    const jittersMs = [-412, 233, 611, -187, 352, -94, 518];
    for (var i = 0; i < times; i++) {
      foregroundApp = app;
      clock.advance(Duration(
          milliseconds: 10000 + jittersMs[jitterStep++ % jittersMs.length]));
      await service.runMetricsTick();
    }
  }

  group('planned sessions', () {
    test('planning stores a session that never starts on its own', () async {
      final startAt = base.add(const Duration(hours: 2));
      await service.planFocusSession(
        type: FocusType.creative,
        targetDuration: const Duration(hours: 1),
        startAt: startAt,
      );

      final planned = await service.getPlannedSessions();
      expect(planned, hasLength(1));
      expect(planned.single.state, FocusSessionState.planned);
      expect(planned.single.startTime, startAt);

      // Its time comes and many checks pass: still no running session.
      clock.advance(const Duration(hours: 2, minutes: 1));
      for (var i = 0; i < 5; i++) {
        await service.checkPlannedSessions();
      }
      expect(service.currentSession, isNull);
    });

    test('a due plan is offered exactly once, and again after editing',
        () async {
      final offers = <String>[];
      service.onPlannedSessionDue = (plan) => offers.add(plan.id);

      final plan = await service.planFocusSession(
        type: FocusType.pomodoro,
        targetDuration: const Duration(minutes: 25),
        startAt: base.add(const Duration(minutes: 40)),
      );

      await service.checkPlannedSessions();
      expect(offers, isEmpty, reason: 'its time has not come');

      clock.advance(const Duration(minutes: 40, seconds: 7));
      await service.checkPlannedSessions();
      await service.checkPlannedSessions();
      expect(offers, [plan.id]);

      // Moved to later: offered again at the new time, not before.
      final moved = plan.copyWith(
        startTime: base.add(const Duration(hours: 2)),
      );
      await service.updatePlannedSession(moved);
      await service.checkPlannedSessions();
      expect(offers, [plan.id]);
      clock.advance(const Duration(hours: 1, minutes: 25));
      await service.checkPlannedSessions();
      expect(offers, [plan.id, plan.id]);
    });

    test('a plan quietly disappears 30 minutes after its time', () async {
      await service.planFocusSession(
        type: FocusType.study,
        targetDuration: const Duration(minutes: 45),
        startAt: base.add(const Duration(minutes: 10)),
      );

      clock.advance(const Duration(minutes: 39));
      await service.checkPlannedSessions();
      expect(await service.getPlannedSessions(), hasLength(1),
          reason: '29 minutes past its time it is still offered');

      clock.advance(const Duration(minutes: 2));
      await service.checkPlannedSessions();
      expect(await service.getPlannedSessions(), isEmpty);
      // Gone from storage too, not only filtered.
      final stored = await service.getFocusSessions();
      expect(stored.where((s) => s.state == FocusSessionState.planned),
          isEmpty);
    });

    test('starting a planned session consumes the plan', () async {
      final plan = await service.planFocusSession(
        type: FocusType.deepWork,
        targetDuration: const Duration(hours: 2),
        startAt: base.add(const Duration(minutes: 5)),
      );

      clock.advance(const Duration(minutes: 5, seconds: 30));
      final session = await service.startPlannedSession(
        plan,
        blockedApps: ['Google Chrome'],
      );

      expect(session.isActive, isTrue);
      expect(session.type, FocusType.deepWork);
      expect(session.targetDuration, const Duration(hours: 2));
      expect(session.blockedApps, ['Google Chrome']);
      expect(await service.getPlannedSessions(), isEmpty);

      await service.endCurrentSession(
          finalState: FocusSessionState.cancelled);
    });

    test('deleting a plan removes it', () async {
      final plan = await service.planFocusSession(
        type: FocusType.pomodoro,
        targetDuration: const Duration(minutes: 25),
        startAt: base.add(const Duration(hours: 1)),
      );
      await service.deleteSession(plan.id);
      expect(await service.getPlannedSessions(), isEmpty);
    });

    test('a plan coming due during a session is held until it ends',
        () async {
      final offers = <String>[];
      service.onPlannedSessionDue = (plan) => offers.add(plan.id);

      final plan = await service.planFocusSession(
        type: FocusType.pomodoro,
        targetDuration: const Duration(minutes: 25),
        startAt: base.add(const Duration(minutes: 10)),
      );
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 30),
        blockedApps: ['Google Chrome'],
      );

      // Its time comes while the session runs: nothing is offered, even
      // while paused.
      clock.advance(const Duration(minutes: 12, seconds: 19));
      await service.checkPlannedSessions();
      await service.checkPlannedSessions();
      expect(offers, isEmpty);
      await service.pauseCurrentSession();
      await service.checkPlannedSessions();
      expect(offers, isEmpty);
      await service.resumeCurrentSession();

      // The session ends 7 minutes past the plan's time, well within the
      // grace: the held plan is offered right away, once.
      clock.advance(const Duration(minutes: 5, seconds: 3));
      await service.endCurrentSession();
      expect(offers, [plan.id]);
      await service.checkPlannedSessions();
      expect(offers, [plan.id]);
    });

    test('a held plan whose grace passed during the session disappears '
        'quietly', () async {
      final offers = <String>[];
      service.onPlannedSessionDue = (plan) => offers.add(plan.id);

      await service.planFocusSession(
        type: FocusType.study,
        targetDuration: const Duration(minutes: 45),
        startAt: base.add(const Duration(minutes: 5)),
      );
      await service.startFocusSession(
        type: FocusType.deepWork,
        targetDuration: const Duration(hours: 1),
        blockedApps: ['Google Chrome'],
      );

      // The watch keeps running during the session; 36 minutes past the
      // plan's time it is pruned without ever being offered.
      clock.advance(const Duration(minutes: 41, seconds: 27));
      await service.checkPlannedSessions();
      expect(offers, isEmpty);

      clock.advance(const Duration(minutes: 19));
      await service.endCurrentSession();
      expect(offers, isEmpty);
      expect(await service.getPlannedSessions(), isEmpty);
    });

    test('plans for tomorrow are kept and ordered', () async {
      final tomorrow = DateTime(2026, 12, 24, 9, 30);
      await service.planFocusSession(
        type: FocusType.creative,
        targetDuration: const Duration(hours: 1),
        startAt: tomorrow,
      );
      await service.planFocusSession(
        type: FocusType.pomodoro,
        targetDuration: const Duration(minutes: 25),
        startAt: base.add(const Duration(hours: 3)),
      );

      final planned = await service.getPlannedSessions();
      expect(planned, hasLength(2));
      expect(planned.first.type, FocusType.pomodoro);
      expect(planned.last.startTime, tomorrow);
    });
  });

  group('distraction visits at their real times', () {
    test('visits are recorded with uneven ticks and survive storage',
        () async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 25),
        blockedApps: ['Google Chrome', 'Safari'],
      );

      await tick('Xcode', times: 12); // ~2 minutes of work
      final beforeFirstVisit = clock.current;
      await tick('Google Chrome', times: 5); // ~50 seconds in the browser
      final endOfFirstVisit = clock.current;
      await tick('Xcode', times: 6);
      await tick(null, times: 3); // the tracker loses the app for a while
      final beforeSecondVisit = clock.current;
      await tick('Safari', times: 4);
      final endOfSecondVisit = clock.current;
      await tick('Xcode', times: 2);

      var session = service.currentSession!;
      expect(session.distractionCount, 2);
      expect(session.distractions, hasLength(2));

      final first = session.distractions[0];
      expect(first.appName, 'Google Chrome');
      // The visit begins where the counted interval begins: at the last
      // tick before the browser was seen.
      expect(first.start.difference(beforeFirstVisit).abs(),
          lessThan(const Duration(seconds: 11)));
      expect(first.end, endOfFirstVisit);

      final second = session.distractions[1];
      expect(second.appName, 'Safari');
      // After unknown readings the start of the visit is unknown, so it
      // begins at the first tick that saw Safari, not earlier.
      expect(second.start.isAfter(beforeSecondVisit), isTrue);
      expect(second.end, endOfSecondVisit);

      // The visits survive the round trip through storage.
      await service.endCurrentSession();
      final stored = (await service.getFocusSessions()).last;
      expect(stored.distractions, session.distractions);
    });

    test('staying in the same distracting app stays one visit', () async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 25),
        blockedApps: ['Google Chrome'],
      );
      await tick('Xcode', times: 3);
      await tick('Google Chrome', times: 18); // ~3 minutes in one go

      final session = service.currentSession!;
      expect(session.distractions, hasLength(1));
      expect(
        session.distractions.single.duration,
        greaterThan(const Duration(minutes: 2, seconds: 30)),
      );
      await service.endCurrentSession(
          finalState: FocusSessionState.cancelled);
    });

    test('sessions stored by older versions load without visits', () {
      final old = FocusSession.fromJson({
        'id': 'session_old',
        'type': 'pomodoro',
        'state': 'completed',
        'startTime': DateTime(2026, 11, 2, 9, 0).millisecondsSinceEpoch,
        'endTime': DateTime(2026, 11, 2, 9, 25).millisecondsSinceEpoch,
        'targetDuration': 25,
        'distractionCount': 2,
        'actualFocusTime': 25,
        'pausedDuration': 0,
        'productivityScore': 85.0,
      });
      expect(old.distractions, isEmpty);
      expect(old.actualFocusTime, const Duration(minutes: 25));
    });
  });

  group('breaks of the running session', () {
    test('pauses and sleep gaps are kept for the strip', () async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 30),
        blockedApps: ['Google Chrome'],
      );
      await tick('Xcode', times: 6);

      final pausedAt = clock.current;
      await service.pauseCurrentSession();
      clock.advance(const Duration(minutes: 3, seconds: 24));
      await service.resumeCurrentSession();

      expect(service.currentSessionBreaks, hasLength(1));
      final pause = service.currentSessionBreaks.single;
      expect(pause.machineSlept, isFalse);
      expect(pause.start, pausedAt);
      expect(pause.duration, const Duration(minutes: 3, seconds: 24));

      // The lid closes for 20 minutes: a sleep break.
      await tick('Xcode', times: 3);
      final beforeSleep = clock.current;
      clock.advance(const Duration(minutes: 20, seconds: 3));
      await service.runMetricsTick();

      expect(service.currentSessionBreaks, hasLength(2));
      final slept = service.currentSessionBreaks.last;
      expect(slept.machineSlept, isTrue);
      expect(slept.start, beforeSleep);

      // A new session starts clean.
      await service.endCurrentSession(
          finalState: FocusSessionState.cancelled);
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 10),
      );
      expect(service.currentSessionBreaks, isEmpty);
      await service.endCurrentSession(
          finalState: FocusSessionState.cancelled);
    });
  });
}
