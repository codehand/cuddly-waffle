import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuddly_waffle/models/app_limit.dart';
import 'package:cuddly_waffle/services/app_classification_service.dart';
import 'package:cuddly_waffle/services/macos_app_tracker.dart';
import 'package:cuddly_waffle/services/storage_service.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/recorded_data.dart';
import 'package:cuddly_waffle/ui/rules_controller.dart';
import 'package:cuddly_waffle/ui/rules_model.dart';

import 'support/sample_days.dart';
import '../support/storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime(2026, 12, 23, 15, 20);
  final storage = StorageService.instance;

  /// The osascript call always fails harmlessly, so no test asks macOS.
  MacOSAppTracker tracker() => MacOSAppTracker.forTesting(
    runProcess: (_, _) async =>
        ProcessResult(0, 1, '', 'execution error: Connection is invalid.'),
    now: () => now,
  );

  late RulesController controller;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await clearStorage();
    await storage.removeData('app_classification_overrides');
    await storage.removeData('mindful_rules');
    await storage.removeData('reminder_overrides');
    await storage.removeData(MacOSAppTracker.idleThresholdKey);

    await storage.saveAppUsage([
      usage(
        'Orca',
        DateTime(2026, 12, 23, 9, 2, 11),
        DateTime(2026, 12, 23, 11, 13, 47),
      ),
      usage(
        'Google Chrome',
        DateTime(2026, 12, 23, 11, 13, 47),
        DateTime(2026, 12, 23, 11, 31, 2),
      ),
      usage(
        'Safari',
        DateTime(2026, 12, 23, 12, 0, 40),
        DateTime(2026, 12, 23, 12, 21, 5),
      ),
    ]);

    controller = RulesController(now: () => now, tracker: tracker());
    await controller.load();
  });

  AppRule row(String appName) =>
      controller.rows!.singleWhere((row) => row.appName == appName);

  test('a limit is saved at once and shown', () async {
    await controller.setLimit('Orca', const Duration(minutes: 30));

    final stored = await storage.getAppLimits();
    expect(stored.single.appName, 'Orca');
    expect(stored.single.dailyLimit, const Duration(minutes: 30));
    expect(stored.single.isEnabled, isTrue);
    expect(row('Orca').activeLimit, const Duration(minutes: 30));
  });

  test('"Không" turns a limit off without losing it', () async {
    final created = DateTime(2026, 11, 2, 19, 4);
    await storage.saveAppLimits([
      AppLimit(
        appName: 'Safari',
        dailyLimit: const Duration(minutes: 45),
        isEnabled: true,
        createdAt: created,
      ),
    ]);
    await controller.load();

    await controller.setLimit('Safari', null);
    final stored = await storage.getAppLimits();
    expect(stored.single.isEnabled, isFalse);
    expect(stored.single.dailyLimit, const Duration(minutes: 45));
    expect(stored.single.createdAt, created);
    expect(row('Safari').activeLimit, isNull);

    // Choosing a time again turns it back on, keeping its age.
    await controller.setLimit('Safari', const Duration(hours: 1));
    final again = await storage.getAppLimits();
    expect(again.single.isEnabled, isTrue);
    expect(again.single.dailyLimit, const Duration(hours: 1));
    expect(again.single.createdAt, created);
  });

  test('a limit stored by an older version shows as it is', () async {
    // Written without the fields newer versions know.
    await storage.saveData('app_limits_data', [
      {
        'appName': 'Google Chrome',
        'dailyLimit': const Duration(minutes: 90).inMilliseconds,
        'isEnabled': true,
        'createdAt': DateTime(2025, 7, 14, 10, 0).millisecondsSinceEpoch,
      },
    ]);
    await controller.load();
    expect(
      row('Google Chrome').activeLimit,
      const Duration(minutes: 90),
    );
  });

  test('changing a reminder changes no other app', () async {
    final safariBefore = row('Safari').reminder;

    await controller.setReminder('Google Chrome', null);
    expect(row('Google Chrome').reminder.after, isNull);
    expect(row('Google Chrome').reminder.fromOverride, isTrue);
    expect(row('Safari').reminder, safariBefore);

    // The saved rules were not touched at all.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('mindful_rules'), isNull);
  });

  test('a new time keeps whether it is bound to working hours', () async {
    // From the rules, Chrome reminds during working hours only.
    expect(row('Google Chrome').reminder.workHoursOnly, isTrue);

    await controller.setReminder(
      'Google Chrome',
      const Duration(minutes: 30),
    );
    expect(
      row('Google Chrome').reminder,
      const EffectiveReminder(
        after: Duration(minutes: 30),
        workHoursOnly: true,
        fromOverride: true,
      ),
    );

    await controller.setReminderWorkHours('Google Chrome', false);
    expect(
      row('Google Chrome').reminder,
      const EffectiveReminder(
        after: Duration(minutes: 30),
        fromOverride: true,
      ),
    );
  });

  test('changing the group is shared with the rest of the app', () async {
    expect(row('Google Chrome').group, AppGroup.distracting);
    await controller.setGroup('Google Chrome', AppGroup.work);
    expect(row('Google Chrome').group, AppGroup.work);
    final overrides =
        await AppClassificationService.instance.getOverrides();
    expect(overrides['Google Chrome'], AppClassification.productive);
  });

  test('the away threshold is a stored setting with 5 minutes as default',
      () async {
    expect(controller.idleThreshold, const Duration(minutes: 5));

    await controller.setIdleThreshold(const Duration(minutes: 10));
    expect(controller.idleThreshold, const Duration(minutes: 10));

    // Another tracker, as after a restart, reads the same choice.
    final restarted = tracker();
    await restarted.loadIdleThreshold();
    expect(restarted.idleThreshold, const Duration(minutes: 10));
  });

  test('unusable stored thresholds fall back to the default', () async {
    await storage.saveData(MacOSAppTracker.idleThresholdKey, 'soon');
    final fresh = tracker();
    await fresh.loadIdleThreshold();
    expect(fresh.idleThreshold, const Duration(minutes: 5));
  });

  test('turning tracking on and off tells the listeners', () async {
    expect(controller.tracker.trackingActive.value, isFalse);
    await controller.setTracking(true);
    expect(controller.tracker.trackingActive.value, isTrue);
    expect(controller.tracker.isTracking, isTrue);
    await controller.setTracking(false);
    expect(controller.tracker.trackingActive.value, isFalse);
  });

  test('deleting removes everything recorded and keeps everything set',
      () async {
    // What the user has set.
    await controller.setLimit('Orca', const Duration(hours: 2));
    await controller.setReminder('Safari', const Duration(minutes: 15));
    await controller.setGroup('Safari', AppGroup.other);
    await controller.setIdleThreshold(const Duration(minutes: 15));
    // What the app has recorded, as other versions and parts wrote it.
    await storage.saveHealthScores([
      {'anything': true},
    ]);
    await storage.saveData('daily_usage_data', [
      {'appName': 'Orca'},
    ]);
    await storage.saveData('focus_sessions', [
      {'id': 'session-1'},
    ]);
    await storage.saveData('focus_streak_2026-12-21', {'currentStreak': 3});
    await storage.saveData('focus_streak_2025-7-14', {'currentStreak': 1});
    await storage.saveData('usage_patterns', [
      {'type': 'doomscrolling'},
    ]);
    await storage.saveData('prompt_history', [
      {'ruleId': 'work_focus'},
    ]);
    await storage.saveData('limit_notices', {
      'day': '2026-12-23',
      'apps': {'Orca': 'warned'},
    });

    await controller.deleteAllData();

    // Recorded: gone, streaks of any age included.
    expect(await storage.getAppUsage(), isEmpty);
    expect(await storage.getHealthScores(), isEmpty);
    for (final key in RecordedData.keys) {
      expect(await storage.getData(key), isNull, reason: key);
    }
    expect(await storage.getData('focus_streak_2026-12-21'), isNull);
    expect(await storage.getData('focus_streak_2025-7-14'), isNull);

    // Set by the user: still there, the limit included.
    final limits = await storage.getAppLimits();
    expect(limits.single.appName, 'Orca');
    expect(limits.single.dailyLimit, const Duration(hours: 2));
    expect(row('Safari').reminder.after, const Duration(minutes: 15));
    expect(row('Safari').group, AppGroup.other);
    expect(controller.idleThreshold, const Duration(minutes: 15));
    expect(controller.rows!.map((r) => r.appName), ['Orca', 'Safari']);
  });
}
