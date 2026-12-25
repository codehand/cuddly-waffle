import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/services/app_classification_service.dart';
import 'package:cuddly_waffle/services/app_clock.dart';
import 'package:cuddly_waffle/services/calendar_service.dart';
import 'package:cuddly_waffle/services/current_usage.dart';
import 'package:cuddly_waffle/services/daily_reset_service.dart';
import 'package:cuddly_waffle/services/macos_app_tracker.dart';
import 'package:cuddly_waffle/services/storage_service.dart';
import 'package:cuddly_waffle/ui/day_controller.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/history_model.dart';

import '../support/fake_mac.dart';
import 'support/sample_days.dart';
import 'support/sample_history.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final storage = StorageService.instance;
  final midnight = startOfDay(DateTime.now());
  DateTime at(int hour, [int minute = 0]) =>
      midnight.add(Duration(hours: hour, minutes: minute));

  late DayController controller;
  late int notified;

  setUp(() async {
    // The services ask AppClock which day it is. They get the controller's
    // time, not the real one, which may have reached the next day since
    // [midnight] was worked out.
    AppClock.use(() => at(18));
    SharedPreferences.setMockInitialValues({});
    DailyResetService.resetInstanceForTesting();
    await storage.saveAppUsage([]);
    await storage.saveHealthScores([]);
    await storage.removeData('app_classification_overrides');
    await storage.removeData('focus_sessions');
    controller = DayController(now: () => at(18));
    notified = 0;
    controller.addListener(() => notified++);
    // As the shell does.
    DailyResetService.instance.beforeReset = controller.saveExactTimes;
  });

  tearDown(() {
    controller.dispose();
    DailyResetService.resetInstanceForTesting();
    AppClock.use(null);
  });

  // Issue #29: the dashboard took the first five apps as they were stored.
  test('apps are sorted by time, whatever the stored order', () async {
    await storage.saveAppUsage([
      usage('Code', at(8), at(8, 50)),
      usage('Google Chrome', at(8, 50), at(9, 10)),
      usage('AcmeMac', at(9, 10), at(9, 10).add(const Duration(seconds: 10))),
      usage('brainrot', at(9, 11), at(9, 11).add(const Duration(seconds: 20))),
      usage('Safari', at(9, 12), at(9, 17)),
      usage('Notes', at(9, 17), at(9, 27)),
      usage('Terminal', at(9, 27), at(9, 57)),
    ]);
    await controller.refresh();
    expect(controller.data!.summary.apps.take(5).map((app) => app.appName), [
      'Code',
      'Terminal',
      'Google Chrome',
      'Notes',
      'Safari',
    ]);
  });

  test('tells listeners only about visible changes', () async {
    await storage.saveAppUsage([usage('Orca', at(8), at(9))]);
    await controller.refresh();
    expect(notified, 1);
    await controller.refresh();
    expect(notified, 1);

    await storage.addAppUsage(usage('Orca', at(9, 10), at(9, 20)));
    await controller.refresh();
    expect(notified, 2);
    expect(controller.data!.summary.total, const Duration(minutes: 70));
  });

  test('a new group counts everywhere at once', () async {
    await storage.saveAppUsage([usage('Google Chrome', at(8), at(9))]);
    await controller.refresh();
    expect(controller.data!.summary.blocks.single.group, AppGroup.distracting);
    final before = controller.data!.healthScore!;

    await controller.setGroup('Google Chrome', AppGroup.work);

    final summary = controller.data!.summary;
    expect(summary.blocks.single.group, AppGroup.work);
    expect(summary.apps.single.group, AppGroup.work);
    expect(summary.timeIn(AppGroup.work), const Duration(hours: 1));
    expect(controller.data!.healthScore, greaterThan(before));
    expect(await AppClassificationService.instance.getOverrides(), {
      'Google Chrome': AppClassification.productive,
    });
  });

  test('saves the health score for the calendar', () async {
    await controller.refresh();
    expect(controller.data!.healthScore, isNull);
    expect(controller.data!.summary.isEmpty, isTrue);

    await storage.saveAppUsage([usage('Orca', at(8), at(9))]);
    await controller.refresh();
    final stored = await CalendarService.instance.getHealthScores();
    expect(stored.single.score, controller.data!.healthScore);
  });

  test('calls during a load lead to one more load', () async {
    final first = controller.refresh();
    await storage.saveAppUsage([usage('Orca', at(8), at(9))]);
    controller.refresh();
    controller.refresh();
    await first;
    expect(controller.data!.summary.records, hasLength(1));
  });

  group('past days', () {
    DateTime ago(int days, [int hour = 0, int minute = 0]) => DateTime(
      midnight.year,
      midnight.month,
      midnight.day - days,
      hour,
      minute,
    );

    Future<Map<DateTime, int>> storedScores() async => {
      for (final score in await CalendarService.instance.getHealthScores())
        startOfDay(score.date): score.score,
    };

    test('can be shown, and today comes back', () async {
      await storage.saveAppUsage([
        usage('Orca', ago(2, 9), ago(2, 11)),
        usage('Safari', at(8), at(9)),
      ]);
      await controller.refresh();
      expect(controller.shown, same(controller.data));

      controller.show(ago(2, 15));
      expect(controller.shownDay, ago(2));
      expect(controller.shown!.summary.day, ago(2));
      expect(controller.shown!.summary.total, const Duration(hours: 2));
      expect(controller.shown!.stored, isNull);

      controller.show(midnight);
      expect(controller.shownDay, isNull);
      controller.show(ago(-1));
      expect(controller.shownDay, isNull, reason: 'tomorrow is not a past day');
      expect(controller.shown, same(controller.data));
    });

    test('without records show what is stored', () async {
      await CalendarService.instance.saveHealthScores([
        storedScore(
          ago(45, 20),
          score: 66,
          work: const Duration(hours: 4),
          total: const Duration(hours: 6),
        ),
      ]);
      await controller.refresh();
      controller.show(ago(45));
      final shown = controller.shown!;
      expect(shown.summary.isEmpty, isTrue);
      expect(shown.healthScore, 66);
      expect(shown.stored!.work, const Duration(hours: 4));
    });

    test('keep their focus sessions', () async {
      await storage.saveAppUsage([usage('Orca', ago(1, 9), ago(1, 11))]);
      await storage.saveData('focus_sessions', [
        FocusSession(
          id: 'a',
          type: FocusType.pomodoro,
          state: FocusSessionState.completed,
          startTime: ago(1, 9),
          endTime: ago(1, 9, 25),
        ).toJson(),
      ]);
      await controller.refresh();
      expect(controller.shown!.focusSessions, isEmpty);
      controller.show(ago(1));
      expect(controller.shown!.focusSessions.single.type, FocusType.pomodoro);
    });

    test('a new group counts on the shown day, and in its score', () async {
      await storage.saveAppUsage([
        for (final days in [1, 2]) usage('Zalo', ago(days, 8), ago(days, 11)),
        usage('Zalo', at(8), at(10)),
      ]);
      await CalendarService.instance.saveHealthScores([
        for (final days in [1, 2])
          storedScore(
            ago(days, 18),
            score: 10 + days,
            total: const Duration(hours: 3),
          ),
      ]);
      await controller.refresh();
      controller.show(ago(2));

      await controller.setGroup('Zalo', AppGroup.work, day: ago(2));

      expect(
        controller.shown!.summary.timeIn(AppGroup.work),
        const Duration(hours: 3),
      );
      final scores = await storedScores();
      expect(scores, hasLength(3), reason: 'one per day, none twice');
      expect(scores[ago(2)], greaterThan(12));
      expect(controller.shown!.healthScore, scores[ago(2)]);
      // The working time of the other day follows; its score stays.
      expect(scores[ago(1)], 11);
      expect(
        controller.history!.of(ago(1)).stored!.work,
        const Duration(hours: 3),
      );
      expect(controller.history!.of(ago(1)).work, const Duration(hours: 3));
      expect(scores[midnight], controller.data!.healthScore);
    });

    test('a day that lost records keeps its stored score', () async {
      final score = storedScore(
        ago(30, 18),
        score: 70,
        work: const Duration(hours: 5),
        total: const Duration(hours: 7),
      );
      await CalendarService.instance.saveHealthScores([score]);
      await storage.saveAppUsage([usage('Zalo', ago(30, 17), ago(30, 18))]);
      await controller.refresh();
      await controller.setGroup('Zalo', AppGroup.work, day: ago(30));
      expect((await storedScores())[ago(30)], 70);
      expect(controller.history!.of(ago(30)).work, const Duration(hours: 5));
    });

    test('changes of the past are told once', () async {
      await storage.saveAppUsage([usage('Orca', at(8), at(9))]);
      await controller.refresh();
      expect(notified, 1);
      await CalendarService.instance.addOrUpdateHealthScore(
        storedScore(ago(3, 18), score: 55),
      );
      await controller.refresh();
      expect(notified, 2);
      await controller.refresh();
      expect(notified, 2);
    });
  });

  group('exact times', () {
    DateTime ago(int days, [int hour = 0, int minute = 0]) => DateTime(
      midnight.year,
      midnight.month,
      midnight.day - days,
      hour,
      minute,
    );

    /// As if the app had last removed old records [days] ago.
    Future<void> lastResetWas(int days) async {
      DailyResetService.resetInstanceForTesting();
      SharedPreferences.setMockInitialValues({
        'last_reset_date': ago(days).toIso8601String(),
      });
      DailyResetService.instance.beforeReset = controller.saveExactTimes;
    }

    Future<List<dynamic>> storedJson() async =>
        await storage.getData('health_scores_data') as List;

    Future<Map<DateTime, Map<String, dynamic>>> storedByDay() async => {
      for (final json in (await storedJson()).cast<Map<String, dynamic>>())
        startOfDay(DateTime.fromMillisecondsSinceEpoch(json['date'])): json,
    };

    /// Three hours of Zalo and one of Safari on each of [days], with scores
    /// from an old version.
    Future<void> storeOldDays(List<int> days) async {
      await storage.saveAppUsage([
        for (final day in days) ...[
          oldUsage('Zalo', ago(day, 9), ago(day, 12)),
          oldUsage('Safari', ago(day, 13), ago(day, 14)),
        ],
      ]);
      await storage.saveData('health_scores_data', [
        for (final day in days)
          oldStoredScore(ago(day, 14), total: const Duration(hours: 4)),
      ]);
    }

    const hour = 3600000;

    test(
      'are saved before old records go, after days without the app',
      () async {
        await lastResetWas(4);
        await storeOldDays([34, 33, 32, 31, 30, 3]);
        await AppClassificationService.instance.setOverride(
          'Zalo',
          AppClassification.productive,
        );

        await controller.refresh();

        final left = recordsByDay(await storage.getAppUsage()).keys;
        expect(left, isNot(contains(ago(31))));
        final stored = await storedByDay();
        for (final day in [33, 32, 31, 30, 3]) {
          expect(stored[ago(day)]!['productiveTime'], 3 * hour, reason: '$day');
          expect(stored[ago(day)]!['distractingTime'], hour, reason: '$day');
          expect(stored[ago(day)]!['score'], 57, reason: '$day');
          expect(
            controller.history!.of(ago(day)).work,
            const Duration(hours: 3),
          );
        }
        // Its morning may already have gone four days ago.
        expect(stored[ago(34)]!['productiveTime'], 0);
        expect(stored[ago(34)], isNot(contains('recordedTime')));
      },
    );

    test('follow a group that changed just before a day expires', () async {
      await lastResetWas(0);
      await storeOldDays([29]);
      await controller.refresh();
      await controller.setGroup('Zalo', AppGroup.work);
      final shown = controller.history!.of(ago(29));
      expect(shown.work, const Duration(hours: 3));

      // The next day begins, and the records go.
      await storage.saveAppUsage([]);
      await controller.refresh();
      final left = controller.history!.of(ago(29));
      expect(left.summary, isNull);
      expect(left.work, shown.work);
      expect(left.total, shown.total);
      expect(left.score, 57);
    });

    test('follow a change from the old settings before the reset', () async {
      // Changed last night without the controller; the app quit right after.
      await lastResetWas(1);
      await storeOldDays([30]);
      await AppClassificationService.instance.setOverride(
        'Safari',
        AppClassification.productive,
      );
      // Not started by the controller, but by the timer of the service.
      await DailyResetService.instance.checkAndResetIfNeeded();
      expect((await storedByDay())[ago(30)]!['productiveTime'], hour);
    });

    test('are written only when something differs', () async {
      await lastResetWas(0);
      await storeOldDays([5, 4]);
      await controller.refresh();
      // A field this version does not know disappears with any write.
      final scores = await storedJson();
      expect((scores.first as Map)['recordedTime'], 4 * hour);
      (scores.first as Map)['canary'] = true;
      await storage.saveData('health_scores_data', scores);

      await controller.refresh();
      await controller.refresh();
      expect((await storedJson()).first, contains('canary'));

      await controller.setGroup('Zalo', AppGroup.work);
      expect((await storedJson()).first, isNot(contains('canary')));
    });

    test('survive resets and refreshes at the same moment', () async {
      await lastResetWas(1);
      await storeOldDays([30, 29, 2]);
      await Future.wait([
        DailyResetService.instance.checkAndResetIfNeeded(),
        controller.refresh(),
        DailyResetService.instance.checkAndResetIfNeeded(),
        controller.setGroup('Zalo', AppGroup.work),
      ]);
      await controller.refresh();
      final stored = await storedByDay();
      for (final day in [29, 2]) {
        expect(stored[ago(day)]!['productiveTime'], 3 * hour, reason: '$day');
      }
      expect(stored, hasLength(3));
    });

    test('do not bring back days that are being deleted', () async {
      final calendar = CalendarService.instance;
      await storage.saveAppUsage([usage('Zalo', ago(2, 9), ago(2, 12))]);
      final deleted = Completer<void>();
      final deleting = calendar.updateHealthScores((_) async {
        await deleted.future;
        return const [];
      });
      // As a reset that begins in the middle of it.
      final saving = controller.saveExactTimes();
      await pumpEventQueue();
      await storage.updateAppUsage((_) => const []);
      deleted.complete();
      await Future.wait([deleting, saving]);
      expect(await storedJson(), isEmpty);
    });

    test('and other changes of the scores do not lose each other', () async {
      final calendar = CalendarService.instance;
      await Future.wait([
        for (var day = 1; day <= 20; day++)
          calendar.addOrUpdateHealthScore(storedScore(ago(day, 9), score: day)),
        expectLater(
          calendar.updateHealthScores((_) => throw StateError('no')),
          throwsStateError,
        ),
        calendar.addOrUpdateHealthScore(storedScore(ago(21, 9), score: 21)),
      ]);
      expect(await calendar.getHealthScores(), hasLength(21));
    });
  });

  group('the app in front', () {
    // The tracker of the app itself, with the frontmost app and the clock
    // under control.
    late DateTime now;
    late MacOSAppTracker tracker;
    final mac = FakeMac();

    setUp(() {
      now = at(9);
      AppClock.use(() => now);
      controller.dispose();
      controller = DayController();
      notified = 0;
      controller.addListener(() => notified++);
      tracker = mac.install();
    });

    tearDown(() {
      tracker.stopTracking();
      MacOSAppTracker.useForTesting(null);
      AppClock.use(null);
    });

    /// [app] is in front for [length], seen every five seconds.
    Future<void> stay(String app, Duration length) async {
      mac.front = app;
      // The first look of a tracker that has just started.
      await pumpEventQueue();
      final end = now.add(length);
      while (now.isBefore(end)) {
        await tracker.pollOnce();
        now = now.add(const Duration(seconds: 5));
      }
      await tracker.pollOnce();
    }

    Duration shown(String app) => controller.data!.summary.apps
        .where((total) => total.appName == app)
        .fold(Duration.zero, (sum, total) => sum + total.time);

    test('counts before its session is stored, and once after', () async {
      await tracker.startTracking();
      await stay('Orca', const Duration(minutes: 20));
      expect(await storage.getAppUsage(), isEmpty);
      await controller.refresh();
      expect(shown('Orca'), const Duration(minutes: 20));
      expect(controller.data!.summary.blocks.single.group, AppGroup.work);

      // Every moment of the switch to another app counts it once.
      mac.front = 'Safari';
      now = now.add(const Duration(seconds: 5));
      final switching = tracker.pollOnce();
      final during = controller.refresh();
      await Future.wait([switching, during]);
      expect(
        shown('Orca').inSeconds,
        inInclusiveRange(20 * 60, 20 * 60 + 5),
      );
      await controller.refresh();
      expect(shown('Orca'), const Duration(minutes: 20, seconds: 5));
      expect(await storage.getAppUsage(), hasLength(1));
    });

    test('is never written, neither as use nor in a score', () async {
      await tracker.startTracking();
      await stay('Orca', const Duration(minutes: 30));
      await controller.refresh();
      expect(await storage.getAppUsage(), isEmpty);
      expect(await CalendarService.instance.getHealthScores(), isEmpty);
      expect(controller.data!.healthScore, isNull);

      await stay('Safari', const Duration(minutes: 10));
      await controller.refresh();
      final score = (await CalendarService.instance.getHealthScores()).single;
      expect(score.totalScreenTime, const Duration(minutes: 30));
      expect(score.distractingTime, Duration.zero);
      expect(shown('Safari'), const Duration(minutes: 10));
    });

    test('that was there before midnight counts on both days', () async {
      final yesterday = DateTime(midnight.year, midnight.month, midnight.day - 1);
      now = yesterday.add(const Duration(hours: 23, minutes: 50));
      await tracker.startTracking();
      await stay('Orca', const Duration(minutes: 9));
      await controller.refresh();
      expect(shown('Orca'), const Duration(minutes: 9));

      await stay('Orca', const Duration(minutes: 13));
      // Before the reset of the new day has stored anything.
      final facts = await CurrentUsage.read();
      expect(facts.stored, isEmpty);
      expect(facts.open.map((part) => part.duration.inMinutes), [10, 12]);

      await controller.refresh();
      expect(shown('Orca').inMinutes, 12);
      expect(controller.history!.of(yesterday).work!.inMinutes, 10);
      await controller.refresh();
      expect(shown('Orca').inMinutes, 12);
      expect(controller.history!.of(yesterday).work!.inMinutes, 10);
    });
  });

  group('focus sessions', () {
    FocusSession session({
      DateTime? start,
      DateTime? end,
      FocusSessionState state = FocusSessionState.completed,
      bool tracked = true,
      Duration focused = Duration.zero,
      String id = 'a',
    }) => FocusSession(
      id: id,
      type: FocusType.deepWork,
      state: state,
      startTime: start ?? at(9),
      endTime: end,
      distractionsTracked: tracked,
      productivityScore: 94.6,
      actualFocusTime: focused,
    );

    List<StripSession> shown(FocusSession session, {String? runningId}) =>
        stripSessions(
          [session],
          day: midnight,
          now: at(10),
          runningId: runningId,
        );

    test('have a name, and a score when distractions were tracked', () {
      expect(shown(session(end: at(9, 50))), [
        StripSession(at(9), at(9, 50), type: FocusType.deepWork, score: 95),
      ]);
      expect(shown(session(end: at(9, 50), tracked: false)), [
        StripSession(at(9), at(9, 50), type: FocusType.deepWork),
      ]);
    });

    test('of another day or shorter than a minute are left out', () {
      final yesterday = at(9).subtract(const Duration(days: 1));
      expect(
        shown(
          session(
            start: yesterday,
            end: yesterday.add(const Duration(hours: 1)),
          ),
        ),
        isEmpty,
      );
      expect(
        shown(session(end: at(9).add(const Duration(seconds: 50)))),
        isEmpty,
      );
    });

    test('grow while running, but not when the app quit during one', () {
      final open = session(
        state: FocusSessionState.active,
        focused: const Duration(minutes: 12),
      );
      expect(shown(open, runningId: 'a').single.end, at(10));
      expect(shown(open).single.end, at(9, 12));
    });
  });
}
