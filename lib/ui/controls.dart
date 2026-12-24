import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'day_model.dart';
import 'ui_strings.dart';
import 'ui_theme.dart';

/// Draws the keyboard focus ring: two pixels wide, and two pixels away
/// unless [gap] says otherwise. A gap of -2 draws it inside the edge, for
/// what fills its surroundings from edge to edge.
class FocusRing extends StatelessWidget {
  const FocusRing({
    super.key,
    required this.visible,
    required this.child,
    this.radius = 8,
    this.gap = 2,
    this.color = UiColors.ink,
  });

  final bool visible;
  final double radius;
  final double gap;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: visible ? _RingPainter(radius, gap, color) : null,
    child: child,
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.radius, this.gap, this.color);

  final double radius;
  final double gap;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      (Offset.zero & size).inflate(gap + 1),
      Radius.circular(math.max(0, radius + gap + 1)),
    ),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color,
  );

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.gap != gap ||
      oldDelegate.color != color;
}

ButtonStyle _buttonStyle({
  required Color background,
  required Color hover,
  required Color foreground,
  required EdgeInsets padding,
  required FontWeight weight,
  required double radius,
  Color ring = UiColors.ink,
  BorderSide side = BorderSide.none,
}) => ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(Size.zero),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  padding: WidgetStatePropertyAll(padding),
  textStyle: WidgetStatePropertyAll(UiText.body.weight(weight)),
  foregroundColor: WidgetStateProperty.resolveWith(
    (states) =>
        states.contains(WidgetState.disabled) ? UiColors.other : foreground,
  ),
  backgroundColor: WidgetStateProperty.resolveWith(
    (states) =>
        states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.pressed)
        ? hover
        : background,
  ),
  overlayColor: const WidgetStatePropertyAll(Colors.transparent),
  animationDuration: const Duration(milliseconds: 80),
  side: WidgetStatePropertyAll(side),
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
  ),
  backgroundBuilder: (context, states, child) => FocusRing(
    visible: states.contains(WidgetState.focused),
    radius: radius,
    color: ring,
    child: child ?? const SizedBox.shrink(),
  ),
);

/// The two buttons of the design: [UiButton.primary] once per screen, and
/// [UiButton.ghost] for everything else. Set [onDark] on the session screen.
///
/// A button that leads to a place shows with [isCurrent] that the place is
/// open: outlined in ink, like today in the calendar.
class UiButton extends StatelessWidget {
  const UiButton.primary(
    this.label, {
    super.key,
    required this.onPressed,
    this.onDark = false,
    this.isCurrent = false,
    this.autofocus = false,
    this.semanticLabel,
  }) : _primary = true;

  const UiButton.ghost(
    this.label, {
    super.key,
    required this.onPressed,
    this.onDark = false,
    this.isCurrent = false,
    this.autofocus = false,
    this.semanticLabel,
  }) : _primary = false;

  final String label;
  final VoidCallback? onPressed;
  final bool onDark;
  final bool isCurrent;

  /// For the safe button of a dialog, which holds the keyboard focus.
  final bool autofocus;

  /// Replaces [label] for screen readers when the label alone is unclear.
  final String? semanticLabel;

  final bool _primary;

  @override
  Widget build(BuildContext context) {
    final ring = onDark ? UiColors.surface : UiColors.ink;
    final style = isCurrent
        ? _buttonStyle(
            background: UiColors.surface,
            hover: UiColors.surface,
            foreground: UiColors.ink,
            // As wide as before, so that nothing moves in the header.
            padding: EdgeInsets.symmetric(
              horizontal: _primary ? 14 : 13,
              vertical: 8,
            ),
            weight: _primary ? FontWeight.w600 : FontWeight.w500,
            radius: 8,
            side: const BorderSide(color: UiColors.ink, width: 2),
          )
        : _primary
        ? _buttonStyle(
            background: onDark ? UiColors.surface : UiColors.ink,
            hover: onDark ? UiColors.line : UiColors.sessionTrack,
            foreground: onDark ? UiColors.ink : UiColors.surface,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            weight: FontWeight.w600,
            radius: 8,
            ring: ring,
          )
        : _buttonStyle(
            background: onDark ? UiColors.ink : UiColors.surface,
            hover: onDark ? UiColors.sessionTrack : UiColors.background,
            foreground: onDark ? UiColors.surface : UiColors.ink,
            // One pixel less than the design, which counts the border extra.
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
            weight: FontWeight.w500,
            radius: 8,
            ring: ring,
            side: BorderSide(
              color: onDark ? UiColors.sessionLine : UiColors.line,
            ),
          );
    final button = TextButton(
      onPressed: onPressed,
      style: style,
      autofocus: autofocus,
      child: Text(label, semanticsLabel: semanticLabel, softWrap: false),
    );
    // Merged, so that screen readers say it together with the label.
    return isCurrent
        ? MergeSemantics(child: Semantics(selected: true, child: button))
        : button;
  }
}

/// A row of options of which at most one is chosen, as in the zoom control.
class SegmentedControl<T> extends StatelessWidget {
  const SegmentedControl({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.semanticLabel,
  });

  final Map<T, String> options;

  /// Null when none of the options applies.
  final T? selected;
  final ValueChanged<T> onSelected;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: semanticLabel,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: UiColors.control,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in options.entries)
              _segment(entry.key, entry.value, entry.key == selected),
          ],
        ),
      ),
    ),
  );

  Widget _segment(T value, String label, bool isSelected) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(6),
      boxShadow: isSelected
          ? const [
              BoxShadow(
                color: Color(0x29121722),
                offset: Offset(0, 1),
                blurRadius: 2,
              ),
            ]
          : null,
    ),
    child: MergeSemantics(
      child: Semantics(
        selected: isSelected,
        inMutuallyExclusiveGroup: true,
        child: TextButton(
          onPressed: () => onSelected(value),
          style: _buttonStyle(
            background: isSelected ? UiColors.surface : Colors.transparent,
            hover: isSelected ? UiColors.surface : UiColors.line,
            foreground: isSelected ? UiColors.ink : UiColors.muted,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
            weight: FontWeight.w500,
            radius: 6,
          ),
          child: Text(
            label,
            softWrap: false,
            // The languages stand beside each other, each in its own letters.
            style: const TextStyle(fontFamilyFallback: UiText.everyScript),
          ),
        ),
      ),
    ),
  );
}

/// The small coloured square that stands for a group.
class GroupDot extends StatelessWidget {
  const GroupDot(this.group, {super.key});

  final AppGroup group;

  @override
  Widget build(BuildContext context) => Container(
    width: 9,
    height: 9,
    decoration: BoxDecoration(
      color: UiColors.ofGroup(group),
      borderRadius: BorderRadius.circular(2),
    ),
  );
}

/// Explains the three colours. Belongs under every strip or set of strips.
class GroupLegend extends StatelessWidget {
  const GroupLegend({super.key});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 16,
    children: [
      for (final group in AppGroup.values)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GroupDot(group),
            const SizedBox(width: 6),
            Text(UiStrings.group(group), style: UiText.small),
          ],
        ),
    ],
  );
}

/// Button that changes the group of one app, with a menu of the three groups.
class ChangeGroupButton extends StatelessWidget {
  const ChangeGroupButton({
    super.key,
    required this.appName,
    required this.group,
    required this.onChanged,
  });

  final String appName;
  final AppGroup group;
  final ValueChanged<AppGroup> onChanged;

  static const double _menuWidth = 160;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    // The menu ends where the button ends: the button is usually at the right
    // edge of a panel or a table.
    style: const MenuStyle(
      alignment: AlignmentDirectional.bottomEnd,
      minimumSize: WidgetStatePropertyAll(Size(_menuWidth, 0)),
      maximumSize: WidgetStatePropertyAll(Size(_menuWidth, double.infinity)),
    ),
    alignmentOffset: const Offset(-_menuWidth, 4),
    menuChildren: [
      for (final option in AppGroup.values)
        MenuItemButton(
          onPressed: () => onChanged(option),
          leadingIcon: GroupDot(option),
          trailingIcon: option == group
              ? const Icon(Icons.check, size: 16, color: UiColors.ink)
              : const SizedBox(width: 16),
          child: Text(UiStrings.group(option)),
        ),
    ],
    builder: (context, menu, _) => UiButton.ghost(
      UiStrings.changeGroup,
      semanticLabel: UiStrings.changeGroupOf(appName, group),
      onPressed: () => menu.isOpen ? menu.close() : menu.open(),
    ),
  );
}
