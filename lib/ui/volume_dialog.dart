import 'package:flutter/material.dart';
import '../services/volume_service.dart';
import 'controls.dart';
import 'docker_model.dart';
import 'ui_app.dart';
import 'ui_strings.dart';
import 'ui_theme.dart';
import 'volume_model.dart';
import 'volume_strings.dart';

/// What the dialog asks about, and then clears: its words for every step.
sealed class ClearSubject {
  const ClearSubject();

  String title({required bool isAsking});

  /// Named one below the other above the [question].
  List<String> get names => const [];
  String get question;

  ClearRun start(VolumeService service);

  /// Whether the clearing can be stopped half way.
  bool get canStop => false;

  String get checking => VolumeStrings.checking;
  String inUse(ClearRun run);
  String refused(ClearRun run);
  String running(ClearRun run);
  String done(ClearRun run);

  /// What stayed because something uses it, said under the result.
  String kept(ClearRun run) =>
      VolumeStrings.skippedInUse(run.skippedInUse, run.usedBy);

  /// How far it is, from 0 to 1; null while nobody knows.
  double? progress(ClearRun run) => null;
}

/// Files on the disk, deleted one after the other: the clearing shows how
/// far it is and can be stopped half way.
abstract class FilesSubject extends ClearSubject {
  const FilesSubject();

  @override
  bool get canStop => true;
  @override
  String running(ClearRun run) =>
      VolumeStrings.clearing(run.deletedFiles, run.deletedBytes);
  @override
  double? progress(ClearRun run) => run.expectedBytes > 0
      ? (run.deletedBytes / run.expectedBytes).clamp(0, 1)
      : null;
  @override
  String done(ClearRun run) => switch (run.freedBytes) {
    null => VolumeStrings.clearedWithoutDf(run.deletedFiles, run.deletedBytes),
    final freed => VolumeStrings.freed(freed),
  };
}

/// The folders of one entry of the catalog.
class FolderSubject extends FilesSubject {
  const FolderSubject(this.entry, this.bytes);

  final VolumeEntry entry;
  final int bytes;

  @override
  String title({required bool isAsking}) =>
      VolumeStrings.dialogTitle(entry.id, isAsking: isAsking);
  @override
  String get question => VolumeStrings.confirmBody(entry, bytes);
  @override
  ClearRun start(VolumeService service) => service.startClear(entry.id);
  @override
  String inUse(ClearRun run) => run.canStopGradle
      ? VolumeStrings.gradleIdle
      : entry.nested != null
      ? VolumeStrings.copiesBusy
      : entry.versions != null
      ? VolumeStrings.versionsBusy
      : VolumeStrings.inUse(run.usedBy);
  @override
  String kept(ClearRun run) => entry.nested != null
      ? VolumeStrings.copiesKept(run.skippedInUse)
      : entry.versions != null
      ? VolumeStrings.versionsKept(run.skippedInUse)
      : super.kept(run);
  @override
  String refused(ClearRun run) => switch (run.trouble) {
    ClearTrouble.checkFailed => VolumeStrings.checkFailed,
    ClearTrouble.unreadable => VolumeStrings.unreadableNow,
    ClearTrouble.holdsData => VolumeStrings.holdsData(entry.id),
    ClearTrouble.currentUnknown => VolumeStrings.currentUnknown,
    ClearTrouble.gradleBuilding => VolumeStrings.gradleBuilding,
    ClearTrouble.gradleStays => VolumeStrings.gradleStays(run.usedBy),
    _ => VolumeStrings.unsafePath,
  };
}

/// The `Library` folder of one Unity project. The dialog names the project
/// and the folder it lies in, above the question.
class UnitySubject extends FilesSubject {
  const UnitySubject(this.project, this.name);

  final UnityProject project;

  /// What the row of the project is called: the end of its path.
  final String name;

  @override
  String title({required bool isAsking}) =>
      VolumeStrings.dialogTitle(VolumeEntry.unityId, isAsking: isAsking);
  @override
  List<String> get names => [name, VolumeStrings.inHome(project.relative)];
  @override
  String get question => VolumeStrings.unityConfirmBody(project);
  @override
  ClearRun start(VolumeService service) => service.startUnityClear(project);
  @override
  String inUse(ClearRun run) => VolumeStrings.inUse(run.usedBy);
  @override
  String refused(ClearRun run) => switch (run.trouble) {
    ClearTrouble.checkFailed => VolumeStrings.checkFailed,
    ClearTrouble.unreadable => VolumeStrings.unreadableNow,
    ClearTrouble.unityLocked => VolumeStrings.unityLocked(
      entryOf(VolumeEntry.unityId)!.projects!.quietFor,
    ),
    _ => VolumeStrings.unsafePath,
  };
}

/// What the button of the Docker row takes: images without a name and unused
/// build cache.
class DockerPruneSubject extends ClearSubject {
  const DockerPruneSubject(this.usage);

  final DockerUsage usage;

  @override
  String title({required bool isAsking}) =>
      VolumeStrings.dockerPruneTitle(isAsking: isAsking);
  @override
  String get question => VolumeStrings.dockerConfirmBody(usage);
  @override
  ClearRun start(VolumeService service) => service.startDockerPrune();
  @override
  String inUse(ClearRun run) => VolumeStrings.dockerFailed;
  @override
  String refused(ClearRun run) => VolumeStrings.dockerFailed;
  @override
  String running(ClearRun run) => VolumeStrings.dockerClearing;
  @override
  String done(ClearRun run) => VolumeStrings.dockerFreed(run.freedBytes ?? 0);
}

/// One image of Docker, with all its names.
class ImageSubject extends ClearSubject {
  const ImageSubject(this.image);

  final DockerImage image;

  @override
  String title({required bool isAsking}) =>
      VolumeStrings.imageDialogTitle(isAsking: isAsking);
  @override
  List<String> get names => image.names;
  @override
  String get question => VolumeStrings.imageConfirmBody(image);
  @override
  ClearRun start(VolumeService service) => service.startImageDelete(image);
  @override
  String get checking => VolumeStrings.imageChecking;
  @override
  String inUse(ClearRun run) =>
      _afterNames(run, VolumeStrings.imageInUse(run.usedBy));
  @override
  String refused(ClearRun run) => _afterNames(run, switch (run.trouble) {
    ClearTrouble.dockerSilent => VolumeStrings.imageSilent,
    ClearTrouble.imageRefused => VolumeStrings.imageRefused,
    ClearTrouble.imageChanged => VolumeStrings.imageChanged,
    _ => VolumeStrings.imageFailed,
  });
  @override
  String running(ClearRun run) => VolumeStrings.imageDeleting;
  @override
  String done(ClearRun run) => VolumeStrings.imageDeleted(run.freedBytes);

  /// A refusal between two names leaves an image that lost some of them.
  String _afterNames(ClearRun run, String words) => run.removedNames.isEmpty
      ? words
      : UiStrings.sentences([
          words,
          VolumeStrings.imageNamesGone(run.removedNames),
        ]);
}

/// Asks, clears and reports, in one dialog: the confirmation says what goes,
/// how big it is and what that costs; the deletion shows its progress; the
/// result says what really became free.
Future<void> showClearDialog(
  BuildContext context, {
  required VolumeService service,
  required ClearSubject subject,
}) => showUiDialog<void>(
  context,
  barrierDismissible: false,
  builder: (context) => _ClearDialog(service: service, subject: subject),
);

class _ClearDialog extends StatefulWidget {
  const _ClearDialog({required this.service, required this.subject});

  final VolumeService service;
  final ClearSubject subject;

  @override
  State<_ClearDialog> createState() => _ClearDialogState();
}

class _ClearDialogState extends State<_ClearDialog> {
  ClearRun? _run;

  @override
  Widget build(BuildContext context) {
    final run = _run;
    void close() => Navigator.pop(context);
    if (run == null) {
      return ClearDialogContent(
        subject: widget.subject,
        run: null,
        onCancel: close,
        onConfirm: () =>
            setState(() => _run = widget.subject.start(widget.service)),
      );
    }
    return ListenableBuilder(
      listenable: run,
      // While something runs the dialog stays: closing it would hide the one
      // place that can stop the run.
      builder: (context, _) => PopScope(
        canPop: run.isFinished,
        child: ClearDialogContent(
          subject: widget.subject,
          run: run,
          onCancel: run.requestStop,
          onClose: close,
          // The clearing was confirmed already, so it goes on by itself.
          onStopGradle: () => setState(
            () => _run = widget.service.startClear(
              VolumeEntry.gradleId,
              stopGradle: true,
            ),
          ),
        ),
      ),
    );
  }
}

/// The dialog itself, phase by phase; built directly by the golden tests.
class ClearDialogContent extends StatelessWidget {
  const ClearDialogContent({
    super.key,
    required this.subject,
    required this.run,
    this.onCancel,
    this.onConfirm,
    this.onClose,
    this.onStopGradle,
  });

  final ClearSubject subject;

  /// Null while the dialog still asks.
  final ClearRun? run;

  /// Calls it off: the question, or a clearing that has begun.
  final VoidCallback? onCancel;
  final VoidCallback? onConfirm;
  final VoidCallback? onClose;

  /// Stops Gradle's idle helpers and clears its cache, where the run offers
  /// that.
  final VoidCallback? onStopGradle;

  @override
  Widget build(BuildContext context) => Dialog(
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
            Semantics(
              header: true,
              child: Text(
                subject.title(isAsking: run == null),
                style: UiText.title,
              ),
            ),
            const SizedBox(height: 8),
            ...switch (run) {
              null => _question(),
              final run => _step(run),
            },
          ],
        ),
      ),
    ),
  );

  List<Widget> _question() => [
    if (subject.names.isNotEmpty) ...[
      // However many names there are, the buttons stay in reach.
      Flexible(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              for (final name in subject.names)
                Text(name, style: UiText.semibold),
            ],
          ),
        ),
      ),
      const SizedBox(height: 10),
    ],
    Text(subject.question, style: UiText.body),
    _buttons([
      // The safe button holds the focus: Enter never deletes anything by
      // accident.
      UiButton.primary(
        VolumeStrings.cancel,
        autofocus: true,
        onPressed: onCancel,
      ),
      UiButton.ghost(VolumeStrings.confirmClear, onPressed: onConfirm),
    ]),
  ];

  List<Widget> _step(ClearRun run) => switch (run.phase) {
    ClearPhase.checking => [
      // A question of macOS that nobody answers looks like a check that
      // never ends, so the dialog says what it waits for.
      _waiting(run.isAsking ? VolumeStrings.askingNow : subject.checking),
      _buttons([UiButton.ghost(VolumeStrings.cancel, onPressed: onCancel)]),
    ],
    // Nothing to call off: they were asked to stop, and it takes seconds.
    ClearPhase.stoppingGradle => [_waiting(VolumeStrings.gradleStopping)],
    ClearPhase.inUse => [
      Text(subject.inUse(run), style: UiText.body),
      if (run.canStopGradle)
        _buttons([
          UiButton.primary(
            VolumeStrings.later,
            autofocus: true,
            onPressed: onClose,
          ),
          UiButton.ghost(VolumeStrings.stopGradle, onPressed: onStopGradle),
        ])
      else
        _closeButton(),
    ],
    ClearPhase.refused => [
      Text(subject.refused(run), style: UiText.body),
      _closeButton(),
    ],
    ClearPhase.running => [
      Text(subject.running(run), style: UiText.body),
      const SizedBox(height: 10),
      ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          value: subject.progress(run),
          minHeight: 6,
          backgroundColor: UiColors.track,
          color: UiColors.work,
        ),
      ),
      if (subject.canStop)
        _buttons([UiButton.ghost(VolumeStrings.stop, onPressed: onCancel)]),
    ],
    ClearPhase.done || ClearPhase.stopped => [
      Text(
        run.phase == ClearPhase.done
            ? subject.done(run)
            : UiStrings.sentences([
                if (run.deletedFiles == 0)
                  VolumeStrings.stoppedBeforeAny
                else ...[
                  VolumeStrings.stoppedAfter(
                    run.deletedFiles,
                    run.deletedBytes,
                  ),
                  if (run.freedBytes case final freed?)
                    VolumeStrings.freed(freed),
                ],
              ]),
        style: UiText.body,
      ),
      if (run.skippedInUse > 0) ...[
        const SizedBox(height: 6),
        Text(subject.kept(run), style: UiText.muted),
      ],
      if (run.leftBehind > 0) ...[
        const SizedBox(height: 6),
        Text(
          VolumeStrings.leftBehind(run.leftBehind, run.leftReasons),
          style: UiText.muted,
        ),
      ],
      _closeButton(),
    ],
  };

  Widget _waiting(String words) => Row(
    children: [
      const SizedBox(
        width: 14,
        height: 14,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
      const SizedBox(width: 10),
      Flexible(child: Text(words, style: UiText.body)),
    ],
  );

  Widget _closeButton() => _buttons([
    UiButton.primary(VolumeStrings.close, autofocus: true, onPressed: onClose),
  ]);

  /// The buttons at the end of the dialog, apart from what stands above.
  Widget _buttons(List<Widget> buttons) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.end,
      spacing: 10,
      children: buttons,
    ),
  );
}
