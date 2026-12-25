import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/i18n/language.dart';
import 'package:cuddly_waffle/services/background_apps_service.dart';
import 'package:cuddly_waffle/ui/background_model.dart';
import 'package:cuddly_waffle/ui/background_strings.dart';
import 'package:cuddly_waffle/ui/background_view.dart';
import 'package:cuddly_waffle/ui/day_controller.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/day_view.dart';
import 'package:cuddly_waffle/ui/volume_strings.dart';
import 'package:cuddly_waffle/ui/volume_view.dart';

import '../support/whole_app.dart';
import 'day_view_golden_test.dart' show at, dayData, view;
import 'support/harness.dart';
import 'support/sample_days.dart';
import 'support/sample_history.dart';

/// The line of the Day view that opens "Chạy ngầm" is the only way to that
/// place and to its Volume tab. It used to stand under the apps of the day,
/// so a day without records had none (issue #8): right after midnight, on
/// the first day after installing, and on a past day of which nothing is
/// left.
const String way = 'App chạy ngầm và Volume';

/// The button of that line, whatever it says.
Finder line() => find.descendant(
  of: find.byType(BackgroundDayLine),
  matching: find.byType(TextButton),
);

/// A day before today, as the Day view gets it from the history.
Widget pastDay(DateTime day, {bool isStored = false}) {
  final facts = sampleHistory().of(day);
  expect(facts.summary, isNull, reason: 'a day without records');
  expect(facts.stored, isStored ? isNotNull : isNull);
  return DayView(
    data: DayData(
      summary: DaySummary.of(
        day: day,
        records: const [],
        groupOf: defaultGroup,
      ),
      focusSessions: const [],
      healthScore: facts.score,
      stored: facts.stored,
    ),
    clock: ValueNotifier(DateTime(2026, 12, 23, 15, 20)),
    steps: DaySteps(onPrevious: () {}, onNext: () {}, onToday: () {}),
    onChangeGroup: (_, _) {},
    onSetLimit: () {},
  );
}

void main() {
  setUpAll(loadFonts);

  setUp(() => BackgroundTabs.current = BackgroundTab.running);
  tearDown(() => BackgroundTabs.current = BackgroundTab.running);

  group('the view', () {
    final days = <String, Widget Function()>{
      'today right after midnight': () =>
          view(dayData(const [], now: at(0, 4)), at(0, 4)),
      'today in the morning': () =>
          view(dayData(const [], now: at(8, 5)), at(8, 5)),
      'the first day, before macOS lets the app record': () => view(
        dayData(const [], now: at(9, 12), permissionMissing: true),
        at(9, 12),
      ),
      'a past day of which nothing is known': () =>
          pastDay(DateTime(2026, 3, 3)),
      'a past day of which only the score is left': () =>
          pastDay(DateTime(2026, 7, 7), isStored: true),
    };

    for (final MapEntry(key: name, value: build) in days.entries) {
      testWidgets('$name has the way to what runs unseen', (tester) async {
        for (final width in [1000, 700]) {
          await pumpInWindow(
            tester,
            build(),
            size: Size(width.toDouble(), 700),
          );
          final reason = '$name at $width';
          // Nothing is known about the background of such a day here, so
          // the line says where it leads.
          expect(line(), findsOneWidget, reason: reason);
          expect(
            find.descendant(of: line(), matching: find.text(way)),
            findsOneWidget,
            reason: reason,
          );
          expect(
            tester.widget<TextButton>(line()).onPressed,
            isNotNull,
            reason: reason,
          );
          // In the window without scrolling, and below everything the day
          // says about itself.
          final button = tester.getRect(line());
          expect(button.bottom, lessThan(700), reason: reason);
          expect(button.left, greaterThanOrEqualTo(24), reason: reason);
          expect(button.right, lessThanOrEqualTo(width - 24), reason: reason);
          await tester.pumpWidget(const SizedBox());
        }
      });
    }

    testWidgets('the line is whole in every language', (tester) async {
      addTearDown(() => Language.instance.reset());
      for (final language in UiLanguage.values) {
        Language.instance.reset(language);
        for (final width in [1000, 700]) {
          await pumpInWindow(
            tester,
            view(dayData(const [], now: at(8, 5)), at(8, 5)),
            size: Size(width.toDouble(), 700),
          );
          final reason = '${language.name} at $width';
          final words = find.descendant(
            of: line(),
            matching: find.text(BackgroundStrings.openPlace),
          );
          expect(words, findsOneWidget, reason: reason);
          // One line of words, as the button beside "Xem thêm" has.
          expect(
            tester.getSize(words).height,
            lessThan(30),
            reason: '$reason: one line',
          );
          expect(tester.getRect(line()).right, lessThan(width), reason: reason);
          await tester.pumpWidget(const SizedBox());
        }
      }
    });

    testWidgets('where something is known about today, the line says it on '
        'a day without records as well', (tester) async {
      final now = at(0, 4);
      final service = BackgroundAppsService.forTesting(
        sampler: () async => [
          const ProcessSample(
            pid: 302,
            start: 1000,
            path:
                '/Applications/OrbStack.app/Contents/Frameworks'
                '/OrbStack Helper.app/Contents/MacOS/OrbStack Helper',
            cpu: Duration(minutes: 2),
            memory: 6500000000,
            bundlePath: '/Applications/OrbStack.app',
            bundleId: 'dev.kdrag0n.MacVirt',
            bundleName: 'OrbStack',
          ),
        ],
        now: () => now,
      );
      BackgroundAppsService.useForTesting(service);
      addTearDown(() => BackgroundAppsService.useForTesting(null));
      await service.start();
      addTearDown(service.stop);

      await pumpInWindow(tester, view(dayData(const [], now: now), now));
      expect(
        find.descendant(
          of: line(),
          matching: find.text('1 app chạy ngầm, OrbStack 6,5 GB'),
        ),
        findsOneWidget,
      );
      expect(find.text(way), findsNothing);
    });

    testWidgets('a day with records keeps the line under its apps, also '
        'where nothing is known about its background', (tester) async {
      await pumpInWindow(
        tester,
        view(dayData(normalDay(), now: at(15, 20)), at(15, 20)),
      );
      expect(line(), findsOneWidget);
      expect(
        find.descendant(of: line(), matching: find.text(way)),
        findsOneWidget,
      );
      expect(tester.getRect(line()).bottom, lessThan(700));
    });
  });

  group('the app', () {
    /// From the Day view to "Chạy ngầm" and on to its Volume tab, and back.
    Future<void> goThere(WholeApp app) async {
      // The place opens on the tab that was open last.
      BackgroundTabs.current = BackgroundTab.running;
      expect(find.byType(BackgroundTabs), findsNothing);
      expect(line(), findsOneWidget);
      await app.tap(line());
      expect(find.byType(BackgroundTabs), findsOneWidget);
      await app.tap(find.text(VolumeStrings.tab));
      expect(find.byType(VolumeView), findsOneWidget);
      await app.go('Ngày');
      expect(find.byType(BackgroundTabs), findsNothing);
    }

    testWidgets('right after midnight, and on an empty day before it, the '
        'day leads to "Chạy ngầm" and its Volume tab', (tester) async {
      // Used yesterday; the screen has been locked since, so today has
      // nothing yet.
      final app = await WholeApp.start(
        tester,
        at: DateTime(2027, 1, 12, 0, 0, 20),
        records: sampleDay(DateTime(2027, 1, 11), seed: 7, count: 40),
        isLocked: true,
      );
      await app.pass(const Duration(seconds: 20));
      await app.refresh();

      expect(app.day.summary.isEmpty, isTrue);
      expect(app.day.summary.day, DateTime(2027, 1, 12));
      await goThere(app);

      // A day last week of which nothing is known.
      app.shell.openDay(DateTime(2027, 1, 6));
      await app.settle();
      expect(app.day.summary.isEmpty, isTrue);
      expect(app.day.summary.day, DateTime(2027, 1, 6));
      expect(app.day.stored, isNull);
      await goThere(app);

      await app.close();
    });

    testWidgets('on the first day after installing, before macOS lets the '
        'app record, the day leads there too', (tester) async {
      final app = await WholeApp.start(
        tester,
        at: DateTime(2027, 1, 13, 9, 0, 0),
        isAllowed: false,
      );
      await app.pass(const Duration(seconds: 20));
      await app.refresh();

      expect(app.day.summary.isEmpty, isTrue);
      expect(app.day.permissionMissing, isTrue);
      await goThere(app);

      await app.close();
    });
  });
}
