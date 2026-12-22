import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '/core/models/layers/text_highlight_style.dart';
import 'text_curve.dart';

/// Where a highlighted part of a laid out text lies and how it is drawn, in
/// the coordinates of the text.
@immutable
class TextHighlightPlacement {
  const TextHighlightPlacement._({
    required this.style,
    required this.lines,
    required this.scale,
    required this.textSize,
    required this.anchor,
    required this.curve,
  });

  /// Places [range] of the text [painter] laid out, or returns `null` when it
  /// covers nothing that shows.
  ///
  /// The highlight is drawn at the scale of [style], or as much of it as
  /// keeps its line, or the highlight itself when it is drawn alone, within
  /// [maxWidth] around the middle of the text. What is drawn up to [margin]
  /// around the highlight grows with it, and [maxWidth] leaves room for that
  /// much at either end.
  ///
  /// Without [canResize] it keeps the size of the text around it. Text bent
  /// along [curve] makes room for it evenly on both sides, whatever its
  /// alignment, and only as far as its ends stay apart on the circle.
  static TextHighlightPlacement? create(
    TextPainter painter, {
    required TextRange range,
    required TextHighlightStyle style,
    double maxWidth = double.infinity,
    double margin = 0,
    bool canResize = true,
    TextCurve? curve,
  }) {
    if (!range.isValid || range.isCollapsed) return null;
    final boxes = painter.getBoxesForSelection(
      TextSelection(baseOffset: range.start, extentOffset: range.end),
    );
    if (boxes.isEmpty) return null;

    final lines = <TextHighlightLine>[];
    for (final (index, metrics) in painter.computeLineMetrics().indexed) {
      final line = Rect.fromLTRB(
        metrics.left,
        metrics.baseline - metrics.ascent,
        metrics.left + metrics.width,
        metrics.baseline + metrics.descent,
      );
      Rect? rect;
      for (final box in boxes) {
        final centerY = (box.top + box.bottom) / 2;
        // The space a line wraps at lies past its end.
        final left = max(box.left, line.left);
        final right = min(box.right, line.right);
        if (right <= left || centerY < line.top || centerY > line.bottom) {
          continue;
        }
        final part = Rect.fromLTRB(left, box.top, right, box.bottom);
        rect = rect?.expandToInclude(part) ?? part;
      }
      if (rect == null) continue;
      lines.add(
        TextHighlightLine(
          index: index,
          rect: rect,
          line: line,
          baseline: metrics.baseline,
        ),
      );
    }
    if (lines.isEmpty) return null;

    final isAlone = style.visibility == TextHighlightVisibility.onlyHighlight;
    final anchor = curve == null ? _anchorOf(painter) : 0;
    var scale = isAlone || canResize ? style.scale : 1.0;
    if (scale > 1) {
      final center = curve?.centerX ?? painter.width / 2;
      for (final line in lines) {
        final room = curve == null
            ? maxWidth
            : min(maxWidth, 2 * pi * curve.radius - line.rect.height / 2);
        final free = isAlone
            ? room - line.rect.width
            : _freeWidth(line.line, center, room, anchor);
        // Text as wide as it may be stays as it is.
        final limit = 1 + max(0.0, free) / (line.rect.width + margin * 2);
        scale = min(scale, limit);
      }
    }
    return TextHighlightPlacement._(
      style: style,
      lines: lines,
      scale: scale,
      textSize: painter.size,
      anchor: anchor,
      curve: curve,
    );
  }

  /// How much wider [line] may get when it keeps the end [anchor] stands for,
  /// within [maxWidth] around [center].
  static double _freeWidth(
    Rect line,
    double center,
    double maxWidth,
    int anchor,
  ) {
    final left = maxWidth / 2 - (center - line.left);
    final right = maxWidth / 2 - (line.right - center);
    return switch (anchor) {
      -1 => right,
      1 => left,
      _ => min(left, right) * 2,
    };
  }

  static int _anchorOf(TextPainter painter) {
    final isLtr = painter.textDirection != TextDirection.rtl;
    return switch (painter.textAlign) {
      TextAlign.left => -1,
      TextAlign.right => 1,
      // Justified text starts its last line like this.
      TextAlign.start || TextAlign.justify => isLtr ? -1 : 1,
      TextAlign.end => isLtr ? 1 : -1,
      TextAlign.center => 0,
    };
  }

  /// How the highlight stands out.
  final TextHighlightStyle style;

  /// The parts of the highlight on each line it runs over.
  final List<TextHighlightLine> lines;

  /// The scale the highlight is drawn at.
  final double scale;

  /// The size of the whole text.
  final Size textSize;

  /// The side a line keeps when it makes room for the highlight, the one the
  /// text is aligned to: `-1` for its left end, `1` for its right end, and `0`
  /// when it grows from its middle.
  final int anchor;

  /// The curve the text is bent along, or `null` when it is straight.
  final TextCurve? curve;

  /// Whether the highlight is drawn alone in the center of the text.
  bool get isAlone => style.visibility == TextHighlightVisibility.onlyHighlight;

  /// Whether the highlight is drawn in another size among the rest of the
  /// text, which moves apart for it.
  bool get resizesAmongText => !isAlone && scale != 1;

  /// The box around the whole highlight.
  Rect get bounds => _around(lines.map((line) => line.rect));

  static Rect _around(Iterable<Rect> rects) =>
      rects.reduce((bounds, rect) => bounds.expandToInclude(rect));

  /// How much further the ends of [line] lie apart, at each end when it grows
  /// from its middle.
  double _growthOf(TextHighlightLine line) => line.rect.width * (scale - 1) / 2;

  /// How far the middle of [line] moves so it keeps the end it is aligned to.
  double _shiftOf(TextHighlightLine line) => -anchor * _growthOf(line);

  /// The part of [line] from [left] to [right], which holds the highlight,
  /// once it made room for it.
  ({double left, double right}) grow(
    TextHighlightLine line, {
    required double left,
    required double right,
  }) {
    final growth = _growthOf(line);
    final shift = _shiftOf(line);
    return (left: left - growth + shift, right: right + growth + shift);
  }

  /// Whether a line the highlight shares with other text no longer fits
  /// [maxWidth], with what is drawn up to [margin] around the highlight, and
  /// how much narrower than that the text has to wrap to make room for it.
  ({double growth, bool overflows}) growthWithin(
    double maxWidth, {
    double margin = 0,
  }) {
    var growth = 0.0;
    var overflows = false;
    for (final line in lines) {
      // Wrapping makes no room for a highlight that has a line of its own.
      if (line.rect.width >= line.line.width) continue;
      final added = (line.rect.width + margin * 2) * (scale - 1);
      // A line that keeps one end gets all of it at the other, while the
      // text stays in the middle.
      growth = max(growth, anchor == 0 ? added : added * 2);
      overflows |=
          added > _freeWidth(line.line, textSize.width / 2, maxWidth, anchor);
    }
    return (growth: growth, overflows: overflows);
  }

  /// How far what is drawn reaches past [room] on each axis while the
  /// highlight stands out.
  ///
  /// The middle of the text is [center]. Its lines keep [padding] around
  /// them, which a background fills, and the outline, [outlineWidth] wide, and
  /// the shadows reach [effects] past the letters.
  Offset reachPast(
    Rect room, {
    required Offset center,
    required Offset padding,
    required Offset effects,
    required double outlineWidth,
  }) {
    var around = padding;
    if (style.boxColor != null) {
      final box = lines.map((line) => line.rect.height).reduce(max);
      around = Offset(
        max(padding.dx, box * boxPadding * _markScale),
        padding.dy,
      );
    }

    Rect drawn;
    if (isAlone) {
      final alone = curve == null
          ? _inflate(bounds, around)
          : _uprightBounds(around);
      final size = _inflate(alone, effects).size * scale;
      drawn = Rect.fromCenter(
        center: center,
        width: size.width,
        height: size.height,
      );
    } else {
      final grown = _around(
        lines.map((line) {
          final (:left, :right) = grow(
            line,
            left: line.line.left,
            right: line.line.right,
          );
          final height = line.rect.height * (scale - 1) / 2;
          final rect = _inflate(
            Rect.fromLTRB(
              left,
              min(line.line.top, line.rect.top - height),
              right,
              max(line.line.bottom, line.rect.bottom + height),
            ),
            around,
          );
          return curve?.warp(Path()..addRect(rect)).getBounds() ?? rect;
        }),
      );
      // The outline of the highlight grows with it.
      final outline = max(0.0, outlineWidth * (scale - 1));
      drawn = _inflate(grown, effects + Offset(outline, outline));
    }
    return Offset(
      [0.0, room.left - drawn.left, drawn.right - room.right].reduce(max),
      [0.0, room.top - drawn.top, drawn.bottom - room.bottom].reduce(max),
    );
  }

  static Rect _inflate(Rect rect, Offset by) => Rect.fromLTRB(
    rect.left - by.dx,
    rect.top - by.dy,
    rect.right + by.dx,
    rect.bottom + by.dy,
  );

  /// Turns the highlight from where it stands on [curve] so its middle is
  /// upright.
  Matrix4 get _upright {
    final curve = this.curve!;
    final middle = bounds.center;
    final pivot = curve.map(middle);
    return Matrix4.translationValues(pivot.dx, pivot.dy, 0)
      ..rotateZ(-curve.angleAt(middle.dx))
      ..multiply(Matrix4.translationValues(-pivot.dx, -pivot.dy, 0));
  }

  /// The box around the highlight, with [padding] around its lines, bent along
  /// [curve] and turned [_upright].
  Rect _uprightBounds([Offset padding = Offset.zero]) {
    final path = Path();
    for (final line in lines) {
      path.addRect(_inflate(line.rect, padding));
    }
    return curve!.warp(path).transform(_upright.storage).getBounds();
  }

  /// Moves [canvas], which stands at the text, so the highlight is drawn at
  /// its scale with its middle at [center]; upright, when the text is bent.
  void moveToCenter(Canvas canvas, Offset center) {
    final from = (curve == null ? bounds : _uprightBounds()).center;
    canvas
      ..translate(center.dx, center.dy)
      ..scale(scale)
      ..translate(-from.dx, -from.dy);
    if (curve != null) canvas.transform(_upright.storage);
  }

  /// The line of the highlight that [piece] stands on, if any.
  TextHighlightLine? _lineOf(TextCurvePiece piece) {
    for (final line in lines) {
      if (line.index == piece.line.lineNumber) return line;
    }
    return null;
  }

  /// Whether [piece] stands in the highlight.
  bool holds(TextCurvePiece piece) {
    final line = _lineOf(piece);
    if (line == null) return false;
    final x = piece.rect.center.dx;
    return x >= line.rect.left && x <= line.rect.right;
  }

  /// Moves [canvas], on which [piece] stands where the text has it, so the
  /// highlight is drawn at its scale and the rest of its lines makes room for
  /// it.
  void placeLetter(Canvas canvas, TextCurvePiece piece) {
    final line = _lineOf(piece);
    if (line == null) return;
    final pivot = piece.pivot;
    final isHighlighted = holds(piece);
    final Offset target;
    if (isHighlighted) {
      target = _placed(line, pivot);
    } else {
      final growth = _growthOf(line);
      final aside = pivot.dx < line.rect.center.dx ? -growth : growth;
      target = pivot.translate(aside + _shiftOf(line), 0);
    }
    curve?.moveCanvas(canvas, from: pivot, to: target);
    canvas.translate(target.dx, target.dy);
    if (isHighlighted) canvas.scale(scale);
    canvas.translate(-pivot.dx, -pivot.dy);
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
              rect.left - height * boxPadding,
              rect.top,
              rect.right + height * boxPadding,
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

  /// Where [point] of the highlight on [line] lies at [scale] among the text.
  Offset _placed(TextHighlightLine line, Offset point) {
    final center = line.rect.center;
    return center.translate(_shiftOf(line), 0) + (point - center) * scale;
  }

  Rect _sized(TextHighlightLine line, Rect mark) => resizesAmongText
      ? Rect.fromPoints(
          _placed(line, mark.topLeft),
          _placed(line, mark.bottomRight),
        )
      : mark;

  /// How far the box reaches past the highlight at either end, as a share of
  /// the height of a line.
  static const double boxPadding = 0.12;

  /// The other measures of the marks, as shares of the height of a line.
  static const double _boxRadius = 0.18;
  static const double _underlineThickness = 0.11;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TextHighlightPlacement &&
          other.style == style &&
          other.scale == scale &&
          other.textSize == textSize &&
          other.anchor == anchor &&
          other.curve == curve &&
          listEquals(other.lines, lines);

  @override
  int get hashCode =>
      Object.hash(style, scale, textSize, anchor, curve, Object.hashAll(lines));
}

/// The part of a highlight on one line of the text.
@immutable
class TextHighlightLine {
  /// Creates the part of a highlight on one line.
  const TextHighlightLine({
    required this.index,
    required this.rect,
    required this.line,
    required this.baseline,
  });

  /// Where the line stands among the lines of the text, from `0`.
  final int index;

  /// The highlighted part.
  final Rect rect;

  /// The whole line.
  final Rect line;

  /// The baseline of the line.
  final double baseline;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TextHighlightLine &&
          other.index == index &&
          other.rect == rect &&
          other.line == line &&
          other.baseline == baseline;

  @override
  int get hashCode => Object.hash(index, rect, line, baseline);
}
