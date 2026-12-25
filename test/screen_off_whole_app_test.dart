import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/services/focus_session_service.dart';
import 'package:cuddly_waffle/services/macos_app_tracker.dart';
import 'package:cuddly_waffle/services/menu_bar_service.dart';
import 'package:cuddly_waffle/services/screen_off_service.dart';
import 'package:cuddly_waffle/services/storage_service.dart';
import 'package:cuddly_waffle/services/tray_service.dart';
import 'package:cuddly_waffle/ui/menu_bar_strings.dart';

import 'support/whole_app.dart';

const second = Duration(seconds: 1);

/// The whole app with the button of the menu bar panel that turns the screen
/// off: what is recorded of the app in front, what becomes of a focus
/// session, and what quitting does to the five seconds.
///
/// The native side is made up, and so is the Mac: "the screen is off" is a
/// flag of FakeMac that the tracker reads like the real display. Nothing
/// here runs pmset.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late DateTime start;
  var day = 0;

  /// Everything Dart sent to the native side, in order.
  late List<MethodCall> toNative;

  /// What the native side does when it is asked to turn the screen off.
  late Map<String, String> Function(WholeApp app) turnOff;

  setUp(() {
    // Later than the test before; see WholeApp.
    start = DateTime(2027, 3, ++day, 10, 0);
  });

  /// The app with Orca in front and a native side that answers. Asked to
  /// turn the screen off, it does so, unless the test says otherwise.
  Future<WholeApp> open(WidgetTester tester) async {
    WholeApp? running;
    toNative = [];
    turnOff = (app) {
      app.mac.isScreenOff = true;
      return {'outcome': 'done'};
    };
    messenger.setMockMethodCallHandler(MenuBarService.channel, (call) async {
      toNative.add(call);
      return call.method == 'turnScreenOff' ? turnOff(running!) : null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(MenuBarService.channel, null),
    );
    final app = running = await WholeApp.start(tester, at: start);
    await MenuBarService.instance.init();
    return app;
  }

  List<Map<Object?, Object?>> updates() => [
    for (final call in toNative)
      if (call.method == 'update') call.arguments as Map<Object?, Object?>,
  ];

  /// The times the native side was asked to turn the screen off.
  List<MethodCall> asked() => [
    for (final call in toNative)
      if (call.method == 'turnScreenOff') call,
  ];

  /// What is stored of the apps in front, oldest first.
  Future<List<AppUsage>> stored() async =>
      [...await StorageService.instance.getAppUsage()]
        ..sort((a, b) => a.startTime.compareTo(b.startTime));

  Duration timeIn(List<AppUsage> usage) =>
      usage.fold(Duration.zero, (sum, record) => sum + record.duration);

  /// The longest time between two records that follow each other.
  Duration longestGap(List<AppUsage> usage) {
    var longest = Duration.zero;
    for (var i = 1; i < usage.length; i++) {
      final gap = usage[i].startTime.difference(usage[i - 1].endTime);
      if (gap > longest) longest = gap;
    }
    return longest;
  }

  Set<String> appsIn(List<AppUsage> usage) => {
    for (final record in usage) record.appName,
  };

  /// The button in the panel that quits. Completes when the process would
  /// end.
  Future<void> quitFromPanel() {
    final ended = Completer<void>();
    TrayService.instance.endProcess = (_) => ended.complete();
    addTearDown(() => TrayService.instance.endProcess = exit);
    unawaited(sendFromNative('action', 'quit'));
    return ended.future;
  }

  group('what is recorded', () {
    testWidgets('the time with the screen off is not use of the app that '
        'was in front', (tester) async {
      final app = await open(tester);
      // The tracker looks every five seconds. The screen goes off between
      // two looks, more than two seconds after the last one.
      await app.pass(const Duration(minutes: 2, seconds: 2, milliseconds: 500));
      expect(MacOSAppTracker.instance.currentApp, 'Orca');

      await sendFromNative('action', 'screenOff');
      await app.pass(const Duration(seconds: 5));
      final off = app.now;
      await app.settle();
      expect(asked(), hasLength(1));
      expect(app.mac.isScreenOff, isTrue);

      // The seconds stood in the menu bar, one after another.
      final shown = <Object?>[];
      for (final update in updates()) {
        final title = update['title'];
        final isSecond = RegExp(r'^\d$').hasMatch('$title');
        if (isSecond && (shown.isEmpty || shown.last != title)) {
          shown.add(title);
        }
      }
      expect(shown, ['5', '4', '3', '2', '1']);

      // Use ends where the screen went off, not at the last look before it.
      expect(MacOSAppTracker.instance.currentApp, isNull);
      var usage = await stored();
      final before = usage.length;
      expect(appsIn(usage), {'Orca'});
      expect(off.difference(usage.last.endTime).abs(), lessThan(second));
      expect(longestGap(usage), lessThan(second));

      // Half an hour in the dark, with the same app still in front.
      await app.pass(const Duration(minutes: 30));
      expect(await stored(), hasLength(before));
      expect(MacOSAppTracker.instance.runningUsage, isEmpty);
      expect(MacOSAppTracker.instance.currentApp, isNull);

      // A key wakes the screen.
      app.mac.isScreenOff = false;
      final on = app.now;
      await app.pass(const Duration(minutes: 1));
      await app.pass(const Duration(seconds: 6), app: 'Code');
      await app.settle();

      usage = await stored();
      expect(appsIn(usage), {'Orca'});
      expect(usage.length, greaterThan(before));
      expect(usage[before].startTime.isBefore(on), isFalse);
      expect(
        usage[before].startTime.difference(on),
        lessThan(const Duration(seconds: 6)),
        reason: 'recorded again from the first look after it',
      );
      // Two minutes before and one after, not thirty-three.
      expect(
        timeIn(usage),
        greaterThan(const Duration(minutes: 2, seconds: 45)),
      );
      expect(timeIn(usage), lessThan(const Duration(minutes: 3, seconds: 20)));

      await app.close();
    });

    testWidgets('a screen that stays on although macOS took the command is '
        'recorded again by the next look', (tester) async {
      final app = await open(tester);
      // As with a display that something wakes at once.
      turnOff = (_) => {'outcome': 'done'};
      await app.pass(const Duration(minutes: 1));

      await sendFromNative('action', 'screenOff');
      await app.pass(const Duration(seconds: 5));
      await app.pass(const Duration(minutes: 1));
      await app.pass(const Duration(seconds: 6), app: 'Code');
      await app.settle();

      final usage = await stored();
      expect(appsIn(usage), {'Orca'});
      expect(
        longestGap(usage),
        lessThan(const Duration(seconds: 6)),
        reason: 'no more than one look is lost',
      );
      expect(timeIn(usage), greaterThan(const Duration(seconds: 115)));

      await app.close();
    });

    testWidgets('cancelling leaves the screen on and the record in one '
        'piece', (tester) async {
      final app = await open(tester);
      await app.pass(const Duration(minutes: 1));

      await sendFromNative('action', 'screenOff');
      await app.pass(const Duration(seconds: 4));
      expect(ScreenOffService.instance.secondsLeft, 1);
      await sendFromNative('action', 'cancelScreenOff');
      await app.pass(const Duration(minutes: 1));
      await app.pass(const Duration(seconds: 6), app: 'Code');
      await app.settle();

      expect(asked(), isEmpty);
      expect(app.mac.isScreenOff, isFalse);
      final usage = await stored();
      expect(appsIn(usage), {'Orca'});
      expect(longestGap(usage), lessThan(second));
      expect(timeIn(usage), greaterThan(const Duration(minutes: 2)));

      await app.close();
    });

    testWidgets('a command that fails is said in the panel, and use goes '
        'on', (tester) async {
      final app = await open(tester);
      turnOff = (_) => {'outcome': 'failed', 'detail': 'pmset ended with 1'};
      await app.pass(const Duration(minutes: 1));

      await sendFromNative('action', 'screenOff');
      await app.pass(const Duration(seconds: 5));
      await app.settle();

      expect(asked(), hasLength(1));
      expect(updates().last['notice'], MenuBarStrings.screenOffFailed);
      expect(
        toNative.where((call) => call.method == 'showPanel'),
        hasLength(1),
      );
      expect(MacOSAppTracker.instance.currentApp, 'Orca');

      await app.pass(const Duration(minutes: 1));
      expect(updates().last['notice'], '', reason: 'said for a while');
      await app.pass(const Duration(seconds: 6), app: 'Code');
      await app.settle();
      final usage = await stored();
      expect(appsIn(usage), {'Orca'});
      expect(longestGap(usage), lessThan(second));
      expect(timeIn(usage), greaterThan(const Duration(minutes: 2)));

      await app.close();
    });
  });

  group('a focus session', () {
    testWidgets('goes on while the screen is off, and that time is in no '
        'app', (tester) async {
      final app = await open(tester);
      final sessions = FocusSessionService.instance;
      // Orca, which is in front, counts as a distraction.
      await sessions.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 25),
        blockedApps: ['Orca'],
      );
      final began = app.now;
      await app.pass(const Duration(minutes: 2));

      await sendFromNative('action', 'screenOff');
      await app.pass(const Duration(seconds: 5));
      final off = app.now;
      expect(asked(), hasLength(1));
      await app.pass(const Duration(minutes: 10));

      // Only the screen is off: the session runs, and its clock with it.
      var session = sessions.currentSession!;
      expect(session.isActive, isTrue);
      expect(session.pausedDuration, Duration.zero);
      expect(
        sessionRemaining(session, app.now),
        const Duration(minutes: 25) - app.now.difference(began),
      );
      expect(updates().last['running'], isTrue);
      expect('${updates().last['title']}', matches(RegExp(r'^1[23]:\d\d$')));

      app.mac.isScreenOff = false;
      final on = app.now;
      await app.pass(const Duration(minutes: 1));

      session = sessions.currentSession!;
      expect(session.isActive, isTrue);
      expect(
        session.distractionCount,
        1,
        reason: 'the same app before and after is one distraction',
      );
      // Two minutes before and one after, not thirteen.
      expect(session.distractedTime, greaterThan(const Duration(minutes: 2)));
      expect(
        session.distractedTime,
        lessThan(const Duration(minutes: 3, seconds: 15)),
      );
      // And on the strip of the session no visit lies over the dark time.
      expect(session.distractions, hasLength(2));
      expect(session.distractions.first.end.isAfter(off), isFalse);
      expect(session.distractions.last.start.isBefore(on), isFalse);

      await app.close();
    });

    testWidgets('ends at its time with the screen still off', (tester) async {
      final app = await open(tester);
      final sessions = FocusSessionService.instance;
      await sessions.startFocusSession(
        type: FocusType.work,
        targetDuration: const Duration(minutes: 25),
      );
      final began = app.now;
      await app.pass(const Duration(minutes: 20));

      await sendFromNative('action', 'screenOff');
      await app.pass(const Duration(seconds: 5));
      expect(app.mac.isScreenOff, isTrue);
      expect(sessions.currentSession, isNotNull);
      await app.pass(const Duration(minutes: 5, seconds: 10));

      expect(sessions.currentSession, isNull);
      final session = (await sessions.getFocusSessions()).single;
      expect(session.isCompleted, isTrue);
      expect(session.pausedDuration, Duration.zero);
      final length = session.endTime!.difference(began);
      expect(length, greaterThanOrEqualTo(const Duration(minutes: 25)));
      expect(length, lessThan(const Duration(minutes: 25, seconds: 11)));
      expect(session.actualFocusTime, length);

      await app.close();
    });
  });

  for (final (name, quit) in [
    ('Cmd+Q, logout or shutdown', quitLikeMacOS),
    ('the button that quits', quitFromPanel),
  ]) {
    testWidgets('$name in the five seconds leaves the screen on', (
      tester,
    ) async {
      final app = await open(tester);
      await app.pass(const Duration(seconds: 30));

      await sendFromNative('action', 'screenOff');
      await app.pass(const Duration(seconds: 3));
      expect(ScreenOffService.instance.secondsLeft, 2);

      var isDone = false;
      unawaited(quit().then((_) => isDone = true));
      for (var i = 0; i < 60 && !isDone; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(isDone, isTrue, reason: 'still storing');
      expect(ScreenOffService.instance.secondsLeft, isNull);
      expect(updates().last['screenOffCountdown'], isNull);

      // What is left of the process may take longer than the two seconds
      // that were left: the screen stays on all the same.
      await app.pass(const Duration(seconds: 10));
      expect(asked(), isEmpty);
      expect(app.mac.isScreenOff, isFalse);

      await app.close();
    });
  }
}
