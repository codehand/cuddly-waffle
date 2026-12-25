import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cuddly_waffle/services/app_clock.dart';
import 'package:cuddly_waffle/services/menu_bar_service.dart';
import 'package:cuddly_waffle/services/screen_off_service.dart';

const second = Duration(seconds: 1);

/// The third button of the menu bar panel: five seconds, then the screen
/// goes off. No test here runs the real command; each puts its own in its
/// place and counts how often it is asked for.
void main() {
  final service = ScreenOffService.instance;
  final start = DateTime(2026, 12, 25, 10, 0);

  /// The numbers of the countdowns for which macOS was asked.
  late List<int> asked;

  /// How often the tracker was told that the screen is off.
  late int told;
  late Future<ScreenOffOutcome> Function(int countdown) answer;

  setUp(() {
    asked = [];
    told = 0;
    answer = (_) async => ScreenOffOutcome.done;
    service
      ..reset()
      ..command = (countdown) {
        asked.add(countdown);
        return answer(countdown);
      }
      ..onTurnedOff = () => told++;
  });

  tearDown(() {
    service
      ..reset()
      ..command = ScreenOffService.askNative
      ..onTurnedOff = ScreenOffService.tellTracker;
  });

  // A test may not end with a timer still waiting, so whichever leaves a
  // countdown or a failure behind ends with service.reset().

  /// The time of the app passes with the time of the test.
  void followTime(WidgetTester tester) {
    final began = tester.binding.clock.now();
    AppClock.use(
      () => start.add(tester.binding.clock.now().difference(began)),
    );
    addTearDown(() => AppClock.use(null));
  }

  group('the countdown', () {
    testWidgets('shows 5, 4, 3, 2, 1, one second each, then asks macOS '
        'once', (tester) async {
      followTime(tester);
      final seen = <int?>[];
      void note() => seen.add(service.secondsLeft);
      service.addListener(note);
      addTearDown(() => service.removeListener(note));

      expect(service.secondsLeft, isNull);
      expect(service.countdown, isNull);
      service.start();
      expect(service.secondsLeft, 5);
      final number = service.countdown;
      expect(number, isNotNull);

      for (final left in [4, 3, 2, 1]) {
        await tester.pump(second);
        expect(service.secondsLeft, left);
        expect(service.countdown, number, reason: 'still the same one');
        expect(asked, isEmpty, reason: 'not before the five seconds are over');
      }
      await tester.pump(second);
      expect(service.secondsLeft, isNull);
      expect(service.countdown, isNull);
      expect(asked, [number]);
      expect(told, 1, reason: 'the tracker hears that the screen is off');
      expect(seen, [5, 4, 3, 2, 1, null]);
      expect(service.hasFailed, isFalse);

      // Nothing follows by itself.
      await tester.pump(const Duration(minutes: 1));
      expect(asked, hasLength(1));
      expect(told, 1);
    });

    testWidgets('asks nothing of macOS a moment before the five seconds are '
        'over', (tester) async {
      followTime(tester);
      service.start();
      await tester.pump(const Duration(milliseconds: 4990));
      expect(asked, isEmpty);
      expect(service.secondsLeft, 1);
      await tester.pump(const Duration(milliseconds: 10));
      expect(asked, hasLength(1));
    });

    testWidgets('a second click starts no second countdown, and does not '
        'begin the first one again', (tester) async {
      followTime(tester);
      service.start();
      final number = service.countdown;
      await tester.pump(second * 2);
      expect(service.secondsLeft, 3);

      service.start();
      service.start();
      expect(service.secondsLeft, 3, reason: 'not back to 5');
      expect(service.countdown, number, reason: 'not another one');

      await tester.pump(second * 3);
      expect(asked, [number]);
      await tester.pump(const Duration(seconds: 30));
      expect(asked, [number], reason: 'no second one was waiting');
      expect(told, 1);
    });

    testWidgets('a click while macOS is being asked starts nothing', (
      tester,
    ) async {
      followTime(tester);
      final taken = Completer<ScreenOffOutcome>();
      answer = (_) => taken.future;
      service.start();
      await tester.pump(second * 5);
      expect(asked, hasLength(1));

      service.start();
      expect(service.secondsLeft, isNull);
      await tester.pump(second * 6);
      expect(asked, hasLength(1));

      taken.complete(ScreenOffOutcome.done);
      await tester.pump();
      expect(told, 1);

      // Afterwards the button works again, with a countdown of its own.
      service.start();
      expect(service.secondsLeft, 5);
      expect(service.countdown, isNot(asked.single));
      service.reset();
    });
  });

  group('cancelling', () {
    testWidgets('leaves the screen on', (tester) async {
      followTime(tester);
      service.start();
      await tester.pump(second * 3);
      expect(service.secondsLeft, 2);

      service.cancel();
      expect(service.secondsLeft, isNull);
      expect(service.countdown, isNull);
      await tester.pump(const Duration(minutes: 1));
      expect(asked, isEmpty);
      expect(told, 0);
      expect(service.hasFailed, isFalse);
    });

    testWidgets('works in the last moment too', (tester) async {
      followTime(tester);
      service.start();
      await tester.pump(const Duration(milliseconds: 4999));
      service.cancel();
      await tester.pump(const Duration(minutes: 1));
      expect(asked, isEmpty);
    });

    testWidgets('the next click starts another countdown, from 5', (
      tester,
    ) async {
      followTime(tester);
      service.start();
      final first = service.countdown;
      await tester.pump(second * 4);
      service.cancel();

      service.start();
      expect(service.secondsLeft, 5);
      final again = service.countdown;
      expect(again, isNot(first));
      // The seconds of the first one are not counted on.
      await tester.pump(second * 4);
      expect(asked, isEmpty);
      await tester.pump(second);
      expect(asked, [again]);
    });

    testWidgets('without a countdown there is nothing to cancel', (
      tester,
    ) async {
      var changes = 0;
      void count() => changes++;
      service.addListener(count);
      addTearDown(() => service.removeListener(count));
      service.cancel();
      expect(changes, 0);
      expect(service.secondsLeft, isNull);
    });
  });

  group('a command that fails', () {
    testWidgets('is said, the tracker is not told, and the button works '
        'again', (tester) async {
      followTime(tester);
      answer = (_) async => ScreenOffOutcome.failed;
      service.start();
      await tester.pump(second * 5);
      expect(asked, hasLength(1));
      expect(service.hasFailed, isTrue);
      expect(told, 0, reason: 'the screen is still on');

      // It stays to be read, and then goes.
      await tester.pump(ScreenOffService.noticeTime - second);
      expect(service.hasFailed, isTrue);
      await tester.pump(second);
      expect(service.hasFailed, isFalse);

      answer = (_) async => ScreenOffOutcome.done;
      service.start();
      await tester.pump(second * 5);
      expect(asked, hasLength(2));
      expect(told, 1);
    });

    testWidgets('that throws is a failure too', (tester) async {
      followTime(tester);
      answer = (_) async => throw PlatformException(code: 'gone');
      service.start();
      await tester.pump(second * 5);
      expect(service.hasFailed, isTrue);
      expect(told, 0);
      service.reset();
    });

    testWidgets('that never answers is a failure after its time limit, and '
        'does not block the button for good', (tester) async {
      followTime(tester);
      answer = (_) => Completer<ScreenOffOutcome>().future;
      service.start();
      await tester.pump(second * 5);
      expect(service.hasFailed, isFalse);
      await tester.pump(ScreenOffService.answerLimit - second);
      expect(service.hasFailed, isFalse);
      await tester.pump(second);
      expect(service.hasFailed, isTrue);
      expect(told, 0);

      service.start();
      expect(service.secondsLeft, 5);
      service.reset();
    });

    testWidgets('is no longer said once the button is clicked again', (
      tester,
    ) async {
      followTime(tester);
      answer = (_) async => ScreenOffOutcome.failed;
      service.start();
      await tester.pump(second * 5);
      expect(service.hasFailed, isTrue);

      service.start();
      expect(service.hasFailed, isFalse);
      expect(service.secondsLeft, 5);
      service.cancel();
      await tester.pump(ScreenOffService.noticeTime);
      expect(service.hasFailed, isFalse);
    });
  });

  testWidgets('a screen that the native side left on is no failure: nothing '
      'is said and the tracker is not told', (tester) async {
    followTime(tester);
    answer = (_) async => ScreenOffOutcome.held;
    service.start();
    await tester.pump(second * 5);
    expect(asked, hasLength(1));
    expect(service.hasFailed, isFalse);
    expect(told, 0);
  });

  testWidgets('a countdown that was held up, as by a Mac that slept, is '
      'dropped without a word', (tester) async {
    final began = tester.binding.clock.now();
    var slept = Duration.zero;
    AppClock.use(
      () => start.add(tester.binding.clock.now().difference(began) + slept),
    );
    addTearDown(() => AppClock.use(null));

    service.start();
    await tester.pump(second * 3);
    // The lid closes: the timers stand still, the clock on the wall does not.
    slept = const Duration(minutes: 20);
    await tester.pump(second * 2);
    expect(service.secondsLeft, isNull);
    expect(asked, isEmpty, reason: 'nobody asked for a dark screen now');
    expect(service.hasFailed, isFalse);

    // A countdown that is only a little late still counts.
    service.start();
    await tester.pump(second * 3);
    slept += const Duration(seconds: 3);
    await tester.pump(second * 2);
    expect(asked, hasLength(1));
  });

  testWidgets('reset forgets a countdown and a failure, and asks macOS for '
      'nothing', (tester) async {
    followTime(tester);
    answer = (_) async => ScreenOffOutcome.failed;
    service.start();
    await tester.pump(second * 5);
    expect(service.hasFailed, isTrue);
    service.start();
    await tester.pump(second * 2);

    service.reset();
    expect(service.secondsLeft, isNull);
    expect(service.hasFailed, isFalse);
    await tester.pump(const Duration(minutes: 1));
    expect(asked, hasLength(1));
  });

  group('the answer of the native side', () {
    test('is read as it is written in ScreenOff.swift', () {
      expect(
        ScreenOffService.fromNative({'outcome': 'done'}),
        ScreenOffOutcome.done,
      );
      for (final reason in ['cancelled', 'quitting']) {
        expect(
          ScreenOffService.fromNative({'outcome': 'held', 'detail': reason}),
          ScreenOffOutcome.held,
        );
      }
      expect(
        ScreenOffService.fromNative({
          'outcome': 'failed',
          'detail': 'pmset ended with 1',
        }),
        ScreenOffOutcome.failed,
      );
    });

    test('counts as failed when it is not understood', () {
      expect(ScreenOffService.fromNative(null), ScreenOffOutcome.failed);
      expect(ScreenOffService.fromNative({}), ScreenOffOutcome.failed);
      expect(
        ScreenOffService.fromNative({'outcome': 'maybe'}),
        ScreenOffOutcome.failed,
      );
    });

    testWidgets('is asked for over the channel of the menu bar, with the '
        'number of the countdown', (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      Object? reply = {'outcome': 'done'};
      messenger.setMockMethodCallHandler(MenuBarService.channel, (call) async {
        calls.add(call);
        return reply;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(MenuBarService.channel, null),
      );

      expect(await ScreenOffService.askNative(41), ScreenOffOutcome.done);
      expect(calls.single.method, 'turnScreenOff');
      expect(calls.single.arguments, 41);

      reply = {'outcome': 'held', 'detail': 'cancelled'};
      expect(await ScreenOffService.askNative(42), ScreenOffOutcome.held);
      reply = {'outcome': 'failed', 'detail': 'pmset ended with 1'};
      expect(await ScreenOffService.askNative(43), ScreenOffOutcome.failed);
    });

    testWidgets('a native side that is not there, or gives no answer, is a '
        'failure that is said', (tester) async {
      followTime(tester);
      service.command = ScreenOffService.askNative;
      service.start();
      await tester.pump(second * 5);
      // Nobody answers on this channel here: the limit of the service ends
      // the wait, if no error does so before.
      await tester.pump(ScreenOffService.answerLimit);
      await tester.pump();
      expect(service.hasFailed, isTrue);
      expect(told, 0);
      service.reset();
    });
  });
}
