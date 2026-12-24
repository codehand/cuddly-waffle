import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'ui_strings.dart';

/// Text whose digits all take the same width, so that times line up in a
/// column and a running clock does not shake.
///
/// FontFeature.tabularFigures() has no effect: Be Vietnam Pro has no tabular
/// figures, its "1" is little more than half as wide as its "4". So every
/// digit is drawn in the middle of a place as wide as a "0".
class TabularText extends StatelessWidget {
  const TabularText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final line = TabularLine(
      text,
      style,
      textScaler: MediaQuery.textScalerOf(context),
    );
    return Semantics(
      label: text,
      child: CustomPaint(size: line.size, painter: _LinePainter(line)),
    );
  }
}

/// The same for custom painters.
class TabularLine {
  TabularLine(this.text, this.style, {this.textScaler = TextScaler.noScaling}) {
    final zero = _character('0');
    final digitWidth = zero.width;
    final baseline = zero.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    var x = 0.0;
    for (var i = 0; i < text.length; i++) {
      final character = _character(text[i]);
      final isDigit = '0123456789'.contains(text[i]);
      final width = isDigit ? digitWidth : character.width;
      _characters.add((
        character,
        Offset(
          x + (width - character.width) / 2,
          // Letters of another font, as Japanese ones, stand on the same line.
          baseline -
              character.computeDistanceToActualBaseline(
                TextBaseline.alphabetic,
              ),
        ),
      ));
      x += width;
    }
    size = Size(x, zero.height);
  }

  final String text;
  final TextStyle style;
  final TextScaler textScaler;
  late final Size size;
  final List<(TextPainter, Offset)> _characters = [];

  // A handful of characters in a handful of styles, used all the time.
  static final Map<(String, TextStyle, TextScaler), TextPainter> _cache = {};

  TextPainter _character(String character) => _cache.putIfAbsent(
    (character, style, textScaler),
    () => TextPainter(
      text: TextSpan(text: character, style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout(),
  );

  void paint(Canvas canvas, Offset offset) {
    for (final (character, place) in _characters) {
      character.paint(canvas, offset + place);
    }
  }
}

/// How wide a column has to be for its [labels] in the current language: at
/// least [design], and [extra] is what else stands in a cell. A column that
/// all languages fit into keeps the width of the design.
///
/// With [times] it also has room for every time shorter than a day, drawn as
/// [TabularText] in that style.
double columnWidth(
  double design,
  Iterable<String> labels,
  TextStyle style, {
  double extra = 0,
  TextStyle? times,
}) {
  var width = design;
  for (final label in labels) {
    width = math.max(width, _widthOf(label, style) + extra);
  }
  if (times != null) {
    const longest = Duration(hours: 23, minutes: 59);
    final time = UiStrings.durationShort(longest);
    // Every digit takes the room of a "0".
    final zeros = time.replaceAll(RegExp(r'\d'), '0');
    width = math.max(width, _widthOf(zeros, times) + extra);
  }
  return width;
}

/// Asked for with every row of a table, always for the same few labels.
final Map<(String, TextStyle), double> _widths = {};

double _widthOf(String label, TextStyle style) =>
    _widths[(label, style)] ??= () {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      final width = painter.width.ceilToDouble();
      painter.dispose();
      return width;
    }();

class _LinePainter extends CustomPainter {
  const _LinePainter(this.line);

  final TabularLine line;

  @override
  void paint(Canvas canvas, Size size) => line.paint(canvas, Offset.zero);

  @override
  bool shouldRepaint(_LinePainter oldDelegate) =>
      oldDelegate.line.text != line.text ||
      oldDelegate.line.style != line.style ||
      oldDelegate.line.textScaler != line.textScaler;
}
