import 'package:flutter/material.dart';
import 'controls.dart';
import 'day_model.dart';
import 'day_strip.dart';
import 'headline.dart';
import 'history_controls.dart';
import 'history_model.dart';
import 'history_strings.dart';
import 'tabular_text.dart';
import 'ui_theme.dart';

/// The last seven days, one strip each, on one axis.
class WeekView extends StatelessWidget {
  const WeekView({super.key, required this.history, required this.onOpenDay});

  /// Null while loading for the first time.
  final History? history;
  final ValueChanged<DateTime> onOpenDay;

  // The columns of the design, with a second number for the score. Some
  // languages need more room for their titles.
  static double get _labelWidth => columnWidth(62, [
    HistoryStrings.today,
    for (final weekday in HistoryStrings.weekdays)
      HistoryStrings.weekRowOf(weekday, 28),
  ], UiText.body.weight(FontWeight.w700));
  static const double _gap = 12;
  static double get _workWidth => columnWidth(
    50,
    [HistoryStrings.workColumn],
    UiText.axis,
    times: UiText.body.weight(FontWeight.w700),
  );
  static double get _scoreWidth =>
      columnWidth(30, [HistoryStrings.scoreColumn], UiText.axis);

  /// Rows reach this far beyond the page margin, so that their background has
  /// some room around the text.
  static const double _overhang = 8;

  @override
  Widget build(BuildContext context) {
    final history = this.history;
    if (history == null) return const SizedBox.expand();

    final days = history.lastDays(7);
    final total = DaysTotal(days);
    final hours = days
        .map((facts) => facts.summary?.hours ?? HourRange.standard)
        .reduce((a, b) => a.union(b));

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          vertical: 22,
          horizontal: 24 - _overhang,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _inset(
              Row(
                children: [
                  Expanded(
                    child: Text(
                      HistoryStrings.lastSevenDays,
                      style: UiText.eyebrow,
                    ),
                  ),
                  if (total.averageScore case final score?)
                    ScoreLabel(score, label: HistoryStrings.averageScore),
                ],
              ),
            ),
            const SizedBox(height: 6),
            _inset(
              Headline(
                HistoryStrings.weekSentence(peakHours(days), total),
                fontSize: constraints.maxWidth < 620 ? 22 : 27,
              ),
            ),
            const SizedBox(height: 20),
            _inset(_columnTitles()),
            for (final facts in days) _row(facts, hours, history.today),
            const SizedBox(height: 2),
            _inset(
              Padding(
                padding: EdgeInsets.only(
                  left: _labelWidth + _gap,
                  right: _gap + _workWidth + _gap + _scoreWidth,
                ),
                child: StripAxis(
                  range: hours.on(history.today),
                  step: const Duration(hours: 2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            _inset(const GroupLegend()),
          ],
        ),
      ),
    );
  }

  Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: _overhang),
    child: child,
  );

  Widget _columnTitles() => ExcludeSemantics(
    child: Row(
      children: [
        const Spacer(),
        for (final (title, width) in [
          (HistoryStrings.workColumn, _workWidth),
          (HistoryStrings.scoreColumn, _scoreWidth),
        ]) ...[
          const SizedBox(width: _gap),
          SizedBox(
            width: width,
            child: Text(
              title,
              style: UiText.axis,
              textAlign: TextAlign.right,
              softWrap: false,
            ),
          ),
        ],
      ],
    ),
  );

  Widget _row(DayFacts facts, HourRange hours, DateTime today) {
    final isToday = facts.day == today;
    final style = isToday
        ? UiText.body.weight(FontWeight.w700)
        : UiText.medium.copyWith(color: UiColors.muted);
    final score = facts.score;

    return OpenDayArea(
      label: HistoryStrings.describe(facts, today),
      onOpen: facts.hasData || isToday ? () => onOpenDay(facts.day) : null,
      radius: 7,
      builder: (context, isHovered) => Container(
        padding: const EdgeInsets.symmetric(
          horizontal: _overhang,
          vertical: 4.5,
        ),
        decoration: BoxDecoration(
          color: isHovered ? UiColors.surface : null,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Row(
          children: [
            SizedBox(
              width: _labelWidth,
              child: Text(
                HistoryStrings.weekRow(facts.day, today),
                style: style,
                softWrap: false,
              ),
            ),
            const SizedBox(width: _gap),
            Expanded(child: _strip(facts, hours)),
            const SizedBox(width: _gap),
            _number(HistoryStrings.shortTime(facts.work), _workWidth, style),
            const SizedBox(width: _gap),
            _number(
              score == null ? '–' : '$score',
              _scoreWidth,
              isToday ? style : style.weight(FontWeight.w400),
            ),
          ],
        ),
      ),
    );
  }

  Widget _strip(DayFacts facts, HourRange hours) {
    final strip = DayStrip(
      size: StripSize.small,
      range: hours.on(facts.day),
      blocks: facts.summary?.blocks ?? const [],
    );
    // A day can have numbers but no records any more. An empty strip would say
    // that nothing was used.
    if (facts.summary != null || facts.stored == null) return strip;
    return Stack(
      alignment: Alignment.center,
      children: [
        strip,
        Text(HistoryStrings.noDetails, style: UiText.axis),
      ],
    );
  }

  Widget _number(String text, double width, TextStyle style) => SizedBox(
    width: width,
    child: Align(
      alignment: Alignment.centerRight,
      heightFactor: 1,
      child: TabularText(text, style: style),
    ),
  );
}
