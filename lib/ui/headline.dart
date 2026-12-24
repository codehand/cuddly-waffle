import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'ui_theme.dart';

/// A piece of a [Headline]. Highlighted pieces are bold, underlaid with a
/// highlighter stroke, and never break across lines.
class HeadlinePart {
  const HeadlinePart(this.text) : highlight = null;
  const HeadlinePart.work(this.text) : highlight = UiColors.workHighlight;
  const HeadlinePart.total(this.text) : highlight = UiColors.totalHighlight;

  final String text;
  final Color? highlight;

  /// The parts of a translated [sentence], which marks what to highlight:
  /// `Bạn đã dành <work>4 giờ</work> cho công việc.`
  static List<HeadlinePart> of(String sentence) => [
    for (final (mark, text) in markedParts(sentence))
      switch (mark) {
        null => HeadlinePart(text),
        'work' => HeadlinePart.work(text),
        _ => HeadlinePart.total(text),
      },
  ];
}

/// Takes a translated [sentence] with marks like `<app>Xcode</app>` apart.
/// Every language puts the marks where its own word order wants them; the
/// first of each pair is the mark, null for the text around it.
List<(String?, String)> markedParts(String sentence) {
  final parts = <(String?, String)>[];
  var end = 0;
  for (final match in _marked.allMatches(sentence)) {
    if (match.start > end) {
      parts.add((null, sentence.substring(end, match.start)));
    }
    parts.add((match.group(1), match.group(2)!));
    end = match.end;
  }
  if (end < sentence.length) parts.add((null, sentence.substring(end)));
  return parts;
}

final RegExp _marked = RegExp(r'<([a-z]+)>(.*?)</\1>');

/// The sentence at the top of a view, with its lines broken to similar
/// lengths.
class Headline extends StatelessWidget {
  const Headline(this.parts, {super.key, this.fontSize = 27});

  final List<HeadlinePart> parts;
  final double fontSize;

  // Descent of Be Vietnam Pro, as a share of the font size.
  static const double _descent = 0.265;

  @override
  Widget build(BuildContext context) {
    final style = UiText.semibold.copyWith(
      fontSize: fontSize,
      height: 1.28,
      letterSpacing: -0.02 * fontSize,
    );
    final drawn = _drawn(parts);
    final span = TextSpan(
      style: style,
      children: [
        for (final (index, part) in parts.indexed)
          TextSpan(
            text: drawn[index],
            style: part.highlight == null
                ? null
                : UiText.weightOnly(FontWeight.w700),
          ),
      ],
    );
    final scaler = MediaQuery.textScalerOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: span,
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        );
        final width = _balancedWidth(
          painter,
          math.min(constraints.maxWidth, 23 * fontSize),
        );
        painter.layout(maxWidth: width);
        final strokes = _strokes(painter, drawn, scaler.scale(fontSize));
        painter.dispose();
        return SizedBox(
          width: width,
          child: CustomPaint(
            painter: _StrokePainter(strokes),
            child: Semantics(
              header: true,
              child: Text.rich(
                span,
                textScaler: scaler,
                // Without what only holds the lines together.
                semanticsLabel: parts
                    .map((part) => part.text)
                    .join()
                    .replaceAll('\u200B', ''),
              ),
            ),
          ),
        );
      },
    );
  }

  /// The texts of [parts] as they are drawn: with nothing in a highlighted one
  /// where a line may break.
  ///
  /// Between two Japanese letters a line may break without any space, also in
  /// the middle of a word. In a headline it may only do so after 、 and 。 and
  /// where the translation has a space of no width (U+200B).
  static List<String> _drawn(List<HeadlinePart> parts) {
    final sentence = parts.map((part) => part.text).join();
    final together = {
      for (final match in _besideJapanese.allMatches(sentence)) match.start,
    };
    final drawn = <String>[];
    var at = 0;
    for (final part in parts) {
      final text = StringBuffer();
      for (final letter in part.text.split('')) {
        if (together.contains(at++)) text.write('\u2060');
        text.write(part.highlight != null && letter == ' ' ? '\u00A0' : letter);
      }
      drawn.add(text.toString());
    }
    return drawn;
  }

  static final RegExp _besideJapanese = RegExp(
    r'(?<=[\u3003-\u9FFF\uFF00-\uFFEF])(?=[^\u200B])'
    r'|(?<=[^\u200B、。])(?=[\u3000-\u9FFF\uFF00-\uFFEF])',
  );

  /// The smallest width that needs no more lines than [maxWidth] does.
  static double _balancedWidth(TextPainter painter, double maxWidth) {
    painter.layout(maxWidth: maxWidth);
    final height = painter.height;
    // Where a phrase is longer than the widest line, nothing can keep it whole.
    final staysWhole = !_breaksPhrase(painter);
    var tooNarrow = painter.minIntrinsicWidth.floorToDouble() - 1;
    var fits = maxWidth;
    while (fits - tooNarrow > 1) {
      final middle = (fits + tooNarrow) / 2;
      painter.layout(maxWidth: middle);
      if (painter.height > height ||
          painter.width > middle ||
          staysWhole && _breaksPhrase(painter)) {
        tooNarrow = middle;
      } else {
        fits = middle;
      }
    }
    return math.min(fits.ceilToDouble(), maxWidth);
  }

  /// Whether a line ends where [_drawn] put a joiner, for want of room.
  static bool _breaksPhrase(TextPainter painter) {
    final text = painter.text!.toPlainText();
    if (!text.contains('\u2060')) return false;
    var end = painter.getLineBoundary(const TextPosition(offset: 0)).end;
    while (end < text.length) {
      if (text[end] == '\u2060' || text[end - 1] == '\u2060') return true;
      final next = painter.getLineBoundary(TextPosition(offset: end + 1)).end;
      if (next <= end) return false;
      end = next;
    }
    return false;
  }

  List<(Rect, Color)> _strokes(
    TextPainter painter,
    List<String> drawn,
    double size,
  ) {
    final strokes = <(Rect, Color)>[];
    final lines = painter.computeLineMetrics();
    var offset = 0;
    for (final (index, part) in parts.indexed) {
      final color = part.highlight;
      final end = offset + drawn[index].length;
      if (color != null) {
        final boxes = painter.getBoxesForSelection(
          TextSelection(baseOffset: offset, extentOffset: end),
        );
        for (final box in boxes) {
          final line = lines.firstWhere(
            (line) => line.baseline > box.top && line.baseline <= box.bottom,
            orElse: () => lines.last,
          );
          final bottom = line.baseline + _descent * size;
          strokes.add((
            Rect.fromLTRB(box.left, bottom - 0.36 * size, box.right, bottom),
            color,
          ));
        }
      }
      offset = end;
    }
    return strokes;
  }
}

class _StrokePainter extends CustomPainter {
  const _StrokePainter(this.strokes);

  final List<(Rect, Color)> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (rect, color) in strokes) {
      canvas.drawRect(rect, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_StrokePainter oldDelegate) => true;
}
