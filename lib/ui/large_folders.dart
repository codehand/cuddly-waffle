import 'package:flutter/material.dart';
import 'controls.dart';
import 'tabular_text.dart';
import 'ui_theme.dart';
import 'volume_model.dart';
import 'volume_rows.dart';
import 'volume_strings.dart';

/// The large folders under the opened row of /private/tmp, largest first,
/// each with a button that shows it in the Finder. None of them has a button
/// that clears: nobody can know whether a script still needs its folder.
class LargeFolders extends StatefulWidget {
  const LargeFolders({
    super.key,
    required this.folders,
    required this.onReveal,
  });

  final List<LargeFolder> folders;
  final void Function(LargeFolder folder)? onReveal;

  /// Lines before "Xem thêm".
  static const int linesBeforeMore = 5;

  @override
  State<LargeFolders> createState() => _LargeFoldersState();
}

class _LargeFoldersState extends State<LargeFolders> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final folders = widget.folders;
    final more = folders.skip(LargeFolders.linesBeforeMore).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 11),
        Semantics(
          header: true,
          child: Text(VolumeStrings.largeFolders, style: UiText.semibold),
        ),
        const SizedBox(height: 8),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: UiColors.surface,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              for (final (index, folder)
                  in (_showAll
                          ? folders
                          : folders.take(LargeFolders.linesBeforeMore))
                      .indexed)
                _FolderLine(
                  key: ValueKey(folder.name),
                  folder: folder,
                  isFirst: index == 0,
                  onReveal: switch (widget.onReveal) {
                    null => null,
                    final onReveal => () => onReveal(folder),
                  },
                ),
              if (more.isNotEmpty)
                MoreLine(
                  label: VolumeStrings.moreFolders(
                    more.length,
                    more.fold(0, (sum, folder) => sum + folder.bytes),
                  ),
                  showAll: _showAll,
                  onToggle: () => setState(() => _showAll = !_showAll),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One folder: its name, its size, and the way to it.
class _FolderLine extends StatelessWidget {
  const _FolderLine({
    super.key,
    required this.folder,
    required this.isFirst,
    required this.onReveal,
  });

  final LargeFolder folder;
  final bool isFirst;
  final VoidCallback? onReveal;

  @override
  Widget build(BuildContext context) => Container(
    decoration: isFirst
        ? null
        : const BoxDecoration(
            border: Border(top: BorderSide(color: UiColors.line)),
          ),
    padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
    child: Row(
      children: [
        Expanded(
          // Whatever a program called its folder: one line, cut where it
          // gets too long.
          child: Text(
            folder.name,
            style: UiText.medium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 16),
        TabularText(VolumeStrings.size(folder.bytes), style: UiText.semibold),
        const SizedBox(width: 18),
        UiButton.ghost(
          VolumeStrings.openInFinder,
          semanticLabel: VolumeStrings.openFolderLabel(folder),
          onPressed: onReveal,
        ),
      ],
    ),
  );
}
