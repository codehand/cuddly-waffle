import 'package:flutter/material.dart';
import '../services/app_clock.dart';
import '../services/background_apps_service.dart';
import '../services/macos_app_tracker.dart';
import 'background_model.dart';
import 'background_strings.dart';
import 'controls.dart';
import 'day_model.dart';
import 'headline.dart';
import 'places.dart';
import 'shell.dart';
import 'tabular_text.dart';
import 'temperature_strip.dart';
import 'ui_strings.dart';
import 'ui_theme.dart';

/// Everything the "Chạy ngầm" view shows. [BackgroundPlace] puts it together;
/// tests build it directly.
class BackgroundViewData {
  const BackgroundViewData({
    required this.apps,
    required this.tools,
    this.toolsToday,
    this.since,
    this.macOSCount = 0,
    this.frontPath,
    this.frontName,
    this.temperature,
  });

  /// The running apps, unsorted; the view orders them.
  final List<BackgroundRow> apps;

  /// Command line tools and services without an app, by executable name.
  final List<ProcessGroup> tools;

  /// Today's running and CPU time of all tools together.
  final BackgroundAppDay? toolsToday;

  /// Since when today has been counted.
  final DateTime? since;

  /// macOS's own processes, which the view leaves out and says so.
  final int macOSCount;

  /// The app in front right now: running, but not in the background.
  final String? frontPath;
  final String? frontName;

  /// How hot the Mac is; null when nothing is known about that, and the
  /// view is then as it was before it showed any temperature.
  final TemperatureViewData? temperature;
}

/// The place: joins the sampled processes with today's usage records and
/// hands the result to the view.
class BackgroundPlace extends StatefulWidget {
  const BackgroundPlace({super.key});

  @override
  State<BackgroundPlace> createState() => _BackgroundPlaceState();
}

class _BackgroundPlaceState extends State<BackgroundPlace> {
  final BackgroundAppsService _service = BackgroundAppsService.instance;

  /// The tabs above already leave some space.
  static const double _topPadding = 9;

  @override
  void initState() {
    super.initState();
    // The minute cadence is fine unseen, not for a fresh look at the list.
    _service.sampleNow();
  }

  @override
  Widget build(BuildContext context) {
    // Null outside the shell, as in an image test of the place alone; the
    // rows then know nothing about what was in front today.
    final shell = AppShell.maybeOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([_service, if (shell != null) shell.today]),
      builder: (context, _) {
        final sample = _service.current;
        if (sample == null) {
          return BackgroundView(
            data: null,
            failed: _service.failed,
            topPadding: _topPadding,
          );
        }
        final day = _service.dayData(sample.time);
        final inFront = InFrontToday.of(
          shell?.today.data?.summary.records ?? const [],
          since: day?.since,
        );
        return BackgroundView(
          topPadding: _topPadding,
          data: BackgroundViewData(
            apps: backgroundRows(sample: sample, today: day, inFront: inFront),
            tools: sample.tools,
            toolsToday: day?.tools,
            since: day?.since,
            macOSCount: sample.macOSCount,
            frontPath: MacOSAppTracker.instance.currentAppPath,
            frontName: MacOSAppTracker.instance.currentApp,
            temperature: _temperature(shell),
          ),
        );
      },
    );
  }

  /// Today's temperatures, on the hours of today's strip in the Day view.
  TemperatureViewData? _temperature(ShellAccess? shell) {
    final clock = AppClock.now();
    final today = startOfDay(clock);
    final samples = _service.temperaturesOf(today);
    // A reading from before the Mac slept is not the present. The next one
    // comes within the minute.
    final last = _service.temperatureNow;
    final now =
        last != null &&
            clock.difference(last.time) <=
                BackgroundAppsService.sampleInterval * 2
        ? last
        : null;
    if (samples.isEmpty && now == null) return null;
    final summary = shell?.today.data?.summary;
    return TemperatureViewData(
      day: today,
      samples: samples,
      now: now,
      hours: summary != null && summary.day == today
          ? summary.hours
          : HourRange.standard,
      clock: clock,
    );
  }
}

/// The apps that run although nobody is looking at them: what they cost in
/// CPU and memory, and how long they ran unseen today.
///
/// It only shows; there is no button to quit or disable anything.
class BackgroundView extends StatefulWidget {
  const BackgroundView({
    super.key,
    required this.data,
    this.failed = false,
    this.topPadding = 22,
  });

  /// Null while the first sample is still being read.
  final BackgroundViewData? data;

  /// Whether reading failed, as on a build without the native side.
  final bool failed;

  final double topPadding;

  @override
  State<BackgroundView> createState() => _BackgroundViewState();
}

class _BackgroundViewState extends State<BackgroundView> {
  BackgroundSort _sort = BackgroundSort.cpu;

  /// Key of the opened row; 'tools' opens the tools row.
  String? _open;

  static const String _toolsKey = 'tools';

  // Widths the header shares with every row.
  static TextStyle get _headerStyle => UiText.small.weight(FontWeight.w500);
  static double get _timeWidth => columnWidth(86, [
    BackgroundStrings.columnBackground,
    BackgroundStrings.columnCpu,
  ], _headerStyle);
  static double get _memoryWidth =>
      columnWidth(80, [BackgroundStrings.columnMemory], _headerStyle);
  static const double _chevronWidth = 24;
  static const double _gap = 10;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, widget.topPadding, 24, 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: double.infinity),
        child: _content(isNarrow: constraints.maxWidth < 620),
      ),
    ),
  );

  Widget _content({required bool isNarrow}) {
    final data = widget.data;
    final rows = data == null
        ? const <BackgroundRow>[]
        : sortedRows(data.apps, _sort);
    final count = data == null
        ? 0
        : rows
              .where(
                (row) => !isFrontApp(
                  row.key,
                  row.name,
                  frontPath: data.frontPath,
                  frontName: data.frontName,
                ),
              )
              .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(BackgroundStrings.place, style: UiText.eyebrow),
        const SizedBox(height: 6),
        Headline(
          data == null
              ? (widget.failed
                    ? BackgroundStrings.unavailable
                    : BackgroundStrings.reading)
              : BackgroundStrings.headline(count),
          fontSize: isNarrow ? 22 : 27,
        ),
        if (data != null) ...[
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Text(
              UiStrings.sentences([
                BackgroundStrings.cpuMeaning,
                if (data.since case final since?)
                  BackgroundStrings.sinceWhen(since),
              ]),
              style: UiText.muted,
            ),
          ),
          // Above the table, which names the apps that keep the processor
          // busy. It claims no cause: what heats the Mac may be macOS
          // itself, whose processes the table leaves out.
          if (data.temperature case final temperature?) ...[
            const SizedBox(height: 18),
            TemperatureBlock(data: temperature),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Text(BackgroundStrings.sortLabel, style: UiText.muted),
              const SizedBox(width: 10),
              SegmentedControl<BackgroundSort>(
                semanticLabel: BackgroundStrings.sortLabel,
                options: {
                  for (final sort in BackgroundSort.values)
                    sort: BackgroundStrings.sort(sort),
                },
                selected: _sort,
                onSelected: (sort) => setState(() => _sort = sort),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _table(rows, data),
          const SizedBox(height: 10),
          Text(
            UiStrings.sentences([
              BackgroundStrings.macOSLeftOut(data.macOSCount),
              BackgroundStrings.approximateMeaning,
            ]),
            style: UiText.small,
          ),
        ],
      ],
    );
  }

  Widget _table(List<BackgroundRow> rows, BackgroundViewData data) {
    final toolCount = data.tools.fold(
      0,
      (sum, tool) => sum + tool.processes.length,
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: UiColors.surface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          _headerRow(),
          for (final row in rows) ...[
            _AppRow(
              key: ValueKey(row.key),
              row: row,
              isOpen: _open == row.key,
              onToggle: () => setState(() {
                _open = _open == row.key ? null : row.key;
              }),
            ),
            if (_open == row.key) _ProcessList(processes: row.processes),
          ],
          if (toolCount > 0) ...[
            _ToolsRow(
              count: toolCount,
              today: data.toolsToday,
              tools: data.tools,
              isOpen: _open == _toolsKey,
              onToggle: () => setState(() {
                _open = _open == _toolsKey ? null : _toolsKey;
              }),
            ),
            if (_open == _toolsKey) _ToolList(tools: data.tools),
          ],
        ],
      ),
    );
  }

  Widget _headerRow() {
    final style = _headerStyle;
    Widget cell(String label, {double? width}) {
      final text = Semantics(
        header: true,
        child: Text(
          label,
          style: style,
          textAlign: width == null ? null : TextAlign.right,
        ),
      );
      if (width == null) return Expanded(child: text);
      return SizedBox(
        width: width,
        child: Align(alignment: Alignment.centerRight, child: text),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: UiColors.line)),
      ),
      child: Row(
        children: [
          cell(BackgroundStrings.columnApp),
          const SizedBox(width: _gap),
          cell(BackgroundStrings.columnBackground, width: _timeWidth),
          const SizedBox(width: _gap),
          cell(BackgroundStrings.columnCpu, width: _timeWidth),
          const SizedBox(width: _gap),
          cell(BackgroundStrings.columnMemory, width: _memoryWidth),
          const SizedBox(width: _chevronWidth),
        ],
      ),
    );
  }
}

/// The style of a whole row that opens and closes: flat, with the usual
/// focus ring.
ButtonStyle get _rowStyle => ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(Size.zero),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  padding: const WidgetStatePropertyAll(
    EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  ),
  textStyle: WidgetStatePropertyAll(UiText.body),
  foregroundColor: const WidgetStatePropertyAll(UiColors.ink),
  backgroundColor: WidgetStateProperty.resolveWith(
    (states) =>
        states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.pressed)
        ? UiColors.background
        : UiColors.surface,
  ),
  overlayColor: const WidgetStatePropertyAll(Colors.transparent),
  animationDuration: const Duration(milliseconds: 80),
  shape: const WidgetStatePropertyAll(RoundedRectangleBorder()),
  backgroundBuilder: (context, states, child) => FocusRing(
    visible: states.contains(WidgetState.focused),
    radius: 0,
    child: child ?? const SizedBox.shrink(),
  ),
);

class _AppRow extends StatelessWidget {
  const _AppRow({
    super.key,
    required this.row,
    required this.isOpen,
    required this.onToggle,
  });

  final BackgroundRow row;
  final bool isOpen;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: UiColors.line)),
    ),
    child: TextButton(
      onPressed: onToggle,
      style: _rowStyle,
      child: Semantics(
        label: BackgroundStrings.rowLabel(row),
        expanded: isOpen,
        excludeSemantics: true,
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      row.name,
                      style: UiText.semibold,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (!row.openedToday) ...[
                    const SizedBox(width: 8),
                    _Chip(BackgroundStrings.notOpenedToday),
                  ],
                  if (row.onlyHelpers) ...[
                    const SizedBox(width: 8),
                    _Chip(BackgroundStrings.onlyHelpers),
                  ],
                ],
              ),
            ),
            const SizedBox(width: _BackgroundViewState._gap),
            _number(BackgroundStrings.shortTime(row.background)),
            const SizedBox(width: _BackgroundViewState._gap),
            _number(BackgroundStrings.shortTime(row.cpu)),
            const SizedBox(width: _BackgroundViewState._gap),
            _number(
              BackgroundStrings.memory(
                row.memory,
                approximate: row.memoryIsApproximate,
              ),
              width: _BackgroundViewState._memoryWidth,
            ),
            SizedBox(
              width: _BackgroundViewState._chevronWidth,
              child: Icon(
                isOpen ? Icons.expand_less : Icons.expand_more,
                size: 14,
                color: UiColors.muted,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _number(String text, {double? width}) => SizedBox(
  width: width ?? _BackgroundViewState._timeWidth,
  child: Align(
    alignment: Alignment.centerRight,
    heightFactor: 1,
    child: TabularText(text, style: UiText.semibold),
  ),
);

/// A small still mark beside a name, such as "Hôm nay chưa mở".
class _Chip extends StatelessWidget {
  const _Chip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      color: UiColors.track,
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(label, style: UiText.small, softWrap: false),
  );
}

/// The processes of an opened row, heaviest first.
class _ProcessList extends StatelessWidget {
  const _ProcessList({required this.processes});

  final List<ProcessSample> processes;

  @override
  Widget build(BuildContext context) {
    final sorted = processes.toList()
      ..sort((a, b) => (b.memory ?? 0).compareTo(a.memory ?? 0));
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 2, 12, 8),
      color: UiColors.background,
      child: Column(
        children: [
          for (final process in sorted)
            Semantics(
              container: true,
              excludeSemantics: true,
              label: BackgroundStrings.processLabel(process),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              BackgroundStrings.nameOfProcess(process),
                              style: UiText.body,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (process.runsAsSystem) ...[
                            const SizedBox(width: 8),
                            _Chip(BackgroundStrings.runsAsSystem),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: _BackgroundViewState._gap),
                    _number(
                      process.cpu == null
                          ? '–'
                          : BackgroundStrings.shortTime(process.cpu!),
                    ),
                    const SizedBox(width: _BackgroundViewState._gap),
                    _number(
                      process.memory == null
                          ? '–'
                          : BackgroundStrings.memory(
                              process.memory!,
                              approximate: process.memoryIsApproximate,
                            ),
                      width: _BackgroundViewState._memoryWidth,
                    ),
                    const SizedBox(width: _BackgroundViewState._chevronWidth),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The one closed row for everything that runs without an app.
class _ToolsRow extends StatelessWidget {
  const _ToolsRow({
    required this.count,
    required this.today,
    required this.tools,
    required this.isOpen,
    required this.onToggle,
  });

  final int count;
  final BackgroundAppDay? today;
  final List<ProcessGroup> tools;
  final bool isOpen;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final memory = tools.fold(0, (sum, tool) => sum + tool.memory);
    final approximate = tools.any((tool) => tool.memoryIsApproximate);
    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: UiColors.line)),
      ),
      child: TextButton(
        onPressed: onToggle,
        style: _rowStyle,
        child: Semantics(
          label: BackgroundStrings.toolsRowLabel(
            count,
            cpu: today?.cpu ?? Duration.zero,
            memory: memory,
            approximate: approximate,
          ),
          expanded: isOpen,
          excludeSemantics: true,
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        BackgroundStrings.toolsRow,
                        style: UiText.semibold,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _Chip(BackgroundStrings.processCount(count)),
                  ],
                ),
              ),
              const SizedBox(width: _BackgroundViewState._gap),
              _number(
                BackgroundStrings.shortTime(today?.running ?? Duration.zero),
              ),
              const SizedBox(width: _BackgroundViewState._gap),
              _number(BackgroundStrings.shortTime(today?.cpu ?? Duration.zero)),
              const SizedBox(width: _BackgroundViewState._gap),
              _number(
                BackgroundStrings.memory(memory, approximate: approximate),
                width: _BackgroundViewState._memoryWidth,
              ),
              SizedBox(
                width: _BackgroundViewState._chevronWidth,
                child: Icon(
                  isOpen ? Icons.expand_less : Icons.expand_more,
                  size: 14,
                  color: UiColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The tools of the opened tools row, by executable name, heaviest first.
class _ToolList extends StatelessWidget {
  const _ToolList({required this.tools});

  final List<ProcessGroup> tools;

  @override
  Widget build(BuildContext context) {
    final sorted = tools.toList()..sort((a, b) => b.memory.compareTo(a.memory));
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 2, 12, 8),
      color: UiColors.background,
      child: Column(
        children: [
          for (final tool in sorted)
            Semantics(
              container: true,
              excludeSemantics: true,
              label: BackgroundStrings.toolLabel(tool),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              tool.name,
                              style: UiText.body,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (tool.runsAsSystem) ...[
                            const SizedBox(width: 8),
                            _Chip(BackgroundStrings.runsAsSystem),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: _BackgroundViewState._gap),
                    _number(
                      BackgroundStrings.processCount(tool.processes.length),
                    ),
                    const SizedBox(width: _BackgroundViewState._gap),
                    _number(
                      BackgroundStrings.memory(
                        tool.memory,
                        approximate: tool.memoryIsApproximate,
                      ),
                      width: _BackgroundViewState._memoryWidth,
                    ),
                    const SizedBox(width: _BackgroundViewState._chevronWidth),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The one line under "App đã dùng" in the Day view: how much runs unseen.
/// It opens the full view with its two tabs and is the only way there, so
/// every day has it: where nothing is known about what ran that day, it only
/// says where it leads.
class BackgroundDayLine extends StatelessWidget {
  const BackgroundDayLine({super.key, required this.day});

  /// Midnight at the start of the shown day.
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final service = BackgroundAppsService.instance;
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final sample = service.current;
        final isToday = sample != null && startOfDay(sample.time) == day;
        final facts = isToday
            ? lineOfSample(
                sample,
                frontPath: MacOSAppTracker.instance.currentAppPath,
                frontName: MacOSAppTracker.instance.currentApp,
              )
            : switch (service.dayData(day)) {
                null => null,
                final stored => lineOfDay(stored),
              };
        // Looks like UiButton.ghost, but the sentence may wrap: beside the
        // panel the column is narrow, and a clipped line would hide the
        // memory. The spacing around it belongs to whoever places it.
        return TextButton(
          // Without the shell around it, as in a widget test of the view
          // alone, the button just has nowhere to go.
          onPressed: () => AppShell.maybeOf(context)?.go(AppPlace.background),
          style: _lineStyle,
          child: Text(
            facts == null
                ? BackgroundStrings.openPlace
                : BackgroundStrings.dayLine(facts, isToday: isToday),
          ),
        );
      },
    );
  }

  /// The ghost button of controls.dart, without its refusal to wrap.
  static ButtonStyle get _lineStyle => ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size.zero),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 13, vertical: 8),
    ),
    textStyle: WidgetStatePropertyAll(UiText.medium),
    foregroundColor: const WidgetStatePropertyAll(UiColors.ink),
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) =>
          states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.pressed)
          ? UiColors.background
          : UiColors.surface,
    ),
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    animationDuration: const Duration(milliseconds: 80),
    side: const WidgetStatePropertyAll(BorderSide(color: UiColors.line)),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    backgroundBuilder: (context, states, child) => FocusRing(
      visible: states.contains(WidgetState.focused),
      child: child ?? const SizedBox.shrink(),
    ),
  );
}
