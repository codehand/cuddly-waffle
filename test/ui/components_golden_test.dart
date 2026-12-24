import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/models/mindful_prompt.dart';
import 'package:cuddly_waffle/ui/announcer.dart';
import 'package:cuddly_waffle/ui/controls.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/day_strip.dart';
import 'package:cuddly_waffle/ui/notices.dart';
import 'package:cuddly_waffle/ui/ui_theme.dart';

import 'support/harness.dart';
import 'support/sample_days.dart';

DateTime at(int hour, [int minute = 0]) => DateTime(2026, 12, 23, hour, minute);

void main() {
  setUpAll(() async {
    await loadFonts();
    useTolerantGoldens();
  });

  final summary = DaySummary.of(
    day: sampleDate,
    records: normalDay(),
    groupOf: defaultGroup,
    now: at(15, 20),
  );
  final late = DaySummary.of(
    day: sampleDate,
    records: lateDay(),
    groupOf: defaultGroup,
  );

  goldenTest('every size of the strip', (tester) async {
    final shared = summary.hours.union(late.hours).on(sampleDate);
    await pumpInWindow(
      tester,
      Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Day, with a planned session.
            DayStrip(
              range: summary.hours.on(sampleDate),
              blocks: summary.blocks,
              focusSessions: [
                StripSession(at(13, 30), at(14, 50), type: FocusType.deepWork),
              ],
              plannedSessions: [
                StripSession(at(16), at(17), type: FocusType.creative),
                StripSession(at(18), at(18, 15), type: FocusType.pomodoro),
              ],
              now: at(15, 20),
              selected: summary.blocks[4],
              onSelected: (_) {},
            ),
            const SizedBox(height: 24),
            // Week: rows with one axis.
            for (final day in [summary, late]) ...[
              DayStrip(
                size: StripSize.small,
                range: shared,
                blocks: day.blocks,
              ),
              const SizedBox(height: 9),
            ],
            StripAxis(range: shared, step: const Duration(hours: 2)),
            const SizedBox(height: 24),
            // Month: a cell.
            for (final day in [summary, late]) ...[
              SizedBox(
                width: 117,
                child: DayStrip(
                  size: StripSize.tiny,
                  range: day.hours.on(sampleDate),
                  blocks: day.blocks,
                ),
              ),
              const SizedBox(height: 9),
            ],
            const SizedBox(height: 15),
            // Menu bar panel.
            SizedBox(
              width: 288,
              child: DayStrip(
                size: StripSize.small,
                height: 40,
                range: summary.hours.on(sampleDate),
                blocks: summary.blocks,
                now: at(15, 20),
              ),
            ),
          ],
        ),
      ),
    );
    await expectGolden('strip_sizes');
  });

  goldenTest('running session', (tester) async {
    final range = TimeSpan(at(15), at(15, 25));
    DateTime minute(int minute, [int second = 0]) =>
        DateTime(2026, 12, 23, 15, minute, second);
    await pumpInWindow(
      tester,
      isDark: true,
      size: const Size(700, 300),
      Container(
        color: UiColors.ink,
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            DayStrip(
              height: 64,
              range: range,
              palette: StripPalette.dark,
              showAxis: false,
              now: minute(10, 28),
              blocks: [
                DayBlock(minute(0), minute(5, 12), AppGroup.work),
                DayBlock(minute(5, 12), minute(6, 2), AppGroup.distracting),
                DayBlock(minute(6, 2), minute(10, 28), AppGroup.work),
              ],
            ),
            const SizedBox(height: 15),
            StripAxis(
              range: range,
              palette: StripPalette.dark,
              step: const Duration(minutes: 5),
              labelOf: (time) => '${time.minute} phút',
              keepInside: true,
            ),
            const Spacer(),
            Row(
              children: [
                UiButton.primary('Tạm dừng', onDark: true, onPressed: () {}),
                const SizedBox(width: 10),
                UiButton.ghost('Kết thúc', onDark: true, onPressed: () {}),
              ],
            ),
          ],
        ),
      ),
    );
    await expectGolden('strip_dark');
  });

  goldenTest('notices', (tester) async {
    final notices = NoticeController()
      ..show(
        () => const Notice(
          kind: NoticeKind.cue,
          title: '12 phút ở Google Chrome',
        ),
      )
      ..show(
        () => noticeInWindow(
          reminderNotice(
            MindfulPromptTemplates.reflectivePrompts().first,
            'Google Chrome',
            const Duration(minutes: 30, seconds: 14),
          ),
        ),
      )
      ..show(
        () => const Notice(
          kind: NoticeKind.achievement,
          title: 'Thành tích mới',
          message: 'Khởi đầu tốt: 5 phiên tập trung.',
        ),
      );
    await pumpInWindow(
      tester,
      size: const Size(700, 700),
      Align(
        alignment: Alignment.topRight,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 12, 16, 0),
          child: NoticeHost(controller: notices),
        ),
      ),
    );
    await expectGolden('notices');
    // Their timers.
    await tester.pump(const Duration(seconds: 30));
  });
}
