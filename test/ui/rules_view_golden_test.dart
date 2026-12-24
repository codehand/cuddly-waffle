import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuddly_waffle/models/app_limit.dart';
import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/models/mindful_rule.dart';
import 'package:cuddly_waffle/services/macos_app_tracker.dart';
import 'package:cuddly_waffle/services/mindfulness_service.dart';
import 'package:cuddly_waffle/services/notification_service.dart';
import 'package:cuddly_waffle/services/storage_service.dart';
import 'package:cuddly_waffle/ui/places.dart';
import 'package:cuddly_waffle/ui/rules_controller.dart';
import 'package:cuddly_waffle/ui/rules_view.dart';

import 'support/harness.dart';
import 'support/sample_days.dart';
import '../support/fake_notifications.dart';
import '../support/storage.dart';

/// A week of realistic use before the day of the design: more than twenty
/// distinct apps, hundreds of uneven records a day.
List<AppUsage> weekRecords() => [
  for (final (day, seed, count, to) in [
    (DateTime(2026, 12, 17), 31, 180, 17.8),
    (DateTime(2026, 12, 18), 32, 240, 18.4),
    (DateTime(2026, 12, 19), 33, 90, 13.2),
    (DateTime(2026, 12, 20), 34, 120, 16.1),
    (DateTime(2026, 12, 21), 35, 310, 19.0),
    (DateTime(2026, 12, 22), 36, 260, 17.2),
  ])
    ...sampleDay(day, seed: seed, count: count, to: to),
  ...normalDay(),
];

void main() {
  final now = DateTime(2026, 12, 23, 15, 20);
  final storage = StorageService.instance;

  setUpAll(() async {
    await loadFonts();
    useTolerantGoldens();
  });

  setUp(() async {
    NotificationService.useForTesting(
      NotificationService.forTesting(system: FakeSystem()),
    );
    SharedPreferences.setMockInitialValues({});
    await clearStorage();
    await storage.removeData('app_classification_overrides');
    await storage.removeData('mindful_rules');
    await storage.removeData('reminder_overrides');
    await storage.removeData(MacOSAppTracker.idleThresholdKey);
  });

  tearDown(() => NotificationService.useForTesting(null));

  Future<void> seedFullState() async {
    await storage.saveAppUsage(weekRecords());
    await storage.saveAppLimits([
      AppLimit(
        appName: 'Google Chrome',
        dailyLimit: const Duration(hours: 1),
        isEnabled: true,
        createdAt: DateTime(2026, 11, 2, 19, 4),
      ),
      AppLimit(
        appName: 'Safari',
        dailyLimit: const Duration(minutes: 30),
        isEnabled: true,
        createdAt: DateTime(2026, 11, 2, 19, 5),
      ),
      // Never used on this Mac: the row stays visible all the same.
      AppLimit(
        appName: 'YouTube',
        dailyLimit: const Duration(hours: 2),
        isEnabled: true,
        createdAt: DateTime(2026, 10, 1, 12, 0),
      ),
      // An uneven value from an older version of the app.
      AppLimit(
        appName: 'Telegram',
        dailyLimit: const Duration(minutes: 90),
        isEnabled: true,
        createdAt: DateTime(2025, 7, 14, 10, 0),
      ),
    ]);
    await MindfulnessService.instance.setReminderOverride(
      'Zalo',
      const ReminderOverride(after: Duration(minutes: 15), workHoursOnly: true),
    );
  }

  Future<RulesController> pumpRules(
    WidgetTester tester, {
    Size size = const Size(1000, 700),
    bool tracking = true,
  }) async {
    final controller = RulesController(
      now: () => now,
      tracker: MacOSAppTracker.forTesting(
        runProcess: (_, _) async =>
            ProcessResult(0, 1, '', 'execution error: Connection is invalid.'),
        now: () => now,
      ),
    );
    controller.tracker.trackingActive.value = tracking;
    await controller.load();
    await pumpInWindow(
      tester,
      RulesView(controller: controller),
      size: size,
      place: AppPlace.rules,
    );
    return controller;
  }

  for (final width in [1000, 700]) {
    final size = Size(width.toDouble(), 700);
    group('$width wide', () {
      goldenTest('a full table', (tester) async {
        await seedFullState();
        await pumpRules(tester, size: size);
        await expectGolden('rules_normal_$width');
      });

      goldenTest('nothing recorded yet', (tester) async {
        await pumpRules(tester, size: size);
        await expectGolden('rules_empty_$width');
      });

      goldenTest('notifications turned off in macOS', (tester) async {
        await NotificationService.instance.askPermission();
        await pumpRules(tester, size: size);
        await expectGolden('rules_blocked_$width');
      });
    });
  }

  goldenTest('searching the table', (tester) async {
    await seedFullState();
    await pumpRules(tester);
    await tester.enterText(find.byType(TextField), 'chr');
    await tester.pumpAndSettle();
    await expectGolden('rules_search_1000');
  });

  goldenTest('the menu of a reminder', (tester) async {
    await seedFullState();
    await pumpRules(tester);
    await tester.tap(
      find.bySemanticsLabel(RegExp('^Nhắc nhở cho Google Chrome')),
    );
    await tester.pumpAndSettle();
    await expectGolden('rules_reminder_menu_1000');
  });

  goldenTest('the question before deleting everything', (tester) async {
    await seedFullState();
    await pumpRules(tester);
    await tester.ensureVisible(find.text('Xoá toàn bộ dữ liệu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xoá toàn bộ dữ liệu'));
    await tester.pumpAndSettle();
    await expectGolden('rules_delete_1000');
  });
}
