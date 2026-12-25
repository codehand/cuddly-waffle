import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/services/macos_app_tracker.dart';
import 'package:cuddly_waffle/services/storage_service.dart';

class FakeClock {
  FakeClock(this.current);
  DateTime current;
  void advance(Duration d) => current = current.add(d);
}

ProcessResult okResult(String appName) => ProcessResult(0, 0, '$appName\n', '');

/// Where every test starts: a morning, never the real time. A session that
/// crosses midnight is stored as one record per day, so a test that lets an
/// hour or two pass would find a record too many when run late in the
/// evening.
final DateTime morning = DateTime(2026, 12, 24, 10);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeClock clock;
  late Future<ProcessResult> Function() frontmost;
  late ActivityState Function() activity;
  late DateTime lastInputAt;
  late bool screenLockedState;
  late bool displayAsleepState;
  late bool displaySleepPreventedState;

  Future<ProcessResult> fakeRunProcess(
      String executable, List<String> arguments) {
    if (arguments.join(' ').contains('POSIX path')) {
      return Future.value(ProcessResult(0, 0, '/Applications/Test.app\n', ''));
    }
    return frontmost();
  }

  MacOSAppTracker makeTracker() {
    return MacOSAppTracker.forTesting(
      runProcess: fakeRunProcess,
      now: () => clock.current,
      activityReader: () async => activity(),
    );
  }

  Future<List<AppUsage>> storedUsage() => StorageService.instance.getAppUsage();

  Future<void> tick(MacOSAppTracker tracker,
      {Duration advance = const Duration(seconds: 5)}) async {
    clock.advance(advance);
    await tracker.pollOnce();
    await pumpEventQueue();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.instance.saveAppUsage([]);
    clock = FakeClock(morning);
    lastInputAt = clock.current;
    screenLockedState = false;
    displayAsleepState = false;
    displaySleepPreventedState = false;
    // Real-looking default: input a moment ago, screen unlocked and awake,
    // nothing keeping the display awake.
    activity = () => ActivityState(
          idle: clock.current.difference(lastInputAt),
          displaySleepPrevented: displaySleepPreventedState,
          screenLocked: screenLockedState,
          displayAsleep: displayAsleepState,
        );
    frontmost = () async => okResult('Safari');
  });

  group('idle time', () {
    test('ends the session at the last input, not at detection', () async {
      final tracker = makeTracker();
      await tick(tracker, advance: const Duration(milliseconds: 5070));
      final sessionStart = clock.current;
      await tick(tracker, advance: const Duration(milliseconds: 5210));
      await tick(tracker, advance: const Duration(milliseconds: 4880));
      lastInputAt = clock.current; // input stops here

      // Reading without typing, polls running normally every ~5 seconds:
      // under the threshold, time keeps counting.
      final advances = [5090, 4930, 5270];
      var i = 0;
      while (clock.current.difference(lastInputAt) <
          const Duration(minutes: 1)) {
        await tick(tracker,
            advance: Duration(milliseconds: advances[i++ % advances.length]));
      }
      expect(await storedUsage(), isEmpty);
      expect(tracker.currentApp, 'Safari');

      // Once there has been no input for 5 minutes, the session is closed
      // at the last input, not at the poll that noticed.
      while (tracker.currentApp != null) {
        await tick(tracker,
            advance: Duration(milliseconds: advances[i++ % advances.length]));
      }
      final records = await storedUsage();
      expect(records, hasLength(1));
      expect(records.single.appName, 'Safari');
      expect(records.single.startTime, sessionStart);
      expect(records.single.endTime, lastInputAt);

      // Still idle: nothing is recorded.
      for (var j = 0; j < 3; j++) {
        await tick(tracker,
            advance: Duration(milliseconds: advances[i++ % advances.length]));
      }
      expect(await storedUsage(), hasLength(1));
      expect(tracker.currentApp, isNull);

      // Input resumes: a new session starts at the next poll.
      lastInputAt = clock.current.add(const Duration(milliseconds: 4100));
      await tick(tracker, advance: const Duration(milliseconds: 5160));
      final resumeTime = clock.current;
      expect(tracker.currentApp, 'Safari');
      await tick(tracker, advance: const Duration(milliseconds: 4930));
      frontmost = () async => okResult('Google Chrome');
      await tick(tracker, advance: const Duration(milliseconds: 5240));

      final all = (await storedUsage())
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
      expect(all, hasLength(2));
      expect(all[1].startTime, resumeTime);
      expect(all[1].endTime, clock.current);
      // The idle gap is attributed to nobody and nothing overlaps.
      expect(all[0].endTime.isBefore(all[1].startTime), isTrue);
    });

    test('a display-awake power assertion (video, call) is not idle',
        () async {
      final tracker = makeTracker();
      displaySleepPreventedState = true;
      await tick(tracker, advance: const Duration(milliseconds: 5020));
      final sessionStart = clock.current;
      lastInputAt = clock.current; // watching a video: no input from here

      // The poll timer keeps running every ~5 seconds for over 15 minutes
      // without any input.
      final advances = [5110, 4890, 5230, 4970];
      var i = 0;
      while (clock.current.difference(lastInputAt) <
          const Duration(minutes: 16)) {
        await tick(tracker,
            advance: Duration(milliseconds: advances[i++ % advances.length]));
      }
      expect(tracker.currentApp, 'Safari');

      frontmost = () async => okResult('Google Chrome');
      await tick(tracker, advance: const Duration(milliseconds: 5180));

      final records = await storedUsage();
      expect(records, hasLength(1));
      expect(records.single.startTime, sessionStart);
      // The whole input-less stretch counts as use.
      expect(records.single.endTime, clock.current);
    });

    test('a 90-minute film followed by leaving ends the session when '
        'playback stopped, not 90 minutes earlier', () async {
      final tracker = makeTracker();
      await tick(tracker, advance: const Duration(milliseconds: 5030));
      final sessionStart = clock.current;
      lastInputAt = clock.current; // last input: pressing play

      // 90 minutes of film: no input, display kept awake, polls normal.
      displaySleepPreventedState = true;
      final advances = [5120, 4890, 5240, 4960];
      var i = 0;
      final filmEnd = clock.current.add(const Duration(minutes: 90));
      while (clock.current.isBefore(filmEnd)) {
        await tick(tracker,
            advance: Duration(milliseconds: advances[i++ % advances.length]));
      }
      final lastAwakePoll = clock.current;

      // Playback stops; the very next poll must not erase the film.
      displaySleepPreventedState = false;
      await tick(tracker, advance: const Duration(milliseconds: 5050));
      expect(tracker.currentApp, 'Safari');
      expect(await storedUsage(), isEmpty);

      // The user never comes back: 5 minutes later the session ends at the
      // moment playback stopped.
      while (tracker.currentApp != null) {
        await tick(tracker,
            advance: Duration(milliseconds: advances[i++ % advances.length]));
      }
      final records = await storedUsage();
      expect(records, hasLength(1));
      expect(records.single.startTime, sessionStart);
      expect(records.single.endTime, lastAwakePoll);
      expect(records.single.duration.inMinutes, greaterThanOrEqualTo(89));
    });

    test('a 90-minute film followed by continued use loses nothing',
        () async {
      final tracker = makeTracker();
      await tick(tracker, advance: const Duration(milliseconds: 5010));
      final sessionStart = clock.current;
      lastInputAt = clock.current;

      displaySleepPreventedState = true;
      final advances = [5140, 4870, 5290, 4930];
      var i = 0;
      final filmEnd = clock.current.add(const Duration(minutes: 90));
      while (clock.current.isBefore(filmEnd)) {
        await tick(tracker,
            advance: Duration(milliseconds: advances[i++ % advances.length]));
      }

      // Playback stops and the user picks up typing within the 5-minute
      // grace period, polls running normally in between.
      displaySleepPreventedState = false;
      final graceUntil =
          clock.current.add(const Duration(minutes: 3, seconds: 42));
      while (clock.current.isBefore(graceUntil)) {
        await tick(tracker,
            advance: Duration(milliseconds: advances[i++ % advances.length]));
      }
      lastInputAt = clock.current;
      final typingUntil = clock.current.add(const Duration(minutes: 10));
      while (clock.current.isBefore(typingUntil)) {
        lastInputAt = clock.current;
        await tick(tracker,
            advance: Duration(milliseconds: advances[i++ % advances.length]));
      }
      frontmost = () async => okResult('Google Chrome');
      await tick(tracker, advance: const Duration(milliseconds: 5160));

      final records = await storedUsage();
      expect(records, hasLength(1));
      expect(records.single.startTime, sessionStart);
      // Film, pause and typing are one unbroken session.
      expect(records.single.endTime, clock.current);
      expect(records.single.duration.inMinutes, greaterThanOrEqualTo(103));
    });
  });

  group('sleep and lock', () {
    for (final (event, setPausedState) in const [
      ('willSleep', 'displayAsleep'),
      ('screensDidSleep', 'displayAsleep'),
      ('screenLocked', 'screenLocked'),
    ]) {
      test(
          '$event closes the session; a poll that sees an active screen '
          'resumes without any end event', () async {
        final tracker = makeTracker();
        await tick(tracker, advance: const Duration(milliseconds: 5130));
        final sessionStart = clock.current;
        await tick(tracker, advance: const Duration(milliseconds: 4910));
        await tick(tracker, advance: const Duration(milliseconds: 5060));
        lastInputAt = clock.current;

        clock.advance(const Duration(milliseconds: 2300));
        final pauseTime = clock.current;
        tracker.handleSystemEvent(event);
        await pumpEventQueue();

        var records = await storedUsage();
        expect(records, hasLength(1));
        // The notification marks the moment use stopped: no tail is lost.
        expect(records.single.startTime, sessionStart);
        expect(records.single.endTime, pauseTime);
        expect(tracker.currentApp, isNull);

        // Polls while the state reads locked or asleep record nothing,
        // whatever osascript says.
        if (setPausedState == 'displayAsleep') {
          displayAsleepState = true;
        } else {
          screenLockedState = true;
        }
        for (final ms in [5090, 4970, 5210]) {
          lastInputAt = clock.current;
          await tick(tracker, advance: Duration(milliseconds: ms));
        }
        expect(await storedUsage(), hasLength(1));
        expect(tracker.currentApp, isNull);

        // The matching end event never arrives (macOS held it back or the
        // sleep was cancelled): the next poll that sees an unlocked, awake
        // screen resumes recording by itself.
        screenLockedState = false;
        displayAsleepState = false;
        lastInputAt = clock.current.add(const Duration(milliseconds: 3100));
        await tick(tracker, advance: const Duration(milliseconds: 5170));
        final resumeTime = clock.current;
        expect(tracker.currentApp, 'Safari');
        await tick(tracker, advance: const Duration(milliseconds: 4850));
        frontmost = () async => okResult('Google Chrome');
        await tick(tracker, advance: const Duration(milliseconds: 5230));

        records = (await storedUsage())
          ..sort((a, b) => a.startTime.compareTo(b.startTime));
        expect(records, hasLength(2));
        expect(records[1].startTime, resumeTime);
        expect(records[0].endTime.isBefore(records[1].startTime), isTrue);
      });
    }

    test('the screen turned off by the app itself ends the session at '
        'that moment, without a word from macOS', () async {
      final tracker = makeTracker();
      await tick(tracker, advance: const Duration(milliseconds: 5080));
      final sessionStart = clock.current;
      await tick(tracker, advance: const Duration(milliseconds: 4930));
      await tick(tracker, advance: const Duration(milliseconds: 5110));
      lastInputAt = clock.current;

      // The button of the menu bar panel: pmset has just taken the command.
      clock.advance(const Duration(milliseconds: 3400));
      final off = clock.current;
      tracker.screenTurnedOff();
      await pumpEventQueue();

      var records = await storedUsage();
      expect(records, hasLength(1));
      expect(records.single.startTime, sessionStart);
      expect(records.single.endTime, off, reason: 'no tail is lost');
      expect(tracker.currentApp, isNull);
      expect(tracker.runningUsage, isEmpty);

      // Two hours with the display asleep and the same app in front, also
      // with something that would keep a screen awake.
      displayAsleepState = true;
      displaySleepPreventedState = true;
      for (var i = 0; i < 1440; i++) {
        await tick(tracker);
      }
      expect(await storedUsage(), hasLength(1));
      expect(tracker.currentApp, isNull);

      // A key wakes it.
      displayAsleepState = false;
      displaySleepPreventedState = false;
      lastInputAt = clock.current.add(const Duration(seconds: 2));
      await tick(tracker, advance: const Duration(milliseconds: 5040));
      final on = clock.current;
      expect(tracker.currentApp, 'Safari');
      await tick(tracker, advance: const Duration(milliseconds: 4960));
      frontmost = () async => okResult('Google Chrome');
      await tick(tracker, advance: const Duration(milliseconds: 5020));

      records = (await storedUsage())
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
      expect(records, hasLength(2));
      expect(records[1].startTime, on);
      final total = records.fold(
          Duration.zero, (sum, record) => sum + record.duration);
      expect(total, lessThan(const Duration(seconds: 30)),
          reason: 'not the two hours in the dark');
    });

    test('a screen that stays on after the app turned it off is recorded '
        'again by the next poll', () async {
      final tracker = makeTracker();
      await tick(tracker, advance: const Duration(milliseconds: 5050));
      await tick(tracker, advance: const Duration(milliseconds: 5010));
      lastInputAt = clock.current;

      clock.advance(const Duration(milliseconds: 1200));
      final off = clock.current;
      tracker.screenTurnedOff();
      await pumpEventQueue();
      expect(tracker.currentApp, isNull);

      // The display never reads as asleep: something woke it at once.
      lastInputAt = clock.current.add(const Duration(seconds: 1));
      await tick(tracker, advance: const Duration(milliseconds: 3800));
      final again = clock.current;
      expect(tracker.currentApp, 'Safari');
      lastInputAt = clock.current;
      await tick(tracker, advance: const Duration(milliseconds: 5000));
      frontmost = () async => okResult('Google Chrome');
      await tick(tracker, advance: const Duration(milliseconds: 5000));

      final records = (await storedUsage())
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
      expect(records, hasLength(2));
      expect(records[0].endTime, off);
      expect(records[1].startTime, again);
      expect(records[1].endTime, clock.current);
    });

    test('a lock event with no unlock event does not stop recording: '
        'an hour of typing afterwards is stored', () async {
      final tracker = makeTracker();
      await tick(tracker, advance: const Duration(milliseconds: 5110));
      await tick(tracker, advance: const Duration(milliseconds: 4940));
      lastInputAt = clock.current;

      // The lock event arrives, but no screenUnlocked ever follows, and the
      // screen state reads unlocked again right away (brief lock, or a
      // spurious event).
      clock.advance(const Duration(milliseconds: 1700));
      tracker.handleSystemEvent('screenLocked');
      await pumpEventQueue();
      expect(tracker.currentApp, isNull);

      // An hour of typing, polls every ~5 seconds with fresh input.
      DateTime? typingStart;
      final advances = [5080, 4920, 5260];
      var i = 0;
      final typingUntil = clock.current.add(const Duration(minutes: 60));
      while (clock.current.isBefore(typingUntil)) {
        lastInputAt = clock.current;
        await tick(tracker,
            advance: Duration(milliseconds: advances[i++ % advances.length]));
        typingStart ??= clock.current;
      }
      frontmost = () async => okResult('Google Chrome');
      await tick(tracker, advance: const Duration(milliseconds: 5140));

      final records = (await storedUsage())
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
      final typed = records.last;
      expect(typed.appName, 'Safari');
      expect(typed.startTime, typingStart);
      expect(typed.endTime, clock.current);
      // The hour of use is stored, not thrown away.
      expect(typed.duration.inMinutes, greaterThanOrEqualTo(59));
    });

    test('a poll that reads a locked screen closes the session even when '
        'the lock event never arrived', () async {
      final tracker = makeTracker();
      await tick(tracker, advance: const Duration(milliseconds: 5060));
      final sessionStart = clock.current;
      await tick(tracker, advance: const Duration(milliseconds: 5190));
      final lastConfirmed = clock.current;

      screenLockedState = true;
      lastInputAt = clock.current;
      await tick(tracker, advance: const Duration(milliseconds: 4980));
      expect(tracker.currentApp, isNull);

      final records = await storedUsage();
      expect(records, hasLength(1));
      expect(records.single.startTime, sessionStart);
      // Never extended into the locked stretch.
      expect(records.single.endTime, lastConfirmed);
    });

    test('same app after an unnoticed stall does not bridge the gap',
        () async {
      final tracker = makeTracker();
      await tick(tracker, advance: const Duration(milliseconds: 5040));
      final sessionStart = clock.current;
      await tick(tracker, advance: const Duration(milliseconds: 5220));
      await tick(tracker, advance: const Duration(milliseconds: 4870));
      final lastConfirmed = clock.current;

      // No sleep notification arrived, the timer simply did not run.
      lastInputAt = clock.current.add(const Duration(hours: 2));
      await tick(tracker, advance: const Duration(hours: 2, seconds: 3));
      final wakePoll = clock.current;
      expect(tracker.currentApp, 'Safari');

      await tick(tracker, advance: const Duration(milliseconds: 5110));
      frontmost = () async => okResult('Google Chrome');
      await tick(tracker, advance: const Duration(milliseconds: 4990));

      final records = (await storedUsage())
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
      expect(records, hasLength(2));
      expect(records[0].startTime, sessionStart);
      expect(records[0].endTime, lastConfirmed);
      expect(records[1].startTime, wakePoll);
      expect(records[1].endTime, clock.current);
    });
  });

  group('midnight', () {
    test('a session crossing midnight is stored as one record per day',
        () async {
      final base = morning;
      clock = FakeClock(DateTime(base.year, base.month, base.day, 23, 58, 11));
      lastInputAt = clock.current;
      final midnight = DateTime(base.year, base.month, base.day + 1);

      final tracker = makeTracker();
      await tick(tracker, advance: const Duration(milliseconds: 5080));
      final sessionStart = clock.current;
      final advances = [5100, 4950, 5300];
      var i = 0;
      while (clock.current
          .isBefore(midnight.add(const Duration(seconds: 25)))) {
        lastInputAt = clock.current;
        await tick(tracker,
            advance: Duration(milliseconds: advances[i++ % advances.length]));
      }
      frontmost = () async => okResult('Google Chrome');
      await tick(tracker, advance: const Duration(milliseconds: 5120));
      final switchTime = clock.current;

      final records = (await storedUsage())
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
      expect(records, hasLength(2));
      expect(records[0].appName, 'Safari');
      expect(records[1].appName, 'Safari');
      expect(records[0].startTime, sessionStart);
      expect(records[0].endTime, midnight);
      expect(records[1].startTime, midnight);
      expect(records[1].endTime, switchTime);
      // Each record is dated on its own day.
      expect(records[0].date.day, sessionStart.day);
      expect(records[1].date, midnight);
      // No time is lost in the split.
      expect(records[0].duration + records[1].duration,
          switchTime.difference(sessionStart));
    });

  });

  group('running usage and quitting', () {
    test('the open session is visible up to the last confirmed moment',
        () async {
      final tracker = makeTracker();
      await tracker.startTracking();
      addTearDown(tracker.stopTracking);
      await pumpEventQueue();
      final start = clock.current;
      await tick(tracker, advance: const Duration(milliseconds: 5140));
      await tick(tracker, advance: const Duration(milliseconds: 4880));
      final confirmed = clock.current;

      final running = tracker.runningUsage;
      expect(running, hasLength(1));
      expect(running.single.appName, 'Safari');
      expect(running.single.startTime, start);
      expect(running.single.endTime, confirmed);
      expect(await storedUsage(), isEmpty,
          reason: 'the open session is not stored yet; this getter is how '
              'the present is seen');
    });

    test('the open session splits at midnight like stored records', () async {
      final base = morning;
      clock = FakeClock(DateTime(base.year, base.month, base.day, 23, 58, 41));
      lastInputAt = clock.current;
      final midnight = DateTime(base.year, base.month, base.day + 1);

      final tracker = makeTracker();
      await tracker.startTracking();
      addTearDown(tracker.stopTracking);
      await pumpEventQueue();
      final start = clock.current;
      final advances = [5100, 4950, 5300];
      var i = 0;
      while (clock.current.isBefore(midnight.add(const Duration(seconds: 20)))) {
        lastInputAt = clock.current;
        await tick(tracker,
            advance: Duration(milliseconds: advances[i++ % advances.length]));
      }

      final running = tracker.runningUsage;
      expect(running, hasLength(2));
      expect(running[0].startTime, start);
      expect(running[0].endTime, midnight);
      expect(running[1].startTime, midnight);
      expect(running[1].endTime, clock.current);
      expect(running[0].date.day, start.day);
      expect(running[1].date, midnight);
    });

    test('empty while away, while locked, and while tracking is off',
        () async {
      final tracker = makeTracker();
      // Polls without startTracking: whatever they see, nothing counts as
      // running while tracking is off.
      await tick(tracker, advance: const Duration(milliseconds: 5080));
      await tick(tracker, advance: const Duration(milliseconds: 4920));
      expect(tracker.runningUsage, isEmpty);

      await tracker.startTracking();
      addTearDown(tracker.stopTracking);
      await tick(tracker, advance: const Duration(milliseconds: 5110));
      expect(tracker.runningUsage, isNotEmpty);

      // The screen locks: the session closes, nothing is running.
      screenLockedState = true;
      await tick(tracker, advance: const Duration(milliseconds: 5060));
      expect(tracker.runningUsage, isEmpty);
      screenLockedState = false;

      // Away past the threshold: same. Two sightings first, because a
      // session seen only once has no confirmed time yet.
      await tick(tracker, advance: const Duration(milliseconds: 5090));
      await tick(tracker, advance: const Duration(milliseconds: 4940));
      expect(tracker.runningUsage, isNotEmpty);
      final idleStart = clock.current;
      lastInputAt = idleStart.subtract(const Duration(minutes: 6));
      await tick(tracker, advance: const Duration(milliseconds: 5120));
      expect(tracker.runningUsage, isEmpty);
    });

    test('flushBeforeQuit stores the open session before the app ends',
        () async {
      final tracker = makeTracker();
      await tracker.startTracking();
      await pumpEventQueue();
      final start = clock.current;
      await tick(tracker, advance: const Duration(milliseconds: 5130));
      await tick(tracker, advance: const Duration(milliseconds: 4870));
      final confirmed = clock.current;

      await tracker.flushBeforeQuit();

      final records = await storedUsage();
      expect(records, hasLength(1));
      expect(records.single.appName, 'Safari');
      expect(records.single.startTime, start);
      expect(records.single.endTime, confirmed);
      expect(tracker.isTracking, isFalse);
      expect(tracker.runningUsage, isEmpty);
    });
  });

  group('ordinary use', () {
    test('switches with realistic timing stay contiguous and lose no time',
        () async {
      final tracker = makeTracker();
      final apps = ['Safari', 'Safari', 'Mail', 'Mail', 'Mail', 'Safari'];
      final advancesMs = [5090, 4940, 5280, 4910, 5330, 5060];
      final pollTimes = <DateTime>[];
      for (var i = 0; i < apps.length; i++) {
        final app = apps[i];
        frontmost = () async => okResult(app);
        lastInputAt = clock.current;
        await tick(tracker, advance: Duration(milliseconds: advancesMs[i]));
        pollTimes.add(clock.current);
      }

      final records = (await storedUsage())
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
      expect(records.map((r) => r.appName), ['Safari', 'Mail']);
      expect(records[0].startTime, pollTimes[0]);
      expect(records[0].endTime, pollTimes[2]);
      expect(records[1].startTime, pollTimes[2]);
      expect(records[1].endTime, pollTimes[5]);
      final total = records.fold(Duration.zero, (sum, r) => sum + r.duration);
      expect(total, pollTimes[5].difference(pollTimes[0]));
    });
  });
}
