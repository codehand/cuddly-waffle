import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../models/input_activity.dart';
import 'background_view.dart';
import 'controls.dart';
import 'day_controller.dart';
import 'day_model.dart';
import 'day_strip.dart';
import 'focus_upcoming.dart';
import 'headline.dart';
import 'history_controls.dart';
import 'history_model.dart';
import 'history_strings.dart';
import 'input_strings.dart';
import 'tabular_text.dart';
import 'ui_strings.dart';
import 'ui_theme.dart';

/// Where the buttons beside the date lead. Null means that there is no such day,
/// and for [onToday] that this is today.
class DaySteps {
  const DaySteps({this.onPrevious, this.onNext, this.onToday});

  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onToday;
}

/// One day: a sentence, the strip, the apps, and details of a chosen block.
///
/// It only shows what it is given; [DayController] does the loading.
class DayView extends StatefulWidget {
  const DayView({
    super.key,
    required this.data,
    required this.clock,
    required this.onChangeGroup,
    required this.onSetLimit,
    this.steps,
  });

  /// Null while loading for the first time.
  final DayData? data;

  /// Only the strip listens to this.
  final ValueListenable<DateTime> clock;

  final void Function(String appName, AppGroup group) onChangeGroup;
  final VoidCallback onSetLimit;

  /// Null leaves the buttons for other days out.
  final DaySteps? steps;

  @override
  State<DayView> createState() => _DayViewState();
}

class _DayViewState extends State<DayView> {
  /// Start of the chosen block. Blocks change while the view is open, when
  /// time passes or an app changes its group; whichever block now covers this
  /// moment stays chosen.
  DateTime? _chosenTime;

  DayBlock? _chosenBlock(DaySummary summary) {
    final time = _chosenTime;
    if (time == null) return null;
    for (final block in summary.blocks) {
      if (block.contains(time)) return block;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    if (data == null) return const SizedBox.expand();

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        // The buttons in the first line are higher than its text; the text
        // stays where it is in the design.
        padding: const EdgeInsets.fromLTRB(24, 18.5, 24, 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: double.infinity),
          child: _content(data, isNarrow: constraints.maxWidth < 620),
        ),
      ),
    );
  }

  Widget _content(DayData data, {required bool isNarrow}) {
    final summary = data.summary;
    final isEmpty = summary.isEmpty;
    final today = startOfDay(widget.clock.value);
    final isPast = summary.day.isBefore(today);
    final stored = data.stored;
    final sentence = isPast
        ? isEmpty && stored == null
              ? HistoryStrings.nothingKnown
              : HistoryStrings.pastDaySentence(
                  summary.day,
                  today,
                  work: isEmpty ? stored?.work : summary.timeIn(AppGroup.work),
                  total: isEmpty ? stored?.total : summary.total,
                )
        : !isEmpty
        ? UiStrings.daySentence(summary.timeIn(AppGroup.work), summary.total)
        : data.permissionMissing
        ? UiStrings.permissionSentence
        : UiStrings.emptyDaySentence;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (data.permissionMissing && !isEmpty) ...[
          const SizedBox(height: 3.5),
          _PermissionPanel(title: UiStrings.permissionTitle),
          const SizedBox(height: 18.5),
        ],
        _dateLine(summary.day, today, data.healthScore),
        const SizedBox(height: 2.5),
        Headline(sentence, fontSize: isNarrow ? 22 : 27),
        // Without records there is no strip. An empty one would say that
        // nothing was used.
        if (isPast && isEmpty) ...[
          const SizedBox(height: 24),
          if (stored != null) ...[
            _StoredPanel(stored),
            const SizedBox(height: 16),
          ],
          _backgroundLine(summary.day),
        ] else
          ..._stripAndApps(data, isNarrow),
      ],
    );
  }

  /// The way to what runs unseen and to the Volume tab, on a day without
  /// the list of apps it otherwise stands under. It is the only way there,
  /// so a day without records has it as well.
  Widget _backgroundLine(DateTime day) => Align(
    alignment: Alignment.centerLeft,
    child: BackgroundDayLine(day: day),
  );

  List<Widget> _stripAndApps(DayData data, bool isNarrow) {
    final summary = data.summary;
    final isEmpty = summary.isEmpty;
    return [
      SizedBox(
        height: 42 - (data.focusSessions.isEmpty ? 0 : DayStrip.sessionLane),
      ),
      ValueListenableBuilder(
        valueListenable: widget.clock,
        builder: (context, now, _) => DayStrip(
          range: summary.hours.on(summary.day),
          blocks: summary.blocks,
          focusSessions: data.focusSessions,
          plannedSessions: data.planned.onStrip(summary.day),
          now: startOfDay(now) == summary.day ? now : null,
          selected: _chosenBlock(summary),
          onSelected: isEmpty
              ? null
              : (block) => setState(() => _chosenTime = block?.start),
        ),
      ),
      const SizedBox(height: 6),
      const GroupLegend(),
      const SizedBox(height: 26),
      if (!isEmpty)
        _columns(data, isNarrow)
      else ...[
        if (data.permissionMissing)
          const _PermissionPanel()
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(UiStrings.emptyDayBody, style: UiText.muted),
                UpcomingSessions(planned: data.planned, today: summary.day),
              ],
            ),
          ),
        const SizedBox(height: 16),
        _backgroundLine(summary.day),
      ],
    ];
  }

  Widget _dateLine(DateTime day, DateTime today, int? score) {
    final steps = widget.steps;
    return SizedBox(
      height: StepButtons.height,
      child: Row(
        children: [
          ConstrainedBox(
            // As wide as the longest date, so that the buttons stay under the
            // pointer from one day to the next.
            constraints: BoxConstraints(
              minWidth: columnWidth(
                142,
                HistoryStrings.longDates.map(UiStrings.asHeading),
                UiText.eyebrow,
              ),
            ),
            child: Text(
              UiStrings.asHeading(HistoryStrings.date(day, today)),
              style: UiText.eyebrow,
              softWrap: false,
            ),
          ),
          if (steps != null) ...[
            const SizedBox(width: 8),
            StepButtons(
              previousLabel: HistoryStrings.previousDay,
              nextLabel: HistoryStrings.nextDay,
              presentLabel: HistoryStrings.today,
              onPrevious: steps.onPrevious,
              onNext: steps.onNext,
              onPresent: steps.onToday,
            ),
          ],
          const Spacer(),
          if (score != null) ScoreLabel(score),
        ],
      ),
    );
  }

  Widget _columns(DayData data, bool isNarrow) {
    final summary = data.summary;
    final block = _chosenBlock(summary);
    final opens = appOpens(summary.records);
    // What ran unseen goes beside the show-more button: it is the only way
    // into its view, and below the button it would sit at the window's edge.
    final apps = _AppList(
      apps: summary.apps,
      opens: opens,
      input: data.input,
      trailing: BackgroundDayLine(day: summary.day),
    );
    final panel = _Panel(
      child: block == null
          ? _WholeDay(summary: summary, opens: opens, input: data.input)
          : _BlockDetails(
              block: block,
              summary: summary,
              input: data.input,
              focusSessions: data.focusSessions,
              onChangeGroup: widget.onChangeGroup,
              onSetLimit: widget.onSetLimit,
            ),
    );
    final upcoming = UpcomingSessions(
      planned: data.planned,
      today: summary.day,
    );
    if (isNarrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [panel, upcoming, const SizedBox(height: 26), apps],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 125, child: apps),
        const SizedBox(width: 32),
        Expanded(
          flex: 100,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [panel, upcoming],
          ),
        ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    decoration: BoxDecoration(
      color: UiColors.surface,
      borderRadius: BorderRadius.circular(10),
    ),
    child: child,
  );
}

/// The apps by time. A real day has dozens, most of them opened for seconds,
/// so only the first ones are shown until asked for more. A click on a row
/// opens its keyboard and mouse figures.
class _AppList extends StatefulWidget {
  const _AppList({
    required this.apps,
    required this.opens,
    required this.input,
    this.trailing,
  });

  final List<AppTotal> apps;

  /// Times each app came to the front, from the usage records.
  final Map<String, int> opens;

  /// Null on days without keyboard and mouse figures.
  final DayInput? input;

  /// Beside the show-more button, under the rows when there is none, and on
  /// its own line when the column is narrow.
  final Widget? trailing;

  @override
  State<_AppList> createState() => _AppListState();
}

class _AppListState extends State<_AppList> {
  static const int _shortLength = 6;
  bool _showAll = false;

  /// Apps whose row is showing its details.
  final Set<String> _opened = {};

  String _details(AppTotal app) {
    final opened = widget.opens[app.appName] ?? 0;
    final input = widget.input;
    return input == null
        ? InputStrings.appDetailsUnknown(opened)
        : InputStrings.appDetails(opened, input.ofApp(app.appName));
  }

  @override
  Widget build(BuildContext context) {
    final apps = widget.apps;
    // Never hide just one app behind a button that takes the same room.
    final canShorten = apps.length > _shortLength + 1;
    final shown = canShorten && !_showAll
        ? apps.sublist(0, _shortLength)
        : apps;
    final hidden = apps.skip(shown.length).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(UiStrings.appsUsed, style: UiText.semibold),
        ),
        const SizedBox(height: 10),
        for (final app in shown)
          _AppRow(
            app: app,
            longest: apps.first.time,
            isLast: app == shown.last && !canShorten,
            details: _details(app),
            isOpen: _opened.contains(app.appName),
            onToggle: () => setState(() {
              _opened.contains(app.appName)
                  ? _opened.remove(app.appName)
                  : _opened.add(app.appName);
            }),
          ),
        if (canShorten || widget.trailing != null) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (canShorten)
                UiButton.ghost(
                  _showAll
                      ? UiStrings.showLess
                      : UiStrings.showMore(hidden.length, sumOf(hidden)),
                  onPressed: () => setState(() => _showAll = !_showAll),
                ),
              if (widget.trailing case final trailing?) trailing,
            ],
          ),
        ],
      ],
    );
  }
}

class _AppRow extends StatefulWidget {
  const _AppRow({
    required this.app,
    required this.longest,
    required this.isLast,
    required this.details,
    required this.isOpen,
    required this.onToggle,
  });

  final AppTotal app;
  final Duration longest;
  final bool isLast;

  /// The figures under the row while it is open.
  final String details;
  final bool isOpen;
  final VoidCallback onToggle;

  @override
  State<_AppRow> createState() => _AppRowState();
}

class _AppRowState extends State<_AppRow> {
  /// As in the background list: room for the open-and-close sign.
  static const double chevronWidth = 24;

  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    return Semantics(
      container: true,
      button: true,
      focusable: true,
      focused: _focused,
      expanded: widget.isOpen,
      excludeSemantics: true,
      label: UiStrings.list([
        app.appName,
        UiStrings.durationWords(app.time),
        UiStrings.group(app.group),
        if (widget.isOpen) widget.details,
      ]),
      onTap: widget.onToggle,
      child: Container(
        decoration: BoxDecoration(
          border: widget.isLast
              ? null
              : const Border(bottom: BorderSide(color: UiColors.line)),
        ),
        child: Tooltip(
          message: UiStrings.appTooltip(app.appName, app.time, app.group),
          child: FocusRing(
            visible: _focused,
            radius: 4,
            child: InkWell(
              onTap: widget.onToggle,
              onFocusChange: (focused) => setState(() => _focused = focused),
              splashFactory: NoSplash.splashFactory,
              highlightColor: Colors.transparent,
              hoverColor: Colors.transparent,
              focusColor: Colors.transparent,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          flex: 42,
                          child: Text(
                            app.appName,
                            style: UiText.body,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 58,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor:
                                  app.time.inMicroseconds /
                                  widget.longest.inMicroseconds,
                              child: Container(
                                height: 8,
                                constraints: const BoxConstraints(minWidth: 2),
                                decoration: BoxDecoration(
                                  color: UiColors.ofGroup(app.group),
                                  borderRadius: const BorderRadius.horizontal(
                                    right: Radius.circular(4),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: columnWidth(
                            46,
                            const [],
                            UiText.semibold,
                            times: UiText.semibold,
                          ),
                          child: Align(
                            alignment: Alignment.centerRight,
                            heightFactor: 1,
                            child: TabularText(
                              UiStrings.durationShort(app.time),
                              style: UiText.semibold,
                            ),
                          ),
                        ),
                        // The same sign as every row that opens; all rows
                        // have it, so the times stay aligned.
                        SizedBox(
                          width: _AppRowState.chevronWidth,
                          child: Icon(
                            widget.isOpen
                                ? Icons.expand_less
                                : Icons.expand_more,
                            size: 14,
                            color: UiColors.muted,
                          ),
                        ),
                      ],
                    ),
                    if (widget.isOpen)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(widget.details, style: UiText.small),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fills the panel while no block is chosen.
class _WholeDay extends StatelessWidget {
  const _WholeDay({
    required this.summary,
    required this.opens,
    required this.input,
  });

  final DaySummary summary;

  /// Times each app came to the front, from the usage records.
  final Map<String, int> opens;

  /// Null on days without keyboard and mouse figures.
  final DayInput? input;

  @override
  Widget build(BuildContext context) {
    final opened = opens.values.fold(0, (sum, times) => sum + times);
    final input = this.input;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(UiStrings.wholeDay, style: UiText.title),
        const SizedBox(height: 3),
        Text(UiStrings.pickBlock, style: UiText.muted),
        const SizedBox(height: 9),
        for (final group in AppGroup.values)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: MergeSemantics(
              child: Row(
                children: [
                  GroupDot(group),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(UiStrings.group(group), style: UiText.body),
                  ),
                  TabularText(
                    UiStrings.durationShortOrZero(summary.timeIn(group)),
                    style: UiText.semibold,
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: input == null
                ? [
                    Text(
                      InputStrings.dayCountsUnknown(opened),
                      style: UiText.small,
                    ),
                  ]
                : [
                    Text(
                      InputStrings.dayCounts(opened, input.total),
                      style: UiText.small,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      InputStrings.dayTimes(input.total),
                      style: UiText.small,
                    ),
                  ],
          ),
        ),
      ],
    );
  }
}

/// What is left of a day after its records are gone.
class _StoredPanel extends StatelessWidget {
  const _StoredPanel(this.stored);

  final StoredDay stored;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 460),
    child: _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(HistoryStrings.storedTitle, style: UiText.title),
          const SizedBox(height: 3),
          Text(HistoryStrings.storedReason, style: UiText.muted),
          const SizedBox(height: 9),
          if (stored.work case final work?)
            _line(
              const GroupDot(AppGroup.work),
              HistoryStrings.workColumn,
              work,
            ),
          if (stored.distracting case final time?)
            _line(
              const GroupDot(AppGroup.distracting),
              UiStrings.group(AppGroup.distracting),
              time,
            ),
          if (stored.total case final total?)
            _line(null, HistoryStrings.screenTime, total),
          if (stored.work == null) ...[
            const SizedBox(height: 9),
            Text(HistoryStrings.workUnknown, style: UiText.small),
          ],
        ],
      ),
    ),
  );

  Widget _line(Widget? dot, String label, Duration time) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: MergeSemantics(
      child: Row(
        children: [
          SizedBox(
            width: 17,
            child: Align(alignment: Alignment.centerLeft, child: dot),
          ),
          Expanded(child: Text(label, style: UiText.body)),
          TabularText(HistoryStrings.shortTime(time), style: UiText.semibold),
        ],
      ),
    ),
  );
}

class _BlockDetails extends StatelessWidget {
  const _BlockDetails({
    required this.block,
    required this.summary,
    required this.input,
    required this.focusSessions,
    required this.onChangeGroup,
    required this.onSetLimit,
  });

  static const int _shownApps = 3;

  final DayBlock block;
  final DaySummary summary;

  /// Null on days without keyboard and mouse figures.
  final DayInput? input;
  final List<StripSession> focusSessions;
  final void Function(String appName, AppGroup group) onChangeGroup;
  final VoidCallback onSetLimit;

  @override
  Widget build(BuildContext context) {
    final apps = summary.appsWithin(block);
    final others = apps.skip(_shownApps).toList();
    final sessions = focusSessions.where(
      (session) => session.overlapWith(block) > Duration.zero,
    );
    final opened = appOpens(
      summary.records,
      startingIn: block,
    ).values.fold(0, (sum, times) => sum + times);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            UiStrings.blockTitle(block.group, sumOf(apps, block.group)),
            style: UiText.title,
          ),
        ),
        const SizedBox(height: 3),
        Text(UiStrings.blockTimes(block, sumOf(apps)), style: UiText.muted),
        if (input == null)
          Text(InputStrings.blockDetailsUnknown(opened), style: UiText.muted)
        else
          Text(
            InputStrings.blockDetails(
              opened,
              input!.within(block.start, block.end),
            ),
            // Short on the screen, full words for screen readers.
            semanticsLabel: InputStrings.blockDetailsSpoken(
              opened,
              input!.within(block.start, block.end),
            ),
            style: UiText.muted,
          ),
        if (sessions.isNotEmpty)
          Text(
            UiStrings.sentences(sessions.map(UiStrings.blockSession)),
            style: UiText.muted,
          ),
        const SizedBox(height: 9),
        for (final app in apps.take(_shownApps)) _appRow(app),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: others.isEmpty
                  ? const SizedBox.shrink()
                  : Text(
                      UiStrings.moreApps(others.length, sumOf(others)),
                      style: UiText.small,
                    ),
            ),
            const SizedBox(width: 8),
            UiButton.ghost(UiStrings.setLimit, onPressed: onSetLimit),
          ],
        ),
      ],
    );
  }

  Widget _appRow(AppTotal app) => Container(
    padding: const EdgeInsets.symmetric(vertical: 5),
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: UiColors.line)),
    ),
    child: Row(
      children: [
        GroupDot(app.group),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                app.appName,
                style: UiText.medium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(UiStrings.durationExact(app.time), style: UiText.small),
            ],
          ),
        ),
        const SizedBox(width: 8),
        ChangeGroupButton(
          appName: app.appName,
          group: app.group,
          onChanged: (group) => onChangeGroup(app.appName, group),
        ),
      ],
    ),
  );
}

/// Says why nothing is recorded, and how to allow it. The view shows it when
/// the tracker reports that macOS permission is missing.
class _PermissionPanel extends StatelessWidget {
  const _PermissionPanel({this.title});

  final String? title;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 620),
    child: _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Text(title!, style: UiText.title),
            const SizedBox(height: 3),
          ],
          Text(UiStrings.permissionReason, style: UiText.body),
          const SizedBox(height: 6),
          for (final (index, step) in UiStrings.permissionSteps.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 20,
                    child: Text('${index + 1}.', style: UiText.semibold),
                  ),
                  Expanded(child: Text(step, style: UiText.body)),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}
