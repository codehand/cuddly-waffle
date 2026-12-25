import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';
import 'package:cuddly_waffle/i18n/language.dart';
import 'package:cuddly_waffle/main.dart';
import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/services/app_clock.dart';
import 'package:cuddly_waffle/services/daily_reset_service.dart';
import 'package:cuddly_waffle/services/focus_session_service.dart';
import 'package:cuddly_waffle/services/input_activity_service.dart';
import 'package:cuddly_waffle/services/macos_app_tracker.dart';
import 'package:cuddly_waffle/services/menu_bar_service.dart';
import 'package:cuddly_waffle/services/notification_service.dart';
import 'package:cuddly_waffle/services/storage_service.dart';
import 'package:cuddly_waffle/ui/day_controller.dart';
import 'package:cuddly_waffle/ui/day_view.dart';
import 'package:cuddly_waffle/ui/focus_controller.dart';
import 'package:cuddly_waffle/ui/shell.dart';
import 'package:cuddly_waffle/ui/shell_header.dart';

import 'fake_input.dart';
import 'fake_mac.dart';
import 'fake_notifications.dart';
import 'storage.dart';

/// A message of the native side, over the channel and through the handler
/// that the app itself has registered. Completes with its answer.
Future<void> sendFromNative(String method, [Object? arguments]) {
  final answered = Completer<void>();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        'brainrot/menu_bar',
        const StandardMethodCodec().encodeMethodCall(
          MethodCall(method, arguments),
        ),
        (reply) {
          // Throws on an error, and null means that nobody listens.
          const StandardMethodCodec().decodeEnvelope(reply!);
          answered.complete();
        },
      );
  return answered.future;
}

/// AppDelegate.applicationShouldTerminate, which waits for the answer.
Future<void> quitLikeMacOS() => sendFromNative('flush');

/// The real app, from CuddlyWaffleApp down, in a world under control: the Mac
/// it watches, Notification Center, the stored data, and the time.
///
/// Time passes with [pass]; every timer of the app runs as it would.
///
/// Services keep some memory between tests, such as the last reminder. Give
/// each test in a file a later [start] than the one before.
class WholeApp {
  WholeApp._(this.tester);

  final WidgetTester tester;
  final FakeMac mac = FakeMac(front: 'Orca');
  final FakeSystem notificationCenter = FakeSystem()
    ..enabled = true
    ..promptAnswer = true;

  /// With [isLocked] the screen is locked from the start, and without
  /// [isAllowed] macOS does not let the app see what is in front, as on the
  /// first day after installing. Either way today gets no records.
  static Future<WholeApp> start(
    WidgetTester tester, {
    required DateTime at,
    List<AppUsage> records = const [],
    Map<String, Object?> stored = const {},
    DateTime? lastReset,
    Size size = const Size(1000, 700),
    bool isLocked = false,
    bool isAllowed = true,
  }) async {
    SharedPreferences.setMockInitialValues({
      'last_reset_date': (lastReset ?? at).toIso8601String(),
    });
    await clearStorage();
    final storage = StorageService.instance;
    await storage.saveAppUsage(records);
    for (final MapEntry(:key, :value) in stored.entries) {
      await storage.saveData(key, value);
    }
    return _open(tester, at, size, isLocked: isLocked, isAllowed: isAllowed);
  }

  /// Starts with everything that is stored on a Mac. The screen is locked, so
  /// that no time is added to it.
  ///
  /// Only as the first use of the store in a file: services keep the store
  /// they once opened.
  static Future<WholeApp> startWith(
    WidgetTester tester,
    Map<String, Object> preferences, {
    required DateTime at,
    Size size = const Size(1000, 700),
  }) {
    SharedPreferences.setMockInitialValues(preferences);
    return _open(tester, at, size, isLocked: true);
  }

  /// Starts again after [quit], with everything that was stored.
  static Future<WholeApp> reopen(
    WidgetTester tester, {
    required DateTime at,
    Size size = const Size(1000, 700),
  }) => _open(tester, at, size);

  static Future<WholeApp> _open(
    WidgetTester tester,
    DateTime at,
    Size size, {
    bool isLocked = false,
    bool isAllowed = true,
  }) async {
    final app = WholeApp._(tester)
      ..mac.isLocked = isLocked
      ..mac.isAllowed = isAllowed;
    final began = tester.binding.clock.now();
    AppClock.use(() => at.add(tester.binding.clock.now().difference(began)));

    // Left over when the test before failed.
    FocusSessionService.instance.discardAll();
    FocusUiController.instance.forgetAll();
    app.mac.install();
    DailyResetService.resetInstanceForTesting();
    NotificationService.useForTesting(
      NotificationService.forTesting(
        system: app.notificationCenter,
        runningUsage: () => MacOSAppTracker.instance.runningUsage,
      ),
    );

    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await Language.instance.load();
    await tester.pumpWidget(const CuddlyWaffleApp());
    await app.settle();
    return app;
  }

  /// Closes the app. A timer that is left over fails the test.
  Future<void> close() async {
    FocusSessionService.instance.discardAll();
    FocusUiController.instance.forgetAll();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    DailyResetService.resetInstanceForTesting();
    NotificationService.useForTesting(null);
    MacOSAppTracker.useForTesting(null);
    InputActivityService.useForTesting(null);
    AppClock.use(null);
  }

  /// Ends the app like Cmd+Q: macOS lets it store everything, then it is gone.
  Future<void> quit() async {
    // Not awaited: no native side answers here.
    unawaited(MenuBarService.instance.init());
    var isDone = false;
    unawaited(quitLikeMacOS().then((_) => isDone = true));
    await settle();
    expect(isDone, isTrue, reason: 'still storing');
    await close();
  }

  DateTime get now => AppClock.now();

  /// Lets everything that has begun finish, in less than a second.
  Future<void> settle() async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// The keyboard and mouse of the fake Mac.
  FakeInputSampler get input => mac.input;

  /// Time passes, with [app] in front if given.
  Future<void> pass(Duration time, {String? app}) async {
    if (app != null) mac.front = app;
    await tester.pump(time);
  }

  Future<void> passUntil(DateTime time) => pass(time.difference(now));

  /// Lets the views load what has happened.
  Future<void> refresh() async {
    shell.today.refresh();
    await settle();
  }

  WindowListener get _window =>
      tester.state(find.byType(AppShell)) as WindowListener;

  /// Another window comes to the front.
  void leaveWindow() => _window.onWindowBlur();
  void returnToWindow() => _window.onWindowFocus();

  ShellAccess get shell =>
      AppShell.of(tester.element(find.byType(ShellHeader)));

  /// What the open Day view shows.
  DayData get day => tester.widget<DayView>(find.byType(DayView)).data!;

  /// Presses a button of the header.
  Future<void> go(String label) async {
    await tester.tap(
      find.descendant(of: find.byType(ShellHeader), matching: find.text(label)),
    );
    await settle();
  }

  Future<void> tap(Finder what) async {
    await tester.ensureVisible(what);
    await tester.pump();
    await tester.tap(what);
    await settle();
  }

  /// Titles of everything sent to Notification Center so far.
  List<String> get notifications => [
    for (final shown in notificationCenter.shown) shown.$2,
  ];
}
