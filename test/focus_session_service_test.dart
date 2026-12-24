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

  final base = DateTime(2026, 12, 22, 9, 3, 12);

  late FakeClock clock;
  late AwarenessService awareness;
  late FocusSessionService service;
  late List<String> achievements;
  late List<FocusStreak> streakUpdates;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    // StorageService caches its SharedPreferences object, so the mock reset
    // above is not enough: clear the used keys through the same path the
    // code under test uses.
    await StorageService.instance.removeData('usage_patterns');
    await StorageService.instance.removeData('focus_sessions');
    await StorageService.instance
        .removeData('focus_streak_${base.year}-${base.month}-${base.day}');
    clock = FakeClock(base);
    achievements = [];
    streakUpdates = [];
    awareness = AwarenessService.forTesting(
      now: () => clock.current,
      currentApp: () => null,
    );
    awareness.onAchievementUnlocked = achievements.add;
    awareness.onFocusStreakUpdated = streakUpdates.add;
    service = FocusSessionService.forTesting(
      now: () => clock.current,
      awareness: awareness,
    );
  });

  /// Runs a session to its target with uneven ~10-second metric ticks, the
  /// way the real session timer samples time, and returns once it has
  /// completed itself.
  Future<void> runSessionToCompletion(Duration target) async {
    await service.startFocusSession(
      type: FocusType.work,
      targetDuration: target,
      goal: 'test goal',
    );

    var guard = 0;
    const jittersMs = [-412, 233, 611, -187, 352];
    while (service.hasActiveSession && guard < 1000) {
      clock.advance(
          Duration(milliseconds: 10000 + jittersMs[guard % jittersMs.length]));
      await service.runMetricsTick();
      guard++;
    }
    expect(service.hasActiveSession, isFalse,
        reason: 'session should complete itself at its target');
  }

  test('completing a 25-minute session adds 25 minutes and 1 session',
      () async {
    await runSessionToCompletion(const Duration(minutes: 25));

    final sessions = await service.getTodayFocusSessions();
    final completed = sessions.where((s) => s.isCompleted).toList();
    expect(completed, hasLength(1));

    // The session carries the really elapsed time: at least the target,
    // at most one metrics tick more.
    expect(completed.single.actualFocusTime,
        greaterThanOrEqualTo(const Duration(minutes: 25)));
    expect(completed.single.actualFocusTime,
        lessThan(const Duration(minutes: 25, seconds: 12)));

    // The streak holds exactly that time and one session - not one tick's
    // worth of extra minutes per timer firing.
    final streak = await awareness.getCurrentFocusStreak();
    expect(streak, isNotNull);
    expect(streak!.sessionsCompleted, 1);
    expect(streak.currentStreak, 1);
    expect(streak.longestStreak, 1);
    expect(
        (streak.totalFocusTime - completed.single.actualFocusTime)
            .abs(),
        lessThan(const Duration(seconds: 1)));
  });

  test('metric ticks during a session never inflate the streak', () async {
    await service.startFocusSession(
      type: FocusType.work,
      targetDuration: const Duration(minutes: 30),
    );

    // Twenty ticks mid-session: no streak yet, the session is not done.
    for (var i = 0; i < 20; i++) {
      clock.advance(Duration(milliseconds: 9800 + 73 * (i % 7)));
      await service.runMetricsTick();
    }
    expect(service.hasActiveSession, isTrue);
    expect(await awareness.getCurrentFocusStreak(), isNull);
    expect(streakUpdates, isEmpty);

    await service.endCurrentSession();
    final streak = await awareness.getCurrentFocusStreak();
    expect(streak!.sessionsCompleted, 1);
  });

  test('average productivity comes from the sessions, not a fixed 0.8',
      () async {
    await runSessionToCompletion(const Duration(minutes: 25));
    final sessions = await service.getTodayFocusSessions();
    final expected = sessions.single.productivityScore / 100.0;

    final streak = await awareness.getCurrentFocusStreak();
    expect(streak!.averageProductivity, closeTo(expected, 0.0001));
    expect(streak.averageProductivity, isNot(closeTo(0.8, 0.0001)));
  });

  test('an interrupted session breaks the run but keeps completed totals',
      () async {
    await runSessionToCompletion(const Duration(minutes: 15));
    clock.advance(const Duration(minutes: 4, seconds: 32));
    await runSessionToCompletion(const Duration(minutes: 15));

    // Third session is abandoned after a few minutes.
    clock.advance(const Duration(minutes: 2, seconds: 11));
    await service.startFocusSession(
        type: FocusType.work, targetDuration: const Duration(minutes: 15));
    clock.advance(const Duration(minutes: 3, seconds: 47));
    await service.endCurrentSession(
        finalState: FocusSessionState.interrupted);

    clock.advance(const Duration(minutes: 1, seconds: 19));
    await runSessionToCompletion(const Duration(minutes: 15));

    final streak = await awareness.getCurrentFocusStreak();
    expect(streak!.sessionsCompleted, 3);
    expect(streak.currentStreak, 1);
    expect(streak.longestStreak, 2);

    final completedTime = (await service.getTodayFocusSessions())
        .where((s) => s.isCompleted)
        .fold<Duration>(Duration.zero, (sum, s) => sum + s.actualFocusTime);
    expect((streak.totalFocusTime - completedTime).abs(),
        lessThan(const Duration(seconds: 3)));
  });

  test('five completed sessions unlock Focus Starter exactly once', () async {
    for (var i = 0; i < 5; i++) {
      await runSessionToCompletion(const Duration(minutes: 20));
      clock.advance(Duration(minutes: 3, seconds: 17 * (i + 1) % 60));
    }

    expect(achievements.where((a) => a.contains('Focus Starter')).length, 1);
    expect(streakUpdates.last.currentStreak, 5);
    expect(streakUpdates.last.sessionsCompleted, 5);
  });

  test('ending without a session does nothing', () async {
    expect(await service.endCurrentSession(), isNull);
    expect(await awareness.getCurrentFocusStreak(), isNull);
  });

  group('sleep and stalled timers', () {
    /// Runs [count] uneven ~10-second ticks.
    Future<void> ticks(int count) async {
      const jittersMs = [-412, 233, 611, -187, 352];
      for (var i = 0; i < count; i++) {
        clock.advance(Duration(milliseconds: 10000 + jittersMs[i % 5]));
        await service.runMetricsTick();
      }
    }

    test('8 hours of sleep inside a pomodoro interrupts it at the last '
        'tick with its real focus time', () async {
      await service.startFocusSession(
        type: FocusType.pomodoro,
        targetDuration: const Duration(minutes: 25),
      );
      await ticks(60); // ~10 minutes of real work
      final lastTick = clock.current;

      // The Mac sleeps for 8 hours; on waking the timer fires again.
      clock.advance(const Duration(hours: 8));
      await service.runMetricsTick();

      expect(service.hasActiveSession, isFalse);
      final session = (await service.getTodayFocusSessions()).single;
      expect(session.state, FocusSessionState.interrupted);
      expect(session.isCompleted, isFalse);
      expect(session.endTime, lastTick);
      expect(session.actualFocusTime,
          greaterThan(const Duration(minutes: 9)));
      expect(session.actualFocusTime,
          lessThan(const Duration(minutes: 11)));

      // No completed session, so no streak either.
      expect(await awareness.getCurrentFocusStreak(), isNull);
    });

    test('nothing is left of a pause after resuming', () async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 25),
      );
      await service.pauseCurrentSession();
      expect(service.currentSession!.pausedAt, isNotNull);
      clock.advance(const Duration(minutes: 4));
      await service.resumeCurrentSession();
      expect(service.currentSession!.pausedAt, isNull);
      expect(service.currentSession!.pausedDuration,
          const Duration(minutes: 4));
      await service.endCurrentSession();
    });

    test('a gap of up to 30 minutes counts as pause and the session '
        'continues', () async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 25),
      );
      await ticks(60); // ~10 minutes of real work

      // Lid closed for 20 minutes.
      clock.advance(const Duration(minutes: 20, seconds: 17));
      await service.runMetricsTick();

      expect(service.hasActiveSession, isTrue);
      expect(service.currentSession!.pausedDuration,
          greaterThanOrEqualTo(const Duration(minutes: 20)));

      // The remaining ~15 minutes of real work complete the session.
      var guard = 0;
      while (service.hasActiveSession && guard++ < 500) {
        await ticks(1);
      }
      final session = (await service.getTodayFocusSessions()).single;
      expect(session.isCompleted, isTrue);
      // Only worked time counts: about 25 minutes, nowhere near 45.
      expect(session.actualFocusTime,
          greaterThanOrEqualTo(const Duration(minutes: 25)));
      expect(session.actualFocusTime,
          lessThan(const Duration(minutes: 26)));
    });

    test('the time between the last tick and a normal end still counts',
        () async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 25),
      );
      await ticks(12); // ~2 minutes
      clock.advance(const Duration(seconds: 7));

      final ended = await service.endCurrentSession();
      expect(ended!.endTime, clock.current);
      expect(ended.actualFocusTime,
          clock.current.difference(ended.startTime));
    });
  });
}
