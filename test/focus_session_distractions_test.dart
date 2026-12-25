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
  late String? foregroundApp;
  late AwarenessService awareness;
  late FocusSessionService service;
  var jitterStep = 0;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    // StorageService caches its SharedPreferences object, so the mock reset
    // above is not enough: clear the used keys through the same path the
    // code under test uses.
    await StorageService.instance.removeData('usage_patterns');
    await StorageService.instance.removeData('focus_sessions');
    await StorageService.instance.removeData('last_session_app_choice');
    await StorageService.instance
        .removeData('focus_streak_${base.year}-${base.month}-${base.day}');
    clock = FakeClock(base);
    foregroundApp = null;
    jitterStep = 0;
    awareness = AwarenessService.forTesting(
      now: () => clock.current,
      currentApp: () => foregroundApp,
    );
    service = FocusSessionService.forTesting(
      now: () => clock.current,
      currentApp: () => foregroundApp,
      awareness: awareness,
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

  /// Keeps ticking in [app] until the session completes itself.
  Future<void> finishIn(String? app) async {
    var guard = 0;
    while (service.hasActiveSession && guard++ < 1000) {
      await tick(app);
    }
    expect(service.hasActiveSession, isFalse);
  }

  Future<FocusSession> lastStoredSession() async {
    final sessions = await service.getFocusSessions();
    return sessions.last;
  }

  group('distraction counting', () {
    test('switching to a blocked app twice stores distractionCount 2 '
        'and lowers the score', () async {
      // Distracted session: two visits to the blocked browser.
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 20),
        blockedApps: ['Google Chrome'],
      );
      await tick('Xcode', times: 25); // ~4 min of real work
      await tick('Google Chrome', times: 6); // first distraction, ~1 min
      await tick('Xcode', times: 25);
      await tick('Google Chrome', times: 6); // second distraction
      await finishIn('Xcode');

      final distracted = await lastStoredSession();
      expect(distracted.isCompleted, isTrue);
      expect(distracted.distractionCount, 2);
      expect(distracted.distractionsTracked, isTrue);
      expect(distracted.distractedTime,
          greaterThan(const Duration(seconds: 60)));

      // Clean session with the same setup for comparison.
      clock.advance(const Duration(minutes: 7, seconds: 23));
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 20),
        blockedApps: ['Google Chrome'],
      );
      await finishIn('Xcode');

      final clean = await lastStoredSession();
      expect(clean.distractionCount, 0);
      expect(clean.distractionsTracked, isTrue);
      expect(clean.productivityScore,
          greaterThan(distracted.productivityScore));
    });

    test('staying in a blocked app does not count again', () async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 15),
        blockedApps: ['Google Chrome'],
      );
      await tick('Xcode', times: 5);
      await tick('Google Chrome', times: 20); // one long visit
      await finishIn('Xcode');

      final session = await lastStoredSession();
      expect(session.distractionCount, 1);
    });

    test('more time in a blocked app means a lower score for the same '
        'number of distractions', () async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 20),
        blockedApps: ['Google Chrome'],
      );
      await tick('Xcode', times: 20);
      await tick('Google Chrome', times: 3); // brief visit
      await tick('Xcode', times: 20);
      await tick('Google Chrome', times: 3);
      await finishIn('Xcode');
      final briefly = await lastStoredSession();

      clock.advance(const Duration(minutes: 5, seconds: 41));
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 20),
        blockedApps: ['Google Chrome'],
      );
      await tick('Xcode', times: 5);
      await tick('Google Chrome', times: 45); // ~7.5 min in the browser
      await tick('Xcode', times: 5);
      await tick('Google Chrome', times: 45);
      await finishIn('Xcode');
      final mostly = await lastStoredSession();

      expect(briefly.distractionCount, 2);
      expect(mostly.distractionCount, 2);
      expect(mostly.distractedTime, greaterThan(briefly.distractedTime));
      expect(mostly.productivityScore, lessThan(briefly.productivityScore));
    });

    test('nothing is counted while the foreground app is unknown', () async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 15),
        blockedApps: ['Google Chrome'],
      );
      await tick('Xcode', times: 5);
      await tick('Google Chrome', times: 3);
      await tick(null, times: 6); // tracker cannot read the app
      await tick('Google Chrome', times: 3);
      await finishIn('Xcode');

      final session = await lastStoredSession();
      // Chrome before and after the unknown gap is one distraction: no
      // other app was ever observed in between.
      expect(session.distractionCount, 1);
      // The unknown minute itself is not attributed: at most the observed
      // Chrome intervals plus the entries into Chrome count.
      expect(session.distractedTime, lessThan(const Duration(seconds: 75)));
      expect(session.distractionsTracked, isTrue);
    });

    test('with the screen off in a distracting app, the session goes on '
        'and its visit does not reach across the dark time', () async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 25),
        blockedApps: ['Google Chrome'],
      );
      final began = clock.current;
      await tick('Xcode', times: 6);
      await tick('Google Chrome', times: 6); // ~1 minute in the browser
      final off = clock.current;
      // The screen is off for ten minutes: nothing is in front, the Mac and
      // the ticks go on.
      await tick(null, times: 60);
      final on = clock.current;
      await tick('Google Chrome', times: 6); // ~1 more minute, same app
      final left = clock.current;
      await tick('Xcode', times: 3);

      final session = service.currentSession!;
      expect(session.isActive, isTrue, reason: 'only the screen was off');
      expect(session.pausedDuration, Duration.zero,
          reason: 'the Mac did not sleep');
      // Its time went on through the dark.
      expect(
        session.actualFocusTime,
        greaterThan(on.difference(began)),
      );
      expect(session.distractionCount, 1,
          reason: 'the same app before and after is one distraction');
      // About two minutes in the browser, not twelve.
      expect(session.distractedTime, greaterThan(const Duration(seconds: 90)));
      expect(session.distractedTime, lessThan(const Duration(seconds: 135)));

      // Two pieces on the strip, and the dark time between them.
      expect(session.distractions, hasLength(2));
      final before = session.distractions[0];
      final after = session.distractions[1];
      expect(before.appName, 'Google Chrome');
      expect(after.appName, 'Google Chrome');
      expect(before.end, off);
      expect(after.start.isAfter(on), isTrue);
      expect(after.end, left);
    });

    test('a session where the app could never be read stores no score',
        () async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 15),
        blockedApps: ['Google Chrome'],
      );
      await finishIn(null);

      final session = await lastStoredSession();
      expect(session.isCompleted, isTrue);
      expect(session.distractionsTracked, isFalse);
      expect(session.distractionCount, 0);
    });

    test('brainrot itself never counts as a distraction', () async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 15),
        allowedApps: ['Xcode'],
        blockedApps: ['brainrot'],
      );
      await tick('Xcode', times: 5);
      await tick('brainrot', times: 10); // checking this very app is fine
      await finishIn('Xcode');

      final session = await lastStoredSession();
      expect(session.distractionCount, 0);
      expect(session.distractedTime, Duration.zero);
    });

    test('with an allowed list, every other app counts', () async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 15),
        allowedApps: ['Xcode', 'Terminal'],
      );
      await tick('Xcode', times: 5);
      await tick('Mail', times: 3); // not allowed: distraction
      await tick('Terminal', times: 5); // allowed
      await tick('Slack', times: 3); // not allowed: distraction
      await finishIn('Xcode');

      final session = await lastStoredSession();
      expect(session.distractionCount, 2);
    });
  });

  group('score scale', () {
    test('a session that reaches its target without distractions scores '
        '100, whatever its type', () async {
      await service.startFocusSession(
        type: FocusType.pomodoro,
        targetDuration: const Duration(minutes: 10),
        blockedApps: ['Google Chrome'],
      );
      await finishIn('Xcode');
      final pomodoro = await lastStoredSession();

      clock.advance(const Duration(minutes: 4, seconds: 13));
      await service.startFocusSession(
        type: FocusType.deepWork,
        targetDuration: const Duration(minutes: 10),
        blockedApps: ['Google Chrome'],
      );
      await finishIn('Xcode');
      final deepWork = await lastStoredSession();

      expect(pomodoro.productivityScore, 100.0);
      expect(deepWork.productivityScore, 100.0);
    });

    test('distractions subtract from 100 following the formula', () async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 10),
        blockedApps: ['Google Chrome'],
      );
      await tick('Xcode', times: 10);
      await tick('Google Chrome', times: 6);
      await tick('Xcode', times: 10);
      await tick('Google Chrome', times: 6);
      await finishIn('Xcode');

      final session = await lastStoredSession();
      expect(session.distractionCount, 2);
      final expected = (100.0 -
              5.0 * session.distractionCount -
              100.0 *
                  session.distractedTime.inSeconds /
                  session.actualFocusTime.inSeconds)
          .clamp(0.0, 100.0);
      expect(session.productivityScore, closeTo(expected, 0.5));
      expect(session.productivityScore, lessThan(100.0));
    });

    test('a session spent entirely in a blocked app scores 0', () async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 25),
        blockedApps: ['Google Chrome'],
      );
      await finishIn('Google Chrome');

      final session = await lastStoredSession();
      expect(session.isCompleted, isTrue);
      expect(session.distractionCount, 1);
      expect(session.productivityScore, 0.0);
    });

    test('6 of 25 minutes in a blocked app over two visits scores about 66',
        () async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 25),
        blockedApps: ['Google Chrome'],
      );
      await tick('Xcode', times: 30); // ~5 min
      await tick('Google Chrome', times: 18); // ~3 min
      await tick('Xcode', times: 60); // ~10 min
      await tick('Google Chrome', times: 18); // ~3 min
      await finishIn('Xcode');

      final session = await lastStoredSession();
      expect(session.distractionCount, 2);
      // 100 - 5 x 2 - 100 x (6 / 25) = 66, give or take tick jitter.
      expect(session.productivityScore, closeTo(66, 3));
    });

    test('a session ended before its target scales down', () async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 20),
        blockedApps: ['Google Chrome'],
      );
      await tick('Xcode', times: 60); // ~10 of 20 minutes
      final ended = await service.endCurrentSession();

      final expected =
          100.0 * ended!.actualFocusTime.inSeconds / (20 * 60);
      expect(ended.productivityScore, closeTo(expected, 0.5));
      expect(ended.productivityScore, greaterThan(40.0));
      expect(ended.productivityScore, lessThan(60.0));
    });
  });

  group('sleep gaps', () {
    test('a sleep gap is neither focus nor distracted time', () async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 30),
        blockedApps: ['Google Chrome'],
      );
      await tick('Google Chrome', times: 6); // ~1 real minute distracted

      // Lid closed for 20 minutes with the browser still in front.
      foregroundApp = 'Google Chrome';
      clock.advance(const Duration(minutes: 20, seconds: 3));
      await service.runMetricsTick();
      expect(service.hasActiveSession, isTrue);

      await tick('Google Chrome', times: 6); // ~1 more real minute
      await finishIn('Xcode');

      final session = await lastStoredSession();
      expect(session.isCompleted, isTrue);
      expect(session.pausedDuration,
          greaterThanOrEqualTo(const Duration(minutes: 20)));
      // Roughly two real minutes in the browser, not twenty-two.
      expect(session.distractedTime, lessThan(const Duration(minutes: 3)));
      // Staying in the same app across the gap is no new distraction.
      expect(session.distractionCount, 1);
    });
  });

  group('sessions without tracking', () {
    test('no chosen apps means no tracking and no score', () async {
      await service.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 15),
      );
      await tick('Xcode', times: 10);
      await tick('Google Chrome', times: 10); // switching freely
      await finishIn('Xcode');

      final session = await lastStoredSession();
      expect(session.isCompleted, isTrue);
      expect(session.distractionsTracked, isFalse);
      expect(session.distractionCount, 0);
    });

    test('sessions stored before this change load as untracked', () {
      final old = FocusSession.fromJson({
        'id': 'session_old',
        'type': 'deepWork',
        'state': 'completed',
        'startTime': DateTime(2026, 11, 2, 9, 0).millisecondsSinceEpoch,
        'endTime': DateTime(2026, 11, 2, 11, 0).millisecondsSinceEpoch,
        'targetDuration': 120,
        'allowedApps': [],
        'blockedApps': [],
        'distractionCount': 0,
        'actualFocusTime': 118,
        'pausedDuration': 2,
        'productivityScore': 85.0,
        'goal': null,
        'achievements': [],
        'pomodoroPhase': null,
        'pomodoroRound': 0,
      });

      // Their constant 85 means nothing; the flag keeps it hidden.
      expect(old.distractionsTracked, isFalse);
      expect(old.actualFocusTime, const Duration(minutes: 118));
    });
  });
}
