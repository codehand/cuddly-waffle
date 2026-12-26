import 'package:flutter/material.dart';
import '../services/system_settings.dart';
import '../services/volume_service.dart';
import 'background_strings.dart';
import 'background_view.dart';
import 'controls.dart';
import 'docker_images.dart';
import 'docker_model.dart';
import 'headline.dart';
import 'large_folders.dart';
import 'tabular_text.dart';
import 'ui_strings.dart';
import 'ui_theme.dart';
import 'unity_folders.dart';
import 'volume_dialog.dart';
import 'volume_model.dart';
import 'volume_rows.dart';
import 'volume_strings.dart';

/// The two halves of the "Chạy ngầm" place.
enum BackgroundTab { running, volume }

/// The place with its two tabs: the background list as it always was, and
/// "Volume". The chosen tab is kept while the app runs, although the place
/// itself is built afresh on every visit.
class BackgroundTabs extends StatefulWidget {
  const BackgroundTabs({super.key});

  /// The tab that is open, surviving the place like a zoom level.
  static BackgroundTab current = BackgroundTab.running;

  @override
  State<BackgroundTabs> createState() => _BackgroundTabsState();
}

class _BackgroundTabsState extends State<BackgroundTabs> {
  /// Whether content is hidden above the visible part. A line then shows
  /// where it goes under the tabs, which stay where they are.
  bool _isScrolled = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 12),
        child: SegmentedControl<BackgroundTab>(
          semanticLabel: VolumeStrings.tabsLabel,
          options: {
            BackgroundTab.running: BackgroundStrings.place,
            BackgroundTab.volume: VolumeStrings.tab,
          },
          selected: BackgroundTabs.current,
          onSelected: (tab) => setState(() {
            if (tab != BackgroundTabs.current) _isScrolled = false;
            BackgroundTabs.current = tab;
          }),
        ),
      ),
      ColoredBox(
        color: _isScrolled ? UiColors.line : Colors.transparent,
        child: const SizedBox(width: double.infinity, height: 1),
      ),
      Expanded(
        child: NotificationListener<Notification>(
          onNotification: _onNotification,
          child: switch (BackgroundTabs.current) {
            BackgroundTab.running => const BackgroundPlace(),
            BackgroundTab.volume => const VolumePlace(),
          },
        ),
      ),
    ],
  );

  bool _onNotification(Notification notification) {
    final metrics = switch (notification) {
      ScrollNotification(:final metrics) => metrics,
      // The content became shorter or longer, as when a group is folded.
      ScrollMetricsNotification(:final metrics) => metrics,
      _ => null,
    };
    if (metrics != null && metrics.axis == Axis.vertical) {
      final isScrolled = metrics.pixels > 0;
      if (isScrolled != _isScrolled) setState(() => _isScrolled = isScrolled);
    }
    return false;
  }
}

/// What the "Volume" view shows. [VolumePlace] reads it off the service;
/// tests build it directly.
class VolumeViewData {
  const VolumeViewData({
    required this.measurement,
    this.measuring = const {},
    this.asking = const {},
    this.askingFolders = const {},
    this.available = true,
    this.clearingEnabled = true,
    this.clearingBusy = false,
    this.docker,
    this.largeFolders = const {},
    this.searchFolders = const [],
    this.searchTroubles = const {},
    this.unityProjects,
    this.folderRefusal,
  });

  /// Null before anything was ever measured or loaded.
  final VolumeMeasurement? measurement;

  /// Entry ids being measured right now.
  final Set<String> measuring;

  /// Entry ids that macOS is asking its owner about: it has not let the app
  /// into their folder yet and waits for an answer. They are not being
  /// measured, and nothing else waits for them.
  final Set<String> asking;

  /// The chosen folders that macOS is asking about in the same way.
  final Set<String> askingFolders;

  /// False when this build knows no home folder and cannot measure at all.
  final bool available;

  /// False on a build that may only look; the clear buttons stay away.
  final bool clearingEnabled;

  /// True while a clearing runs, so no second one can start.
  final bool clearingBusy;

  /// What Docker answered since the tab was opened. The numbers of the
  /// [measurement] may be older, and without an answer there is nothing to
  /// press.
  final DockerState? docker;

  /// The large folders of the places that are shown folder by folder, by
  /// entry id, as they were found since the tab was opened. The size of the
  /// row may be older, and without them the row only says how much there is.
  final Map<String, List<LargeFolder>> largeFolders;

  /// The folders the owner chose to look for Unity projects in, relative to
  /// the home folder, and those of them that could not be searched.
  final List<String> searchFolders;
  final Map<String, FolderTrouble> searchTroubles;

  /// The Unity projects that were found there since the tab was opened,
  /// each with a row of its own; null while nobody has looked. What the
  /// [measurement] has of them is only their sum, and may be older.
  final List<UnityProject>? unityProjects;

  /// Why the folder that was chosen last was not taken.
  final FolderRefusal? folderRefusal;

  /// Whether a clearing may begin right now.
  bool get mayClear => clearingEnabled && !clearingBusy;

  bool get isMeasuring => measuring.isNotEmpty;

  /// Nothing measured yet: the first measuring is still under way.
  bool get isFirstMeasuring =>
      measurement == null || measurement!.at == null && isMeasuring;
}

/// The place: wires [VolumeService] to the view, starts the measuring when
/// the tab opens and stops it when the tab is left.
class VolumePlace extends StatefulWidget {
  const VolumePlace({super.key});

  @override
  State<VolumePlace> createState() => _VolumePlaceState();
}

class _VolumePlaceState extends State<VolumePlace> {
  final VolumeService _service = VolumeService.instance;

  @override
  void initState() {
    super.initState();
    _service.openTab();
  }

  @override
  void dispose() {
    _service.closeTab();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _service,
    builder: (context, _) => VolumeView(
      data: VolumeViewData(
        measurement: _service.measurement,
        measuring: _service.measuring,
        asking: _service.asking,
        askingFolders: _service.askingFolders,
        available: _service.available,
        clearingEnabled: _service.clearingEnabled,
        clearingBusy: !(_service.clearing?.isFinished ?? true),
        docker: _service.docker,
        largeFolders: _service.largeFolders,
        searchFolders: _service.searchFolders,
        searchTroubles: _service.searchTroubles,
        unityProjects: _service.unityProjects,
        folderRefusal: _service.folderRefusal,
      ),
      onRemeasure: _service.remeasure,
      onClear: (subject) =>
          showClearDialog(context, service: _service, subject: subject),
      onReveal: (id) => _service.revealInFinder(id),
      onRevealFolder: _service.revealLargeFolder,
      onOpenSettings: SystemSettings.openAppleIntelligence,
      onHideAdvice: _service.hideAdvice,
      onShowAdvice: _service.showAdvice,
      // The words of the chooser are asked for when it opens, in the
      // language of that moment.
      onAddFolder: () => _service.addSearchFolder(
        message: VolumeStrings.folderChooserMessage,
        button: VolumeStrings.folderChooserButton,
      ),
      onRemoveFolder: _service.removeSearchFolder,
    ),
  );
}

/// The tab itself: how much could be cleared, the disk as one bar, and the
/// known places in two groups, largest first. The first group also has a
/// row for the `Library` folder of every Unity project that was found. Below
/// both groups stand the folders such projects are looked for in, or one
/// line that offers to choose some, and then what only macOS can remove,
/// when that is worth a word. Its owner can hide that; one line then offers
/// to bring it back.
class VolumeView extends StatefulWidget {
  const VolumeView({
    super.key,
    required this.data,
    this.onRemeasure,
    this.onClear,
    this.onReveal,
    this.onRevealFolder,
    this.onOpenSettings,
    this.onHideAdvice,
    this.onShowAdvice,
    this.onAddFolder,
    this.onRemoveFolder,
  });

  final VolumeViewData data;
  final VoidCallback? onRemeasure;
  final void Function(ClearSubject subject)? onClear;
  final void Function(String id)? onReveal;

  /// Shows one large folder of the entry [id] in the Finder.
  final void Function(String id, LargeFolder folder)? onRevealFolder;

  /// Opens the page of System Settings that has the switch of Apple
  /// Intelligence.
  final VoidCallback? onOpenSettings;

  /// Hides the advice with the entry [id], and brings it back.
  final void Function(String id)? onHideAdvice;
  final void Function(String id)? onShowAdvice;

  /// Opens the folder chooser of macOS, for one more folder to look for
  /// Unity projects in.
  final VoidCallback? onAddFolder;

  /// Takes a chosen folder off that list.
  final void Function(String folder)? onRemoveFolder;

  /// Rows shown of a group before "Xem thêm", so both groups start above
  /// the fold of a 1000x700 window.
  static const int rowsBeforeMore = 4;

  @override
  State<VolumeView> createState() => _VolumeViewState();
}

class _VolumeViewState extends State<VolumeView> {
  /// Id of the opened row.
  String? _open;

  final Set<VolumeGroup> _showAll = {};

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 5, 24, 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: double.infinity),
        child: _content(isNarrow: constraints.maxWidth < 620),
      ),
    ),
  );

  Widget _content({required bool isNarrow}) {
    final data = widget.data;
    final measurement = data.measurement;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(VolumeStrings.tab, style: UiText.eyebrow),
        const SizedBox(height: 6),
        Headline(
          !data.available
              ? VolumeStrings.unavailable
              : data.isFirstMeasuring || measurement == null
              ? VolumeStrings.firstMeasuring
              : VolumeStrings.headline(measurement.clearableBytes),
          fontSize: isNarrow ? 22 : 27,
        ),
        if (data.available && measurement != null) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: Text(
                    UiStrings.sentences([
                      VolumeStrings.approximateMeaning,
                      if (data.isMeasuring)
                        VolumeStrings.measuringNow
                      else if (measurement.at case final at?)
                        VolumeStrings.measuredWhen(at),
                    ]),
                    style: UiText.muted,
                  ),
                ),
              ),
              const SizedBox(width: 18),
              UiButton.ghost(
                VolumeStrings.remeasure,
                onPressed: data.isMeasuring ? null : widget.onRemeasure,
              ),
            ],
          ),
          if (measurement.diskTotal > 0) ...[
            const SizedBox(height: 16),
            _DiskBar(measurement: measurement),
          ],
          for (final group in const [
            VolumeGroup.clearNow,
            VolumeGroup.reviewFirst,
          ]) ...[const SizedBox(height: 20), ..._group(group, measurement)],
          // Below both groups, so that each still begins above the fold.
          const SizedBox(height: 20),
          _unityFolders(),
          ..._advice(measurement),
        ],
      ],
    );
  }

  /// What only macOS can remove: its size, and which switch makes it go.
  /// Where macOS does not let the app look, it stands here without a size.
  /// What its owner hid is one line that offers to bring it back. Nothing
  /// stands here while there is nothing to say.
  List<Widget> _advice(VolumeMeasurement measurement) {
    const group = VolumeGroup.advice;
    final entries = measurement.shown(group);
    final buttonWidth = _buttonWidth(group);
    return [
      if (entries.isNotEmpty) ...[
        const SizedBox(height: 20),
        Semantics(
          header: true,
          child: Text(VolumeStrings.groupTitle(group), style: UiText.title),
        ),
        const SizedBox(height: 2),
        Text(VolumeStrings.groupMeaning(group), style: UiText.small),
        const SizedBox(height: 8),
        for (final entry in entries)
          _AdviceCard(
            key: ValueKey(entry.id),
            entry: entry,
            bytes: measurement.sizeOf(entry),
            isUnreadable: measurement.isUnreadable(entry),
            buttonWidth: buttonWidth,
            onOpenSettings: widget.onOpenSettings,
            onHide: switch (widget.onHideAdvice) {
              null => null,
              final onHide => () => onHide(entry.id),
            },
          ),
      ],
      for (final entry in measurement.hiddenAdvice) ...[
        const SizedBox(height: 12),
        _HiddenAdvice(
          key: ValueKey('hidden ${entry.id}'),
          onShow: switch (widget.onShowAdvice) {
            null => null,
            final onShow => () => onShow(entry.id),
          },
        ),
      ],
    ];
  }

  /// The Unity projects with a row: those whose `Library` is large enough
  /// to be shown, like every other place, or could not be read.
  List<UnityProject> get _projects => [
    for (final project in widget.data.unityProjects ?? const <UnityProject>[])
      if (project.isShown) project,
  ];

  /// Where Unity projects are looked for, and the offer to say so.
  Widget _unityFolders() {
    final data = widget.data;
    final unity = entryOf(VolumeEntry.unityId)!;
    return UnityFolders(
      folders: data.searchFolders,
      depth: unity.projects!.depth,
      troubles: data.searchTroubles,
      asking: data.askingFolders,
      refusal: data.folderRefusal,
      // Only where the app could look: a folder that was refused or is gone
      // says so itself, and so does one that macOS is still asking about.
      // Neither is the same as holding no project.
      noneFound:
          data.searchFolders.any(
            (folder) =>
                !data.searchTroubles.containsKey(folder) &&
                !data.askingFolders.contains(folder),
          ) &&
          data.unityProjects != null &&
          _projects.isEmpty &&
          !data.measuring.contains(unity.id),
      onAdd: widget.onAddFolder,
      onRemove: widget.onRemoveFolder,
    );
  }

  /// Whether macOS is asking its owner about the folder of [entry].
  bool _isAsking(VolumeEntry entry) => widget.data.asking.contains(entry.id);

  /// What the row of [entry] says where its size would stand: that macOS is
  /// asking, or that it kept the folder closed. Null for a row with a size.
  /// A row with such words has no button.
  String? _note(VolumeEntry entry, VolumeMeasurement measurement) =>
      _isAsking(entry)
      ? VolumeStrings.asking
      : measurement.isUnreadable(entry)
      ? VolumeStrings.unreadable
      : null;

  /// The rows of [group], largest first: the places of the catalog, and in
  /// the first group one row for every Unity project among them.
  List<_Row> _rows(VolumeGroup group, VolumeMeasurement measurement) {
    final projects = group == VolumeGroup.clearNow
        ? _projects
        : const <UnityProject>[];
    final titles = unityTitles(projects);
    final entries = measurement.shown(group);
    final sized = [
      for (final project in projects)
        if (!project.isUnreadable) project,
    ];
    // What macOS is asking about stands first, whatever was known of it
    // before: its owner has something to do there. Then what could not be
    // read: nobody knows its size, and it may be the largest.
    final rows = <_Row>[
      for (final entry in volumeCatalog)
        if (entry.group == group && entry.projects == null && _isAsking(entry))
          _PlaceRow(entry, 0),
      for (final entry in entries)
        if (!_isAsking(entry) && measurement.isUnreadable(entry))
          _PlaceRow(entry, 0),
      for (final project in projects)
        if (project.isUnreadable) _ProjectRow(project, titles[project]!),
    ];
    var next = 0;
    for (final entry in entries) {
      if (_isAsking(entry) || measurement.isUnreadable(entry)) continue;
      final bytes = measurement.sizeOf(entry);
      while (next < sized.length && sized[next].bytes > bytes) {
        rows.add(_ProjectRow(sized[next], titles[sized[next]]!));
        next++;
      }
      rows.add(_PlaceRow(entry, bytes));
    }
    for (final project in sized.skip(next)) {
      rows.add(_ProjectRow(project, titles[project]!));
    }
    return rows;
  }

  List<Widget> _group(VolumeGroup group, VolumeMeasurement measurement) {
    final rows = _rows(group, measurement);
    final showAll = _showAll.contains(group);
    final buttonWidth = _buttonWidth(group);
    final shown = showAll
        ? rows
        : rows.take(VolumeView.rowsBeforeMore).toList();
    final more = rows.skip(VolumeView.rowsBeforeMore).toList();
    final measuringHere = widget.data.measuring
        .where(
          (id) =>
              entryOf(id)?.group == group &&
              !rows.any((row) => row is _PlaceRow && row.entry.id == id),
        )
        .isNotEmpty;
    return [
      Semantics(
        header: true,
        child: Text(VolumeStrings.groupTitle(group), style: UiText.title),
      ),
      const SizedBox(height: 2),
      Text(VolumeStrings.groupMeaning(group), style: UiText.small),
      const SizedBox(height: 8),
      if (rows.isEmpty && !measuringHere)
        Text(VolumeStrings.emptyGroup, style: UiText.muted)
      else
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: UiColors.surface,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            children: [
              for (final (index, row) in shown.indexed) ...[
                _EntryRow(
                  key: ValueKey(row.id),
                  name: row.name,
                  label: switch (row) {
                    _PlaceRow(:final entry) => VolumeStrings.rowLabel(
                      entry.id,
                      row.bytes,
                      isUnreadable: measurement.isUnreadable(entry),
                      isAsking: _isAsking(entry),
                    ),
                    _ProjectRow(:final title, :final project) =>
                      VolumeStrings.unityRowLabel(
                        title,
                        row.bytes,
                        isUnreadable: project.isUnreadable,
                      ),
                  },
                  bytes: row.bytes,
                  note: switch (row) {
                    _PlaceRow(:final entry) => _note(entry, measurement),
                    _ProjectRow(:final project) =>
                      project.isUnreadable ? VolumeStrings.unreadable : null,
                  },
                  isFirst: index == 0,
                  isOpen: _open == row.id,
                  onToggle: () => setState(() {
                    _open = _open == row.id ? null : row.id;
                  }),
                  button: switch (row) {
                    _PlaceRow(:final entry) => _button(entry, measurement),
                    _ProjectRow() => _projectButton(row),
                  },
                  buttonWidth: buttonWidth,
                ),
                if (_open == row.id)
                  switch (row) {
                    _PlaceRow(:final entry) => _EntryDetail(
                      place: VolumeStrings.place(entry),
                      texts: _texts(entry, measurement),
                      images: _images(entry),
                      folders: _folders(entry),
                    ),
                    _ProjectRow(:final project) => _EntryDetail(
                      place: VolumeStrings.unityPlace(project),
                      texts: [
                        if (project.isUnreadable)
                          VolumeStrings.unreadableFolder,
                        VolumeStrings.consequence(VolumeEntry.unityId),
                      ],
                    ),
                  },
              ],
              if (more.isNotEmpty)
                MoreLine(
                  label: VolumeStrings.showMore(
                    more.length,
                    more.fold(0, (sum, row) => sum + row.bytes),
                  ),
                  showAll: showAll,
                  onToggle: () => setState(() {
                    showAll ? _showAll.remove(group) : _showAll.add(group);
                  }),
                ),
              if (measuringHere)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: rows.isEmpty
                      ? null
                      : const BoxDecoration(
                          border: Border(top: BorderSide(color: UiColors.line)),
                        ),
                  child: Text(VolumeStrings.measuringNow, style: UiText.small),
                ),
            ],
          ),
        ),
    ];
  }

  /// What the opened row of [entry] says: why it has no size, what Docker
  /// holds, and what happens once it is gone.
  List<String> _texts(VolumeEntry entry, VolumeMeasurement measurement) {
    final docker = entry.isDocker ? measurement.docker : null;
    return [
      // What macOS is asking, and where its question may hide.
      if (_isAsking(entry))
        VolumeStrings.askingMeaning
      // Only the container of another program can be opened by its owner;
      // for every other folder nothing is promised.
      else if (measurement.isUnreadable(entry))
        entry.nested != null
            ? VolumeStrings.unreadableMeaning
            : VolumeStrings.unreadableFolder,
      if (docker != null) ...[
        ?VolumeStrings.dockerSummary(docker),
        if (docker.prunable > 0) VolumeStrings.dockerPruneMeaning(docker),
      ],
      if (docker == null || docker.clearable > 0)
        VolumeStrings.consequence(entry.id),
      if (docker != null && docker.volumeCount > 0)
        VolumeStrings.dockerVolumes(docker),
    ];
  }

  /// The button of a project of Unity: it asks about this one project. A
  /// Library that could not be read has none: nobody knows what is in it.
  Widget? _projectButton(_ProjectRow row) => row.project.isUnreadable
      ? null
      : UiButton.ghost(
          VolumeStrings.clearButton,
          semanticLabel: VolumeStrings.clearUnityLabel(row.title),
          onPressed: widget.data.mayClear
              ? () => widget.onClear?.call(UnitySubject(row.project, row.title))
              : null,
        );

  /// The single images under the opened Docker row, each with its button.
  Widget? _images(VolumeEntry entry) {
    final data = widget.data;
    final docker = data.docker;
    if (!entry.isDocker || docker == null) return null;
    if (docker.images.isEmpty && docker.smallImages == 0) return null;
    return DockerImages(
      docker: docker,
      onDelete: data.mayClear
          ? (image) => widget.onClear?.call(ImageSubject(image))
          : null,
    );
  }

  /// The large folders under the opened row of a place that is shown folder
  /// by folder, each with its way to the Finder.
  Widget? _folders(VolumeEntry entry) {
    final folders = widget.data.largeFolders[entry.id];
    if (folders == null || folders.isEmpty) return null;
    return LargeFolders(
      folders: folders,
      onReveal: (folder) => widget.onRevealFolder?.call(entry.id, folder),
    );
  }

  /// Room for the widest button of the group, so that the sizes of all its rows
  /// end at the same edge.
  double _buttonWidth(VolumeGroup group) {
    final docker = widget.data.docker?.usage;
    return switch (group) {
      VolumeGroup.clearNow => columnWidth(
        52,
        [VolumeStrings.clearButton],
        UiText.medium,
        extra: _besideLabel,
      ),
      VolumeGroup.reviewFirst => columnWidth(
        128,
        [
          VolumeStrings.openInFinder,
          if (docker != null && docker.prunable > 0)
            VolumeStrings.dockerPruneButton(docker),
        ],
        UiText.medium,
        extra: _besideLabel,
      ),
      VolumeGroup.advice => columnWidth(
        128,
        [VolumeStrings.openSystemSettings],
        UiText.medium,
        extra: _besideLabel,
      ),
    };
  }

  /// The padding of a [UiButton].
  static const double _besideLabel = 26;

  /// The button at the end of a row. Clearing is offered on the row itself,
  /// greyed out while another clearing runs or this build may not clear.
  /// Docker has none while there is nothing for it to do, and neither has a
  /// folder that could not be read or that macOS is asking about: nobody
  /// knows what is in it.
  Widget? _button(VolumeEntry entry, VolumeMeasurement measurement) {
    final data = widget.data;
    if (_note(entry, measurement) != null) return null;
    if (entry.isDocker) {
      final usage = data.docker?.usage;
      if (usage == null || usage.prunable == 0) return null;
      return UiButton.ghost(
        VolumeStrings.dockerPruneButton(usage),
        semanticLabel: VolumeStrings.dockerPruneButtonLabel(usage),
        onPressed: data.mayClear
            ? () => widget.onClear?.call(DockerPruneSubject(usage))
            : null,
      );
    }
    return switch (entry.group) {
      VolumeGroup.clearNow => UiButton.ghost(
        VolumeStrings.clearButton,
        semanticLabel: VolumeStrings.clearButtonLabel(entry.id),
        onPressed: data.mayClear
            ? () => widget.onClear?.call(
                FolderSubject(entry, measurement.sizeOf(entry)),
              )
            : null,
      ),
      VolumeGroup.reviewFirst => UiButton.ghost(
        VolumeStrings.openInFinder,
        semanticLabel: VolumeStrings.openInFinderLabel(entry.id),
        onPressed: () => widget.onReveal?.call(entry.id),
      ),
      // Its card has the button, see [_AdviceCard].
      VolumeGroup.advice => null,
    };
  }
}

/// The disk as one bar: used, clearable, free, with their numbers beneath.
class _DiskBar extends StatelessWidget {
  const _DiskBar({required this.measurement});

  final VolumeMeasurement measurement;

  @override
  Widget build(BuildContext context) {
    final clearable = measurement.clearableBytes;
    final used = measurement.diskUsed;
    final usedBeside = (used - clearable).clamp(0, used);
    final free = measurement.diskFree;
    final total = measurement.diskTotal;
    Widget piece(int bytes, Color color) => Expanded(
      flex: ((bytes / total) * 1000).round().clamp(1, 1000),
      child: ColoredBox(color: color),
    );
    Widget legend(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: UiText.small),
      ],
    );
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: VolumeStrings.diskBarLabel(
        used: used,
        clearable: clearable,
        free: free,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: SizedBox(
                height: 10,
                child: Row(
                  // Stretched, or the colours would size themselves to
                  // nothing.
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    piece(usedBeside, UiColors.ink),
                    piece(clearable, UiColors.work),
                    piece(free, UiColors.track),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 7),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                legend(UiColors.ink, VolumeStrings.diskUsed(used)),
                legend(UiColors.work, VolumeStrings.diskClearable(clearable)),
                legend(UiColors.track, VolumeStrings.diskFree(free)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One row of a group: a place of the catalog with what it takes up, or the
/// `Library` folder of one Unity project.
sealed class _Row {
  const _Row();

  /// What tells the row from every other one, for the one that is open.
  String get id;

  /// What the row is called.
  String get name;

  /// 0 when there is nothing to clear here.
  int get bytes;
}

class _PlaceRow extends _Row {
  const _PlaceRow(this.entry, this.bytes);

  final VolumeEntry entry;
  @override
  final int bytes;

  @override
  String get id => entry.id;
  @override
  String get name => VolumeStrings.name(entry.id);
}

class _ProjectRow extends _Row {
  const _ProjectRow(this.project, this.title);

  final UnityProject project;

  /// The end of the path of the project, see [unityTitles].
  final String title;

  // No id of the catalog has a slash.
  @override
  String get id => '${VolumeEntry.unityId}/${project.relative}';
  @override
  String get name => VolumeStrings.unityRow(title);
  @override
  int get bytes => project.bytes;
}

/// One row: its name, its size, and its button.
class _EntryRow extends StatelessWidget {
  const _EntryRow({
    super.key,
    required this.name,
    required this.label,
    required this.bytes,
    required this.note,
    required this.isFirst,
    required this.isOpen,
    required this.onToggle,
    required this.button,
    required this.buttonWidth,
  });

  /// What the row is called, and what a screen reader says of it.
  final String name;
  final String label;

  /// 0 when there is nothing to clear here; the row then shows no size.
  final int bytes;

  /// What stands where the size would: that macOS did not let the folder be
  /// read, or that it is asking its owner about it. Null for a row with a
  /// size, or with nothing to say.
  final String? note;
  final bool isFirst;
  final bool isOpen;
  final VoidCallback onToggle;
  final Widget? button;

  /// Of every row of the group, whatever stands in this one.
  final double buttonWidth;

  @override
  Widget build(BuildContext context) => Container(
    decoration: isFirst
        ? null
        : const BoxDecoration(
            border: Border(top: BorderSide(color: UiColors.line)),
          ),
    // The button lies on the row instead of beside it, so that the whole row
    // answers the pointer.
    child: Stack(
      children: [
        TextButton(
          onPressed: onToggle,
          // High enough that the buttons of neighbouring rows do not touch.
          style: volumeRowStyle(
            EdgeInsets.fromLTRB(12, 13, buttonWidth + 26, 13),
          ),
          child: Semantics(
            label: label,
            expanded: isOpen,
            excludeSemantics: true,
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          style: UiText.semibold,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        isOpen ? Icons.expand_less : Icons.expand_more,
                        size: 14,
                        color: UiColors.muted,
                      ),
                    ],
                  ),
                ),
                if (note case final note?) ...[
                  const SizedBox(width: 10),
                  Text(note, style: UiText.muted),
                ] else if (bytes > 0) ...[
                  const SizedBox(width: 10),
                  TabularText(
                    VolumeStrings.size(bytes),
                    style: UiText.semibold,
                  ),
                ],
              ],
            ),
          ),
        ),
        if (button case final button?)
          Positioned(
            top: 0,
            right: 8,
            bottom: 0,
            child: Center(widthFactor: 1, child: button),
          ),
      ],
    ),
  );
}

/// The opened row: where it lies and what happens once it is gone.
class _EntryDetail extends StatelessWidget {
  const _EntryDetail({
    required this.place,
    required this.texts,
    this.images,
    this.folders,
  });

  /// Where it lies, with ~ for the home folder.
  final String place;

  /// What there is to say about it, one sentence or more each.
  final List<String> texts;

  /// The images of the Docker row, while Docker answers.
  final Widget? images;

  /// The large folders of /private/tmp, once they were looked for.
  final Widget? folders;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
    color: UiColors.background,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 3,
      children: [
        Text(place, style: UiText.small),
        for (final text in texts)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Text(text, style: UiText.body),
          ),
        ?images,
        ?folders,
      ],
    ),
  );
}

/// What only macOS can remove, with the advice that goes with it: always in
/// full, because the advice is all there is to it. Its button opens System
/// Settings; nothing here deletes anything.
///
/// Without Full Disk Access macOS does not let an app look into these
/// folders. The card then has no size and says so, and the app never asks
/// for that access. It cannot see either whether the advice was followed,
/// so the card would stand there for good: its last button hides it.
class _AdviceCard extends StatelessWidget {
  const _AdviceCard({
    super.key,
    required this.entry,
    required this.bytes,
    required this.isUnreadable,
    required this.buttonWidth,
    required this.onOpenSettings,
    required this.onHide,
  });

  final VolumeEntry entry;

  /// 0 while [isUnreadable]: nobody knows the size then.
  final int bytes;

  /// macOS did not let the folders be listed.
  final bool isUnreadable;

  /// Room for the button, as the rows of the groups above have theirs.
  final double buttonWidth;
  final VoidCallback? onOpenSettings;

  /// Puts the card away until its owner brings it back.
  final VoidCallback? onHide;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: UiColors.surface,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  label: VolumeStrings.rowLabel(entry.id, bytes),
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          VolumeStrings.name(entry.id),
                          style: UiText.semibold,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      // Without a size the first sentence below says why:
                      // beside a button this wide there is no room for it in
                      // every language.
                      if (!isUnreadable) ...[
                        const SizedBox(width: 10),
                        TabularText(
                          VolumeStrings.size(bytes),
                          style: UiText.semibold,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 18),
              SizedBox(
                width: buttonWidth,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: UiButton.ghost(
                    VolumeStrings.openSystemSettings,
                    onPressed: onOpenSettings,
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          color: UiColors.background,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 3,
            children: [
              Text(VolumeStrings.place(entry), style: UiText.small),
              for (final text in [
                // The reason for the missing size first, then the advice,
                // which holds whether the models are still there or not.
                if (isUnreadable) VolumeStrings.appleIntelligenceUnmeasured,
                VolumeStrings.appleIntelligenceAdvice,
                // About the number above, so only where there is one.
                if (!isUnreadable) VolumeStrings.consequence(entry.id),
              ])
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: Text(text, style: UiText.body),
                ),
              // Last and apart from the text: for whoever has read it and
              // has turned the switch off, or does not want to.
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: UiButton.ghost(
                  VolumeStrings.appleIntelligenceHide,
                  semanticLabel: VolumeStrings.appleIntelligenceHideLabel,
                  onPressed: onHide,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// In the place of advice that its owner hid: one quiet line that says so,
/// and a button that brings the advice back. Without it nobody could undo
/// the hiding, short of deleting everything the app has recorded.
class _HiddenAdvice extends StatelessWidget {
  const _HiddenAdvice({super.key, required this.onShow});

  final VoidCallback? onShow;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Flexible(
        child: Text(VolumeStrings.appleIntelligenceHidden, style: UiText.small),
      ),
      const SizedBox(width: 12),
      UiButton.ghost(
        VolumeStrings.appleIntelligenceShow,
        semanticLabel: VolumeStrings.appleIntelligenceShowLabel,
        onPressed: onShow,
      ),
    ],
  );
}
