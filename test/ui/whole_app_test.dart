import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/services/calendar_service.dart';
import 'package:cuddly_waffle/services/focus_session_service.dart';
import 'package:cuddly_waffle/services/menu_bar_service.dart';
import 'package:cuddly_waffle/services/storage_service.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/day_strip.dart';
import 'package:cuddly_waffle/ui/day_view.dart';
import 'package:cuddly_waffle/ui/month_view.dart';
import 'package:cuddly_waffle/ui/tabular_text.dart';
import 'package:cuddly_waffle/ui/ui_strings.dart';
import 'package:cuddly_waffle/ui/week_view.dart';

import '../support/whole_app.dart';
import 'support/harness.dart';
import 'support/sample_days.dart';
import 'support/sample_history.dart';

const minute = Duration(minutes: 1);

void main() {
  setUpAll(loadFonts);

  final storage = StorageService.instance;

  /// A time that tests show in a column.
  Finder number(String text) => find.byWidgetPredicate(
    (widget) => widget is TabularText && widget.text == text,
  );

  testWidgets('a day of use is the same in every view', (tester) async {
    final app = await WholeApp.start(tester, at: DateTime(2027, 1, 4, 8, 12, 7));
    final spent = <String, Duration>{};
    Future<void> use(String name, Duration time) async {
      await app.pass(time, app: name);
      spent[name] = (spent[name] ?? Duration.zero) + time;
    }

    // Uneven stretches, glances, a lunch break, and sitting in one app.
    for (final (name, seconds) in [
      ('Orca', 1391), ('Google Chrome', 37), ('Orca', 803), ('Signal', 64), //
      ('Claude', 922), ('Google Chrome', 611), ('Orca', 2749), ('Slack', 41),
      ('Orca', 388), ('Postman', 517), ('Signal', 149), ('Orca', 1933),
    ]) {
      await use(name, Duration(seconds: seconds));
    }
    app.mac.isLocked = true;
    await app.pass(const Duration(minutes: 63));
    app.mac.isLocked = false;
    for (final (name, seconds) in [('Signal', 77), ('Orca', 4127)]) {
      await use(name, Duration(seconds: seconds));
    }
    await app.refresh();

    // The tracker looks every five seconds, so each switch can be off by that.
    final tolerance = 5.0 * 14;
    final total = spent.values.fold(Duration.zero, (sum, time) => sum + time);
    void isAbout(Duration shown, Duration expected) =>
        expect(shown.inSeconds, closeTo(expected.inSeconds, tolerance));

    isAbout(app.day.summary.total, total);
    isAbout(
      app.day.summary.apps.firstWhere((a) => a.appName == 'Orca').time,
      spent['Orca']!,
    );
    // The last hour in Orca is not stored yet, and shown all the same.
    final stored = await storage.getAppUsage();
    isAbout(
      stored.fold(Duration.zero, (sum, record) => sum + record.duration),
      total - const Duration(seconds: 4127),
    );
    expect(app.day.summary.blocks.last.group, AppGroup.work);
    expect(
      app.now.difference(app.day.summary.blocks.last.end),
      lessThan(minute),
      reason: 'the strip reaches the present',
    );

    final work = UiStrings.durationShort(
      app.day.summary.timeIn(AppGroup.work),
    );
    final orca = UiStrings.durationShort(app.day.summary.apps.first.time);
    expect(number(work), findsOneWidget);
    await app.go('Tuần');
    expect(number(work), findsOneWidget);
    await app.go('Tháng');
    expect(number(work), findsOneWidget);
    await app.go('App và quy tắc');
    expect(number(orca), findsOneWidget);
    await app.close();
  });

  testWidgets('reminders and limits arrive outside the window', (
    tester,
  ) async {
    final app = await WholeApp.start(tester, at: DateTime(2027, 1, 5, 9, 31));
    await app.pass(minute * 3, app: 'Google Chrome');

    // A limit of 30 minutes, set in the table while Chrome is in front.
    await app.go('App và quy tắc');
    await app.tap(
      find.bySemanticsLabel(RegExp('Giới hạn mỗi ngày của Google Chrome')),
    );
    await app.tap(find.text('30 phút').last);
    expect((await storage.getAppLimits()).single.dailyLimit, minute * 30);

    app.leaveWindow();
    await app.pass(minute * 29);
    expect(app.notifications, [
      '15 phút ở Google Chrome',
      'Sắp hết giờ cho Google Chrome',
      '30 phút ở Google Chrome',
      'Hết giờ cho Google Chrome',
    ]);
    // Reminders about one app replace each other, and so do its limits.
    final ids = [
      for (final shown in app.notificationCenter.shown) shown.$1,
    ];
    expect(ids[0], ids[2]);
    expect(ids[1], ids[3]);
    expect(ids[0], isNot(ids[1]));
    expect(find.text('Đã hiểu'), findsNothing, reason: 'never both');

    // A click brings the view that fits.
    await app.go('Ngày');
    app.notificationCenter.onTap!('rules');
    await app.settle();
    expect(find.text('Mỗi app một dòng, chỉnh hết tại đây.'), findsOneWidget);
    await app.close();
  });

  testWidgets('a session from start to finish, reported once', (tester) async {
    final start = DateTime(2027, 1, 6, 13, 40, 11);
    final app = await WholeApp.start(
      tester,
      at: start,
      records: [
        usage(
          'Google Chrome',
          DateTime(2027, 1, 6, 9),
          DateTime(2027, 1, 6, 9, 50),
        ),
      ],
      stored: {
        // The four before make this one the fifth, which is an achievement.
        'focus_sessions': [
          for (var i = 0; i < 4; i++)
            {
              'id': 'morning_$i',
              'type': 'pomodoro',
              'state': 'completed',
              'startTime': DateTime(2027, 1, 6, 8 + i).millisecondsSinceEpoch,
              'endTime': DateTime(2027, 1, 6, 8 + i, 25).millisecondsSinceEpoch,
              'targetDuration': 25,
              'actualFocusTimeSeconds': 1500,
            },
        ],
      },
    );

    await app.go('Tập trung');
    await app.tap(find.text('Bắt đầu'));
    expect(find.text('Tạm dừng'), findsOneWidget);
    expect(find.text('Ngày'), findsNothing, reason: 'dark header');

    await app.pass(minute * 8);
    await app.pass(minute * 2, app: 'Google Chrome');
    await app.pass(minute, app: 'Orca');
    // A pause stops the clock, and it goes on from there.
    final clock = find.byWidgetPredicate(
      (widget) => widget is TabularText && widget.style.fontSize! > 60,
    );
    String left() => tester.widget<TabularText>(clock).text;
    await app.tap(find.text('Tạm dừng'));
    final frozen = left();
    await app.pass(minute * 4);
    expect(left(), frozen);
    await app.tap(find.text('Tiếp tục'));
    await app.pass(minute * 3);
    int seconds(String clock) {
      final [minutes, seconds] = clock.split(':').map(int.parse).toList();
      return minutes * 60 + seconds;
    }

    expect(seconds(frozen) - seconds(left()), closeTo(180, 3));

    app.leaveWindow();
    await app.pass(minute * 12);
    expect(FocusSessionService.instance.currentSession, isNull);
    // The session, the streak and the achievement came at the same moment.
    expect(app.notifications, ['Xong phiên Pomodoro']);
    final body = app.notificationCenter.shown.single.$3!;
    expect(body, startsWith('Bạn đã tập trung 25 phút, '));
    expect(body, contains('điểm.'));
    expect(body, contains('5 phiên tập trung liên tiếp hôm nay.'));
    expect(body, contains('Khởi đầu tốt: 5 phiên tập trung.'));
    expect(body, contains('Làm sâu: hôm nay đã tập trung 2 giờ.'));

    // The result is there, and the day has the session.
    app.returnToWindow();
    await app.settle();
    expect(find.text('Phiên đã xong'), findsOneWidget);
    await app.tap(find.text('Về màn hình Ngày'));
    expect(app.day.focusSessions, hasLength(5));
    expect(find.text('Đã hiểu'), findsNothing);
    await app.close();
  });

  testWidgets('a session that ends in sight says so once', (tester) async {
    final app = await WholeApp.start(tester, at: DateTime(2027, 1, 6, 18, 3));
    // Looking at another view: a notice in the corner.
    await MenuBarService.instance.handleAction('start');
    await app.pass(const Duration(minutes: 25, seconds: 1));
    await app.settle();
    expect(find.text('Xong phiên Pomodoro'), findsOneWidget);
    await app.pass(const Duration(seconds: 10));
    expect(find.text('Xong phiên Pomodoro'), findsNothing);

    // Looking at the session: its result is enough.
    await app.go('Tập trung');
    await app.tap(find.text('Phiên mới'));
    await app.tap(find.text('Bắt đầu'));
    await app.pass(const Duration(minutes: 25, seconds: 1));
    await app.settle();
    expect(find.text('Phiên đã xong'), findsOneWidget);
    expect(find.text('Xong phiên Pomodoro'), findsNothing);
    // The streak is news all the same.
    expect(find.text('2 phiên tập trung liên tiếp hôm nay.'), findsOneWidget);
    await app.pass(const Duration(seconds: 10));
    expect(app.notifications, isEmpty);
    await app.close();
  });

  testWidgets('ending a session by hand needs no notice', (tester) async {
    final app = await WholeApp.start(tester, at: DateTime(2027, 1, 7, 10, 2));
    // From the menu bar, twice by accident, with the window hidden.
    app.leaveWindow();
    final menuBar = MenuBarService.instance;
    await Future.wait([
      menuBar.handleAction('start'),
      menuBar.handleAction('start'),
    ]);
    await app.pass(minute * 6);
    final sessions = await FocusSessionService.instance.getFocusSessions();
    expect(sessions, hasLength(1));
    expect(find.textContaining('Đang tập trung · 1'), findsOneWidget);

    await menuBar.handleAction('end');
    await app.pass(minute);
    expect(app.notifications, isEmpty);
    expect(find.text('Tập trung'), findsOneWidget);
    await app.close();
  });

  testWidgets('a planned session is offered once and starts', (tester) async {
    final app = await WholeApp.start(tester, at: DateTime(2027, 1, 8, 14, 7));
    await app.pass(minute * 2);
    await app.go('Tập trung');
    await app.tap(find.text('Lên lịch…'));
    await tester.enterText(find.byType(TextField), '15:00');
    await app.settle();
    await app.tap(find.text('Lưu'));

    await app.go('Ngày');
    expect(find.textContaining('Sắp tới: Pomodoro lúc 15:00'), findsOneWidget);
    expect(
      tester.widget<DayStrip>(find.byType(DayStrip)).plannedSessions,
      hasLength(1),
    );

    app.leaveWindow();
    await app.pass(minute * 50);
    expect(app.notifications, isEmpty);
    await app.pass(minute * 5);
    expect(app.notifications, ['Đến giờ Pomodoro']);
    app.notificationCenter.onTap!('focus');
    await app.settle();
    await app.tap(find.text('Bắt đầu Pomodoro'));
    expect(FocusSessionService.instance.currentSession, isNotNull);
    await app.pass(minute * 3);
    expect(app.notifications, hasLength(1));
    expect(await FocusSessionService.instance.getPlannedSessions(), isEmpty);
    await app.close();
  });

  testWidgets('a group changed on a past day counts everywhere', (
    tester,
  ) async {
    final monday = DateTime(2027, 1, 11);
    final app = await WholeApp.start(
      tester,
      at: monday.add(const Duration(days: 1, hours: 9, minutes: 5)),
      records: [
        usage(
          'Zalo',
          monday.add(const Duration(hours: 9)),
          monday.add(const Duration(hours: 11, minutes: 20)),
        ),
        usage(
          'Orca',
          monday.add(const Duration(hours: 13)),
          monday.add(const Duration(hours: 14)),
        ),
      ],
      stored: {
        'health_scores_data': [
          oldStoredScore(
            monday.add(const Duration(hours: 14)),
            total: const Duration(hours: 3, minutes: 20),
          ),
        ],
      },
    );
    await app.go('Tuần');
    expect(number('1h00'), findsOneWidget);
    await app.tap(find.text('T2 11'));
    expect(app.day.summary.day, monday);
    expect(find.textContaining('Hôm qua bạn dành'), findsOneWidget);

    final strip = tester.widget<DayStrip>(find.byType(DayStrip));
    strip.onSelected!(strip.blocks.first);
    await app.settle();
    await app.tap(find.text('Đổi nhóm').first);
    await app.tap(find.text('Làm việc').last);
    expect(app.day.summary.timeIn(AppGroup.work), minute * 200);

    await app.go('Tuần');
    expect(number('3h20'), findsOneWidget);
    await app.go('App và quy tắc');
    expect(
      find.bySemanticsLabel('Nhóm của Zalo: Làm việc'),
      findsOneWidget,
    );
    final stored = (await CalendarService.instance.getHealthScores()).first;
    expect(stored.productiveTime, minute * 200);
    await app.close();
  });

  testWidgets('midnight passes while the app is open', (tester) async {
    final evening = DateTime(2027, 1, 13, 23, 41, 18);
    DateTime ago(int days, int hour) => DateTime(2027, 1, 13 - days, hour);
    final app = await WholeApp.start(
      tester,
      at: evening,
      lastReset: ago(1, 9),
      records: [
        // Has old numbers so far, and expires within the next hour.
        oldUsage('Orca', ago(30, 20), ago(30, 23)),
        usage('Orca', ago(0, 20), ago(0, 22)),
      ],
      stored: {
        'health_scores_data': [
          oldStoredScore(ago(30, 23), total: const Duration(hours: 3)),
        ],
      },
    );
    await app.pass(minute * 10, app: 'Claude');
    await app.pass(minute * 21, app: 'Orca');

    // Without a click, the Day view shows the new day.
    final today = DateTime(2027, 1, 14);
    expect(startOfDay(app.now), today);
    expect(app.day.summary.day, today);
    expect(app.day.summary.total.inSeconds, closeTo(12 * 60 + 18, 40));
    expect(find.text('Thứ Năm, 14 tháng 1'), findsOneWidget);
    await app.refresh();

    // The evening kept all of its time, and nothing was counted twice.
    final yesterday = app.shell.today.history!.of(ago(0, 0));
    expect(yesterday.work!.inSeconds, closeTo(2 * 3600 + 18 * 60 + 42, 10));
    // The old day has gone, with its exact time saved before.
    final gone = app.shell.today.history!.of(ago(30, 0));
    expect(gone.summary, isNull);
    expect(gone.work, const Duration(hours: 3));

    // And back to yesterday, by hand.
    await app.tap(find.byIcon(Icons.chevron_left));
    expect(find.textContaining('Hôm qua bạn dành'), findsOneWidget);
    await app.close();
  });

  testWidgets('deleting everything empties every view at once', (
    tester,
  ) async {
    final start = DateTime(2027, 1, 20, 15, 20);
    DateTime ago(int days, int hour) => DateTime(2027, 1, 20 - days, hour);
    final app = await WholeApp.start(
      tester,
      at: start,
      records: [
        for (final days in [0, 1, 2, 20]) ...[
          usage('Google Chrome', ago(days, 9), ago(days, 11)),
          usage('Signal', ago(days, 12), ago(days, 13)),
        ],
      ],
      stored: {
        'health_scores_data': [
          oldStoredScore(ago(60, 14), total: const Duration(hours: 5)),
        ],
      },
    );
    // Something of everything: the app in front, a limit notice, a plan, a
    // running session, and an open past day.
    await FocusSessionService.instance.planFocusSession(
      type: FocusType.study,
      targetDuration: minute * 45,
      startAt: ago(0, 18),
    );
    await storage.saveData('limit_notices', {'day': 'x', 'apps': {}});
    await app.pass(minute * 3, app: 'Orca');
    await MenuBarService.instance.handleAction('start');
    await app.pass(minute * 2);
    app.shell.openDay(ago(1, 0));
    await app.go('Tuần');
    await app.go('Tháng');
    await app.go('App và quy tắc');
    await app.tap(find.text('Xoá toàn bộ dữ liệu'));
    await app.tap(find.text('Xoá'));

    expect(find.textContaining('Chưa ghi lại app nào'), findsOneWidget);
    await app.go('Tháng');
    expect(find.text('Tháng này chưa có gì được ghi lại.'), findsOneWidget);
    expect(find.byType(MonthView), findsOneWidget);
    await app.go('Tuần');
    expect(find.text('Chưa có gì được ghi lại.'), findsOneWidget);
    expect(find.byType(WeekView), findsOneWidget);
    await app.go('Tập trung');
    expect(find.text('Bắt đầu'), findsOneWidget);
    // The apps chosen for the last session are a setting and stay.
    expect(find.text('Google Chrome'), findsOneWidget);
    expect(find.text('Signal'), findsNothing);

    final keys = await storage.getKeys();
    expect(keys.where((key) => key.contains('session') && key.contains('focus')), isEmpty);
    expect(keys, isNot(contains('health_scores_data')));
    expect(keys, isNot(contains('limit_notices')));
    expect(await storage.getAppUsage(), isEmpty);

    await app.go('Ngày');
    expect(find.byType(DayView), findsOneWidget);
    expect(app.day.focusSessions, isEmpty);
    expect(app.day.planned.isEmpty, isTrue);
    // Nothing old comes back later either.
    await app.pass(minute * 40);
    await app.refresh();
    expect(app.day.summary.apps.single.appName, 'Orca');
    expect(app.day.summary.total, lessThan(minute * 42));
    expect(app.shell.today.history!.firstDay, ago(0, 0));
    await app.close();
  });
}
