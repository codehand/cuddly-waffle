import 'package:flutter/material.dart';
import '../services/app_clock.dart';
import 'controls.dart';
import 'docker_model.dart';
import 'tabular_text.dart';
import 'ui_theme.dart';
import 'volume_rows.dart';
import 'volume_strings.dart';

/// The images under the opened Docker row that no container uses, largest
/// first, each with a button of its own. There is none for all of them.
class DockerImages extends StatefulWidget {
  const DockerImages({super.key, required this.docker, required this.onDelete});

  final DockerState docker;

  /// Null while nothing may be deleted.
  final void Function(DockerImage image)? onDelete;

  /// Lines before "Xem thêm".
  static const int linesBeforeMore = 5;

  @override
  State<DockerImages> createState() => _DockerImagesState();
}

class _DockerImagesState extends State<DockerImages> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final images = widget.docker.images;
    final more = images.skip(DockerImages.linesBeforeMore).toList();
    final small = widget.docker.smallImages;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (images.isNotEmpty) ...[
          const SizedBox(height: 11),
          Semantics(
            header: true,
            child: Text(VolumeStrings.images, style: UiText.semibold),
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
                for (final (index, image)
                    in (_showAll
                            ? images
                            : images.take(DockerImages.linesBeforeMore))
                        .indexed)
                  _ImageLine(
                    key: ValueKey(image.id),
                    image: image,
                    isFirst: index == 0,
                    onDelete: switch (widget.onDelete) {
                      null => null,
                      final onDelete => () => onDelete(image),
                    },
                  ),
                if (more.isNotEmpty)
                  MoreLine(
                    label: VolumeStrings.moreImages(
                      more.length,
                      more.fold(0, (sum, image) => sum + image.ownBytes),
                    ),
                    showAll: _showAll,
                    onToggle: () => setState(() => _showAll = !_showAll),
                  ),
              ],
            ),
          ),
        ],
        if (small > 0) ...[
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Text(VolumeStrings.smallImages(small), style: UiText.small),
          ),
        ],
      ],
    );
  }
}

/// One image: its name, what else there is to know, its own size, its button.
class _ImageLine extends StatelessWidget {
  const _ImageLine({
    super.key,
    required this.image,
    required this.isFirst,
    required this.onDelete,
  });

  final DockerImage image;
  final bool isFirst;
  final VoidCallback? onDelete;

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
          child: MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  image.title,
                  style: UiText.medium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  VolumeStrings.imageFacts(image, AppClock.now()),
                  style: UiText.small,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        TabularText(VolumeStrings.size(image.ownBytes), style: UiText.semibold),
        const SizedBox(width: 18),
        UiButton.ghost(
          VolumeStrings.deleteImage,
          semanticLabel: VolumeStrings.deleteImageLabel(image),
          onPressed: onDelete,
        ),
      ],
    ),
  );
}
