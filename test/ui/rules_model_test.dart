import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/models/app_limit.dart';
import 'package:cuddly_waffle/models/mindful_rule.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/rules_model.dart';

import 'support/sample_days.dart';

void main() {
  // 15:20 on Wednesday, 23 December 2026, as in the design.
  final now = DateTime(2026, 12, 23, 15, 20);

  final workFocus = MindfulRuleTemplates.workFocus();
  final socialBalance = MindfulRuleTemplates.socialMediaBalance();
  final defaultRules = [workFocus, socialBalance];

  group('effectiveReminder', () {
    test('shows what the saved rules do', () {
      // "Chrome" in Work Focus matches "Google Chrome" by whole words, and
      // only during working hours.
      expect(
        effectiveReminder(
          'Google Chrome',
          rules: defaultRules,
          overrides: const {},
        ),
        const EffectiveReminder(
          after: Duration(minutes: 15),
          workHoursOnly: true,
        ),
      );
      // Instagram is in both rules: the earliest reminder wins, and the
      // always-on rule keeps it out of working-hours-only.
      expect(
        effectiveReminder(
          'Instagram',
          rules: defaultRules,
          overrides: const {},
        ),
        const EffectiveReminder(after: Duration(minutes: 15)),
      );
      // TikTok is only in Social Media Balance, which always applies.
      expect(
        effectiveReminder('TikTok', rules: defaultRules, overrides: const {}),
        const EffectiveReminder(after: Duration(minutes: 20)),
      );
      expect(
        effectiveReminder('Orca', rules: defaultRules, overrides: const {}),
        const EffectiveReminder(),
      );
    });

    test('a disabled rule does nothing', () {
      final rules = [
        workFocus.copyWith(isEnabled: false),
        socialBalance.copyWith(isEnabled: false),
      ];
      expect(
        effectiveReminder('Google Chrome', rules: rules, overrides: const {}),
        const EffectiveReminder(),
      );
    });

    test('the user choice replaces the rules for exactly that app', () {
      final overrides = {
        'Google Chrome': const ReminderOverride(after: Duration(minutes: 30)),
        'Safari': const ReminderOverride(),
      };
      expect(
        effectiveReminder(
          'Google Chrome',
          rules: defaultRules,
          overrides: overrides,
        ),
        const EffectiveReminder(
          after: Duration(minutes: 30),
          fromOverride: true,
        ),
      );
      // "Không" silences the app although a rule names it.
      expect(
        effectiveReminder('Safari', rules: defaultRules, overrides: overrides),
        const EffectiveReminder(fromOverride: true),
      );
      // Other apps keep following the rules.
      expect(
        effectiveReminder(
          'YouTube',
          rules: defaultRules,
          overrides: overrides,
        ),
        const EffectiveReminder(
          after: Duration(minutes: 15),
          workHoursOnly: true,
        ),
      );
    });

    test('rules saved by an older version work unchanged', () {
      // Exactly what older versions stored, nothing added.
      final old = MindfulRule.fromJson({
        'id': 'work_focus',
        'name': 'Work Focus',
        'description': 'Gentle reminders during work hours to stay focused',
        'targetApps': ['Chrome', 'Safari', 'YouTube', 'Instagram', 'Twitter'],
        'scheduleType': 'workHours',
        'startTime': null,
        'endTime': null,
        'weekdays': null,
        'maxLevel': 'mindful',
        'warningThreshold': 15,
        'reflectionThreshold': 30,
        'isEnabled': true,
        'createdAt': DateTime(2025, 7, 1, 9, 30).millisecondsSinceEpoch,
        'lastTriggered': null,
      });
      expect(
        effectiveReminder('Google Chrome', rules: [old], overrides: const {}),
        const EffectiveReminder(
          after: Duration(minutes: 15),
          workHoursOnly: true,
        ),
      );
      // Website names in the rule never match an app that is not there.
      expect(
        effectiveReminder('Orca', rules: [old], overrides: const {}),
        const EffectiveReminder(),
      );
    });
  });

  group('buildAppRules', () {
    List<AppRule> build({
      List<AppLimit> limits = const [],
      Map<String, ReminderOverride> overrides = const {},
    }) => buildAppRules(
      records: [
        // Today, with uneven timings down to the second.
        usage(
          'Orca',
          DateTime(2026, 12, 23, 9, 2, 11),
          DateTime(2026, 12, 23, 10, 13, 47),
        ),
        usage(
          'Google Chrome',
          DateTime(2026, 12, 23, 10, 13, 47),
          DateTime(2026, 12, 23, 10, 31, 2),
        ),
        usage(
          'Orca',
          DateTime(2026, 12, 23, 11, 0, 3),
          DateTime(2026, 12, 23, 11, 20, 40),
        ),
        // Three days ago, inside the sorting window.
        usage(
          'Figma',
          DateTime(2026, 12, 20, 14, 5, 30),
          DateTime(2026, 12, 20, 17, 11, 8),
        ),
        // Nine days ago: stored, but not recent.
        usage(
          'Xcode',
          DateTime(2026, 12, 14, 8, 30),
          DateTime(2026, 12, 14, 13, 30),
        ),
      ],
      limits: limits,
      rules: defaultRules,
      reminderOverrides: overrides,
      groupOf: defaultGroup,
      now: now,
    );

    test('one row per app, most recently used first', () {
      final rows = build();
      expect(rows.map((row) => row.appName), [
        'Figma', // 3h06 in the last days
        'Orca', // 1h32
        'Google Chrome', // 17m
        'Xcode', // stored but not recent, so after the recent ones
      ]);
    });

    test('times are exact, today separate from the last days', () {
      final rows = build();
      final orca = rows.singleWhere((row) => row.appName == 'Orca');
      expect(
        orca.today,
        const Duration(hours: 1, minutes: 11, seconds: 36) +
            const Duration(minutes: 20, seconds: 37),
      );
      expect(orca.recent, orca.today);
      final figma = rows.singleWhere((row) => row.appName == 'Figma');
      expect(figma.today, Duration.zero);
      expect(figma.recent, const Duration(hours: 3, minutes: 5, seconds: 38));
      final xcode = rows.singleWhere((row) => row.appName == 'Xcode');
      expect(xcode.today, Duration.zero);
      expect(xcode.recent, Duration.zero);
    });

    test('apps with only a limit or a reminder stay visible', () {
      final rows = build(
        limits: [
          AppLimit(
            appName: 'YouTube',
            dailyLimit: const Duration(minutes: 30),
            isEnabled: true,
            createdAt: DateTime(2026, 11, 2, 19, 4),
          ),
          AppLimit(
            appName: 'Safari',
            dailyLimit: const Duration(minutes: 45),
            isEnabled: false,
            createdAt: DateTime(2026, 10, 12, 8, 41),
          ),
        ],
        overrides: {
          'Preview': const ReminderOverride(after: Duration(minutes: 10)),
        },
      );
      final names = rows.map((row) => row.appName).toList();
      // Never used, still there, in alphabetical order at the end.
      expect(names.sublist(names.length - 4), [
        'Preview',
        'Safari',
        'Xcode',
        'YouTube',
      ]);
      final youtube = rows.singleWhere((row) => row.appName == 'YouTube');
      expect(youtube.activeLimit, const Duration(minutes: 30));
      expect(youtube.today, Duration.zero);
      // A limit that is turned off applies to nothing.
      final safari = rows.singleWhere((row) => row.appName == 'Safari');
      expect(safari.limit, isNotNull);
      expect(safari.activeLimit, isNull);
    });

    test('groups come from the shared classification', () {
      final rows = build();
      expect(
        rows.singleWhere((row) => row.appName == 'Orca').group,
        AppGroup.work,
      );
      expect(
        rows.singleWhere((row) => row.appName == 'Google Chrome').group,
        AppGroup.distracting,
      );
      expect(
        rows.singleWhere((row) => row.appName == 'Figma').group,
        AppGroup.other,
      );
    });

    test('search filters by name, without regard to case', () {
      final rows = build();
      expect(
        searchAppRules(rows, 'chrome').map((row) => row.appName),
        ['Google Chrome'],
      );
      expect(searchAppRules(rows, '  '), rows);
      expect(searchAppRules(rows, 'zzz'), isEmpty);
    });
  });
}
