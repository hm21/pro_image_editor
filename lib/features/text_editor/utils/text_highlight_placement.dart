import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '/core/models/layers/text_highlight_style.dart';

/// Where a highlighted part of a laid out text lies and how it is drawn, in
/// the coordinates of the text.
@immutable
class TextHighlightPlacement {
  const TextHighlightPlacement._({
    required this.style,
    required this.lines,
    required this.scale,
    required this.textSize,
  });

  /// Places [range] of the text [painter] laid out, or returns `null` when it
  /// covers nothing that shows.
  ///
  /// The highlight is drawn at the scale of [style], or as much of it as
  /// keeps it within [maxWidth].
  static TextHighlightPlacement? create(
    TextPainter painter, {
    required TextRange range,
    required TextHighlightStyle style,
    double maxWidth = double.infinity,
  }) {
    if (!range.isValid || range.isCollapsed) return null;
    final boxes = painter.getBoxesForSelection(
      TextSelection(baseOffset: range.start, extentOffset: range.end),
    );
    if (boxes.isEmpty) return null;

    final lines = <TextHighlightLine>[];
    for (final metrics in painter.computeLineMetrics()) {
      final top = metrics.baseline - metrics.ascent;
      final bottom = metrics.baseline + metrics.descent;
      Rect? rect;
      for (final box in boxes) {
        final centerY = (box.top + box.bottom) / 2;
        if (box.right <= box.left || centerY < top || centerY > bottom) {
          continue;
        }
        rect = rect?.expandToInclude(box.toRect()) ?? box.toRect();
      }
      if (rect == null) continue;
      lines.add(
        TextHighlightLine(
          rect: rect,
          line: Rect.fromLTRB(
            metrics.left,
            top,
            metrics.left + metrics.width,
            bottom,
          ),
          baseline: metrics.baseline,
        ),
      );
    }
    if (lines.isEmpty) return null;

    final widest = lines.map((line) => line.rect.width).reduce(max);
    // Text as wide as it may be stays as it is.
    final scale = style.scale <= 1
        ? style.scale
        : min(style.scale, max(1.0, maxWidth / widest));
    return TextHighlightPlacement._(
      style: style,
      lines: lines,
      scale: scale,
      textSize: painter.size,
    );
  }

  /// How the highlight stands out.
  final TextHighlightStyle style;

  /// The parts of the highlight on each line it runs over.
  final List<TextHighlightLine> lines;

  /// The scale the highlight is drawn at.
  final double scale;

  /// The size of the whole text.
  final Size textSize;

  /// Whether the highlight is drawn alone in the center of the text.
  bool get isAlone => style.visibility == TextHighlightVisibility.onlyHighlight;

  /// Whether the highlight is drawn in another size among the rest of the
  /// text, which moves apart for it.
  bool get resizesAmongText => !isAlone && scale != 1;

  /// The box around the whole highlight.
  Rect get bounds => lines
      .map((line) => line.rect)
      .reduce((bounds, rect) => bounds.expandToInclude(rect));

  /// How far a highlight reaches past the text on each axis.
  Offset get reach {
    if (isAlone) {
      final size = bounds.size * scale;
      return Offset(
        max(0, (size.width - textSize.width) / 2),
        max(0, (size.height - textSize.height) / 2),
      );
    }
    if (scale <= 1) return Offset.zero;
    var dx = 0.0;
    var dy = 0.0;
    for (final line in lines) {
      final growthX = line.growth(scale);
      final growthY = line.rect.height * (scale - 1) / 2;
      dx = [
        dx,
        growthX - line.line.left,
        line.line.right + growthX - textSize.width,
      ].reduce(max);
      dy = [
        dy,
        growthY - line.rect.top,
        line.rect.bottom + growthY - textSize.height,
      ].reduce(max);
    }
    return Offset(dx, dy);
  }

  /// Moves [canvas], which stands at the text, so the highlight is drawn at
  /// its scale in the center of the text.
  void moveToCenter(Canvas canvas) {
    final center = textSize.center(Offset.zero);
    final from = bounds.center;
    canvas
      ..translate(center.dx, center.dy)
      ..scale(scale)
      ..translate(-from.dx, -from.dy);
  }

  /// Moves [canvas] for the letter in [rect], which lies in the highlight
  /// when [isHighlighted], so the highlight is drawn at its scale and the
  /// rest of its lines makes room for it.
  void placeLetter(Canvas canvas, Rect rect, {required bool isHighlighted}) {
    for (final line in lines) {
      if (rect.center.dy < line.line.top || rect.center.dy > line.line.bottom) {
        continue;
      }
      if (!isHighlighted) {
        final growth = line.growth(scale);
        canvas.translate(
          rect.center.dx < line.rect.center.dx ? -growth : growth,
          0,
        );
        return;
      }
      final center = line.rect.center;
      canvas
        ..translate(center.dx, center.dy)
        ..scale(scale)
        ..translate(-center.dx, -center.dy);
      return;
    }
  }

  /// The boxes behind the highlight, one for each of its lines, or `null`
  /// without a [TextHighlightStyle.boxColor].
  Path? get boxPath {
    if (style.boxColor == null) return null;
    final path = Path();
    for (final line in lines) {
      final rect = line.rect;
      final height = rect.height;
      path.addRRect(
        RRect.fromRectAndRadius(
          _sized(
            line,
            Rect.fromLTRB(
              rect.left - height * _boxPadding,
              rect.top,
              rect.right + height * _boxPadding,
              rect.bottom,
            ),
          ),
          Radius.circular(height * _boxRadius * _markScale),
        ),
      );
    }
    return path;
  }

  /// The lines under the highlight, clear of an outline of [outlineWidth],
  /// or `null` without a [TextHighlightStyle.underlineColor].
  Path? underlinePath({double outlineWidth = 0}) {
    if (style.underlineColor == null) return null;
    final path = Path();
    for (final line in lines) {
      final rect = line.rect;
      final thickness = rect.height * _underlineThickness;
      final top = line.baseline + outlineWidth + thickness * 0.6;
      path.addRRect(
        RRect.fromRectAndRadius(
          _sized(
            line,
            Rect.fromLTRB(rect.left, top, rect.right, top + thickness),
          ),
          Radius.circular(thickness / 2 * _markScale),
        ),
      );
    }
    return path;
  }

  /// The scale the marks are drawn at; on its own the whole canvas is scaled.
  double get _markScale => isAlone ? 1 : scale;

  Rect _sized(TextHighlightLine line, Rect mark) {
    final scale = _markScale;
    if (scale == 1) return mark;
    final center = line.rect.center;
    return Rect.fromPoints(
      center + (mark.topLeft - center) * scale,
      center + (mark.bottomRight - center) * scale,
    );
  }

  /// The measures of the marks, as shares of the height of a line.
  static const double _boxPadding = 0.12;
  static const double _boxRadius = 0.18;
  static const double _underlineThickness = 0.11;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TextHighlightPlacement &&
          other.style == style &&
          other.scale == scale &&
          other.textSize == textSize &&
          listEquals(other.lines, lines);

  @override
  int get hashCode =>
      Object.hash(style, scale, textSize, Object.hashAll(lines));
}

/// The part of a highlight on one line of the text.
@immutable
class TextHighlightLine {
  /// Creates the part of a highlight on one line.
  const TextHighlightLine({
    required this.rect,
    required this.line,
    required this.baseline,
  });

  /// The highlighted part.
  final Rect rect;

  /// The whole line.
  final Rect line;

  /// The baseline of the line.
  final double baseline;

  /// How much further the highlighted part reaches on either side at [scale].
  double growth(double scale) => rect.width * (scale - 1) / 2;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TextHighlightLine &&
          other.rect == rect &&
          other.line == line &&
          other.baseline == baseline;

  @override
  int get hashCode => Object.hash(rect, line, baseline);
}
