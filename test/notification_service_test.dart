import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dart:io';

import 'package:cuddly_waffle/models/app_limit.dart';
import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/models/mindful_prompt.dart';
import 'package:cuddly_waffle/services/macos_app_tracker.dart';
import 'package:cuddly_waffle/services/notification_service.dart';
import 'package:cuddly_waffle/services/storage_service.dart';
import 'package:cuddly_waffle/ui/announcer.dart';
import 'package:cuddly_waffle/ui/menu_bar_strings.dart';

import 'support/fake_notifications.dart';
import 'ui/support/sample_days.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime(2026, 12, 23, 14, 7, 9);
  late FakeSystem system;
  late bool windowInFront;
  late List<AppNotice> inWindow;
  late List<String> opened;

  NotificationService makeService() {
    final service = NotificationService.forTesting(
      system: system,
      now: () => now,
    );
    service.attach(
      showInWindow: (say) => inWindow.add(say()),
      openPlace: opened.add,
      windowInFront: () => windowInFront,
    );
    return service;
  }

  const notice = AppNotice(kind: 'reminder', title: 'Nghỉ mắt một chút');

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.instance.saveAppUsage([]);
    await StorageService.instance.saveAppLimits([]);
    await StorageService.instance.removeData('limit_notices');
    system = FakeSystem();
    windowInFront = true;
    inWindow = [];
    opened = [];
  });

  group('where a notice appears', () {
    test('in the window when it is in front, and only there', () async {
      final service = makeService();
      await service.deliver(() => notice);

      expect(inWindow, hasLength(1));
      expect(system.shown, isEmpty);
      expect(system.prompts, 0, reason: 'no permission prompt at start');
    });

    test('as a macOS notification when the window is hidden or behind',
        () async {
      windowInFront = false;
      system.promptAnswer = true;
      final service = makeService();
      await service.deliver(() => notice);

      expect(system.shown, hasLength(1));
      expect(inWindow, isEmpty, reason: 'never both');
      expect(service.permission.value, NotificationPermission.granted);
    });

    test('permission is asked once, at the first thing to show', () async {
      windowInFront = false;
      system.promptAnswer = true;
      final service = makeService();
      await service.deliver(() => notice);
      await service.deliver(() => const AppNotice(kind: 'cue', title: 'Hai'));

      expect(system.prompts, 1);
      expect(system.shown, hasLength(2));
    });

    test('permission given in an earlier run never prompts again', () async {
      windowInFront = false;
      system.enabled = true;
      final service = makeService();
      await service.deliver(() => notice);

      expect(system.prompts, 0);
      expect(system.shown, hasLength(1));
    });

    test('refusal keeps the app working and explains itself in the window',
        () async {
      windowInFront = false;
      system.promptAnswer = false;
      final service = makeService();
      await service.deliver(() => notice);

      expect(system.shown, isEmpty);
      expect(service.permission.value, NotificationPermission.denied);

      // Back at the window: the next notice also brings the hint, once.
      windowInFront = true;
      await service.deliver(() => notice);
      expect(inWindow, hasLength(2));
      expect(inWindow.last.title, MenuBarStrings.notificationsOffTitle);
      await service.deliver(() => notice);
      expect(
        inWindow.where(
          (shown) => shown.title == MenuBarStrings.notificationsOffTitle,
        ),
        hasLength(1),
      );
    });

    test('a broken plugin counts as refusal, not as a crash', () async {
      windowInFront = false;
      system.ready = false;
      final service = makeService();
      await service.deliver(() => notice);

      expect(system.shown, isEmpty);
      expect(service.permission.value, NotificationPermission.denied);
    });

    test('permission given later in System Settings counts without asking',
        () async {
      windowInFront = false;
      final service = makeService();
      await service.deliver(() => notice);
      expect(service.permission.value, NotificationPermission.denied);
      expect(system.prompts, 1);

      system.enabled = true;
      await service.deliver(() => notice);
      expect(system.shown, hasLength(1));
      expect(system.prompts, 1);
    });

    test('looking at the permission never asks, asking does', () async {
      final service = makeService();
      await service.checkPermission();
      expect(service.permission.value, NotificationPermission.unknown);
      expect(system.prompts, 0);

      system.promptAnswer = true;
      await service.askPermission();
      expect(service.permission.value, NotificationPermission.granted);
      expect(system.prompts, 1);

      // Turned off in System Settings.
      system.enabled = false;
      await service.checkPermission();
      expect(service.permission.value, NotificationPermission.denied);
    });

    test('a click on a notification opens the fitting view', () async {
      windowInFront = false;
      system.enabled = true;
      final service = makeService();
      await service.deliver(() => const AppNotice(
          kind: 'limit', title: 'Hết giờ', opens: 'rules'));

      expect(system.shown.single.$4, 'rules');
      system.onTap!('rules');
      expect(opened, ['rules']);
    });
  });

  group('daily limits', () {
    final chrome = AppLimit(
      appName: 'Google Chrome',
      dailyLimit: const Duration(hours: 1),
      isEnabled: true,
      createdAt: DateTime(2026, 11, 2),
    );

    AppUsage piece(String app, DateTime start, Duration length) =>
        usage(app, start, start.add(length));

    Future<void> storeChromeUsage(Duration total) async {
      // Uneven pieces, like the tracker writes them.
      final records = [
        piece('Google Chrome', DateTime(2026, 12, 23, 9, 12, 7), total * 0.43),
        piece('Google Chrome', DateTime(2026, 12, 23, 10, 1, 44), total * 0.31),
        piece('Google Chrome', DateTime(2026, 12, 23, 13, 27, 2),
            total - total * 0.43 - total * 0.31),
        // Yesterday does not count.
        piece('Google Chrome', DateTime(2026, 12, 22, 9, 0, 0),
            const Duration(hours: 3)),
      ];
      await StorageService.instance.saveAppUsage(records);
    }

    test('one warning at 80 percent, one when passed, per app and day',
        () async {
      windowInFront = false;
      system.enabled = true;
      await StorageService.instance.saveAppLimits([chrome]);
      await storeChromeUsage(const Duration(minutes: 50, seconds: 24));

      final service = makeService();
      await service.checkLimits();
      await service.checkLimits();
      expect(system.shown, hasLength(1));
      expect(system.shown.single.$2,
          MenuBarStrings.limitNearTitle('Google Chrome'));

      await storeChromeUsage(const Duration(minutes: 61, seconds: 2));
      await service.checkLimits();
      await service.checkLimits();
      expect(system.shown, hasLength(2));
      expect(system.shown.last.$2,
          MenuBarStrings.limitOverTitle('Google Chrome'));
      expect(system.shown.last.$4, 'rules');
      expect(system.shown.last.$1, system.shown.first.$1,
          reason: 'the passed warning replaces the 80 percent one in '
              'Notification Center');
    });

    test('a restart does not repeat the warnings', () async {
      windowInFront = false;
      system.enabled = true;
      await StorageService.instance.saveAppLimits([chrome]);
      await storeChromeUsage(const Duration(minutes: 55));

      await makeService().checkLimits();
      expect(system.shown, hasLength(1));

      // The same day after a restart: a fresh service, the same storage.
      await makeService().checkLimits();
      expect(system.shown, hasLength(1));
    });

    test('a disabled limit and a quiet app stay silent', () async {
      windowInFront = false;
      system.enabled = true;
      await StorageService.instance.saveAppLimits([
        chrome.copyWith(isEnabled: false),
        AppLimit(
          appName: 'Safari',
          dailyLimit: const Duration(minutes: 30),
          isEnabled: true,
          createdAt: DateTime(2026, 11, 2),
        ),
      ]);
      await storeChromeUsage(const Duration(hours: 2));

      await makeService().checkLimits();
      expect(system.shown, isEmpty);
    });

    test('the warning comes while the user still sits in the app', () async {
      // The probe from the review: a 60-minute limit on Google Chrome and
      // two hours in Chrome without a break. The session never ends, so
      // nothing is stored; only the running session can warn in time.
      windowInFront = false;
      system.enabled = true;
      await StorageService.instance.saveAppLimits([chrome]);

      var current = DateTime(2026, 12, 23, 9, 0, 7);
      final tracker = MacOSAppTracker.forTesting(
        runProcess: (executable, arguments) async =>
            ProcessResult(0, 0, 'Google Chrome\n', ''),
        now: () => current,
      );
      await tracker.startTracking();
      addTearDown(tracker.stopTracking);
      // Let the first poll finish, so the session starts at this moment.
      await pumpEventQueue();
      final sessionStart = current;
      Future<void> inChromeUntil(Duration sinceStart) async {
        while (current.difference(sessionStart) < sinceStart) {
          current = current.add(const Duration(seconds: 5));
          await tracker.pollOnce();
        }
      }

      final service = NotificationService.forTesting(
        system: system,
        now: () => current,
        runningUsage: () => tracker.runningUsage,
      );
      service.attach(
        showInWindow: (say) => inWindow.add(say()),
        openPlace: opened.add,
        windowInFront: () => windowInFront,
      );

      await inChromeUntil(const Duration(minutes: 48));
      await service.checkLimits();
      expect(system.shown, hasLength(1),
          reason: 'the first notice comes at minute 48, in Chrome');
      expect(system.shown.single.$2,
          MenuBarStrings.limitNearTitle('Google Chrome'));

      await inChromeUntil(const Duration(minutes: 60));
      await service.checkLimits();
      expect(system.shown, hasLength(2),
          reason: 'the second at minute 60, still in Chrome');
      expect(system.shown.last.$2,
          MenuBarStrings.limitOverTitle('Google Chrome'));

      await inChromeUntil(const Duration(minutes: 120));
      await service.checkLimits();
      expect(system.shown, hasLength(2),
          reason: 'and nothing more for the rest of the two hours');
    });

    test('passing the limit straight away gives only the passed warning',
        () async {
      windowInFront = false;
      system.enabled = true;
      await StorageService.instance.saveAppLimits([chrome]);
      await storeChromeUsage(const Duration(hours: 1, minutes: 30));

      final service = makeService();
      await service.checkLimits();
      expect(system.shown, hasLength(1));
      expect(system.shown.single.$2,
          MenuBarStrings.limitOverTitle('Google Chrome'));
    });
  });

  group('Notification Center hygiene', () {
    test('a new reminder replaces the previous one instead of piling up',
        () async {
      windowInFront = false;
      system.enabled = true;
      final service = makeService();
      final prompts = MindfulPromptTemplates.mindfulPrompts();
      const quarter = Duration(minutes: 15);
      await service
          .deliver(() => reminderNotice(prompts.first, 'Google Chrome', quarter));
      await service
          .deliver(() => reminderNotice(prompts.last, 'Google Chrome', quarter * 2));
      await service.deliver(() => reminderNotice(prompts.last, 'Safari', quarter));

      expect(system.shown.map((shown) => shown.$2), [
        '15 phút ở Google Chrome',
        '30 phút ở Google Chrome',
        '15 phút ở Safari',
      ]);
      expect(system.shown[0].$1, system.shown[1].$1,
          reason: 'same id, so macOS shows only the newest');
      expect(system.shown[2].$1, isNot(system.shown[0].$1),
          reason: 'another app, another reminder');
    });

    test('notices of different apps and kinds keep their own place',
        () async {
      windowInFront = false;
      system.enabled = true;
      final service = makeService();
      await service.deliver(() => const AppNotice(
          kind: 'limit', title: 'A', replaces: 'limit:Google Chrome'));
      await service.deliver(() => const AppNotice(
          kind: 'limit', title: 'B', replaces: 'limit:Safari'));
      await service.deliver(
          () => const AppNotice(kind: 'achievement', title: 'Thành tích'));

      final ids = system.shown.map((shown) => shown.$1).toSet();
      expect(ids, hasLength(3));
    });
  });
}
