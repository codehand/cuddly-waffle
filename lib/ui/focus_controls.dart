import 'package:flutter/material.dart';
import '../models/focus_streak.dart';
import 'controls.dart';
import 'focus_controller.dart';
import 'focus_strings.dart';
import 'tabular_text.dart';
import 'ui_strings.dart';
import 'ui_theme.dart';

/// A round chip that is on or off, as in the design's chip rows: the kinds
/// of a session and the apps that count as distractions.
class FocusPill extends StatelessWidget {
  const FocusPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.semanticLabel,
    this.inGroup = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Replaces [label] for screen readers when the label alone is unclear.
  final String? semanticLabel;

  /// True for pills of which exactly one is chosen, like the session kind;
  /// false for pills that each stand on their own, like an app.
  final bool inGroup;

  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size.zero),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      textStyle: WidgetStatePropertyAll(
        UiText.body.weight(FontWeight.w500),
      ),
      foregroundColor: WidgetStatePropertyAll(
        selected ? UiColors.surface : UiColors.ink,
      ),
      backgroundColor: WidgetStateProperty.resolveWith(
        (states) => selected
            ? UiColors.ink
            : states.contains(WidgetState.hovered) ||
                  states.contains(WidgetState.pressed)
            ? UiColors.track
            : UiColors.surface,
      ),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      animationDuration: const Duration(milliseconds: 80),
      side: WidgetStatePropertyAll(
        selected ? BorderSide.none : const BorderSide(color: UiColors.line),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      backgroundBuilder: (context, states, child) => FocusRing(
        visible: states.contains(WidgetState.focused),
        radius: 16,
        child: child ?? const SizedBox.shrink(),
      ),
    );
    final button = TextButton(
      onPressed: onTap,
      style: style,
      child: Text(label, semanticsLabel: semanticLabel, softWrap: false),
    );
    return inGroup
        ? Semantics(
            selected: selected,
            inMutuallyExclusiveGroup: true,
            child: button,
          )
        : Semantics(checked: selected, child: button);
  }
}

/// The row of session kinds with their lengths, one of them chosen.
class FocusKindPills extends StatelessWidget {
  const FocusKindPills({
    super.key,
    required this.selected,
    required this.freeMinutes,
    required this.onSelected,
  });

  final FocusType selected;
  final int freeMinutes;
  final ValueChanged<FocusType> onSelected;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: FocusStrings.sessionKindLabel,
    explicitChildNodes: true,
    child: Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final kind in focusKinds)
          FocusPill(
            label: kind == FocusType.general
                ? FocusStrings.freeLength
                : FocusStrings.kindWithLength(kind, focusKindLengths[kind]!),
            selected: kind == selected,
            inGroup: true,
            onTap: () => onSelected(kind),
          ),
      ],
    ),
  );
}

/// Picks the length of a free session, five minutes at a time.
class FocusLengthStepper extends StatelessWidget {
  const FocusLengthStepper({
    super.key,
    required this.minutes,
    required this.onChanged,
  });

  static const int least = 5;
  static const int most = 240;

  final int minutes;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(FocusStrings.lengthLabel, style: UiText.medium),
      const SizedBox(width: 12),
      UiButton.ghost(
        '− 5',
        semanticLabel: FocusStrings.shorter,
        onPressed: minutes > least
            ? () => onChanged((minutes - 5).clamp(least, most))
            : null,
      ),
      const SizedBox(width: 8),
      SizedBox(
        width: columnWidth(72, [UiStrings.minutesOnly(most)], UiText.semibold),
        child: Center(
          child: TabularText(
            UiStrings.minutesOnly(minutes),
            style: UiText.semibold,
          ),
        ),
      ),
      const SizedBox(width: 8),
      UiButton.ghost(
        '+ 5',
        semanticLabel: FocusStrings.longer,
        onPressed: minutes < most
            ? () => onChanged((minutes + 5).clamp(least, most))
            : null,
      ),
    ],
  );
}
