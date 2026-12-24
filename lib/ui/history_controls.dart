import 'package:flutter/material.dart';
import 'controls.dart';
import 'ui_strings.dart';
import 'ui_theme.dart';

/// Back and forward through days or months, and the way back to the present.
/// Belongs right after the date it changes.
class StepButtons extends StatelessWidget {
  const StepButtons({
    super.key,
    required this.previousLabel,
    required this.nextLabel,
    required this.presentLabel,
    required this.onPrevious,
    required this.onNext,
    required this.onPresent,
  });

  static const double height = 26;

  final String previousLabel;
  final String nextLabel;

  /// Text of the button that leads back to today or to this month.
  final String presentLabel;

  /// Null when there is nothing before.
  final VoidCallback? onPrevious;

  /// Null when there is nothing after.
  final VoidCallback? onNext;

  /// Null hides the button, because this is the present.
  final VoidCallback? onPresent;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _button(
        onPrevious,
        previousLabel,
        const Icon(Icons.chevron_left, size: 18),
      ),
      const SizedBox(width: 4),
      _button(onNext, nextLabel, const Icon(Icons.chevron_right, size: 18)),
      if (onPresent != null) ...[
        const SizedBox(width: 4),
        _button(onPresent, null, Text(presentLabel, softWrap: false)),
      ],
    ],
  );

  Widget _button(VoidCallback? onPressed, String? label, Widget child) {
    final button = TextButton(
      onPressed: onPressed,
      style: ButtonStyle(
        fixedSize: WidgetStatePropertyAll(
          label == null
              ? const Size.fromHeight(height)
              : const Size.square(height),
        ),
        minimumSize: const WidgetStatePropertyAll(Size.square(height)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: label == null ? 10 : 0),
        ),
        textStyle: WidgetStatePropertyAll(UiText.medium.copyWith(fontSize: 12)),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? UiColors.other
              : UiColors.ink,
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? Colors.transparent
              : states.contains(WidgetState.hovered)
              ? UiColors.background
              : UiColors.surface,
        ),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        side: const WidgetStatePropertyAll(BorderSide(color: UiColors.line)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
        ),
        backgroundBuilder: (context, states, child) => FocusRing(
          visible: states.contains(WidgetState.focused),
          radius: 7,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
      child: child,
    );
    return label == null
        ? button
        : Tooltip(
            message: label,
            excludeFromSemantics: true,
            child: Semantics(label: label, child: button),
          );
  }
}

/// The average or stored health score at the end of a date line.
class ScoreLabel extends StatelessWidget {
  const ScoreLabel(this.score, {super.key, this.label});

  final int score;

  /// Null for the health score of one day.
  final String? label;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: '${label ?? UiStrings.healthScore} ',
      children: [
        TextSpan(
          text: '$score',
          style: UiText.weightOnly(
            FontWeight.w700,
          ).copyWith(color: UiColors.ink),
        ),
      ],
    ),
    style: UiText.eyebrow,
  );
}

/// A row or cell that opens a day: one stop for the Tab key and one button for
/// screen readers, whatever is inside.
class OpenDayArea extends StatefulWidget {
  const OpenDayArea({
    super.key,
    required this.label,
    required this.onOpen,
    required this.radius,
    required this.builder,
  });

  /// Everything the area says, for screen readers.
  final String label;

  /// Null when there is nothing to open.
  final VoidCallback? onOpen;
  final double radius;
  final Widget Function(BuildContext context, bool isHovered) builder;

  @override
  State<OpenDayArea> createState() => _OpenDayAreaState();
}

class _OpenDayAreaState extends State<OpenDayArea> {
  bool _isHovered = false;
  bool _showFocus = false;

  @override
  Widget build(BuildContext context) {
    final onOpen = widget.onOpen;
    // Merged, so that the button also says whether it has the focus.
    return MergeSemantics(
      child: FocusableActionDetector(
        enabled: onOpen != null,
        mouseCursor: onOpen == null
            ? MouseCursor.defer
            : SystemMouseCursors.click,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => onOpen?.call(),
          ),
        },
        onShowHoverHighlight: (value) => setState(() => _isHovered = value),
        onShowFocusHighlight: (value) => setState(() => _showFocus = value),
        child: Semantics(
          excludeSemantics: true,
          label: widget.label,
          button: onOpen == null ? null : true,
          onTap: onOpen,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpen,
            child: FocusRing(
              visible: _showFocus,
              radius: widget.radius,
              child: widget.builder(context, _isHovered && onOpen != null),
            ),
          ),
        ),
      ),
    );
  }
}
