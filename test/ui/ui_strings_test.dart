import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/models/mindful_prompt.dart';
import 'package:cuddly_waffle/models/mindful_rule.dart';
import 'package:cuddly_waffle/ui/tabular_text.dart';
import 'package:cuddly_waffle/ui/ui_strings.dart';
import 'package:cuddly_waffle/ui/ui_theme.dart';

import 'support/harness.dart';

void main() {
  Duration time(int hours, int minutes, [int seconds = 0]) =>
      Duration(hours: hours, minutes: minutes, seconds: seconds);

  test('durations', () {
    expect(UiStrings.durationWords(time(4, 35, 59)), '4 giờ 35 phút');
    expect(UiStrings.durationWords(time(1, 0)), '1 giờ');
    expect(UiStrings.durationWords(time(0, 45)), '45 phút');
    expect(UiStrings.durationWords(time(0, 0, 59)), 'dưới 1 phút');

    expect(UiStrings.durationShort(time(1, 2)), '1h02');
    expect(UiStrings.durationShort(time(0, 52)), '52p');
    expect(UiStrings.durationShort(time(0, 0, 59)), '<1p');

    expect(UiStrings.durationExact(time(1, 2, 9)), '1 giờ 2 phút');
    expect(UiStrings.durationExact(time(0, 12, 9)), '12 phút 9 giây');
    expect(UiStrings.durationExact(time(0, 12)), '12 phút');
    expect(UiStrings.durationExact(time(0, 0, 45)), '45 giây');
  });

  test('dates and clocks', () {
    expect(UiStrings.date(DateTime(2026, 12, 23)), 'Thứ Tư, 23 tháng 12');
    expect(UiStrings.date(DateTime(2026, 12, 27)), 'Chủ Nhật, 27 tháng 12');
    expect(UiStrings.clock(DateTime(2026, 12, 23, 8, 5)), '08:05');
  });

  test('every reminder that can appear is translated', () {
    final prompts = [
      for (final level in InterventionLevel.values)
        ...MindfulPromptTemplates.getPromptsByLevel(level),
    ];
    for (final prompt in prompts) {
      expect(
        UiStrings.reminder(prompt).message,
        isNot(prompt.message),
        reason: prompt.id,
      );
    }
  });

  testWidgets('all digits take the same width', (tester) async {
    await tester.runAsync(loadFonts);
    double width(String text) => TabularLine(text, UiText.semibold).size.width;
    expect(width('11:11'), closeTo(width('00:00'), 0.01));
    expect(width('4h44'), closeTo(width('1h11'), 0.01));
  });

  test('text is readable on everything it lies on', () {
    double contrast(Color a, Color b) {
      final light = math.max(a.computeLuminance(), b.computeLuminance());
      final dark = math.min(a.computeLuminance(), b.computeLuminance());
      return (light + 0.05) / (dark + 0.05);
    }

    for (final (text, background) in [
      (UiColors.ink, UiColors.background),
      (UiColors.muted, UiColors.background),
      (UiColors.muted, UiColors.surface),
      (UiColors.muted, UiColors.track),
      (UiColors.muted, UiColors.control),
      (UiColors.ink, UiColors.totalHighlight),
      (
        UiColors.ink,
        Color.alphaBlend(UiColors.workHighlight, UiColors.background),
      ),
      (UiColors.surface, UiColors.tooltip),
      (UiColors.sessionMuted, UiColors.ink),
      (UiColors.sessionMuted, UiColors.sessionTrack),
    ]) {
      expect(
        contrast(text, background),
        greaterThanOrEqualTo(4.5),
        reason: '$text on $background',
      );
    }
  });
}
