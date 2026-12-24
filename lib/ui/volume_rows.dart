import 'package:flutter/material.dart';
import 'controls.dart';
import 'ui_theme.dart';
import 'volume_strings.dart';

/// The style of a whole row that can be pressed, from line to line and from
/// edge to edge.
ButtonStyle volumeRowStyle(EdgeInsets padding) => ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(Size.zero),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  padding: WidgetStatePropertyAll(padding),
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
    gap: -2,
    child: child ?? const SizedBox.shrink(),
  ),
);

/// The line that shows the rest of a long list.
class MoreLine extends StatelessWidget {
  const MoreLine({
    super.key,
    required this.label,
    required this.showAll,
    required this.onToggle,
  });

  /// What is hidden, and how much of it.
  final String label;
  final bool showAll;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: UiColors.line)),
    ),
    child: TextButton(
      onPressed: onToggle,
      style: volumeRowStyle(
        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          showAll ? VolumeStrings.showLess : label,
          style: UiText.medium,
        ),
      ),
    ),
  );
}
