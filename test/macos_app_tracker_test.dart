import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/services/app_clock.dart';
import 'package:cuddly_waffle/services/macos_app_tracker.dart';
import 'package:cuddly_waffle/services/storage_service.dart';

/// Controllable clock injected into the tracker.
class FakeClock {
  FakeClock(this.current);
  DateTime current;
  void advance(Duration d) => current = current.add(d);
}

ProcessResult okResult(String appName) => ProcessResult(0, 0, '$appName\n', '');
ProcessResult errResult(String stderr) => ProcessResult(0, 1, '', stderr);

const String permissionDeniedStderr =
    'execution error: Not authorized to send Apple events to System Events. (-1743)';
const String transientStderr =
    'execution error: System Events got an error: Connection is invalid. (-609)';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeClock clock;

  /// The handler for the next frontmost-app osascript call; tests replace it
  /// step by step. Path lookups are answered with a fixed path.
  late Future<ProcessResult> Function() frontmost;
  late int frontmostCalls;

  Future<ProcessResult> fakeRunProcess(String executable, List<String> arguments) {
    if (arguments.join(' ').contains('POSIX path')) {
      return Future.value(ProcessResult(0, 0, '/Applications/Test.app\n', ''));
    }
    frontmostCalls++;
    return frontmost();
  }

  MacOSAppTracker makeTracker({Duration? appleScriptTimeout}) {
    return MacOSAppTracker.forTesting(
      runProcess: fakeRunProcess,
      now: () => clock.current,
      appleScriptTimeout: appleScriptTimeout,
    );
  }

  Future<List<AppUsage>> storedUsage() => StorageService.instance.getAppUsage();

  /// Advances the clock and runs one poll, like the 5-second timer would.
  Future<void> tick(MacOSAppTracker tracker,
      {Duration advance = const Duration(seconds: 5)}) async {
    clock.advance(advance);
    await tracker.pollOnce();
    await pumpEventQueue();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.instance.saveAppUsage([]);
    // A morning, never the real time: a session that crosses midnight is
    // stored as one record per day, so a test run in the last minute of a
    // day would find a record too many. Whole milliseconds only: stored
    // times round-trip through millisecondsSinceEpoch.
    clock = FakeClock(DateTime(2026, 12, 24, 10));
    // clearOldData takes its 30-day cutoff from the app's clock, not from
    // the tracker's, so that one shows the same day.
    AppClock.use(() => clock.current);
    frontmostCalls = 0;
    frontmost = () async => errResult(transientStderr);
  });

  tearDown(() => AppClock.use(null));

  group('permission error classification', () {
    test('recognises missing Automation and Accessibility permission', () {
      expect(MacOSAppTracker.isPermissionError(permissionDeniedStderr), isTrue);
      expect(
        MacOSAppTracker.isPermissionError(
            'osascript is not allowed assistive access. (-25211)'),
        isTrue,
      );
      expect(
        MacOSAppTracker.isPermissionError(
            'execution error: Not authorised to send Apple events to System Events. (-1743)'),
        isTrue,
      );
    });

    test('treats other errors as not permission related', () {
      expect(MacOSAppTracker.isPermissionError(transientStderr), isFalse);
      expect(MacOSAppTracker.isPermissionError(''), isFalse);
      expect(
        MacOSAppTracker.isPermissionError(
            'execution error: Application is not running. (-600)'),
        isFalse,
      );
    });
  });

  group('when the frontmost app cannot be read', () {
    test('stores nothing instead of a guessed or demo name', () async {
      final tracker = makeTracker();
      frontmost = () async => errResult(transientStderr);

      for (var i = 0; i < 6; i++) {
        await tick(tracker);
      }

      expect(await storedUsage(), isEmpty);
      expect(tracker.currentApp, isNull);
      expect(tracker.isPermissionMissing, isFalse);
    });

    test('never stores names containing "Detected via" or "Demo"', () async {
      final tracker = makeTracker();

      frontmost = () async => okResult('Safari');
      await tick(tracker);
      frontmost = () async => errResult(transientStderr);
      await tick(tracker);
      frontmost = () async => okResult('Safari');
      await tick(tracker);
      frontmost = () async => okResult('Google Chrome');
      await tick(tracker);
      await tick(tracker);
      frontmost = () async => errResult(permissionDeniedStderr);
      await tick(tracker);

      final records = await storedUsage();
      expect(records, isNotEmpty);
      for (final record in records) {
        expect(record.appName, isNot(contains('Detected via')));
        expect(record.appName, isNot(contains('Demo')));
        expect(['Safari', 'Google Chrome'], contains(record.appName));
      }
    });
  });

  group('session survival and closing', () {
    test('a single failed call does not end the current session', () async {
      final tracker = makeTracker();
      final t0 = clock.current.add(const Duration(seconds: 5));

      frontmost = () async => okResult('Safari');
      await tick(tracker); // t0: session starts
      await tick(tracker); // t0+5: confirmed
      frontmost = () async => errResult(transientStderr);
      await tick(tracker); // t0+10: one failure, session survives
      frontmost = () async => okResult('Safari');
      await tick(tracker); // t0+15: confirmed again
      frontmost = () async => okResult('Google Chrome');
      await tick(tracker); // t0+20: switch closes the Safari session

      final records = await storedUsage();
      expect(records, hasLength(1));
      expect(records.single.appName, 'Safari');
      expect(records.single.startTime, t0);
      // The poll before the switch succeeded, so the session runs right up
      // to where the Chrome session starts.
      expect(records.single.endTime, t0.add(const Duration(seconds: 20)));
      expect(tracker.currentApp, 'Google Chrome');
    });

    test('a single call slower than the timeout does not end the session',
        () async {
      final tracker =
          makeTracker(appleScriptTimeout: const Duration(milliseconds: 30));
      final t0 = clock.current.add(const Duration(seconds: 5));

      frontmost = () async => okResult('Safari');
      await tick(tracker); // t0
      await tick(tracker); // t0+5
      frontmost = () => Future.delayed(
          const Duration(milliseconds: 120), () => okResult('Safari'));
      await tick(tracker); // t0+10: slower than the timeout
      frontmost = () async => okResult('Safari');
      await tick(tracker); // t0+15
      frontmost = () async => okResult('Google Chrome');
      await tick(tracker); // t0+20: switch closes the Safari session

      final records = await storedUsage();
      expect(records, hasLength(1));
      expect(records.single.appName, 'Safari');
      expect(records.single.startTime, t0);
      expect(records.single.endTime, t0.add(const Duration(seconds: 20)));
    });

    test('after the grace period the session closes at the last confirmed time',
        () async {
      final tracker = makeTracker();
      final t0 = clock.current.add(const Duration(seconds: 5));

      frontmost = () async => okResult('Safari');
      await tick(tracker); // t0
      await tick(tracker); // t0+5
      await tick(tracker); // t0+10: last confirmation
      frontmost = () async => errResult(transientStderr);
      await tick(tracker); // t0+15: gap 5s, survives
      await tick(tracker); // t0+20: gap 10s, survives
      await tick(tracker); // t0+25: gap 15s, survives
      await tick(tracker); // t0+30: gap 20s > 15s, closes

      final records = await storedUsage();
      expect(records, hasLength(1));
      expect(records.single.appName, 'Safari');
      expect(records.single.startTime, t0);
      expect(records.single.endTime, t0.add(const Duration(seconds: 10)));
      expect(tracker.currentApp, isNull);
    });

    test('no two stored records overlap in time', () async {
      final tracker = makeTracker();

      frontmost = () async => okResult('Safari');
      await tick(tracker);
      await tick(tracker);
      frontmost = () async => errResult(transientStderr);
      await tick(tracker);
      frontmost = () async => okResult('Google Chrome');
      await tick(tracker);
      await tick(tracker);
      frontmost = () async => errResult(transientStderr);
      await tick(tracker);
      await tick(tracker);
      await tick(tracker);
      await tick(tracker); // gap exceeds grace period, Chrome closes
      frontmost = () async => okResult('Safari');
      await tick(tracker);
      await tick(tracker);
      frontmost = () async => errResult(permissionDeniedStderr);
      await tick(tracker); // permission denial closes the last session

      final records = (await storedUsage())
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
      expect(records, hasLength(3));
      for (var i = 0; i < records.length - 1; i++) {
        expect(
          records[i].endTime.isAfter(records[i + 1].startTime),
          isFalse,
          reason:
              '${records[i].appName} ends after ${records[i + 1].appName} starts',
        );
      }
      for (final record in records) {
        expect(record.endTime.isBefore(record.startTime), isFalse);
      }
    });
  });

  group('contiguous sessions', () {
    test('normal switches with realistic latency leave no gaps and lose no time',
        () async {
      final tracker = makeTracker();
      final apps = [
        'Safari', 'Safari',
        'Google Chrome', 'Google Chrome', 'Google Chrome',
        'Mail', 'Mail',
        'Safari',
      ];
      final advancesMs = [5120, 4930, 5310, 4870, 5200, 5050, 5400, 4900];
      final pollTimes = <DateTime>[];
      for (var i = 0; i < apps.length; i++) {
        final app = apps[i];
        frontmost = () async => okResult(app);
        await tick(tracker, advance: Duration(milliseconds: advancesMs[i]));
        pollTimes.add(clock.current);
      }

      final records = (await storedUsage())
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
      expect(records.map((r) => r.appName),
          ['Safari', 'Google Chrome', 'Mail']);
      // Each session ends exactly where the next one starts.
      expect(records[0].startTime, pollTimes[0]);
      expect(records[0].endTime, pollTimes[2]);
      expect(records[1].startTime, pollTimes[2]);
      expect(records[1].endTime, pollTimes[5]);
      expect(records[2].startTime, pollTimes[5]);
      expect(records[2].endTime, pollTimes[7]);
      // The stored total is the whole elapsed time, apart from the session
      // still open (the final Safari one).
      final total =
          records.fold(Duration.zero, (sum, r) => sum + r.duration);
      expect(total, pollTimes[7].difference(pollTimes[0]));
    });

    test('an app seen by exactly two polls under 5 seconds apart is stored',
        () async {
      final tracker = makeTracker();
      frontmost = () async => okResult('Safari');
      await tick(tracker);
      await tick(tracker);
      frontmost = () async => okResult('Postman');
      await tick(tracker, advance: const Duration(milliseconds: 4950));
      final postmanStart = clock.current;
      await tick(tracker, advance: const Duration(milliseconds: 4900));
      frontmost = () async => okResult('Google Chrome');
      await tick(tracker, advance: const Duration(milliseconds: 4950));
      final chromeStart = clock.current;

      final postman = (await storedUsage())
          .where((r) => r.appName == 'Postman')
          .toList();
      expect(postman, hasLength(1));
      expect(postman.single.startTime, postmanStart);
      expect(postman.single.endTime, chromeStart);
      expect(postman.single.duration, const Duration(milliseconds: 9850));
    });

    test('a failed poll between two apps leaves the gap unattributed',
        () async {
      final tracker = makeTracker();
      frontmost = () async => okResult('Safari');
      await tick(tracker, advance: const Duration(milliseconds: 5100));
      await tick(tracker, advance: const Duration(milliseconds: 5200));
      final lastSafariConfirmation = clock.current;
      frontmost = () async => errResult(transientStderr);
      await tick(tracker, advance: const Duration(milliseconds: 5150));
      frontmost = () async => okResult('Google Chrome');
      await tick(tracker, advance: const Duration(milliseconds: 5050));
      final chromeStart = clock.current;

      final records = await storedUsage();
      expect(records, hasLength(1));
      expect(records.single.appName, 'Safari');
      expect(records.single.endTime, lastSafariConfirmation);
      expect(chromeStart.difference(lastSafariConfirmation),
          const Duration(milliseconds: 10200));
      expect(tracker.currentApp, 'Google Chrome');
    });

    test('stopTracking loses no time after a successful poll', () async {
      final tracker = makeTracker();
      frontmost = () async => okResult('Safari');
      await tracker.startTracking();
      await pumpEventQueue();
      final start = clock.current;
      await tick(tracker, advance: const Duration(milliseconds: 5100));
      await tick(tracker, advance: const Duration(milliseconds: 4900));
      clock.advance(const Duration(milliseconds: 1800));
      tracker.stopTracking();
      await pumpEventQueue();

      final records = await storedUsage();
      expect(records, hasLength(1));
      expect(records.single.appName, 'Safari');
      expect(records.single.startTime, start);
      expect(records.single.endTime, clock.current);
    });

    test('refreshTodayData loses no time after a successful poll', () async {
      final tracker = makeTracker();
      frontmost = () async => okResult('Safari');
      await tick(tracker);
      final start = clock.current;
      await tick(tracker, advance: const Duration(milliseconds: 5150));
      clock.advance(const Duration(milliseconds: 2100));
      await tracker.refreshTodayData();
      await pumpEventQueue();
      final refreshTime = clock.current;

      var records = await storedUsage();
      expect(records, hasLength(1));
      expect(records.single.startTime, start);
      expect(records.single.endTime, refreshTime);

      // The session continues from the refresh point with no gap.
      frontmost = () async => okResult('Google Chrome');
      await tick(tracker, advance: const Duration(milliseconds: 5050));
      final chromeStart = clock.current;
      records = (await storedUsage())
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
      expect(records, hasLength(2));
      expect(records[1].appName, 'Safari');
      expect(records[1].startTime, refreshTime);
      expect(records[1].endTime, chromeStart);
    });
  });

  group('missing permission', () {
    test('sets the flag, closes the session at the last confirmed time, '
        'and clears once access works again', () async {
      final tracker = makeTracker();
      final t0 = clock.current.add(const Duration(seconds: 5));

      frontmost = () async => okResult('Safari');
      await tick(tracker); // t0
      await tick(tracker); // t0+5
      frontmost = () async => errResult(permissionDeniedStderr);
      await tick(tracker); // t0+10: permission denied

      expect(tracker.isPermissionMissing, isTrue);
      expect(tracker.currentApp, isNull);
      final records = await storedUsage();
      expect(records, hasLength(1));
      expect(records.single.endTime, t0.add(const Duration(seconds: 5)));

      frontmost = () async => okResult('Safari');
      await tick(tracker);

      expect(tracker.isPermissionMissing, isFalse);
      expect(tracker.currentApp, 'Safari');
    });
  });

  group('poll scheduling', () {
    test('does not run two polls at once', () async {
      final tracker = makeTracker();
      final completer = Completer<ProcessResult>();
      frontmost = () => completer.future;

      final first = tracker.pollOnce();
      final second = tracker.pollOnce();
      // Let the first poll reach its osascript call (it reads the activity
      // state first); the second poll must already have bailed out.
      await pumpEventQueue();
      expect(frontmostCalls, 1);

      completer.complete(okResult('Safari'));
      await first;
      await second;
      await pumpEventQueue();

      expect(tracker.currentApp, 'Safari');
      expect(frontmostCalls, 1);
    });
  });
}
