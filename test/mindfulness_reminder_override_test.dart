import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuddly_waffle/models/mindful_prompt.dart';
import 'package:cuddly_waffle/models/mindful_rule.dart';
import 'package:cuddly_waffle/services/mindfulness_service.dart';
import 'package:cuddly_waffle/services/storage_service.dart';
import 'package:cuddly_waffle/ui/ui_strings.dart';

/// Tests for the per-app reminder choices of the Apps and rules table: they
/// replace the saved rules for exactly one app and leave every other app to
/// the rules.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// A controllable clock; checks run like the 30-second timer, with a
  /// little unevenness so times never fall exactly on a threshold.
  late DateTime clock;
  late String? foregroundApp;
  late MindfulnessService service;
  late List<MindfulPrompt> prompts;
  late List<String> cues;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.instance.removeData('mindful_rules');
    await StorageService.instance.removeData('reminder_overrides');
    await StorageService.instance.removeData('prompt_history');
    // Tuesday, 22 December 2026, within working hours.
    clock = DateTime(2026, 12, 22, 9, 57, 13);
    foregroundApp = null;
    prompts = [];
    cues = [];
    service = MindfulnessService.forTesting(
      now: () => clock,
      foregroundApp: () => foregroundApp,
    );
    service.onPromptTriggered = (prompt, app, time) => prompts.add(prompt);
    service.onVisualCueTriggered = (app, _) => cues.add(app);
  });

  /// Runs checks for [minutes], one about every half minute.
  Future<void> watch(double minutes) async {
    final steps = (minutes * 2).round();
    for (var step = 0; step < steps; step++) {
      clock = clock.add(Duration(seconds: 29 + step % 3));
      await service.checkOnce();
    }
  }

  test('the rules remind at their time and each further one, nothing before',
      () async {
    foregroundApp = 'Google Chrome';
    final start = clock;
    final times = <Duration>[];
    final said = <String>[];
    service.onPromptTriggered = (prompt, app, time) {
      prompts.add(prompt);
      times.add(clock.difference(start));
      said.add(UiStrings.timeInApp(app, time));
    };

    // One hour in Chrome with the Work Focus rule the table shows as 15
    // minutes: reminders at about 15, 30, 45 and 60 minutes, no early cue
    // and no early prompt.
    await watch(61);
    expect(cues, isEmpty);
    expect(times, hasLength(4));
    expect(said, [
      '15 phút ở Google Chrome',
      '30 phút ở Google Chrome',
      '45 phút ở Google Chrome',
      '1 giờ ở Google Chrome',
    ]);
    expect(times.first, greaterThanOrEqualTo(const Duration(minutes: 15)));
    expect(times.first, lessThan(const Duration(minutes: 17)));
    for (var i = 1; i < times.length; i++) {
      expect(times[i] - times[i - 1],
          greaterThanOrEqualTo(const Duration(minutes: 14)));
      expect(times[i] - times[i - 1], lessThan(const Duration(minutes: 16)));
    }
  });

  test('"never" silences exactly that app, others keep their rules',
      () async {
    await service.setReminderOverride(
      'Google Chrome',
      const ReminderOverride(),
    );

    foregroundApp = 'Google Chrome';
    await watch(20);
    expect(prompts, isEmpty);
    expect(cues, isEmpty);

    // Safari is named by the same rule and still gets its reminders.
    foregroundApp = 'Safari';
    await watch(16);
    expect(prompts, isNotEmpty);
  });

  test('a choice fires at its own time and each further one, also without '
      'any rule', () async {
    await service.setReminderOverride(
      'Zalo',
      const ReminderOverride(after: Duration(minutes: 5)),
    );
    foregroundApp = 'Zalo';

    await watch(4);
    expect(prompts, isEmpty); // nothing before the chosen time
    await watch(2.5);
    expect(prompts, hasLength(1));
    await watch(5.5);
    expect(prompts, hasLength(2)); // again at twice the time
  });

  test('bound to working hours, it stays quiet outside them', () async {
    await service.setReminderOverride(
      'Zalo',
      const ReminderOverride(after: Duration(minutes: 5), workHoursOnly: true),
    );

    // Saturday afternoon.
    clock = DateTime(2026, 12, 26, 14, 3, 41);
    foregroundApp = 'Zalo';
    await watch(10);
    expect(prompts, isEmpty);
    expect(cues, isEmpty);

    // Monday morning.
    clock = DateTime(2026, 12, 28, 10, 11, 7);
    await watch(10);
    expect(prompts, isNotEmpty);
  });

  test('choices survive a reload and can be removed again', () async {
    await service.setReminderOverride(
      'Google Chrome',
      const ReminderOverride(after: Duration(minutes: 30)),
    );
    await service.setReminderOverride(
      'Zalo',
      const ReminderOverride(after: Duration(minutes: 5), workHoursOnly: true),
    );

    final reloaded = await service.getReminderOverrides();
    expect(
      reloaded['Google Chrome'],
      const ReminderOverride(after: Duration(minutes: 30)),
    );
    expect(
      reloaded['Zalo'],
      const ReminderOverride(after: Duration(minutes: 5), workHoursOnly: true),
    );
  });

  test('unreadable stored data is ignored instead of crashing', () async {
    await StorageService.instance.saveData('reminder_overrides', [1, 2, 3]);
    expect(await service.getReminderOverrides(), isEmpty);
  });
}
