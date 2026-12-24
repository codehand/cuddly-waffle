import 'package:flutter/material.dart';
import 'day_strip.dart';
import 'headline.dart';
import 'history_controls.dart';
import 'history_model.dart';
import 'history_strings.dart';
import 'tabular_text.dart';
import 'ui_strings.dart';
import 'ui_theme.dart';

/// A calendar with the working time of every day, and its strip while there
/// are records of it.
class MonthView extends StatefulWidget {
  const MonthView({super.key, required this.history, required this.onOpenDay});

  /// Null while loading for the first time.
  final History? history;
  final ValueChanged<DateTime> onOpenDay;

  @override
  State<MonthView> createState() => _MonthViewState();
}

class _MonthViewState extends State<MonthView> {
  static const double _gap = 6;

  /// First day of the shown month. Null stands for this month, also after it
  /// has changed.
  DateTime? _month;

  @override
  Widget build(BuildContext context) {
    final history = widget.history;
    if (history == null) return const SizedBox.expand();

    final today = history.today;
    final thisMonth = DateTime(today.year, today.month);
    final month = _month ?? thisMonth;
    final isThisMonth = month == thisMonth;
    final previous = DateTime(month.year, month.month - 1);
    final next = DateTime(month.year, month.month + 1);

    final cells = monthCells(month);
    final facts = [
      for (final day in cells)
        if (day != null && !day.isAfter(today)) history.of(day),
    ];
    final total = DaysTotal(facts);
    final hasOlderDays = facts.any(
      (facts) => facts.stored != null && facts.summary == null,
    );

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        // The buttons in the first line are higher than its text; the text
        // stays where it is in the other views.
        padding: const EdgeInsets.fromLTRB(24, 18.5, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: columnWidth(
                      106,
                      HistoryStrings.allMonths(
                        month.year,
                      ).map(UiStrings.asHeading),
                      UiText.eyebrow,
                      extra: 6,
                    ),
                  ),
                  child: Text(
                    UiStrings.asHeading(HistoryStrings.month(month)),
                    style: UiText.eyebrow,
                  ),
                ),
                StepButtons(
                  previousLabel: HistoryStrings.previousMonth,
                  nextLabel: HistoryStrings.nextMonth,
                  presentLabel: HistoryStrings.thisMonth,
                  onPrevious: history.firstDay.isBefore(month)
                      ? () => _show(previous)
                      : null,
                  onNext: isThisMonth
                      ? null
                      : () => _show(next == thisMonth ? null : next),
                  onPresent: isThisMonth ? null : () => _show(null),
                ),
                const Spacer(),
                if (total.averageScore case final score?)
                  ScoreLabel(score, label: HistoryStrings.averageScore),
              ],
            ),
            const SizedBox(height: 2.5),
            Headline(
              HistoryStrings.monthSentence(total, isThisMonth: isThisMonth),
              fontSize: constraints.maxWidth < 620 ? 22 : 27,
            ),
            const SizedBox(height: 32),
            ExcludeSemantics(
              child: _line([
                for (final day in HistoryStrings.weekdays)
                  Text(day, style: UiText.axis.weight(FontWeight.w500)),
              ]),
            ),
            for (var i = 0; i < cells.length; i += 7) ...[
              const SizedBox(height: _gap),
              _line([
                for (var j = i; j < i + 7; j++)
                  j < cells.length && cells[j] != null
                      ? _cell(cells[j]!, history)
                      : const SizedBox.shrink(),
              ]),
            ],
            if (hasOlderDays) ...[
              const SizedBox(height: 14),
              Text(HistoryStrings.olderDays(total), style: UiText.small),
            ],
          ],
        ),
      ),
    );
  }

  void _show(DateTime? month) => setState(() => _month = month);

  Widget _line(List<Widget> children) => Row(
    children: [
      for (final (index, child) in children.indexed) ...[
        if (index > 0) const SizedBox(width: _gap),
        Expanded(child: child),
      ],
    ],
  );

  Widget _cell(DateTime day, History history) {
    final facts = history.of(day);
    final isToday = day == history.today;
    if (day.isAfter(history.today) || !facts.hasData && !isToday) {
      return _DayCell(day: day, isToday: false);
    }
    return Tooltip(
      message: HistoryStrings.facts(facts).join('\n'),
      excludeFromSemantics: true,
      child: OpenDayArea(
        label: HistoryStrings.describe(facts, history.today),
        onOpen: () => widget.onOpenDay(day),
        radius: 7,
        builder: (context, isHovered) => _DayCell(
          day: day,
          facts: facts,
          isToday: isToday,
          isHovered: isHovered,
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.isToday,
    this.facts,
    this.isHovered = false,
  });

  final DateTime day;

  /// Null when there is nothing to show, or not yet.
  final DayFacts? facts;
  final bool isToday;
  final bool isHovered;

  static TextStyle get _time => UiText.semibold.copyWith(fontSize: 12);

  @override
  Widget build(BuildContext context) {
    final facts = this.facts;
    final summary = facts?.summary;
    final score = facts?.score;
    return Container(
      height: 67,
      padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
      decoration: BoxDecoration(
        color: facts == null ? null : UiColors.surface,
        borderRadius: BorderRadius.circular(7),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        border: isToday
            ? Border.all(color: UiColors.ink, width: 2)
            : isHovered
            ? Border.all(color: UiColors.planned)
            : facts == null
            ? Border.all(color: UiColors.line)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${day.day}', style: facts == null ? UiText.muted : UiText.body),
          const Spacer(),
          if (facts?.work case final work?)
            TabularText(HistoryStrings.shortTime(work), style: _time),
          if (summary != null) ...[
            const SizedBox(height: 5),
            // The cell has one tooltip for everything; five minutes are
            // narrower than a pixel here.
            IgnorePointer(
              child: DayStrip(
                size: StripSize.tiny,
                range: summary.hours.on(day),
                blocks: summary.blocks,
              ),
            ),
          ] else if (score != null)
            Text(
              HistoryStrings.score(score),
              style: UiText.axis,
              softWrap: false,
            ),
        ],
      ),
    );
  }
}
