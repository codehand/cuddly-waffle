import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'background_strings.dart';
import 'day_model.dart';
import 'day_strip.dart';
import 'tabular_text.dart';
import 'temperature_model.dart';
import 'ui_strings.dart';
import 'ui_theme.dart';

/// What the "Chạy ngầm" view shows about the heat of the Mac.
class TemperatureViewData {
  const TemperatureViewData({
    required this.day,
    required this.samples,
    this.now,
    this.hours = HourRange.standard,
    this.clock,
  });

  /// Midnight at the start of today.
  final DateTime day;

  /// Everything measured today, in the order it was taken.
  final List<TemperatureSample> samples;

  /// The last reading; null when it said nothing or is too old to be called
  /// the present.
  final TemperatureSample? now;

  /// The hours of today's strip in the Day view.
  final HourRange hours;

  /// The time, for the line on the strip.
  final DateTime? clock;
}

/// How hot the Mac is: the temperature of the processor now, the highest
/// measured today, and today as a strip with the hours of the Day view.
///
/// Where no sensor is usable it says in words what macOS says, and never a
/// number. It only shows; nothing here is a warning.
class TemperatureBlock extends StatelessWidget {
  const TemperatureBlock({super.key, required this.data});

  final TemperatureViewData data;

  @override
  Widget build(BuildContext context) {
    final samples = data.samples;
    final now = data.now;
    // Degrees wherever there are any; the words of macOS only without them.
    final inDegrees =
        now?.celsius != null || samples.any((sample) => sample.celsius != null);
    final hours = temperatureHours(samples, day: data.day, base: data.hours);
    final range = hours.on(data.day);

    final label = now?.celsius != null || (now == null && inDegrees)
        ? BackgroundStrings.processor
        : BackgroundStrings.temperature;
    final value = BackgroundStrings.heatValue(
      celsius: now?.celsius,
      level: now?.level,
    );
    final highest = BackgroundStrings.hottestToday(samples);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // As wide as the strip, so that the legend ends where the strip
        // ends; in a narrow window it goes below the numbers instead.
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 24,
            runSpacing: 6,
            children: [
              Semantics(
                container: true,
                excludeSemantics: true,
                label: UiStrings.list([label, ?value, ?highest]),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, style: UiText.muted),
                    const SizedBox(width: 8),
                    if (now?.celsius != null)
                      // It changes while one looks at it.
                      TabularText(value!, style: UiText.semibold)
                    else
                      Text(value ?? '–', style: UiText.semibold),
                    if (highest != null) ...[
                      const SizedBox(width: 18),
                      Flexible(child: Text(highest, style: UiText.muted)),
                    ],
                  ],
                ),
              ),
              ExcludeSemantics(child: _Legend(inDegrees: inDegrees)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        TemperatureStrip(
          range: range,
          cells: temperatureCells(samples, day: data.day),
          hours: temperatureByHour(
            samples,
            day: data.day,
            hours: hours,
            now: data.clock,
          ),
          now: data.clock,
          semanticLabel: BackgroundStrings.temperatureStrip(
            inDegrees: inDegrees,
          ),
        ),
        const SizedBox(height: 7),
        StripAxis(range: range, now: data.clock),
      ],
    );
  }
}

/// What the colours of the strip mean: the two ends of the scale in degrees,
/// or the four levels of macOS.
class _Legend extends StatelessWidget {
  const _Legend({required this.inDegrees});

  final bool inDegrees;

  static const double _height = 8;

  @override
  Widget build(BuildContext context) {
    if (!inDegrees) {
      return Wrap(
        spacing: 12,
        children: [
          for (final level in HeatLevel.values)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _swatch(
                  width: _height,
                  color: UiColors.heatAt(shareOfLevel(level)),
                ),
                const SizedBox(width: 5),
                Text(BackgroundStrings.heatLevel(level), style: UiText.small),
              ],
            ),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(BackgroundStrings.celsius(coolestOnStrip), style: UiText.small),
        const SizedBox(width: 6),
        _swatch(
          width: 72,
          gradient: const LinearGradient(colors: UiColors.heat),
        ),
        const SizedBox(width: 6),
        Text(BackgroundStrings.celsius(hottestOnStrip), style: UiText.small),
      ],
    );
  }

  static Widget _swatch({
    required double width,
    Color? color,
    Gradient? gradient,
  }) => Container(
    width: width,
    height: _height,
    decoration: BoxDecoration(
      color: color,
      gradient: gradient,
      borderRadius: BorderRadius.circular(2),
    ),
  );
}

/// Today's temperature as one strip: every step of five minutes in which the
/// Mac was measured has the colour of the hottest reading in it, and a step
/// without a reading stays empty.
///
/// The pointer shows what a step says; a screen reader gets the strip hour
/// by hour.
class TemperatureStrip extends StatefulWidget {
  const TemperatureStrip({
    super.key,
    required this.range,
    required this.cells,
    required this.hours,
    required this.semanticLabel,
    this.now,
  });

  /// From the left to the right edge.
  final TimeSpan range;

  /// In time order, see [temperatureCells].
  final List<TemperatureCell> cells;

  /// What a screen reader hears, see [temperatureByHour].
  final List<TemperatureHour> hours;

  final String semanticLabel;

  /// Draws the line for the current time when it falls inside [range].
  final DateTime? now;

  static const double height = 26;

  @override
  State<TemperatureStrip> createState() => _TemperatureStripState();
}

class _TemperatureStripState extends State<TemperatureStrip> {
  final OverlayPortalController _tooltip = OverlayPortalController();

  /// Where the step under the pointer begins. The step itself changes with
  /// every reading, so it is looked up whenever it is drawn.
  DateTime? _hoveredStart;
  double _width = 0;

  TemperatureCell? get _hovered {
    final start = _hoveredStart;
    if (start == null) return null;
    for (final cell in widget.cells) {
      if (cell.start == start) return cell;
    }
    return null;
  }

  /// Where a cell is drawn. The one that holds the present ends there
  /// instead of reaching into the future, and none is too narrow to see.
  Rect _rectOf(StripScale scale, TemperatureCell cell) {
    final left = scale.x(cell.start);
    var right = scale.x(cell.end);
    final now = widget.now;
    if (now != null && cell.contains(now)) right = scale.x(now);
    return Rect.fromLTRB(
      left,
      0,
      math.max(right, left + 1.5),
      TemperatureStrip.height,
    );
  }

  bool _isOnStrip(TemperatureCell cell) =>
      cell.end.isAfter(widget.range.start) &&
      cell.start.isBefore(widget.range.end);

  TemperatureCell? _cellAt(Offset position) {
    if (position.dy < 0 || position.dy > TemperatureStrip.height) return null;
    final scale = StripScale(widget.range, _width);
    for (final cell in widget.cells) {
      if (!_isOnStrip(cell)) continue;
      // A little to both sides: a step can be two pixels wide.
      final rect = _rectOf(scale, cell).inflate(1);
      if (position.dx >= rect.left && position.dx < rect.right) return cell;
    }
    return null;
  }

  void _hover(Offset position) {
    final start = _cellAt(position)?.start;
    if (start == _hoveredStart) return;
    setState(() => _hoveredStart = start);
    start == null ? _tooltip.hide() : _tooltip.show();
  }

  void _endHover() {
    if (_hoveredStart == null) return;
    setState(() => _hoveredStart = null);
    _tooltip.hide();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: widget.semanticLabel,
    child: RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          _width = constraints.maxWidth;
          return OverlayPortal(
            controller: _tooltip,
            overlayChildBuilder: (overlay) => _buildTooltip(overlay, context),
            child: MouseRegion(
              // Also when the strip moves under a pointer that stands
              // still, as after a change of the language.
              onEnter: (event) => _hover(event.localPosition),
              onHover: (event) => _hover(event.localPosition),
              onExit: (_) => _endHover(),
              child: CustomPaint(
                size: Size(_width, TemperatureStrip.height),
                painter: _TemperaturePainter(this),
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _buildTooltip(BuildContext overlay, BuildContext strip) {
    final cell = _hovered;
    final box = strip.findRenderObject() as RenderBox?;
    if (cell == null || box == null || !box.attached) {
      return const SizedBox.shrink();
    }
    final anchor = MatrixUtils.transformRect(
      box.getTransformTo(Overlay.of(overlay).context.findRenderObject()),
      _rectOf(StripScale(widget.range, _width), cell),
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
                  // Asked for whenever it is drawn, so that it follows a
                  // change of the language.
                  BackgroundStrings.temperatureStep(cell),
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

class _TemperaturePainter extends CustomPainter {
  _TemperaturePainter(this.state);

  final _TemperatureStripState state;

  TemperatureStrip get strip => state.widget;

  static Color _colorOf(TemperatureCell cell) => UiColors.heatAt(
    cell.celsius != null
        ? shareOfDegrees(cell.celsius!)
        : shareOfLevel(cell.level ?? HeatLevel.normal),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final scale = StripScale(strip.range, size.width);
    final track = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(track, const Radius.circular(4)),
      Paint()..color = UiColors.track,
    );

    // Steps that follow each other without a gap are one piece with round
    // ends, like a block of the day strip; inside it they touch.
    final cells = [
      for (final cell in strip.cells)
        if (state._isOnStrip(cell)) cell,
    ];
    for (var first = 0; first < cells.length;) {
      var last = first;
      while (last + 1 < cells.length &&
          cells[last + 1].start == cells[last].end) {
        last++;
      }
      final piece = Rect.fromLTRB(
        state._rectOf(scale, cells[first]).left,
        0,
        state._rectOf(scale, cells[last]).right,
        size.height,
      );
      canvas.save();
      canvas.clipRRect(
        RRect.fromRectAndRadius(
          piece,
          Radius.circular(math.min(3.0, piece.width / 3)),
        ),
      );
      for (var i = first; i <= last; i++) {
        final rect = state._rectOf(scale, cells[i]);
        canvas.drawRect(
          // Up to the next step, so that no line of the track shows between.
          i < last
              ? Rect.fromLTRB(
                  rect.left,
                  0,
                  state._rectOf(scale, cells[i + 1]).left,
                  size.height,
                )
              : rect,
          Paint()
            ..color = _colorOf(cells[i])
            ..isAntiAlias = false,
        );
      }
      canvas.restore();
      first = last + 1;
    }

    final hovered = state._hovered;
    if (hovered != null && state._isOnStrip(hovered)) {
      canvas.drawRect(
        state._rectOf(scale, hovered).inflate(1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = UiColors.ink,
      );
    }

    final now = strip.now;
    if (now != null &&
        !now.isBefore(strip.range.start) &&
        !now.isAfter(strip.range.end)) {
      const overhang = 4.0;
      canvas.drawRect(
        Rect.fromLTRB(
          scale.x(now) - 1,
          -overhang,
          scale.x(now) + 1,
          size.height + overhang,
        ),
        Paint()..color = UiColors.ink,
      );
    }
  }

  @override
  bool shouldRepaint(_TemperaturePainter oldDelegate) => true;

  /// One stop per hour. Every step of five minutes would be far too many to
  /// listen to, and the hour says the lowest and the highest in it.
  @override
  SemanticsBuilderCallback? get semanticsBuilder => (size) {
    final scale = StripScale(strip.range, size.width);
    final day = strip.range.start;
    return [
      for (final hour in strip.hours)
        CustomPainterSemantics(
          rect: Rect.fromLTRB(
            scale.x(DateTime(day.year, day.month, day.day, hour.hour)),
            0,
            scale.x(DateTime(day.year, day.month, day.day, hour.hour + 1)),
            size.height,
          ),
          properties: SemanticsProperties(
            label: BackgroundStrings.temperatureHour(hour),
            textDirection: TextDirection.ltr,
          ),
        ),
    ];
  };

  @override
  bool shouldRebuildSemantics(_TemperaturePainter oldDelegate) => true;
}
