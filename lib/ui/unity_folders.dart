import 'package:flutter/material.dart';
import 'controls.dart';
import 'ui_theme.dart';
import 'volume_model.dart';
import 'volume_strings.dart';

/// Where the tab looks for Unity projects, below both groups. Before a
/// folder was chosen it is one quiet line that offers to choose one: most
/// people have no Unity project, and that is no problem to report. Afterwards
/// it lists the chosen folders, each with a button that takes it off the
/// list again, and says what could not be searched. The projects themselves
/// have their rows in the first group, among the caches.
///
/// Nothing here deletes anything: taking a folder off the list only makes
/// its projects leave the tab.
class UnityFolders extends StatelessWidget {
  const UnityFolders({
    super.key,
    required this.folders,
    required this.depth,
    this.troubles = const {},
    this.asking = const {},
    this.refusal,
    this.noneFound = false,
    this.onAdd,
    this.onRemove,
  });

  /// The chosen folders, relative to the home folder.
  final List<String> folders;

  /// How many folders below a chosen one a project may lie.
  final int depth;

  /// The chosen folders that could not be searched, and why.
  final Map<String, FolderTrouble> troubles;

  /// The chosen folders that macOS is asking its owner about right now.
  /// Nothing is known about them until the answer is there.
  final Set<String> asking;

  /// Why the folder that was chosen last was not taken.
  final FolderRefusal? refusal;

  /// At least one of the folders could be searched, and no project has a
  /// row.
  final bool noneFound;

  /// Opens the folder chooser of macOS.
  final VoidCallback? onAdd;
  final void Function(String folder)? onRemove;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Flexible(
            child: Text(
              folders.isEmpty
                  ? VolumeStrings.unityOffer
                  : VolumeStrings.unityFolders(depth),
              style: UiText.small,
            ),
          ),
          const SizedBox(width: 12),
          UiButton.ghost(
            folders.isEmpty
                ? VolumeStrings.chooseFolder
                : VolumeStrings.addFolder,
            onPressed: onAdd,
          ),
        ],
      ),
      for (final folder in folders)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: _ChosenFolder(
            key: ValueKey(folder),
            folder: folder,
            // The question comes first: what was known before it is old.
            note: asking.contains(folder)
                ? VolumeStrings.asking
                : switch (troubles[folder]) {
                    null => null,
                    final trouble => VolumeStrings.folderTrouble(trouble),
                  },
            onRemove: switch (onRemove) {
              null => null,
              final onRemove => () => onRemove(folder),
            },
          ),
        ),
      for (final text in [
        if (noneFound) VolumeStrings.unityNoneFound,
        if (refusal case final refusal?) VolumeStrings.folderRefused(refusal),
      ])
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Text(text, style: UiText.body),
          ),
        ),
    ],
  );
}

/// One chosen folder: where it is, what is wrong with it if anything, and
/// the button that takes it off the list.
class _ChosenFolder extends StatelessWidget {
  const _ChosenFolder({
    super.key,
    required this.folder,
    required this.note,
    required this.onRemove,
  });

  final String folder;

  /// Why it is not searched, or that macOS is asking about it.
  final String? note;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Flexible(
        // Whatever somebody called the folder: one line, cut where it gets
        // too long.
        child: Text(
          VolumeStrings.inHome(folder),
          style: UiText.medium,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      if (note case final note?) ...[
        const SizedBox(width: 10),
        Text(note, style: UiText.muted),
      ],
      const SizedBox(width: 12),
      UiButton.ghost(
        VolumeStrings.removeFolder,
        semanticLabel: VolumeStrings.removeFolderLabel(folder),
        onPressed: onRemove,
      ),
    ],
  );
}
