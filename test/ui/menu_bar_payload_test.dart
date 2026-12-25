import 'package:flutter_test/flutter_test.dart';

import 'package:cuddly_waffle/i18n/language.dart';
import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/services/menu_bar_service.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/menu_bar_strings.dart';
import 'package:cuddly_waffle/ui/ui_strings.dart';

import 'support/sample_days.dart';

void main() {
  // An uneven moment in the afternoon of the sample day.
  final now = DateTime(2026, 12, 23, 15, 20, 41);

  DaySummary summarize(List<AppUsage> records) =>
      DaySummary.of(day: sampleDate, records: records, groupOf: defaultGroup, now: now);

  void expectValidBlocks(Map<String, Object?> payload) {
    final blocks = (payload['blocks'] as List).cast<Map>();
    var previousEnd = 0.0;
    for (final block in blocks) {
      final from = block['from'] as double;
      final to = block['to'] as double;
      expect(from, inInclusiveRange(0.0, 1.0));
      expect(to, inInclusiveRange(0.0, 1.0));
      expect(to, greaterThanOrEqualTo(from));
      expect(from, greaterThanOrEqualTo(previousEnd - 1e-9),
          reason: 'blocks may not overlap');
      previousEnd = to;
      expect(block['group'], inInclusiveRange(0, 2));
    }
  }

  group('an ordinary day', () {
    test('shows the working time beside the icon and every block', () {
      final summary = summarize(normalDay());
      final payload = menuBarPayload(summary: summary, now: now);

      final work = summary.timeIn(AppGroup.work);
      expect(work, greaterThan(Duration.zero));
      expect(payload['title'], UiStrings.durationShort(work));
      expect(payload['title'], matches(RegExp(r'^(\d+h\d\d|\d+p|<1p)$')));
      expect(payload['heading'], MenuBarStrings.working(work));
      expect(payload['running'], isFalse);
      expect(payload['primary'], MenuBarStrings.start25);
      expect(payload['primaryAction'], 'start');
      expect(payload['secondary'], MenuBarStrings.openApp);
      expect(payload['secondaryAction'], 'open');
      expect(payload['open'], MenuBarStrings.open);
      expect(payload['quit'], MenuBarStrings.quit);
      expect(payload['axisStart'], '07:00');
      expect(payload['now'], isA<double>());
      expect((payload['blocks'] as List).length, summary.blocks.length);
      expectValidBlocks(payload);
      expect(payload['itemLabel'], contains('brainrot'));
      expect(payload['stripLabel'], isNot(isEmpty));
    });

    test('a very busy day stays a handful of blocks', () {
      final summary = summarize(busyDay());
      final payload = menuBarPayload(summary: summary, now: now);

      final blocks = payload['blocks'] as List;
      expect(blocks.length, greaterThan(4));
      expect(blocks.length, lessThan(90),
          reason: '441 records must arrive grouped, not as a barcode');
      expectValidBlocks(payload);
    });

    test('a late evening stretches the axis with the strip', () {
      final summary = summarize(lateDay());
      final payload = menuBarPayload(summary: summary, now: now);

      final range = summary.hours.on(summary.day);
      expect(payload['axisStart'], UiStrings.clock(range.start));
      expect(payload['axisEnd'], UiStrings.clock(range.end));
      expect(summary.hours.end, greaterThan(20));
      expectValidBlocks(payload);
    });
  });

  group('empty day and old data', () {
    test('an empty day shows the icon alone and an empty strip', () {
      final payload = menuBarPayload(summary: summarize([]), now: now);

      expect(payload['title'], '',
          reason: 'no made-up zero next to the icon');
      expect(payload['heading'], MenuBarStrings.nothingYet);
      expect(payload['blocks'], isEmpty);
      expect(payload['axisStart'], '07:00');
      expect(payload['axisEnd'], '20:00');
      expect(payload['now'], isA<double>());
    });

    test('before the first load there is still a well-formed payload', () {
      final payload = menuBarPayload(summary: null, now: now);

      expect(payload['title'], '');
      expect(payload['blocks'], isEmpty);
      expect(payload['running'], isFalse);
    });

    test('records written by older versions still make a payload', () {
      // The shape the first release stored, including an 18-hour record from
      // the sleep-counting bug: it must land clamped, never crash.
      final legacy = [
        AppUsage.fromJson({
          'appName': 'Google Chrome',
          'executablePath': '/Applications/Google Chrome.app',
          'startTime': DateTime(2026, 12, 23, 0, 5, 13).millisecondsSinceEpoch,
          'endTime': DateTime(2026, 12, 23, 18, 11, 2).millisecondsSinceEpoch,
          'duration': const Duration(hours: 18, minutes: 5).inMilliseconds,
          'date': DateTime(2026, 12, 23, 18, 11, 2).millisecondsSinceEpoch,
        }),
        AppUsage.fromJson({
          'appName': 'Code',
          'executablePath': '/Applications/Code.app',
          'startTime': DateTime(2026, 12, 23, 9, 2, 7).millisecondsSinceEpoch,
          'endTime': DateTime(2026, 12, 23, 9, 2, 7).millisecondsSinceEpoch,
          'duration': 0,
          'date': DateTime(2026, 12, 23, 9, 2, 7).millisecondsSinceEpoch,
        }),
      ];
      final payload =
          menuBarPayload(summary: summarize(legacy), now: now);

      expectValidBlocks(payload);
      expect((payload['blocks'] as List), isNotEmpty);
    });
  });

  group('a running session', () {
    FocusSession session({
      FocusSessionState state = FocusSessionState.active,
      DateTime? startTime,
      DateTime? pausedAt,
      Duration pausedDuration = Duration.zero,
      Duration? targetDuration = const Duration(minutes: 25),
    }) =>
        FocusSession(
          id: 'session_1',
          type: FocusType.pomodoro,
          state: state,
          startTime:
              startTime ?? now.subtract(const Duration(minutes: 10, seconds: 28)),
          pausedAt: pausedAt,
          pausedDuration: pausedDuration,
          targetDuration: targetDuration,
        );

    test('counts down in the menu bar and offers pause and end', () {
      final payload = menuBarPayload(
        summary: summarize(normalDay()),
        now: now,
        session: session(),
      );

      expect(payload['running'], isTrue);
      expect(payload['title'], '14:32');
      expect(payload['heading'], MenuBarStrings.remaining(
          const Duration(minutes: 14, seconds: 32)));
      expect(payload['primary'], MenuBarStrings.pause);
      expect(payload['primaryAction'], 'pause');
      expect(payload['secondary'], MenuBarStrings.end);
      expect(payload['secondaryAction'], 'end');
    });

    test('paused freezes the clock and offers to go on', () {
      final payload = menuBarPayload(
        summary: summarize(normalDay()),
        now: now,
        session: session(
          state: FocusSessionState.paused,
          startTime: now.subtract(const Duration(minutes: 12)),
          pausedAt: now.subtract(const Duration(minutes: 2)),
        ),
      );

      expect(payload['title'], '15:00');
      expect(payload['heading'],
          MenuBarStrings.pausedRemaining(const Duration(minutes: 15)));
      expect(payload['primaryAction'], 'resume');
    });

    test('an overrun session shows zero, never a negative time', () {
      final payload = menuBarPayload(
        summary: summarize(normalDay()),
        now: now,
        session: session(startTime: now.subtract(const Duration(minutes: 40))),
      );

      expect(payload['title'], '00:00');
    });

    test('a finished or targetless session leaves the normal view', () {
      final done = menuBarPayload(
        summary: summarize(normalDay()),
        now: now,
        session: session(state: FocusSessionState.completed),
      );
      expect(done['running'], isFalse);

      final noTarget = menuBarPayload(
        summary: summarize(normalDay()),
        now: now,
        session: session(targetDuration: null),
      );
      expect(noTarget['running'], isFalse);
    });
  });

  group('the button that turns the screen off', () {
    tearDown(() => Language.instance.reset());

    FocusSession running() => FocusSession(
      id: 'session_1',
      type: FocusType.pomodoro,
      state: FocusSessionState.active,
      startTime: now.subtract(const Duration(minutes: 10, seconds: 28)),
      targetDuration: const Duration(minutes: 25),
    );

    test('has a name, whether a session runs or not, and nothing else '
        'changes while it is not used', () {
      final summary = summarize(normalDay());
      for (final payload in [
        menuBarPayload(summary: summary, now: now),
        menuBarPayload(summary: summary, now: now, session: running()),
        menuBarPayload(summary: null, now: now),
      ]) {
        expect(payload['screenOff'], MenuBarStrings.screenOff);
        expect(payload['screenOff'], isNot(isEmpty));
        expect(payload['screenOffCountdown'], isNull);
        expect(payload['notice'], '');
      }
    });

    test('in its five seconds the item shows them in the place of the '
        'working time, and says what a click does', () {
      final summary = summarize(normalDay());
      final work = summary.timeIn(AppGroup.work);
      for (final seconds in [5, 4, 3, 2, 1]) {
        final payload = menuBarPayload(
          summary: summary,
          now: now,
          screenOffIn: seconds,
          screenOffCountdown: 17,
        );
        expect(payload['title'], '$seconds');
        expect(payload['itemLabel'], MenuBarStrings.screenOffIn(seconds));
        expect(payload['screenOffCountdown'], 17);
        // The panel behind it is as it was.
        expect(payload['heading'], MenuBarStrings.working(work));
        expect(payload['primaryAction'], 'start');
        expect(payload['notice'], '');
      }
    });

    test('and in the place of the clock of a session, which goes on', () {
      final payload = menuBarPayload(
        summary: summarize(normalDay()),
        now: now,
        session: running(),
        screenOffIn: 3,
        screenOffCountdown: 17,
      );
      expect(payload['title'], '3');
      expect(payload['itemLabel'], MenuBarStrings.screenOffIn(3));
      expect(payload['running'], isTrue);
      expect(
        payload['heading'],
        MenuBarStrings.remaining(const Duration(minutes: 14, seconds: 32)),
      );
      expect(payload['primaryAction'], 'pause');
    });

    test('a number without seconds is no countdown', () {
      final payload = menuBarPayload(
        summary: summarize(normalDay()),
        now: now,
        screenOffCountdown: 17,
      );
      expect(payload['screenOffCountdown'], isNull);
      expect(payload['title'], isNot('17'));
    });

    test('a failure is a line in the panel, and the item is as always', () {
      final summary = summarize(normalDay());
      final payload = menuBarPayload(
        summary: summary,
        now: now,
        screenOffFailed: true,
      );
      expect(payload['notice'], MenuBarStrings.screenOffFailed);
      expect(
        payload['title'],
        UiStrings.durationShort(summary.timeIn(AppGroup.work)),
      );
      expect(payload['screenOffCountdown'], isNull);
    });

    test('every language says it in its own words', () {
      const nbsp = '\u00A0';
      final words = {
        UiLanguage.vi: (
          'Tắt màn hình',
          'Màn hình tắt sau 5 giây. Bấm để huỷ.',
          'Màn hình tắt sau 1 giây. Bấm để huỷ.',
        ),
        UiLanguage.en: (
          'Turn off screen',
          'Screen turns off in 5${nbsp}seconds. Click to cancel.',
          'Screen turns off in 1${nbsp}second. Click to cancel.',
        ),
        UiLanguage.ja: (
          '画面をオフ',
          '5秒後に画面がオフになります。クリックするとキャンセルします。',
          '1秒後に画面がオフになります。クリックするとキャンセルします。',
        ),
        UiLanguage.ru: (
          'Выключить экран',
          'Экран выключится через 5$nbsp' 'с. Нажмите, чтобы отменить.',
          'Экран выключится через 1$nbsp' 'с. Нажмите, чтобы отменить.',
        ),
      };
      expect(words.keys, UiLanguage.values);
      final failures = <String>{};
      for (final language in UiLanguage.values) {
        Language.instance.reset(language);
        final (button, five, one) = words[language]!;
        final payload = menuBarPayload(
          summary: null,
          now: now,
          screenOffIn: 5,
          screenOffCountdown: 1,
          screenOffFailed: true,
        );
        expect(payload['screenOff'], button);
        expect(payload['itemLabel'], five);
        expect(payload['title'], '5');
        expect(MenuBarStrings.screenOffIn(1), one);
        expect(payload['notice'], isNot(isEmpty));
        failures.add(payload['notice']! as String);
      }
      expect(failures, hasLength(UiLanguage.values.length));
    });
  });
}
