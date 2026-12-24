import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/services/awareness_service.dart';
import 'package:cuddly_waffle/services/storage_service.dart';

/// Controllable clock injected into the service.
class FakeClock {
  FakeClock(this.current);
  DateTime current;
  void advance(Duration d) => current = current.add(d);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // A Tuesday at 10:00, inside work hours, so procrastination detection is
  // armed; the exact date is irrelevant for the other tests.
  final base = DateTime(2026, 12, 22, 10, 0);
  final todayKey = '${base.year}-${base.month}-${base.day}';

  late FakeClock clock;
  late String? foregroundApp;
  late AwarenessService awareness;
  late List<String> achievements;
  var jitterStep = 0;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    // StorageService caches its SharedPreferences object, so the mock reset
    // above is not enough: clear the used keys through the same path the
    // code under test uses.
    await StorageService.instance.removeData('usage_patterns');
    await StorageService.instance.removeData('focus_sessions');
    await StorageService.instance.removeData('focus_streak_$todayKey');
    clock = FakeClock(base);
    foregroundApp = null;
    jitterStep = 0;
    achievements = [];
    awareness = AwarenessService.forTesting(
      now: () => clock.current,
      currentApp: () => foregroundApp,
    );
    awareness.onAchievementUnlocked = achievements.add;
  });

  /// Advances the clock unevenly, like a real 15-second timer with load
  /// jitter, and runs one detection tick.
  Future<void> tick({Duration? advance}) async {
    const jittersMs = [-842, 391, 1275, -317, 932, -1108, 614];
    final d = advance ??
        Duration(
            milliseconds: 15000 + jittersMs[jitterStep++ % jittersMs.length]);
    clock.advance(d);
    await awareness.tickOnce();
  }

  FocusSession session({
    required DateTime start,
    required Duration focusTime,
    FocusSessionState state = FocusSessionState.completed,
    double score = 80.0,
  }) {
    return FocusSession(
      id: 'session_${start.millisecondsSinceEpoch}',
      type: FocusType.work,
      state: state,
      startTime: start,
      endTime: start.add(focusTime),
      targetDuration: focusTime,
      actualFocusTime: state == FocusSessionState.completed
          ? focusTime
          : Duration.zero,
      // Scores only exist for sessions whose distractions were tracked.
      distractionsTracked: state == FocusSessionState.completed,
      productivityScore: state == FocusSessionState.completed ? score : 0.0,
    );
  }

  group('no streak without focus sessions', () {
    test('half an hour of ordinary use never creates or changes a streak',
        () async {
      foregroundApp = 'Xcode';
      for (var i = 0; i < 130; i++) {
        await tick();
      }

      // Detection itself ran: half an hour in one app is a deep focus
      // pattern. But no streak was written and no achievement fired.
      final patterns = await awareness.getTodayPatterns();
      expect(patterns.where((p) => p.type == PatternType.deepFocus),
          isNotEmpty);
      expect(await awareness.getCurrentFocusStreak(), isNull);
      expect(
          await StorageService.instance.getData('focus_streak_$todayKey'),
          isNull);
      expect(achievements, isEmpty);
    });

    test('app switching without sessions also leaves no streak', () async {
      final apps = ['Xcode', 'Safari', 'Mail', 'Slack'];
      for (var i = 0; i < 60; i++) {
        foregroundApp = apps[i % apps.length];
        await tick();
      }

      expect(await awareness.getCurrentFocusStreak(), isNull);
      expect(achievements, isEmpty);
    });
  });

  group('streaks from completed sessions', () {
    test('one completed 25-minute session means 1 session and 25 minutes',
        () async {
      final streak = await awareness.updateFocusStreakFromSessions([
        session(
            start: base,
            focusTime: const Duration(minutes: 25, seconds: 13),
            score: 82.0),
      ]);

      expect(streak, isNotNull);
      expect(streak!.currentStreak, 1);
      expect(streak.longestStreak, 1);
      expect(streak.sessionsCompleted, 1);
      expect(streak.totalFocusTime, const Duration(minutes: 25, seconds: 13));
      expect(streak.averageProductivity, closeTo(0.82, 0.0001));

      final reloaded = await awareness.getCurrentFocusStreak();
      expect(reloaded!.totalFocusTime,
          const Duration(minutes: 25, seconds: 13));
    });

    test('an interrupted session breaks the run but keeps totals', () async {
      final sessions = [
        session(start: base, focusTime: const Duration(minutes: 25)),
        session(
            start: base.add(const Duration(minutes: 40)),
            focusTime: const Duration(minutes: 50, seconds: 2)),
        session(
            start: base.add(const Duration(minutes: 100)),
            focusTime: const Duration(minutes: 7),
            state: FocusSessionState.interrupted),
        session(
            start: base.add(const Duration(minutes: 120)),
            focusTime: const Duration(minutes: 21, seconds: 40)),
      ];

      final streak = await awareness.updateFocusStreakFromSessions(sessions);

      expect(streak!.sessionsCompleted, 3);
      expect(streak.currentStreak, 1);
      expect(streak.longestStreak, 2);
      expect(
          streak.totalFocusTime,
          const Duration(minutes: 25) +
              const Duration(minutes: 50, seconds: 2) +
              const Duration(minutes: 21, seconds: 40));
    });

    test('a false record written by the old code is replaced, not added to',
        () async {
      // Old-format record from the buggy version: 29 "sessions" and 422
      // minutes without any real session.
      await StorageService.instance.saveData('focus_streak_$todayKey', {
        'date': base.millisecondsSinceEpoch,
        'currentStreak': 29,
        'longestStreak': 29,
        'totalFocusTime': 422,
        'sessionsCompleted': 1,
        'averageProductivity': 0.8,
      });

      // It must still load without errors.
      final old = await awareness.getCurrentFocusStreak();
      expect(old!.currentStreak, 29);
      expect(old.totalFocusTime, const Duration(minutes: 422));

      // The first real completion replaces it.
      final streak = await awareness.updateFocusStreakFromSessions([
        session(
            start: base, focusTime: const Duration(minutes: 25, seconds: 7)),
      ]);
      expect(streak!.currentStreak, 1);
      expect(streak.totalFocusTime, const Duration(minutes: 25, seconds: 7));

      final reloaded = await awareness.getCurrentFocusStreak();
      expect(reloaded!.currentStreak, 1);
      expect(reloaded.sessionsCompleted, 1);
      expect(reloaded.totalFocusTime, const Duration(minutes: 25, seconds: 7));
    });

    test('achievements follow completed sessions and fire once', () async {
      // Five short sessions, updated one by one like real completions.
      final sessions = <FocusSession>[];
      for (var i = 0; i < 5; i++) {
        sessions.add(session(
            start: base.add(Duration(minutes: 22 * i)),
            focusTime: Duration(minutes: 20, seconds: 11 * i)));
        await awareness.updateFocusStreakFromSessions(List.of(sessions));
      }

      expect(
          achievements.where((a) => a.contains('Focus Starter')).length, 1);
      expect(achievements.where((a) => a.contains('Deep Worker')), isEmpty);

      // A sixth update does not re-fire the five-session achievement.
      sessions.add(session(
          start: base.add(const Duration(minutes: 130)),
          focusTime: const Duration(minutes: 20)));
      await awareness.updateFocusStreakFromSessions(List.of(sessions));
      expect(
          achievements.where((a) => a.contains('Focus Starter')).length, 1);
      // Six sessions of 20+ minutes pass two hours of focus.
      expect(
          achievements.where((a) => a.contains('Deep Worker')).length, 1);
    });

    test('no completed sessions means nothing is written', () async {
      final streak = await awareness.updateFocusStreakFromSessions([
        session(
            start: base,
            focusTime: const Duration(minutes: 5),
            state: FocusSessionState.interrupted),
      ]);

      expect(streak, isNull);
      expect(await awareness.getCurrentFocusStreak(), isNull);
    });
  });

  group('procrastination patterns', () {
    test('ten minutes in one app stores at most one pattern', () async {
      // Rapid switching between a browser and Mail builds up more than
      // eight switches.
      final apps = ['Google Chrome', 'Mail'];
      for (var i = 0; i < 12; i++) {
        foregroundApp = apps[i % 2];
        await tick();
      }
      expect(awareness.recentSwitchCount, greaterThan(8));

      // Then ten minutes in the browser, tick by tick.
      foregroundApp = 'Google Chrome';
      for (var i = 0; i < 40; i++) {
        await tick();
      }

      final procrastination = (await awareness.getTodayPatterns())
          .where((p) => p.type == PatternType.procrastination)
          .toList();
      expect(procrastination, hasLength(1));
      expect(procrastination.single.appName, 'Google Chrome');
    });

    test('the switch count goes down again when switching stops', () async {
      final apps = ['Google Chrome', 'Mail'];
      for (var i = 0; i < 12; i++) {
        foregroundApp = apps[i % 2];
        await tick();
      }
      expect(awareness.recentSwitchCount, greaterThan(8));

      // Staying put for over five minutes empties the sliding window.
      foregroundApp = 'Google Chrome';
      for (var i = 0; i < 25; i++) {
        await tick();
      }
      expect(awareness.recentSwitchCount, 0);
    });
  });

  group('deep focus patterns', () {
    test('appear only after 25 uninterrupted minutes, once per cooldown',
        () async {
      foregroundApp = 'Xcode';

      // Just under 25 minutes: nothing yet.
      for (var i = 0; i < 95; i++) {
        await tick();
      }
      var deepFocus = (await awareness.getTodayPatterns())
          .where((p) => p.type == PatternType.deepFocus);
      expect(deepFocus, isEmpty);

      // Past 25 minutes, up to about 35: exactly one pattern despite a
      // matching tick every 15 seconds.
      for (var i = 0; i < 45; i++) {
        await tick();
      }
      deepFocus = (await awareness.getTodayPatterns())
          .where((p) => p.type == PatternType.deepFocus);
      expect(deepFocus, hasLength(1));
      expect(deepFocus.single.duration,
          greaterThanOrEqualTo(const Duration(minutes: 25)));
    });
  });

  group('stored pattern compatibility', () {
    test('old minute-based pattern records still load', () async {
      await StorageService.instance.saveData('usage_patterns', [
        {
          'appName': 'Safari',
          'detectedAt': base.millisecondsSinceEpoch,
          'type': 'procrastination',
          'duration': 3,
          'frequency': 1300,
          'confidence': 0.7,
          'description': 'written by an older version',
        },
      ]);

      final patterns = await awareness.getTodayPatterns();
      expect(patterns, hasLength(1));
      expect(patterns.single.duration, const Duration(minutes: 3));
    });
  });

  group('sleep gaps', () {
    test('sleep does not create a deep focus pattern; a new app session '
        'starts after the gap', () async {
      // Fifteen seconds of use, then eight hours asleep.
      foregroundApp = 'Xcode';
      await tick();
      await tick(advance: const Duration(hours: 8)); // tick on waking

      var deepFocus = (await awareness.getTodayPatterns())
          .where((p) => p.type == PatternType.deepFocus);
      expect(deepFocus, isEmpty,
          reason: 'the slept hours are not a 480-minute focus session');

      // Deep focus needs 25 fresh minutes after waking, and the stored
      // duration is the real one.
      for (var i = 0; i < 101; i++) {
        await tick();
      }
      deepFocus = (await awareness.getTodayPatterns())
          .where((p) => p.type == PatternType.deepFocus);
      expect(deepFocus, hasLength(1));
      expect(deepFocus.single.duration,
          greaterThanOrEqualTo(const Duration(minutes: 25)));
      expect(deepFocus.single.duration,
          lessThan(const Duration(minutes: 27)));
    });
  });
}
