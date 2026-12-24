import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuddly_waffle/models/mindful_prompt.dart';
import 'package:cuddly_waffle/models/mindful_rule.dart';
import 'package:cuddly_waffle/services/mindfulness_service.dart';
import 'package:cuddly_waffle/services/storage_service.dart';

/// Controllable clock injected into the service.
class FakeClock {
  FakeClock(this.current);
  DateTime current;
  void advance(Duration d) => current = current.add(d);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeClock clock;
  String? foreground;
  late MindfulnessService service;
  late List<MindfulPrompt> prompts;
  late List<String> cues;
  late int tickIndex;

  // Timer.periodic fires a little late and never on the exact second; each
  // tick drifts by an uneven amount so timings resemble real monitoring.
  const lateMs = [340, 120, 450, 80, 290, 170, 60, 380, 230, 140];

  /// Advances the clock roughly one 30-second monitoring interval (or
  /// [advance]) and runs one check, as the timer would.
  Future<void> tick({Duration? advance}) async {
    final jitter = lateMs[tickIndex++ % lateMs.length];
    clock.advance(advance ?? Duration(milliseconds: 30000 + jitter));
    await service.checkOnce();
  }

  Future<List<Map<String, dynamic>>> history() async {
    final data = await StorageService.instance.getData('prompt_history');
    if (data == null) return [];
    return List<Map<String, dynamic>>.from(data);
  }

  MindfulRule makeRule({
    String id = 'test_rule',
    List<String> apps = const ['Chrome'],
    InterventionLevel maxLevel = InterventionLevel.mindful,
    Duration warning = const Duration(minutes: 2),
    Duration reflection = const Duration(minutes: 60),
  }) {
    return MindfulRule(
      id: id,
      name: 'Test rule',
      description: 'Rule used in tests',
      targetApps: apps,
      scheduleType: ScheduleType.always,
      maxLevel: maxLevel,
      warningThreshold: warning,
      reflectionThreshold: reflection,
      createdAt: clock.current,
    );
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    // StorageService caches its SharedPreferences instance across tests, so
    // clear the keys through the service rather than relying on fresh mocks.
    await StorageService.instance.removeData('mindful_rules');
    await StorageService.instance.removeData('prompt_history');

    // A Tuesday morning inside work hours, so workHours rules are active.
    clock = FakeClock(DateTime(2026, 1, 13, 9, 30));
    foreground = null;
    tickIndex = 0;
    prompts = [];
    cues = [];
    service = MindfulnessService.forTesting(
      now: () => clock.current,
      foregroundApp: () => foreground,
    );
    service.onPromptTriggered = (prompt, app, time) => prompts.add(prompt);
    service.onVisualCueTriggered = (app, time) => cues.add(app);
  });

  group('app name matching', () {
    test('matches whole words without regard to case', () {
      final rule = makeRule(apps: ['Chrome']);
      expect(rule.matchesApp('Google Chrome'), isTrue);
      expect(rule.matchesApp('chrome'), isTrue);
      expect(rule.matchesApp('CHROME'), isTrue);
      expect(rule.matchesApp('Chromium'), isFalse);
    });

    test('a short name never matches part of a longer word', () {
      expect(makeRule(apps: ['Note']).matchesApp('Notes'), isFalse);
      expect(makeRule(apps: ['Mail']).matchesApp('Mailplane'), isFalse);
      expect(makeRule(apps: ['Chat']).matchesApp('ChatGPT'), isFalse);
      expect(makeRule(apps: ['Mail']).matchesApp('Mail'), isTrue);
    });

    test('multi-word names match as a whole phrase', () {
      expect(makeRule(apps: ['Google Chrome']).matchesApp('Google Chrome'),
          isTrue);
      expect(makeRule(apps: ['Google Chrome']).matchesApp('Chrome'), isFalse);
      expect(
          makeRule(apps: ['Google Chrome']).matchesApp('Google Chrome Canary'),
          isTrue);
    });
  });

  group('a rule listing "Chrome" fires for Google Chrome', () {
    test('the default Work Focus rule reminds at its 15 minutes, not before',
        () async {
      // No stored rules: the service falls back to its defaults.
      foreground = 'Google Chrome';
      final start = clock.current;

      // Quiet until the chosen time is reached: no early cue, no early
      // prompt.
      for (var i = 0; i < 29; i++) {
        await tick();
      }
      expect(await history(), isEmpty);
      expect(cues, isEmpty);

      for (var i = 0; i < 3; i++) {
        await tick();
      }
      final shown = await history();
      expect(shown, hasLength(1));
      expect(shown.single['ruleId'], 'work_focus');
      expect(shown.single['appName'], 'Google Chrome');
      // The table says 15 minutes, and that is when the reminder comes,
      // as a prompt rather than a cue.
      final firstAt = DateTime.fromMillisecondsSinceEpoch(
          shown.single['timestamp'] as int);
      expect(firstAt.difference(start),
          greaterThanOrEqualTo(const Duration(minutes: 15)));
      expect(cues, isEmpty);
      expect(prompts.single.level, InterventionLevel.mindful);
    });

    test('rules saved by an older version fire without being edited',
        () async {
      // Stored exactly as an older version wrote it, app names included.
      await StorageService.instance.saveData('mindful_rules', [
        {
          'id': 'legacy_rule',
          'name': 'Work Focus',
          'description': 'Saved by an older version',
          'targetApps': ['Chrome', 'Safari'],
          'scheduleType': 'always',
          'startTime': null,
          'endTime': null,
          'weekdays': null,
          'maxLevel': 'mindful',
          'warningThreshold': 10,
          'reflectionThreshold': 20,
          'isEnabled': true,
          'createdAt': clock.current.millisecondsSinceEpoch,
          'lastTriggered': null,
        }
      ]);
      foreground = 'Google Chrome';

      for (var i = 0; i < 21; i++) {
        await tick();
      }

      final shown = await history();
      expect(shown, isNotEmpty);
      expect(shown.first['ruleId'], 'legacy_rule');
      expect(shown.first['appName'], 'Google Chrome');
    });
  });

  group('spacing', () {
    test('one reminder per full threshold, never closer than five minutes',
        () async {
      // Two-minute threshold: reached far more often than reminders may
      // come, so the five-minute spacing decides: ~2, ~7, ~12 minutes.
      await service.saveMindfulRules([makeRule(apps: ['Safari'])]);
      foreground = 'Safari';

      for (var i = 0; i < 30; i++) {
        await tick();
      }

      final shown = await history();
      expect(shown, hasLength(3));
      for (var i = 1; i < shown.length; i++) {
        final gap = Duration(
            milliseconds: (shown[i]['timestamp'] as int) -
                (shown[i - 1]['timestamp'] as int));
        expect(gap, greaterThanOrEqualTo(MindfulnessService.reminderCooldown),
            reason: 'two reminders came closer than the cooldown');
      }
      expect(cues, isEmpty);
    });

    test('the stronger wording from twice the time on, within maxLevel',
        () async {
      await service.saveMindfulRules([
        makeRule(
          apps: ['Safari'],
          maxLevel: InterventionLevel.reflective,
          warning: const Duration(minutes: 10),
        )
      ]);
      foreground = 'Safari';

      for (var i = 0; i < 42; i++) {
        await tick();
      }

      final shown = await history();
      expect(shown.map((e) => e['level']), ['mindful', 'reflective']);
    });
  });

  group('maxLevel', () {
    test('a rule limited to mindful never shows reflective but still reminds',
        () async {
      await service.saveMindfulRules([
        makeRule(
          apps: ['Safari'],
          maxLevel: InterventionLevel.mindful,
          warning: const Duration(minutes: 2),
          reflection: const Duration(minutes: 3),
        )
      ]);
      foreground = 'Safari';
      final start = clock.current;

      for (var i = 0; i < 20; i++) {
        await tick();
      }

      final shown = await history();
      // The second reminder lies past twice the threshold, where the
      // stronger wording would be used, and is capped at mindful.
      expect(shown.map((e) => e['level']), ['mindful', 'mindful']);
      for (final prompt in prompts) {
        expect(prompt.level.index,
            lessThanOrEqualTo(InterventionLevel.mindful.index));
      }
      final secondAt = DateTime.fromMillisecondsSinceEpoch(
          shown.last['timestamp'] as int);
      expect(secondAt.difference(start),
          greaterThanOrEqualTo(const Duration(minutes: 4)));
    });
  });

  group('sessions', () {
    test('leaving an app and returning starts a new session', () async {
      await service.saveMindfulRules([makeRule(apps: ['Safari'])]);
      foreground = 'Safari';
      for (var i = 0; i < 16; i++) {
        await tick();
      }
      final shownBeforeLeaving = (await history()).length;
      expect(shownBeforeLeaving, greaterThan(0));

      // Away long enough that the cooldown also expires, so only a fresh
      // session can explain the silence after returning.
      foreground = 'Xcode';
      for (var i = 0; i < 13; i++) {
        await tick();
      }

      foreground = 'Safari';
      await tick();
      expect((await history()).length, shownBeforeLeaving,
          reason: 'returning must not reuse the old session duration');

      // The new session counts its own two minutes before reminding again.
      for (var i = 0; i < 5; i++) {
        await tick();
      }
      final shown = await history();
      expect(shown.length, shownBeforeLeaving + 1);
      expect(shown.last['level'], 'mindful');
    });

    test('a short switch away does not restart the session', () async {
      await service.saveMindfulRules([
        makeRule(apps: ['Safari'], warning: const Duration(minutes: 20))
      ]);
      foreground = 'Safari';
      await tick();
      final sessionStart = clock.current;
      for (var i = 0; i < 9; i++) {
        await tick();
      }

      // One check sees another app, and Safari is back under 30 seconds
      // later.
      foreground = 'Xcode';
      await tick();
      foreground = 'Safari';
      await tick(advance: const Duration(seconds: 29));

      for (var i = 0; i < 31; i++) {
        await tick();
      }

      final shown = await history();
      expect(shown, isNotEmpty);
      final firstShown = DateTime.fromMillisecondsSinceEpoch(
          shown.first['timestamp'] as int);
      final offset = firstShown.difference(sessionStart);
      // The 20-minute warning threshold counted from the original session
      // start; a restarted session would push this far later.
      expect(offset, greaterThanOrEqualTo(const Duration(minutes: 20)));
      expect(offset, lessThan(const Duration(minutes: 21)));
    });

    test('time asleep does not count as time in the app', () async {
      await service.saveMindfulRules([makeRule(apps: ['Safari'])]);
      foreground = 'Safari';

      // Half a minute in Safari, then the Mac sleeps for three hours with
      // Safari still in front: no check runs while it is asleep.
      await tick();
      await tick();
      await tick(advance: const Duration(hours: 3));
      final wake = clock.current;
      expect(await history(), isEmpty,
          reason: 'waking must not treat the sleep as one long session');

      // The session restarts at the wake-up check and counts its own two
      // minutes before the reminder.
      for (var i = 0; i < 5; i++) {
        await tick();
      }
      final shown = await history();
      expect(shown, hasLength(1));
      expect(shown.single['level'], 'mindful');
      final firstShown = DateTime.fromMillisecondsSinceEpoch(
          shown.single['timestamp'] as int);
      expect(firstShown.difference(wake),
          greaterThanOrEqualTo(const Duration(minutes: 2)));
      expect(firstShown.difference(wake),
          lessThan(const Duration(seconds: 160)));
    });

    test('a check that is only slightly late keeps the session', () async {
      await service.saveMindfulRules([
        makeRule(apps: ['Safari'], warning: const Duration(minutes: 20))
      ]);
      foreground = 'Safari';
      await tick();
      final sessionStart = clock.current;
      for (var i = 0; i < 9; i++) {
        await tick();
      }

      // One check arrives 100 seconds after the previous one: late, but far
      // from the sleep gap.
      await tick(advance: const Duration(seconds: 100));

      for (var i = 0; i < 29; i++) {
        await tick();
      }

      final shown = await history();
      expect(shown, isNotEmpty);
      final firstShown = DateTime.fromMillisecondsSinceEpoch(
          shown.first['timestamp'] as int);
      final offset = firstShown.difference(sessionStart);
      // The 20-minute warning threshold counted from the original session
      // start; a restarted session would push this far later.
      expect(offset, greaterThanOrEqualTo(const Duration(minutes: 20)));
      expect(offset, lessThan(const Duration(minutes: 21)));
    });

    test('the cooldown survives a sleep gap', () async {
      await service.saveMindfulRules([makeRule(apps: ['Safari'])]);
      foreground = 'Safari';
      for (var i = 0; i < 5; i++) {
        await tick();
      }
      var shown = await history();
      expect(shown, hasLength(1));

      // Two and a half minutes asleep: long enough to end the session,
      // short enough that the new session reaches its own two minutes
      // while the five-minute spacing from the reminder above still runs.
      await tick(advance: const Duration(seconds: 150));
      for (var i = 0; i < 4; i++) {
        await tick();
      }
      shown = await history();
      expect(shown, hasLength(1),
          reason: 'a due reminder must wait out the spacing, '
              'sleep or not');

      // Once the spacing has passed, the new session reminds.
      await tick();
      shown = await history();
      expect(shown, hasLength(2));
      final gap = Duration(
          milliseconds: (shown[1]['timestamp'] as int) -
              (shown[0]['timestamp'] as int));
      expect(gap, greaterThanOrEqualTo(MindfulnessService.reminderCooldown));
    });

    test('a check with no detected app records nothing', () async {
      await service.saveMindfulRules([makeRule(apps: ['Safari'])]);
      foreground = null;
      await tick();
      await tick();
      expect(await history(), isEmpty);
      expect(prompts, isEmpty);
      expect(cues, isEmpty);
    });
  });

  group('lastTriggered', () {
    test('is set only when a reminder is actually shown', () async {
      await service.saveMindfulRules([
        makeRule(apps: ['Safari'], warning: const Duration(minutes: 10))
      ]);
      foreground = 'Safari';

      for (var i = 0; i < 4; i++) {
        await tick();
      }
      var rules = await service.getMindfulRules();
      expect(rules.single.lastTriggered, isNull,
          reason: 'evaluations without a reminder must not touch it');

      for (var i = 0; i < 17; i++) {
        await tick();
      }
      final shownAt = clock.current;
      expect(await history(), hasLength(1));
      rules = await service.getMindfulRules();
      expect(rules.single.lastTriggered, shownAt);

      // A suppressed evaluation inside the cooldown leaves it untouched.
      await tick();
      expect(await history(), hasLength(1));
      rules = await service.getMindfulRules();
      expect(rules.single.lastTriggered, shownAt);
    });
  });
}
