import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'controls.dart';
import 'focus_header_button.dart';
import 'places.dart';
import 'ui_strings.dart';
import 'ui_theme.dart';

/// The top of the window: the traffic lights, the zoom control, and the
/// buttons for rules and focus. Its empty parts move the window.
class ShellHeader extends StatelessWidget {
  const ShellHeader({
    super.key,
    required this.place,
    required this.onGo,
    this.isDark = false,
    this.isFullScreen = false,
  });

  /// Keep in step with TrafficLights in macos/Runner/MainFlutterWindow.swift,
  /// which centres the lights in this height.
  static const double height = 60;

  /// The lights end 76 pixels from the left on macOS 27; the design has 14
  /// pixels between them and the zoom control.
  static const double trafficLightsEnd = 90;

  final AppPlace place;
  final ValueChanged<AppPlace> onGo;

  /// Dark and without controls, for a running focus session.
  final bool isDark;

  /// There are no traffic lights in full screen.
  final bool isFullScreen;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    decoration: BoxDecoration(
      color: isDark ? UiColors.ink : UiColors.background,
      border: Border(
        bottom: BorderSide(
          color: isDark ? UiColors.sessionTrack : UiColors.line,
        ),
      ),
    ),
    // The area that moves the window lies behind the buttons. Around them, its
    // double click would hold back every click for a moment.
    child: Stack(
      children: [
        const Positioned.fill(child: DragToMoveArea(child: SizedBox.expand())),
        if (!isDark)
          Positioned.fill(
            left: isFullScreen ? 16 : trafficLightsEnd,
            right: 16,
            child: Row(
              children: [
                SegmentedControl<AppPlace>(
                  semanticLabel: UiStrings.zoomLabel,
                  options: {
                    AppPlace.day: UiStrings.day,
                    AppPlace.week: UiStrings.week,
                    AppPlace.month: UiStrings.month,
                  },
                  selected: place,
                  onSelected: onGo,
                ),
                const Spacer(),
                UiButton.ghost(
                  UiStrings.rules,
                  isCurrent: place == AppPlace.rules,
                  onPressed: () => onGo(AppPlace.rules),
                ),
                const SizedBox(width: 14),
                // Counts down while a session runs, and leads back to it.
                FocusHeaderButton(
                  isCurrent: place == AppPlace.focus,
                  onPressed: () => onGo(AppPlace.focus),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
