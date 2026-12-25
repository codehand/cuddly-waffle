import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/models/input_activity.dart';
import 'package:cuddly_waffle/services/background_apps_service.dart';
import 'package:cuddly_waffle/services/focus_session_service.dart';
import 'package:cuddly_waffle/services/input_activity_service.dart';
import 'package:cuddly_waffle/services/menu_bar_service.dart';
import 'package:cuddly_waffle/services/storage_service.dart';
import 'package:cuddly_waffle/services/tray_service.dart';
import 'package:cuddly_waffle/ui/background_model.dart';

import 'support/whole_app.dart';

const second = Duration(seconds: 1);

/// The whole app, ended the ways it is really ended. What counts is only what
/// stands in storage afterwards.
void main() {
  late Directory folder;
  late DateTime start;
  var day = 0;

  /// Stands in for the native process list; null hangs forever.
  Future<List<ProcessSample>?> Function()? processes;

  setUp(() {
    // Later than the test before; see WholeApp.
    start = DateTime(2027, 2, ++day, 10, 0);
    folder = Directory.systemTemp.createTempSync('before_quit_test');
    processes = () async => [
      const ProcessSample(
        pid: 860,
        start: 1000,
        path: '/Applications/OrbStack.app/Contents/MacOS/OrbStack',
        cpu: Duration(minutes: 1),
        memory: 1000,
        bundlePath: '/Applications/OrbStack.app',
        bundleId: 'dev.kdrag0n.MacVirt',
        bundleName: 'OrbStack',
      ),
    ];
    BackgroundAppsService.useForTesting(
      BackgroundAppsService.forTesting(
        sampler: () => processes!(),
        folder: folder,
      ),
    );
  });

  tearDown(() {
    BackgroundAppsService.useForTesting(null);
    folder.deleteSync(recursive: true);
  });

  /// The button in the panel. Completes when the process would end.
  Future<void> quitFromPanel() {
    final ended = Completer<void>();
    TrayService.instance.endProcess = (_) => ended.complete();
    addTearDown(() => TrayService.instance.endProcess = exit);
    unawaited(sendFromNative('action', 'quit'));
    return ended.future;
  }

  /// Waits for [quitting] in the time of the test and says how long it took.
  Future<Duration> timeOf(WidgetTester tester, Future<void> quitting) async {
    var isDone = false;
    unawaited(quitting.then((_) => isDone = true));
    const step = Duration(milliseconds: 50);
    var passed = Duration.zero;
    await tester.pump();
    while (!isDone) {
      expect(passed, lessThan(const Duration(seconds: 5)), reason: 'hangs');
      await tester.pump(step);
      passed += step;
    }
    return passed;
  }

  /// The figures of Orca as they stand in storage.
  Future<InputTotals> storedInput() async {
    final date = DateTime(start.year, start.month, start.day);
    final stored = await StorageService.instance.getData(
      InputActivityService.keyOf(date),
    );
    return stored == null
        ? InputTotals.zero
        : DayInput.fromJson(date, stored).ofApp('Orca');
  }

  /// The milliseconds that OrbStack ran, as they stand in the file.
  int storedBackground() {
    final file = folder.listSync().whereType<File>().single;
    final day = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final apps = day['apps'] as Map<String, dynamic>;
    return (apps['/Applications/OrbStack.app'] as Map)['running'] as int;
  }

  /// The app right after the write of a minute, with 10 more key presses:
  /// most of them added up in memory, the last ones since the last poll and
  /// so still waiting on the native side.
  Future<WholeApp> startTyping(WidgetTester tester) async {
    final app = await WholeApp.start(tester, at: start);
    // Not awaited: no native side answers here.
    unawaited(MenuBarService.instance.init());
    // One key, so that there is something to write after the first minute.
    app.input.keys(app.now.add(const Duration(seconds: 5)));
    await app.passUntil(start.add(const Duration(seconds: 67)));
    app.input.typing(app.now, const Duration(seconds: 10));
    await app.pass(const Duration(seconds: 11));
    expect((await storedInput()).keyPresses, 1, reason: 'not yet written');
    return app;
  }

  for (final (name, quit) in [
    ('Cmd+Q, logout or shutdown', quitLikeMacOS),
    ('the button in the panel', quitFromPanel),
  ]) {
    testWidgets('$name stores everything of the last minute', (tester) async {
      final app = await startTyping(tester);
      await FocusSessionService.instance.startFocusSession(
        type: FocusType.study,
        targetDuration: const Duration(minutes: 45),
      );
      await app.pass(const Duration(seconds: 25));
      app.input.typing(app.now, const Duration(seconds: 3));
      await app.pass(const Duration(seconds: 4));
      expect((await storedInput()).keyPresses, 1, reason: 'not yet written');

      final took = await timeOf(tester, quit());
      final ended = app.now;

      expect(took, lessThan(second));
      final input = await storedInput();
      expect(input.keyPresses, 14);
      expect(input.keyboardTime, const Duration(seconds: 14));
      final usage = await StorageService.instance.getAppUsage();
      expect(usage.last.appName, 'Orca');
      expect(ended.difference(usage.last.endTime), lessThan(second));
      expect(
        storedBackground(),
        closeTo(ended.difference(start).inMilliseconds, 1000),
      );
      final session =
          (await FocusSessionService.instance.getFocusSessions()).single;
      expect(session.actualFocusTime, const Duration(seconds: 20));
      expect(session.endTime, isNull, reason: 'nobody ended it');

      await app.close();
    });

    testWidgets('$name: a part that hangs costs only itself', (tester) async {
      final app = await startTyping(tester);
      processes = () => Completer<List<ProcessSample>?>().future;

      expect(
        await timeOf(tester, quit()),
        lessThan(const Duration(milliseconds: 1800)),
        reason: 'AppDelegate waits for two seconds',
      );
      expect((await storedInput()).keyPresses, 11);
      expect(await StorageService.instance.getAppUsage(), hasLength(1));

      await app.close();
    });

    testWidgets('$name: a part that fails costs only itself', (tester) async {
      final app = await startTyping(tester);
      await StorageService.instance.saveData('focus_sessions', 'damaged');
      unawaited(
        FocusSessionService.instance
            .startFocusSession(type: FocusType.study)
            .then((_) {}, onError: (_) {}),
      );
      await tester.pump();
      expect(FocusSessionService.instance.currentSession, isNotNull);

      expect(await timeOf(tester, quit()), lessThan(second));
      expect((await storedInput()).keyPresses, 11);
      expect(await StorageService.instance.getAppUsage(), hasLength(1));

      await app.close();
    });
  }

  // An isolate of the Volume tab may be held where macOS waits for an answer
  // of its owner, and ending the process could hang on it. So the native
  // side is told to end it within seconds (QuitDeadline.swift), and only
  // once nothing is left to store.
  testWidgets('the button in the panel announces the end to the native '
      'side only when everything is stored', (tester) async {
    final app = await startTyping(tester);
    final order = <String>[];
    var keysWhenAnnounced = -1;
    final tray = TrayService.instance;
    tray.announceEnd = () async {
      keysWhenAnnounced = (await storedInput()).keyPresses;
      order.add('announced');
    };
    addTearDown(() => tray.announceEnd = MenuBarService.announceEnd);
    tray.endProcess = (_) => order.add('ended');
    addTearDown(() => tray.endProcess = exit);

    unawaited(sendFromNative('action', 'quit'));
    for (var i = 0; i < 20 && order.length < 2; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(order, ['announced', 'ended']);
    expect(keysWhenAnnounced, 11, reason: 'stored before the clock starts');

    await app.close();
  });

  group('announcing the end', () {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    /// What the native side would do with the messages of the menu bar.
    void native(Future<Object?>? Function(MethodCall call) answer) {
      messenger.setMockMethodCallHandler(MenuBarService.channel, answer);
      addTearDown(
        () => messenger.setMockMethodCallHandler(MenuBarService.channel, null),
      );
    }

    testWidgets('asks the native side to start its clock', (tester) async {
      final calls = <String>[];
      native((call) async {
        calls.add(call.method);
        return null;
      });
      await MenuBarService.announceEnd();
      expect(calls, ['quitting']);
    });

    testWidgets('does not wait for a native side that does not answer, and '
        'does not mind one that fails', (tester) async {
      native((call) => Completer<Object?>().future);
      var isDone = false;
      unawaited(MenuBarService.announceEnd().then((_) => isDone = true));
      await tester.pump(
        MenuBarService.announceLimit - const Duration(milliseconds: 1),
      );
      expect(isDone, isFalse);
      await tester.pump(const Duration(milliseconds: 2));
      expect(isDone, isTrue);

      native((call) async => throw PlatformException(code: 'gone'));
      await MenuBarService.announceEnd();
    });
  });

  testWidgets('without an answer from the native side, what is added up is '
      'stored', (tester) async {
    final app = await startTyping(tester);
    app.mac.isSamplerStuck = true;

    expect(await timeOf(tester, quitLikeMacOS()), lessThan(second));
    expect(
      (await storedInput()).keyPresses,
      allOf(greaterThan(1), lessThan(11)),
    );

    app.mac.isSamplerStuck = false;
    await app.close();
  });

  testWidgets('nothing typed at the lock screen is counted on the way out', (
    tester,
  ) async {
    final app = await startTyping(tester);
    app.input.lock(app.now);
    app.input.typing(app.now, const Duration(seconds: 3));
    await app.pass(const Duration(seconds: 4));

    await timeOf(tester, quitLikeMacOS());
    expect((await storedInput()).keyPresses, 11);

    await app.close();
  });
}
