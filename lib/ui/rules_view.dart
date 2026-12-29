import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../i18n/language.dart';
import '../services/notification_service.dart';
import '../services/old_version_data.dart';
import '../services/system_settings.dart';
import 'controls.dart';
import 'day_controller.dart';
import 'day_model.dart';
import 'headline.dart';
import 'input_strings.dart';
import 'rules_controller.dart';
import 'rules_model.dart';
import 'rules_strings.dart';
import 'tabular_text.dart';
import 'ui_app.dart';
import 'ui_strings.dart';
import 'ui_theme.dart';

/// Apps and rules: one table with group, limit and reminder per app, and the
/// general settings below it.
class RulesView extends StatefulWidget {
  const RulesView({super.key, this.controller, this.today, this.onSaved});

  /// The host's controller; without one the view makes and loads its own.
  final RulesController? controller;

  /// The data of the other views. The table follows it, so that the time today
  /// is the same everywhere, and tells it about every change.
  final DayController? today;

  /// Called after a change was saved, so the host can refresh the Day view.
  final VoidCallback? onSaved;

  /// With more rows than this a search field appears.
  static const int searchFrom = 11;

  /// Rows shown before the table is cut off behind a button, so the
  /// settings stay in reach. Apps with a limit or a reminder are always
  /// shown, and searching looks through everything.
  static const int shortLength = 10;

  @override
  State<RulesView> createState() => _RulesViewState();
}

class _RulesViewState extends State<RulesView> {
  String _query = '';
  bool _showAll = false;
  RulesController? _ownController;

  RulesController get _controller =>
      widget.controller ??
      (_ownController ??= RulesController(today: widget.today)..load());

  @override
  void initState() {
    super.initState();
    widget.today?.addListener(_followToday);
  }

  @override
  void dispose() {
    widget.today?.removeListener(_followToday);
    _ownController?.dispose();
    super.dispose();
  }

  void _followToday() => _controller.load();

  Future<void> _save(Future<void> change) async {
    await change;
    widget.today?.refresh();
    widget.onSaved?.call();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final rows = _controller.rows;
      if (rows == null) return const SizedBox.expand();
      return LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: double.infinity),
            child: _content(rows, width: constraints.maxWidth),
          ),
        ),
      );
    },
  );

  /// Whether a row stays visible while the table is cut off.
  static bool _alwaysShown(AppRule row) =>
      row.limit != null ||
      row.reminder.after != null ||
      row.reminder.fromOverride;

  Widget _content(List<AppRule> rows, {required double width}) {
    final isNarrow = width < 620;
    final columns = _Columns(rows);
    // Searching looks through all rows; otherwise the table shows the first
    // rows and every app with a limit or a reminder, the rest on demand.
    final searching = _query.trim().isNotEmpty;
    final matches = searchAppRules(rows, _query);
    final canShorten =
        !searching && !_showAll && rows.length > RulesView.shortLength + 1;
    final shown = !canShorten
        ? matches
        : [
            for (final (index, row) in rows.indexed)
              if (index < RulesView.shortLength || _alwaysShown(row)) row,
          ];
    final hidden = rows.length - shown.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(UiStrings.rules, style: UiText.eyebrow),
        const SizedBox(height: 6),
        Headline([
          HeadlinePart(RulesStrings.title),
        ], fontSize: isNarrow ? 22 : 27),
        const SizedBox(height: 18),
        if (rows.length >= RulesView.searchFrom) ...[
          _search(),
          const SizedBox(height: 12),
        ],
        if (rows.isEmpty)
          _panel(Text(RulesStrings.emptyTable, style: UiText.muted))
        else if (isNarrow || columns.leastWidth > math.max(620, width - 48))
          ScrollConfiguration(
            // Make the table reachable by dragging on every device.
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: columns.leastWidth,
                child: _table(shown, columns),
              ),
            ),
          )
        else
          _table(shown, columns),
        if (!searching && (canShorten && hidden > 0 || _showAll)) ...[
          const SizedBox(height: 10),
          UiButton.ghost(
            _showAll ? UiStrings.showLess : RulesStrings.showMoreApps(hidden),
            onPressed: () => setState(() => _showAll = !_showAll),
          ),
        ],
        const SizedBox(height: 22),
        _settings(),
        const SizedBox(height: 24),
        _DangerButton(label: RulesStrings.deleteAll, onPressed: _confirmDelete),
      ],
    );
  }

  Widget _search() => SizedBox(
    width: 240,
    child: TextField(
      onChanged: (value) => setState(() => _query = value),
      style: UiText.body,
      cursorColor: UiColors.ink,
      decoration: InputDecoration(
        hintText: RulesStrings.searchHint,
        hintStyle: UiText.muted,
        prefixIcon: const Icon(Icons.search, size: 16, color: UiColors.muted),
        prefixIconConstraints: const BoxConstraints(minWidth: 34),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        filled: true,
        fillColor: UiColors.surface,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: UiColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: UiColors.ink, width: 2),
        ),
      ),
    ),
  );

  Widget _panel(Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    decoration: BoxDecoration(
      color: UiColors.surface,
      borderRadius: BorderRadius.circular(10),
    ),
    child: child,
  );

  Widget _table(List<AppRule> shown, _Columns columns) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: UiColors.surface,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      children: [
        _headerRow(columns),
        for (final row in shown)
          _AppRuleRow(
            key: ValueKey(row.appName),
            row: row,
            columns: columns,
            isLast: row == shown.last,
            onGroup: (group) => _save(_controller.setGroup(row.appName, group)),
            onLimit: (limit) => _save(_controller.setLimit(row.appName, limit)),
            onReminder: (after) =>
                _save(_controller.setReminder(row.appName, after)),
            onWorkHours: (only) =>
                _save(_controller.setReminderWorkHours(row.appName, only)),
          ),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(RulesStrings.noMatches, style: UiText.muted),
          ),
      ],
    ),
  );

  Widget _headerRow(_Columns columns) {
    final style = _Columns.headerStyle;
    Widget cell(String label, {double? width, bool right = false}) {
      final text = Semantics(
        header: true,
        child: Text(
          label,
          style: style,
          textAlign: right ? TextAlign.right : null,
        ),
      );
      if (width == null) return Expanded(child: text);
      return SizedBox(
        width: width,
        child: right
            ? Align(alignment: Alignment.centerRight, child: text)
            : text,
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: UiColors.line)),
      ),
      child: Row(
        children: [
          cell(RulesStrings.columnApp),
          const SizedBox(width: _Columns.gap),
          cell(RulesStrings.columnGroup, width: columns.group),
          const SizedBox(width: _Columns.gap),
          cell(RulesStrings.columnLimit, width: columns.limit),
          const SizedBox(width: _Columns.gap),
          cell(RulesStrings.columnReminder, width: columns.reminder),
          const SizedBox(width: _Columns.gap),
          cell(RulesStrings.columnToday, width: columns.today, right: true),
        ],
      ),
    );
  }

  Widget _settings() {
    final items = [
      _Setting(
        label: RulesStrings.tracking,
        child: ValueListenableBuilder(
          valueListenable: _controller.tracker.trackingActive,
          builder: (context, active, _) => SegmentedControl<bool>(
            semanticLabel: RulesStrings.tracking,
            options: {
              true: RulesStrings.trackingOn,
              false: RulesStrings.trackingOff,
            },
            selected: active,
            onSelected: (enabled) => _save(_controller.setTracking(enabled)),
          ),
        ),
      ),
      _Setting(
        label: RulesStrings.idleLabel,
        child: SegmentedControl<int>(
          semanticLabel: RulesStrings.idleLabel,
          options: {
            for (final minutes in const [5, 10, 15])
              minutes: RulesStrings.minutes(minutes),
          },
          selected:
              const [5, 10, 15].contains(_controller.idleThreshold.inMinutes)
              ? _controller.idleThreshold.inMinutes
              : null,
          onSelected: (minutes) =>
              _save(_controller.setIdleThreshold(Duration(minutes: minutes))),
        ),
      ),
      _Setting(
        label: RulesStrings.notifications,
        child: const _NotificationStatus(),
      ),
      _Setting(
        label: RulesStrings.language,
        child: SegmentedControl<UiLanguage?>(
          semanticLabel: RulesStrings.language,
          options: {
            null: RulesStrings.languageOfMac,
            for (final language in UiLanguage.values)
              language: language.ownName,
          },
          selected: Language.instance.choice,
          onSelected: Language.instance.choose,
        ),
      ),
      // Stated as a fact: records are kept for 30 days, not adjustable.
      _Setting(
        label: RulesStrings.keepLabel,
        child: MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(RulesStrings.keepValue, style: UiText.medium),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: Text(RulesStrings.keepMeaning, style: UiText.small),
              ),
            ],
          ),
        ),
      ),
      // Also a fact: the keyboard and mouse figures are counts only.
      _Setting(
        label: InputStrings.privacyLabel,
        child: MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(InputStrings.privacyValue, style: UiText.medium),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: Text(InputStrings.privacyMeaning, style: UiText.small),
              ),
            ],
          ),
        ),
      ),
    ];
    // Flows onto more lines when the window is narrow.
    return Wrap(spacing: 56, runSpacing: 16, children: items);
  }

  Future<void> _confirmDelete() async {
    final old = OldVersionData.places();
    final confirmed = await showUiDialog<bool>(
      context,
      builder: (context) => Dialog(
        backgroundColor: UiColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(RulesStrings.deleteTitle, style: UiText.title),
                const SizedBox(height: 8),
                Text(RulesStrings.deleteWhat, style: UiText.body),
                const SizedBox(height: 6),
                Text(RulesStrings.deleteKept, style: UiText.muted),
                if (old.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(RulesStrings.deleteOldVersion, style: UiText.body),
                  for (final place in old)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(place, style: UiText.small),
                    ),
                ],
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    // The safe button holds the focus, as in the dialogs of
                    // the Volume tab: Enter never deletes by accident.
                    UiButton.primary(
                      RulesStrings.cancel,
                      autofocus: true,
                      onPressed: () => Navigator.pop(context, false),
                    ),
                    const SizedBox(width: 10),
                    UiButton.ghost(
                      RulesStrings.delete,
                      onPressed: () => Navigator.pop(context, true),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (confirmed == true && mounted) {
      setState(() {
        _query = '';
        _showAll = false;
      });
      await _save(_controller.deleteAllData());
    }
  }
}

/// The widths that the header of the table shares with every row: those of the
/// design, or more where the current language needs it.
class _Columns {
  _Columns(List<AppRule> rows)
    : group = _select(112, RulesStrings.columnGroup, [
        for (final group in AppGroup.values) UiStrings.group(group),
      ]),
      limit = _select(130, RulesStrings.columnLimit, [
        RulesStrings.none,
        for (final limit in {
          ..._AppRuleRow._limitSteps,
          for (final row in rows) ?row.activeLimit,
        })
          UiStrings.durationWords(limit),
      ]),
      reminder = _select(168, RulesStrings.columnReminder, [
        RulesStrings.none,
        for (final (after, workHoursOnly) in {
          for (final row in rows)
            (row.reminder.after, row.reminder.workHoursOnly),
        })
          RulesStrings.reminderCell(after, workHoursOnly: workHoursOnly),
      ]),
      today = columnWidth(
        56,
        [RulesStrings.columnToday],
        headerStyle,
        times: UiText.semibold,
      );

  final double group;
  final double limit;
  final double reminder;
  final double today;

  static const double gap = 10;
  static TextStyle get headerStyle => UiText.small.weight(FontWeight.w500);

  /// With at least 90 pixels for the names of the apps.
  double get leastWidth =>
      24 + 90 + gap + group + gap + limit + gap + reminder + gap + today;

  /// A cell that opens a menu has its padding and the arrow around the label.
  static double _select(double design, String title, List<String> labels) =>
      columnWidth(
        columnWidth(design, [title], headerStyle),
        labels,
        UiText.body,
        extra: 2 * 8 + 14 + 2,
      );
}

/// One app: its group, limit, reminder and time today.
class _AppRuleRow extends StatelessWidget {
  const _AppRuleRow({
    super.key,
    required this.row,
    required this.columns,
    required this.isLast,
    required this.onGroup,
    required this.onLimit,
    required this.onReminder,
    required this.onWorkHours,
  });

  final AppRule row;
  final _Columns columns;
  final bool isLast;
  final ValueChanged<AppGroup> onGroup;
  final ValueChanged<Duration?> onLimit;
  final ValueChanged<Duration?> onReminder;
  final ValueChanged<bool> onWorkHours;

  static const List<Duration> _limitSteps = [
    Duration(minutes: 15),
    Duration(minutes: 30),
    Duration(hours: 1),
    Duration(hours: 2),
  ];
  static const List<Duration> _reminderSteps = [
    Duration(minutes: 5),
    Duration(minutes: 15),
    Duration(minutes: 30),
    Duration(hours: 1),
  ];

  /// Không, the usual steps, and the stored value when it is none of them,
  /// so limits from older versions show as they are.
  static List<Duration?> _options(List<Duration> steps, Duration? current) {
    final values = [...steps];
    if (current != null && !values.contains(current)) {
      values
        ..add(current)
        ..sort();
    }
    return [null, ...values];
  }

  @override
  Widget build(BuildContext context) {
    final reminder = row.reminder;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(bottom: BorderSide(color: UiColors.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Tooltip(
              message: row.appName,
              child: Text(
                row.appName,
                style: UiText.semibold,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          const SizedBox(width: _Columns.gap),
          SizedBox(
            width: columns.group,
            child: _CellSelect(
              label: UiStrings.group(row.group),
              semanticLabel: RulesStrings.cellLabel(
                RulesStrings.groupOf(row.appName),
                UiStrings.group(row.group),
              ),
              menuChildren: [
                for (final group in AppGroup.values)
                  _option(
                    label: UiStrings.group(group),
                    selected: group == row.group,
                    leading: GroupDot(group),
                    onPressed: () => onGroup(group),
                  ),
              ],
            ),
          ),
          const SizedBox(width: _Columns.gap),
          SizedBox(
            width: columns.limit,
            child: _CellSelect(
              label: row.activeLimit == null
                  ? RulesStrings.none
                  : UiStrings.durationWords(row.activeLimit!),
              semanticLabel: RulesStrings.cellLabel(
                RulesStrings.limitOf(row.appName),
                row.activeLimit == null
                    ? RulesStrings.none
                    : UiStrings.durationWords(row.activeLimit!),
              ),
              menuChildren: [
                for (final option in _options(_limitSteps, row.activeLimit))
                  _option(
                    label: option == null
                        ? RulesStrings.none
                        : UiStrings.durationWords(option),
                    selected: option == row.activeLimit,
                    onPressed: () => onLimit(option),
                  ),
              ],
            ),
          ),
          const SizedBox(width: _Columns.gap),
          SizedBox(
            width: columns.reminder,
            child: _CellSelect(
              label: RulesStrings.reminderCell(
                reminder.after,
                workHoursOnly: reminder.workHoursOnly,
              ),
              semanticLabel: RulesStrings.cellLabel(
                RulesStrings.reminderOf(row.appName),
                RulesStrings.reminderCell(
                  reminder.after,
                  workHoursOnly: reminder.workHoursOnly,
                ),
              ),
              tooltip: reminder.workHoursOnly
                  ? RulesStrings.workHoursMeaning
                  : null,
              menuChildren: [
                for (final option in _options(_reminderSteps, reminder.after))
                  _option(
                    label: option == null
                        ? RulesStrings.none
                        : UiStrings.durationWords(option),
                    selected: option == reminder.after,
                    onPressed: () => onReminder(option),
                  ),
                const Divider(height: 8, color: UiColors.line),
                MenuItemButton(
                  onPressed: reminder.after == null
                      ? null
                      : () => onWorkHours(!reminder.workHoursOnly),
                  trailingIcon: reminder.workHoursOnly
                      ? const Icon(Icons.check, size: 16, color: UiColors.ink)
                      : const SizedBox(width: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(RulesStrings.workHoursOnly),
                      Text(RulesStrings.workHoursMeaning, style: UiText.small),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: _Columns.gap),
          SizedBox(
            width: columns.today,
            child: Semantics(
              container: true,
              excludeSemantics: true,
              label: RulesStrings.todayOf(row.appName, row.today),
              child: Align(
                alignment: Alignment.centerRight,
                child: TabularText(
                  UiStrings.durationShortOrZero(row.today),
                  style: row.today == Duration.zero
                      ? UiText.small
                      : UiText.semibold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _option({
    required String label,
    required bool selected,
    required VoidCallback onPressed,
    Widget? leading,
  }) => MenuItemButton(
    onPressed: onPressed,
    leadingIcon: leading,
    trailingIcon: selected
        ? const Icon(Icons.check, size: 16, color: UiColors.ink)
        : const SizedBox(width: 16),
    child: Text(label),
  );
}

/// A table cell that opens a menu, looking like the selects of the design.
class _CellSelect extends StatelessWidget {
  const _CellSelect({
    required this.label,
    required this.semanticLabel,
    required this.menuChildren,
    this.tooltip,
  });

  final String label;
  final String semanticLabel;
  final List<Widget> menuChildren;
  final String? tooltip;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    style: const MenuStyle(minimumSize: WidgetStatePropertyAll(Size(200, 0))),
    alignmentOffset: const Offset(0, 4),
    menuChildren: menuChildren,
    builder: (context, menu, _) {
      final button = TextButton(
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
        style: _style,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                label,
                semanticsLabel: semanticLabel,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.expand_more, size: 14, color: UiColors.muted),
          ],
        ),
      );
      return tooltip == null
          ? button
          : Tooltip(message: tooltip!, child: button);
    },
  );

  static ButtonStyle get _style => ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size.zero),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
    side: const WidgetStatePropertyAll(BorderSide(color: UiColors.line)),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    backgroundBuilder: (context, states, child) => FocusRing(
      visible: states.contains(WidgetState.focused),
      radius: 6,
      child: child ?? const SizedBox.shrink(),
    ),
  );
}

/// Whether macOS shows notifications of the app, and the way to change it.
class _NotificationStatus extends StatefulWidget {
  const _NotificationStatus();

  @override
  State<_NotificationStatus> createState() => _NotificationStatusState();
}

class _NotificationStatusState extends State<_NotificationStatus> {
  final NotificationService _service = NotificationService.instance;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _service.checkPermission();
    // It may have changed in System Settings.
    _lifecycle = AppLifecycleListener(onResume: _service.checkPermission);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _service.permission,
    builder: (context, permission, _) {
      // Nobody has decided yet: macOS does not list the app in its settings,
      // but it will ask.
      final isOpen = permission == NotificationPermission.unknown;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(switch (permission) {
                NotificationPermission.granted => RulesStrings.notificationsOn,
                NotificationPermission.denied => RulesStrings.notificationsOff,
                NotificationPermission.unknown =>
                  RulesStrings.notificationsNotAsked,
              }, style: UiText.medium),
              const SizedBox(width: 12),
              UiButton.ghost(
                isOpen
                    ? RulesStrings.allowNotifications
                    : RulesStrings.openSystemSettings,
                onPressed: isOpen
                    ? _service.askPermission
                    : SystemSettings.openNotifications,
              ),
            ],
          ),
          if (permission != NotificationPermission.granted) ...[
            const SizedBox(height: 4),
            Text(RulesStrings.notificationsMeaning, style: UiText.small),
          ],
        ],
      );
    },
  );
}

/// A labelled setting, as in the design's grid under the table.
class _Setting extends StatelessWidget {
  const _Setting({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, style: UiText.muted),
      const SizedBox(height: 5),
      child,
    ],
  );
}

/// A ghost button whose action takes something away.
class _DangerButton extends StatelessWidget {
  const _DangerButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size.zero),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      ),
      textStyle: WidgetStatePropertyAll(UiText.body.weight(FontWeight.w500)),
      foregroundColor: const WidgetStatePropertyAll(UiColors.distracting),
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
        radius: 8,
        color: UiColors.distracting,
        child: child ?? const SizedBox.shrink(),
      ),
    ),
    child: Text(label, softWrap: false),
  );
}
