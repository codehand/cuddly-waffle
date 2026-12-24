import 'package:flutter/material.dart';
import 'controls.dart';
import 'focus_controller.dart';
import 'focus_strings.dart';
import 'ui_strings.dart';

/// The focus button of the header. While a session runs it counts down, so
/// that the session stays in sight from every view, and it always leads to
/// the focus place.
class FocusHeaderButton extends StatelessWidget {
  const FocusHeaderButton({
    super.key,
    required this.onPressed,
    this.isCurrent = false,
    this.controller,
  });

  final VoidCallback onPressed;

  /// Whether the focus place is open.
  final bool isCurrent;

  /// The real one when null; tests pass their own.
  final FocusUiController? controller;

  @override
  Widget build(BuildContext context) {
    final focus = controller ?? FocusUiController.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([focus, focus.clock]),
      builder: (context, _) {
        final session = focus.session;
        if (session == null) {
          return UiButton.primary(
            UiStrings.focus,
            isCurrent: isCurrent,
            onPressed: onPressed,
          );
        }
        if (session.isPaused) {
          return UiButton.primary(
            FocusStrings.headerPaused,
            onPressed: onPressed,
          );
        }
        final remaining = focus.remainingAt(focus.clock.value);
        return UiButton.primary(
          FocusStrings.headerRunning(FocusStrings.clockDuration(remaining)),
          semanticLabel: FocusStrings.headerRunningLabel(remaining),
          onPressed: onPressed,
        );
      },
    );
  }
}
