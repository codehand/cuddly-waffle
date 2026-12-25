import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cuddly_waffle/services/app_clock.dart';
import 'package:cuddly_waffle/services/menu_bar_service.dart';
import 'package:cuddly_waffle/services/screen_off_service.dart';
import 'package:cuddly_waffle/ui/menu_bar_strings.dart';

import 'support/whole_app.dart' show sendFromNative;

const second = Duration(seconds: 1);

/// The button of the menu bar panel that turns the screen off, as the native
/// side sees it: clicks go in as actions, and what the item shows comes back
/// as updates. The native side here is made up; nothing runs pmset.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final service = ScreenOffService.instance;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final start = DateTime(2026, 12, 25, 10, 0);

  /// Everything Dart sent to the native side, in order.
  late List<MethodCall> toNative;

  /// What the native side answers when asked to turn the screen off.
  late Map<String, String> Function(int countdown) native;

  /// How often the tracker was told that the screen is off.
  late int told;

  /// A menu bar with a native side that answers, at a time that passes with
  /// the time of the test. The window is not there: as when it is hidden.
  Future<void> open(WidgetTester tester) async {
    final began = tester.binding.clock.now();
    AppClock.use(
      () => start.add(tester.binding.clock.now().difference(began)),
    );
    addTearDown(() => AppClock.use(null));

    toNative = [];
    told = 0;
    native = (_) => {'outcome': 'done'};
    messenger.setMockMethodCallHandler(MenuBarService.channel, (call) async {
      toNative.add(call);
      return call.method == 'turnScreenOff'
          ? native(call.arguments as int)
          : null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(MenuBarService.channel, null),
    );

    service.reset();
    service.onTurnedOff = () => told++;
    addTearDown(() {
      service.reset();
      service.onTurnedOff = ScreenOffService.tellTracker;
    });

    await MenuBarService.instance.init();
    toNative.clear();
  }

  /// What the menu bar item was told to show, update by update.
  List<Map<Object?, Object?>> updates() => [
    for (final call in toNative)
      if (call.method == 'update') call.arguments as Map<Object?, Object?>,
  ];

  List<Object?> titles() => [for (final update in updates()) update['title']];

  /// The times the native side was asked to turn the screen off.
  List<MethodCall> asked() => [
    for (final call in toNative)
      if (call.method == 'turnScreenOff') call,
  ];

  int panelsOpened() =>
      toNative.where((call) => call.method == 'showPanel').length;

  testWidgets('a click on the button counts down in the menu bar, in the '
      'place of the time, and then asks the native side once', (tester) async {
    await open(tester);

    await sendFromNative('action', 'screenOff');
    final first = updates().single;
    expect(first['title'], '5');
    expect(first['itemLabel'], MenuBarStrings.screenOffIn(5));
    final number = first['screenOffCountdown'];
    expect(number, isA<int>());

    await tester.pump(second * 4);
    expect(titles(), ['5', '4', '3', '2', '1']);
    expect(updates().last['itemLabel'], MenuBarStrings.screenOffIn(1));
    expect(
      updates().map((update) => update['screenOffCountdown']).toSet(),
      {number},
      reason: 'one countdown from 5 to 1',
    );
    expect(asked(), isEmpty, reason: 'not before the five seconds are over');

    await tester.pump(second);
    // The seconds are gone from the menu bar, and then the screen goes off.
    expect(titles(), ['5', '4', '3', '2', '1', '']);
    expect(updates().last['screenOffCountdown'], isNull);
    expect(toNative.last.method, 'turnScreenOff');
    expect(asked().single.arguments, number);
    expect(told, 1);

    await tester.pump(const Duration(minutes: 1));
    expect(asked(), hasLength(1));
    expect(panelsOpened(), 0, reason: 'nothing went wrong');
    expect(updates().last['notice'], '');
  });

  testWidgets('clicking twice, or three times, starts it once', (tester) async {
    await open(tester);

    await sendFromNative('action', 'screenOff');
    await tester.pump(const Duration(milliseconds: 300));
    await sendFromNative('action', 'screenOff');
    await tester.pump(second * 2);
    await sendFromNative('action', 'screenOff');
    await tester.pump(second * 12);

    // Every click is answered with what the item shows, so a second may be
    // there twice. But it is one countdown, and it never goes back up.
    final seconds = [
      for (final title in titles())
        if (title != '') int.parse(title as String),
    ];
    expect(seconds.toSet(), {5, 4, 3, 2, 1});
    expect(seconds, [...seconds]..sort((a, b) => b.compareTo(a)));
    expect(
      {
        for (final update in updates())
          if (update['screenOffCountdown'] != null)
            update['screenOffCountdown'],
      },
      hasLength(1),
    );
    expect(asked(), hasLength(1));
    expect(told, 1);
  });

  testWidgets('a click on the menu bar item in the five seconds cancels: the '
      'time is back and the screen stays on', (tester) async {
    await open(tester);

    await sendFromNative('action', 'screenOff');
    await tester.pump(second * 3);
    expect(updates().last['title'], '2');
    expect(updates().last['screenOffCountdown'], isNotNull);

    // What StatusItemController sends for a click while the seconds run.
    await sendFromNative('action', 'cancelScreenOff');
    expect(updates().last['title'], '');
    expect(updates().last['screenOffCountdown'], isNull);
    expect(updates().last['itemLabel'], MenuBarStrings.itemLabel(Duration.zero));

    await tester.pump(const Duration(minutes: 1));
    expect(asked(), isEmpty);
    expect(told, 0);
    expect(panelsOpened(), 0);

    // A cancel with nothing to cancel does no harm.
    await sendFromNative('action', 'cancelScreenOff');
    expect(updates().last['title'], '');
    expect(asked(), isEmpty);
  });

  testWidgets('when the command fails, the panel opens with a line that '
      'says so, and the line goes away again', (tester) async {
    await open(tester);
    native = (_) => {'outcome': 'failed', 'detail': 'pmset ended with 1'};

    await sendFromNative('action', 'screenOff');
    await tester.pump(second * 5);
    await tester.pump();

    expect(asked(), hasLength(1));
    expect(told, 0, reason: 'the screen is still on');
    expect(updates().last['notice'], MenuBarStrings.screenOffFailed);
    expect(updates().last['title'], '', reason: 'no seconds any more');
    // First the line, then the panel that shows it.
    final opened = toNative.indexWhere((call) => call.method == 'showPanel');
    expect(opened, greaterThan(0));
    expect(toNative[opened - 1].method, 'update');
    expect(
      (toNative[opened - 1].arguments as Map)['notice'],
      MenuBarStrings.screenOffFailed,
    );
    expect(panelsOpened(), 1);

    // The panel asks for what is new when it opens; the line is still there.
    await sendFromNative('panelWillOpen');
    expect(updates().last['notice'], MenuBarStrings.screenOffFailed);

    await tester.pump(ScreenOffService.noticeTime);
    expect(updates().last['notice'], '');
    expect(panelsOpened(), 1, reason: 'said once');
  });

  testWidgets('another click after a failure takes the line away and counts '
      'down again', (tester) async {
    await open(tester);
    native = (_) => {'outcome': 'failed', 'detail': 'pmset ended with 1'};
    await sendFromNative('action', 'screenOff');
    await tester.pump(second * 5);
    await tester.pump();
    expect(updates().last['notice'], MenuBarStrings.screenOffFailed);

    native = (_) => {'outcome': 'done'};
    await sendFromNative('action', 'screenOff');
    expect(updates().last['notice'], '');
    expect(updates().last['title'], '5');
    await tester.pump(second * 5);
    expect(asked(), hasLength(2));
    expect(told, 1);
    expect(panelsOpened(), 1);
  });

  testWidgets('a screen that the native side leaves on, because the click '
      'that cancels reached it first, is no failure', (tester) async {
    await open(tester);
    native = (_) => {'outcome': 'held', 'detail': 'cancelled'};

    await sendFromNative('action', 'screenOff');
    await tester.pump(second * 5);
    await tester.pump();
    // The click itself arrives a moment later.
    await sendFromNative('action', 'cancelScreenOff');
    await tester.pump(const Duration(minutes: 1));

    expect(asked(), hasLength(1));
    expect(told, 0);
    expect(panelsOpened(), 0);
    expect(updates().every((update) => update['notice'] == ''), isTrue);
  });
}
