import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'day_model.dart';
import 'tabular_text.dart';
import 'ui_strings.dart';
import 'ui_theme.dart';

/// How big a strip is, and with it how much it shows.
enum StripSize {
  /// Day view: adds session names, the word for time away and the clock.
  large(height: 96, radius: 6, blockRadius: 3, gap: 2, nowOverhang: 8),

  /// One row of the Week view.
  small(height: 26, radius: 4, blockRadius: 3, gap: 2, nowOverhang: 4),

  /// One cell of the Month view.
  tiny(height: 10, radius: 2, blockRadius: 1, gap: 1, nowOverhang: 2);

  const StripSize({
    required this.height,
    required this.radius,
    required this.blockRadius,
    required this.gap,
    required this.nowOverhang,
  });

  final double height;
  final double radius;
  final double blockRadius;
  final double gap;
  final double nowOverhang;
}

/// Colours of a strip apart from the three group colours.
class StripPalette {
  const StripPalette({
    required this.background,
    required this.track,
    required this.line,
    required this.lineText,
    required this.text,
  });

  static const StripPalette light = StripPalette(
    background: UiColors.background,
    track: UiColors.track,
    line: UiColors.ink,
    lineText: UiColors.surface,
    text: UiColors.muted,
  );

  /// For the dark screen of a running session.
  static const StripPalette dark = StripPalette(
    background: UiColors.ink,
    track: UiColors.sessionTrack,
    line: UiColors.surface,
    lineText: UiColors.ink,
    text: UiColors.sessionMuted,
  );

  /// What the strip lies on.
  final Color background;
  final Color track;

  /// Current time, sessions, selection and focus ring.
  final Color line;
  final Color lineText;
  final Color text;
}

/// A stretch of time as one coloured strip.
///
/// With [onSelected] the strip is one stop for the Tab key: the left and
/// right arrows, Home and End move the selection, Escape clears it, and a
/// click selects the nearest block or clears the selected one. Without it the
/// strip only shows tooltips, and clicks reach whatever is behind it.
class DayStrip extends StatefulWidget {
  const DayStrip({
    super.key,
    required this.range,
    required this.blocks,
    this.size = StripSize.large,
    this.height,
    this.focusSessions = const [],
    this.plannedSessions = const [],
    this.now,
    this.selected,
    this.onSelected,
    this.showAxis,
    this.palette = StripPalette.light,
    this.semanticLabel,
  });

  /// From the left to the right edge, usually `summary.hours.on(day)`.
  final TimeSpan range;
  final List<DayBlock> blocks;
  final StripSize size;

  /// Overrides the height of [size]; the menu bar panel uses 40.
  final double? height;

  /// Drawn above the blocks. Only the large size has room for them; the other
  /// sizes ignore them.
  final List<StripSession> focusSessions;

  /// Drawn as dashed outlines, in the large and the small size.
  final List<StripSession> plannedSessions;

  /// Draws the line for the current time when it falls inside [range].
  final DateTime? now;

  final DayBlock? selected;

  /// Called with null when the selection is cleared.
  final ValueChanged<DayBlock?>? onSelected;

  /// Whether the hours are shown underneath. By default only the large size
  /// does; rows of strips share one [StripAxis] instead.
  final bool? showAxis;

  final StripPalette palette;

  /// What screen readers call the strip, for example "Thứ Năm 17, làm việc
  /// 6 giờ 30 phút".
  final String? semanticLabel;

  /// Room a large strip adds at its top when it has focus sessions.
  static const double sessionLane = 24;

  @override
  State<DayStrip> createState() => _DayStripState();
}

class _DayStripState extends State<DayStrip> {
  final OverlayPortalController _tooltip = OverlayPortalController();
  _Target? _hovered;
  bool _showFocus = false;

  bool get _isLarge => widget.size == StripSize.large;
  double get _height => widget.height ?? widget.size.height;
  double get _top =>
      _isLarge && widget.focusSessions.isNotEmpty ? DayStrip.sessionLane : 0;

  StripScale _scale(double width) => StripScale(widget.range, width);

  void _hover(Offset position, double width) {
    final target = _targetAt(position, width);
    if (target == _hovered) return;
    setState(() => _hovered = target);
    target == null ? _tooltip.hide() : _tooltip.show();
  }

  void _endHover() {
    if (_hovered == null) return;
    setState(() => _hovered = null);
    _tooltip.hide();
  }

  _Target? _targetAt(Offset position, double width) {
    final scale = _scale(width);
    if (position.dy < _top) {
      for (final session in widget.focusSessions) {
        final rect = _sessionRect(scale, session);
        if (rect.inflate(3).contains(position)) {
          return _Target(rect, session: session);
        }
      }
      return null;
    }
    if (position.dy > _top + _height) return null;
    final block = _blockAt(position.dx, scale);
    if (block != null) {
      return _Target(_blockRect(scale, block), block: block);
    }
    for (final session in widget.plannedSessions) {
      final rect = _rect(scale, session);
      if (rect.contains(position)) {
        return _Target(rect, planned: session);
      }
    }
    return null;
  }

  /// The block at [x], or the nearest one a few pixels away, since a block of
  /// five minutes can be as narrow as two pixels.
  DayBlock? _blockAt(double x, StripScale scale) {
    DayBlock? nearest;
    var distance = 4.0;
    for (final block in widget.blocks) {
      final left = scale.x(block.start);
      final right = scale.x(block.end);
      if (x >= left && x < right) return block;
      final away = x < left ? left - x : x - right;
      if (away < distance) {
        distance = away;
        nearest = block;
      }
    }
    return nearest;
  }

  Rect _rect(StripScale scale, TimeSpan span) => Rect.fromLTRB(
    scale.x(span.start),
    _top,
    scale.x(span.end),
    _top + _height,
  );

  Rect _blockRect(StripScale scale, DayBlock block) {
    final rect = _rect(scale, block);
    // The gap on the right separates neighbours. Narrow blocks give up less,
    // so that five minutes never disappear.
    final gap = rect.width >= 3 * widget.size.gap
        ? widget.size.gap
        : rect.width / 4;
    final width = math.max(rect.width - gap, 1.0);
    return Rect.fromLTWH(rect.left, rect.top, width, rect.height);
  }

  Rect _sessionRect(StripScale scale, StripSession session) {
    final left = scale.x(session.start);
    return Rect.fromLTRB(
      left,
      _top - DayStrip.sessionLane + 1,
      math.max(scale.x(session.end), left + 2),
      _top - 4,
    );
  }

  void _select(DayBlock? block) {
    if (block != widget.selected) widget.onSelected?.call(block);
  }

  void _move(int step) {
    final blocks = widget.blocks;
    if (blocks.isEmpty) return;
    final current = widget.selected == null
        ? -1
        : blocks.indexOf(widget.selected!);
    final next = current == -1
        ? (step > 0 ? 0 : blocks.length - 1)
        : (current + step).clamp(0, blocks.length - 1);
    _select(blocks[next]);
  }

  @override
  Widget build(BuildContext context) {
    final showAxis = widget.showAxis ?? _isLarge;
    final interactive = widget.onSelected != null;
    final selected = widget.selected;

    Widget strip = LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final scale = _scale(width);
        Widget paint = CustomPaint(
          size: Size(width, _top + _height),
          painter: _StripPainter(this, scale, widget, _showFocus),
        );
        if (interactive) {
          paint = GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapUp: (details) {
              final block = _targetAt(details.localPosition, width)?.block;
              if (block != null) _select(block == selected ? null : block);
            },
            child: paint,
          );
        }
        return OverlayPortal(
          controller: _tooltip,
          overlayChildBuilder: (overlay) => _buildTooltip(overlay, context),
          child: MouseRegion(
            cursor: interactive && _hovered?.block != null
                ? SystemMouseCursors.click
                : MouseCursor.defer,
            onHover: (event) => _hover(event.localPosition, width),
            onExit: (_) => _endHover(),
            child: paint,
          ),
        );
      },
    );

    strip = Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.semanticLabel ?? UiStrings.stripLabel(widget.blocks.length),
      value: selected == null ? null : UiStrings.block(selected),
      child: RepaintBoundary(child: strip),
    );

    if (interactive) {
      strip = FocusableActionDetector(
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.arrowRight): _MoveIntent(1),
          SingleActivator(LogicalKeyboardKey.arrowLeft): _MoveIntent(-1),
          SingleActivator(LogicalKeyboardKey.end): _MoveIntent(1 << 20),
          SingleActivator(LogicalKeyboardKey.home): _MoveIntent(-(1 << 20)),
          SingleActivator(LogicalKeyboardKey.escape): _ClearIntent(),
        },
        actions: {
          _MoveIntent: CallbackAction<_MoveIntent>(
            onInvoke: (intent) => _move(intent.step),
          ),
          _ClearIntent: _ClearAction(this),
        },
        onShowFocusHighlight: (value) => setState(() => _showFocus = value),
        child: strip,
      );
    }

    if (!showAxis) return strip;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        strip,
        const SizedBox(height: 7),
        StripAxis(
          range: widget.range,
          now: widget.now,
          palette: widget.palette,
        ),
      ],
    );
  }

  Widget _buildTooltip(BuildContext overlay, BuildContext strip) {
    final target = _hovered;
    final box = strip.findRenderObject() as RenderBox?;
    if (target == null || box == null || !box.attached) {
      return const SizedBox.shrink();
    }
    final anchor = MatrixUtils.transformRect(
      box.getTransformTo(Overlay.of(overlay).context.findRenderObject()),
      target.rect,
    );
    final theme = Theme.of(strip).tooltipTheme;
    return Positioned.fill(
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: CustomSingleChildLayout(
            delegate: StripTooltipLayout(anchor),
            child: DecoratedBox(
              decoration: theme.decoration ?? const BoxDecoration(),
              child: Padding(
                padding: theme.padding ?? EdgeInsets.zero,
                child: Text(
                  target.label,
                  softWrap: false,
                  style: theme.textStyle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Something under the pointer that has a tooltip.
class _Target {
  const _Target(this.rect, {this.block, this.session, this.planned});

  final Rect rect;
  final DayBlock? block;
  final StripSession? session;
  final StripSession? planned;

  /// Asked for whenever the tooltip is drawn, so that it follows a change of
  /// the language.
  String get label => switch (this) {
    _Target(:final block?) => UiStrings.block(block),
    _Target(:final session?) => UiStrings.session(session),
    _Target(:final planned?) => UiStrings.plannedSession(planned),
    _ => '',
  };

  @override
  bool operator ==(Object other) =>
      other is _Target &&
      other.rect == rect &&
      other.block == block &&
      other.session == session &&
      other.planned == planned;

  @override
  int get hashCode => Object.hash(rect, block, session, planned);
}

/// Above the target and centred on it, but always inside the window. Where
/// the tooltip of any strip goes.
class StripTooltipLayout extends SingleChildLayoutDelegate {
  const StripTooltipLayout(this.anchor);

  final Rect anchor;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final above = anchor.top - childSize.height - 8;
    final x = anchor.center.dx - childSize.width / 2;
    return Offset(
      x.clamp(4.0, math.max(4.0, size.width - childSize.width - 4)),
      above >= 4 ? above : anchor.bottom + 8,
    );
  }

  @override
  bool shouldRelayout(StripTooltipLayout oldDelegate) =>
      oldDelegate.anchor != anchor;
}

class _MoveIntent extends Intent {
  const _MoveIntent(this.step);
  final int step;
}

class _ClearIntent extends Intent {
  const _ClearIntent();
}

/// Leaves Escape to others when there is nothing to clear.
class _ClearAction extends Action<_ClearIntent> {
  _ClearAction(this.state);
  final _DayStripState state;

  @override
  bool isEnabled(_ClearIntent intent) => state.widget.selected != null;

  @override
  void invoke(_ClearIntent intent) => state._select(null);
}

/// Turns times into positions. Every strip of the app uses it, so that the
/// same hour lies at the same place on all of them.
class StripScale {
  StripScale(this.range, this.width)
    : _start = _wallClock(range.start),
      _length = _wallClock(range.end) - _wallClock(range.start);

  final TimeSpan range;
  final double width;
  final int _start;
  final int _length;

  double x(DateTime time) =>
      ((_wallClock(time) - _start) / _length).clamp(0.0, 1.0) * width;

  /// The time a clock on the wall shows, so that 15:00 is always at the same
  /// place, even on the days when the clock changes.
  static int _wallClock(DateTime time) => DateTime.utc(
    time.year,
    time.month,
    time.day,
    time.hour,
    time.minute,
    time.second,
    time.millisecond,
  ).millisecondsSinceEpoch;
}

TextPainter _layoutText(InlineSpan text, {double maxWidth = double.infinity}) =>
    TextPainter(
      text: text,
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: maxWidth.isFinite ? '…' : null,
    )..layout(maxWidth: maxWidth);

class _StripPainter extends CustomPainter {
  _StripPainter(this.state, this.scale, this.strip, this.showFocus);

  final _DayStripState state;
  final StripScale scale;
  final DayStrip strip;
  final bool showFocus;

  StripPalette get palette => strip.palette;

  @override
  void paint(Canvas canvas, Size size) {
    final track = Rect.fromLTWH(0, state._top, size.width, state._height);
    final trackShape = RRect.fromRectAndRadius(
      track,
      Radius.circular(strip.size.radius),
    );
    canvas.drawRRect(trackShape, Paint()..color = palette.track);

    final isLarge = strip.size == StripSize.large;
    if (isLarge) _paintAway(canvas, track);
    if (strip.size != StripSize.tiny) _paintPlanned(canvas, isLarge);

    for (final block in strip.blocks) {
      _paintBlock(canvas, block);
    }
    final selected = strip.selected;
    if (selected != null && strip.blocks.contains(selected)) {
      final shape = _shape(selected);
      canvas.drawRRect(shape.inflate(4), Paint()..color = palette.line);
      canvas.drawRRect(shape.inflate(2), Paint()..color = palette.background);
      _paintBlock(canvas, selected);
    }
    if (isLarge) _paintSessions(canvas, size.width);

    final now = strip.now;
    if (now != null && _isInside(now)) {
      final overhang = strip.size.nowOverhang;
      canvas.drawRect(
        Rect.fromLTRB(
          scale.x(now) - 1,
          track.top - overhang,
          scale.x(now) + 1,
          track.bottom + overhang,
        ),
        Paint()..color = palette.line,
      );
    }

    if (showFocus) {
      canvas.drawRRect(
        // Close to the strip, so that it stays clear of the session names.
        trackShape.inflate(3),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = palette.line,
      );
    }
  }

  bool _isInside(DateTime time) =>
      !time.isBefore(strip.range.start) && !time.isAfter(strip.range.end);

  RRect _shape(DayBlock block) {
    final rect = state._blockRect(scale, block);
    return RRect.fromRectAndRadius(
      rect,
      Radius.circular(math.min(strip.size.blockRadius, rect.width / 3)),
    );
  }

  void _paintBlock(Canvas canvas, DayBlock block) => canvas.drawRRect(
    _shape(block),
    Paint()..color = UiColors.ofGroup(block.group),
  );

  void _paintAway(Canvas canvas, Rect track) {
    for (final gap in awayGaps(strip.blocks)) {
      final rect = state._rect(scale, gap);
      final text = _layoutText(
        TextSpan(
          text: UiStrings.away,
          style: UiText.axis.copyWith(color: palette.text),
        ),
      );
      if (text.width + 12 <= rect.width) {
        text.paint(
          canvas,
          rect.center - Offset(text.width / 2, text.height / 2),
        );
      }
      text.dispose();
    }
  }

  void _paintSessions(Canvas canvas, double width) {
    final sessions = [...strip.focusSessions]
      ..sort((a, b) => a.start.compareTo(b.start));
    for (var i = 0; i < sessions.length; i++) {
      final rect = state._sessionRect(scale, sessions[i]);
      canvas.drawRect(
        Rect.fromLTRB(rect.left, rect.top, rect.right, rect.top + 2),
        Paint()..color = palette.line,
      );
      // A name may run past its own line, but not into the next session. The
      // tooltip has the names that do not fit.
      final next = i + 1 < sessions.length
          ? scale.x(sessions[i + 1].start) - 6
          : double.infinity;
      final text = _layoutText(
        TextSpan(
          text: UiStrings.focusType(sessions[i].type),
          style: UiText.semibold.copyWith(
            fontSize: 11,
            height: 1.2,
            color: palette.line,
          ),
        ),
      );
      final left = math.max(0.0, math.min(rect.left, width - text.width));
      if (left + text.width <= next) {
        text.paint(canvas, Offset(left, rect.top + 5));
      }
      text.dispose();
    }
  }

  void _paintPlanned(Canvas canvas, bool withLabel) {
    for (final session in strip.plannedSessions) {
      final rect = state._rect(scale, session).deflate(0.75);
      if (rect.width < 4) continue;
      final outline = Path()
        ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(4)));
      final pen = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = UiColors.planned;
      for (final metric in outline.computeMetrics()) {
        for (var at = 0.0; at < metric.length; at += 6) {
          canvas.drawPath(metric.extractPath(at, at + 3.5), pen);
        }
      }
      if (!withLabel || rect.width < 30) continue;
      final text = _layoutText(
        TextSpan(
          text: UiStrings.focusType(session.type),
          style: UiText.axis
              .weight(FontWeight.w500)
              .copyWith(color: palette.text),
        ),
        maxWidth: rect.width - 10,
      );
      text.paint(canvas, rect.topLeft + const Offset(6, 6));
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(_StripPainter oldDelegate) => true;

  /// Month cells have one label each; reading out every block of a month
  /// would help nobody.
  @override
  SemanticsBuilderCallback? get semanticsBuilder => strip.size == StripSize.tiny
      ? null
      : (size) => [
          for (final block in strip.blocks)
            CustomPainterSemantics(
              rect: state._blockRect(scale, block),
              properties: SemanticsProperties(
                label: UiStrings.block(block),
                textDirection: TextDirection.ltr,
                button: strip.onSelected == null ? null : true,
                selected: strip.onSelected == null
                    ? null
                    : block == strip.selected,
                onTap: strip.onSelected == null
                    ? null
                    : () => state._select(block),
              ),
            ),
          if (strip.size == StripSize.large)
            for (final session in strip.focusSessions)
              CustomPainterSemantics(
                rect: state._sessionRect(scale, session),
                properties: SemanticsProperties(
                  label: UiStrings.session(session),
                  textDirection: TextDirection.ltr,
                ),
              ),
          for (final session in strip.plannedSessions)
            CustomPainterSemantics(
              rect: state._rect(scale, session),
              properties: SemanticsProperties(
                label: UiStrings.plannedSession(session),
                textDirection: TextDirection.ltr,
              ),
            ),
        ];

  @override
  bool shouldRebuildSemantics(_StripPainter oldDelegate) => true;
}

/// The hours under a strip, or under several strips of the same width and
/// [range].
class StripAxis extends StatelessWidget {
  const StripAxis({
    super.key,
    required this.range,
    this.now,
    this.step,
    this.labelOf,
    this.keepInside = false,
    this.palette = StripPalette.light,
  });

  final TimeSpan range;

  /// Shown as a clock in place of the hours around it.
  final DateTime? now;

  /// Distance between two labels. By default as many whole hours as the width
  /// needs.
  final Duration? step;

  /// By default the hour, as in "7h".
  final String Function(DateTime time)? labelOf;

  /// Whether the first and last label end at the edges instead of being
  /// centred on them.
  final bool keepInside;

  final StripPalette palette;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 18,
      width: double.infinity,
      child: CustomPaint(painter: _AxisPainter(this)),
    ),
  );
}

class _AxisPainter extends CustomPainter {
  const _AxisPainter(this.axis);

  final StripAxis axis;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = StripScale(axis.range, size.width);
    var clock = Rect.zero;

    final now = axis.now;
    if (now != null &&
        !now.isBefore(axis.range.start) &&
        !now.isAfter(axis.range.end)) {
      final text = TabularLine(
        UiStrings.clock(now),
        UiText.semibold.copyWith(fontSize: 11, color: axis.palette.lineText),
      );
      final width = text.size.width + 12;
      final left = (scale.x(now) - width / 2).clamp(
        -6.0,
        size.width - width + 6,
      );
      clock = Rect.fromLTWH(left, 0, width, 18);
      canvas.drawRRect(
        RRect.fromRectAndRadius(clock, const Radius.circular(4)),
        Paint()..color = axis.palette.line,
      );
      text.paint(canvas, Offset(left + 6, (18 - text.size.height) / 2));
    }

    final step = axis.step ?? _hourStep(size.width);
    final start = axis.range.start;
    for (var i = 0; ; i++) {
      final time = axis.step == null
          ? DateTime(
              start.year,
              start.month,
              start.day,
              start.hour + i * step.inHours,
            )
          : start.add(step * i);
      if (time.isAfter(axis.range.end)) break;
      final label =
          axis.labelOf?.call(time) ??
          UiStrings.hour(
            startOfDay(time) == startOfDay(start) ? time.hour : 24,
          );
      final text = _layoutText(
        TextSpan(
          text: label,
          style: UiText.axis.copyWith(color: axis.palette.text),
        ),
      );
      var left = scale.x(time) - text.width / 2;
      if (axis.keepInside) {
        left = left.clamp(0.0, math.max(0.0, size.width - text.width));
      }
      final place = Rect.fromLTWH(left, 0, text.width, 18);
      if (clock.isEmpty || !place.inflate(4).overlaps(clock)) {
        text.paint(canvas, Offset(left, (18 - text.height) / 2));
      }
      text.dispose();
    }
  }

  Duration _hourStep(double width) {
    final hours = axis.range.duration.inMinutes / 60;
    for (final step in const [1, 2, 3, 4, 6]) {
      if (width / hours * step >= 34) return Duration(hours: step);
    }
    return const Duration(hours: 12);
  }

  @override
  bool shouldRepaint(_AxisPainter oldDelegate) => true;
}
