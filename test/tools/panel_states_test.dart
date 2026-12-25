import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/i18n/language.dart';
import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/services/menu_bar_service.dart';
import 'package:cuddly_waffle/ui/day_model.dart';

import '../ui/support/sample_days.dart';

/// Not a test, but a tool: writes what the menu bar panel is sent, in every
/// language, so that the real native panel can draw it without the app.
///
///     BRAINROT_PANEL_STATES=/tmp/panels.json \
///       flutter test test/tools/panel_states_test.dart
///     macos/native_preview/render.sh --states /tmp/panels.json /tmp
void main() {
  final path = Platform.environment['BRAINROT_PANEL_STATES'];

  test(
    'writes the states of the panel',
    () {
      final now = DateTime(2026, 12, 23, 15, 20);
      final summary = DaySummary.of(
        day: sampleDate,
        records: normalDay(),
        groupOf: defaultGroup,
        now: now,
      );
      final session = FocusSession(
        id: 'sample',
        type: FocusType.pomodoro,
        state: FocusSessionState.paused,
        startTime: now.subtract(const Duration(minutes: 10)),
        pausedAt: now,
        targetDuration: const Duration(minutes: 25),
      );
      final states = <String, Object?>{};
      for (final language in UiLanguage.values) {
        Language.instance.reset(language);
        states.addAll({
          'panel_${language.name}': menuBarPayload(summary: summary, now: now),
          'panel_${language.name}_empty': menuBarPayload(
            summary: null,
            now: now,
          ),
          'panel_${language.name}_paused': menuBarPayload(
            summary: summary,
            now: now,
            session: session,
          ),
          // macOS did not turn the screen off.
          'panel_${language.name}_screen_off_failed': menuBarPayload(
            summary: summary,
            now: now,
            screenOffFailed: true,
          ),
        });
      }
      Language.instance.reset();
      File(path!).writeAsStringSync(jsonEncode(states));
    },
    skip: path == null ? 'A tool; needs BRAINROT_PANEL_STATES' : null,
  );
}
