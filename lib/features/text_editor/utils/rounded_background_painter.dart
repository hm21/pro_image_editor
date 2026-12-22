import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '/core/models/layers/text_layer_effect.dart';
import '/core/models/layers/text_layer_effect_content.dart';
import '/core/models/layers/text_layer_glass.dart';
import '../models/line_metrics_model.dart';
import 'scaled_text_lines.dart';
import 'text_curve.dart';
import 'text_highlight_placement.dart';

/// A [CustomPainter] that paints text with a rounded background, optional
/// padding, and an optional cursor indicator.
///
/// This painter is useful for rendering styled text with enhanced visual
/// elements such as rounded corners, background color, and hit-testing
/// support. It can also reserve space for a cursor, making it suitable for
/// both static and interactive text UIs.
class RoundedBackgroundTextPainter extends CustomPainter {
  /// Creates a [RoundedBackgroundTextPainter] that paints text with a rounded
  /// background.
  RoundedBackgroundTextPainter({
    required this.backgroundColor,
    required this.painter,
    this.innerRadius = 8.0,
    this.outerRadius = 10.0,
    required this.onHitTestResult,
    required this.textAlign,
    required this.textDirection,
    required this.hitBoxCorrectionOffset,
    this.cursorWidth = 0.0,
    this.outlinePainter,
    this.outlineWidth = 0,
    this.outlineColor = const Color(0xFF000000),
    this.silhouettePainters = const [],
    this.silhouetteShadows = const [],
    this.visibleRange,
    this.highlight,
    this.boxSize,
    this.clipToBox = true,
    this.effectSpace = Offset.zero,
    this.scaledText = const {},
    this.curve,
    this.curvedText = const {},
    this.curvedBounds,
    this.slices = const [],
    this.effectPaint,
    this.pieces = const [],
    this.createLetters,
    this.lettersKey,
  });

  /// Callback function triggered with the result of a hit test on the text
  /// area.
  final Function(bool hasHit)? onHitTestResult;

  /// The background color used to paint the rounded background behind the text.
  final Color backgroundColor;

  /// The [TextPainter] used to layout and paint the text.
  final TextPainter painter;

  /// Determines how the text should be aligned horizontally.
  final TextAlign textAlign;

  /// The text direction used to resolve [TextAlign.start] and [TextAlign.end].
  final TextDirection textDirection;

  /// The width of the text cursor (if shown).
  final double cursorWidth;

  /// The radius used for rounding the corners of the inner background shape.
  final double innerRadius;

  /// The radius used for rounding the corners of the outer background shape.
  final double outerRadius;

  /// An offset used to correct the position of the hitbox.
  final Offset hitBoxCorrectionOffset;

  /// Paints the outline of the glyphs underneath [painter], or `null` when
  /// the text has no outline.
  final TextPainter? outlinePainter;

  /// The outline thickness [outlinePainter] was built with; compared to
  /// decide on a repaint, since its stroke paint has no value equality.
  final double outlineWidth;

  /// The outline color [outlinePainter] was built with.
  final Color outlineColor;

  /// Opaque passes that together form the outlined glyphs, used as the shape
  /// that casts each of [silhouetteShadows].
  final List<TextPainter> silhouettePainters;

  /// Shadows cast by the outlined glyphs. The text style of an outlined text
  /// carries none itself, since a text shadow only follows the bare glyphs.
  final List<Shadow> silhouetteShadows;

  /// The part of the text that is drawn, in UTF-16 code units, or `null` when
  /// all of it is.
  ///
  /// The background then only covers that part, so it grows with a text that
  /// types itself out: a line ends at its last drawn glyph and a line with
  /// none gets no background. Hit testing still covers the whole text, so the
  /// layer can be picked before its text has appeared.
  final TextRange? visibleRange;

  /// The part of the text that stands out, such as the word of a caption that
  /// is being spoken, or `null` for none.
  ///
  /// Its marks are drawn between the shadows and the glyphs. One that is
  /// larger than the rest of the text is drawn letter by letter, so it needs
  /// [createLetters] and otherwise keeps the size of the text.
  final TextHighlightPlacement? highlight;

  /// The size of the fixed box the text is laid out in, or `null` when the
  /// background follows the lines.
  ///
  /// The background then fills the box as one rectangle, the text is clipped
  /// to the box unless [clipToBox] is `false`, and a hit anywhere in the box
  /// counts.
  final Size? boxSize;

  /// Whether text past [boxSize] is cut off at the box, which
  /// [TextLayerBoxOverflow.visible] turns off.
  final bool clipToBox;

  /// How far the outline and the shadows paint beyond the glyphs on each
  /// axis, which a capture of text drawn past its box (see [clipToBox])
  /// makes room for.
  final Offset effectSpace;

  /// Draws the glyphs of the text painters it holds in place of those
  /// painters, for text large enough to be drawn from a smaller font (see
  /// [ScaledTextLines]). Layout, background and hit testing still read the
  /// painters themselves.
  final Map<TextPainter, ScaledTextLines> scaledText;

  /// Bends the text into an arc, or `null` for straight text.
  ///
  /// The background is bent along with it and [curvedText] draws the
  /// glyphs. Everything is then measured in the coordinates of the curve,
  /// which [hitBoxCorrectionOffset] moves into the widget, and hit testing
  /// reads the bent background.
  final TextCurve? curve;

  /// Draws the glyphs of the text painters it holds, placed on [curve], in
  /// place of those painters. Layout and the background still read the
  /// painters themselves.
  final Map<TextPainter, CurvedTextRuns> curvedText;

  /// The box around the glyphs placed on [curve], in its coordinates, which
  /// the shadows are drawn within.
  final Rect? curvedBounds;

  /// The letters of the whole text, hidden ones included, for an
  /// [effectPaint] that draws it from its parts; empty for a text that cannot
  /// be taken apart.
  final List<TextCurvePiece> pieces;

  /// Copies the drawn letters of the text painters it holds, one by one, for
  /// an [effectPaint] that draws them on their own; `null` for a text that
  /// cannot be taken apart. Called once, when the effect first asks for them.
  final Map<TextPainter, CurvedTextRuns> Function()? createLetters;

  /// What the letters of [createLetters] are made of, or `null` to never share
  /// them. A painter that takes over from one with an equal key takes its
  /// letters as well while they stand in the same places, so a look that moves
  /// the letters of a text copies them once rather than for every frame.
  final Object? lettersKey;

  /// The letters [createLetters] copied, see [disposeLetters].
  Map<TextPainter, CurvedTextRuns>? _letters;

  /// The passes the letters are copied from, in a fixed order.
  List<TextPainter> get _passes => [
    painter,
    ?outlinePainter,
    ...silhouettePainters,
  ];

  bool _standsAs(RoundedBackgroundTextPainter old) {
    if (pieces.length != old.pieces.length) return false;
    for (final (index, piece) in pieces.indexed) {
      final other = old.pieces[index];
      if (piece.start != other.start ||
          piece.rect != other.rect ||
          piece.line.baseline != other.line.baseline) {
        return false;
      }
    }
    return true;
  }

  /// The letters copied so far, or `null` before an effect asked for them.
  @visibleForTesting
  Map<TextPainter, CurvedTextRuns>? get copiedLetters => _letters;

  /// Takes the letters [old] copied when they are those of this text.
  void _takeLetters(RoundedBackgroundTextPainter old) {
    final letters = old._letters;
    if (_letters != null ||
        letters == null ||
        lettersKey == null ||
        lettersKey != old.lettersKey ||
        !_standsAs(old)) {
      return;
    }
    _letters = {
      for (final (index, pass) in old._passes.indexed)
        _passes[index]: letters[pass]!,
    };
  }

  /// Releases the letters copied for an effect, except those [curvedText]
  /// holds as well.
  void disposeLetters() {
    final letters = _letters;
    _letters = null;
    if (letters == null || identical(letters, curvedText)) return;
    for (final runs in letters.values) {
      runs.dispose();
    }
  }

  /// Draws the glyphs of [textPainter] at [offset].
  void _paintText(Canvas canvas, TextPainter textPainter, Offset offset) {
    final curved = curvedText[textPainter];
    if (curved != null) {
      curved.paint(canvas, offset);
      return;
    }
    final scaled = scaledText[textPainter];
    if (scaled != null) {
      scaled.paint(canvas, offset);
    } else {
      textPainter.paint(canvas, offset);
    }
  }

  /// The background behind the drawn text, or behind all of it when
  /// [revealedOnly] is `false` (see [visibleRange]), bent along [curve].
  Path _backgroundPath({bool revealedOnly = true}) {
    final path = _buildBackgroundPath(revealedOnly: revealedOnly);
    return curve?.warp(path) ?? path;
  }

  /// The box around the background of the whole text, bent along [curve].
  ///
  /// Hit testing reads that background, so a widget that wants to be hit
  /// wherever its background would be makes room for it.
  Rect get backgroundBounds => _backgroundPath(revealedOnly: false).getBounds();

  /// The background behind the drawn text, or behind all of it when
  /// [revealedOnly] is `false` (see [visibleRange]).
  Path _buildBackgroundPath({bool revealedOnly = true}) {
    final metrics = painter.computeLineMetrics();
    if (metrics.isEmpty) return Path();

    final path = Path();
    final cornerPath = Path();

    final bool isLeftAlign =
        textAlign == TextAlign.left ||
        (textAlign == TextAlign.start && textDirection == TextDirection.ltr);
    final bool isRightAlign =
        textAlign == TextAlign.right ||
        (textAlign == TextAlign.end && textDirection == TextDirection.rtl);
    final bool isCenterAlign =
        textAlign == TextAlign.center || textAlign == TextAlign.justify;

    final helpers = metrics.map((lineMetric) {
      return LineMetricsModel(
        metrics: lineMetric,
        length: metrics.length,
        textAlign: textAlign,
        cursorWidth: cursorWidth,
      );
    }).toList();

    // Lines cut back to the part of them that is drawn; they end at that part
    // whatever the alignment.
    final visible = visibleRange;
    final cutLines = revealedOnly && visible != null
        ? _cutToVisible(helpers, visible)
        : const <int>{};

    double? firstMaximalWidth;

    final firstLine = helpers.first;
    final double paddingHorizontal = firstLine.rawHeight * 0.3;
    final double paddingVertical = firstLine.rawHeight * 0.1;
    final double radius = firstLine.innerRadius(innerRadius);

    for (int index = 0; index < helpers.length; index++) {
      final info = helpers[index];
      if (info.isEmpty) continue;

      final bool hasNoLineBefore = index == 0 || helpers[index - 1].isEmpty;
      final bool hasNoLineAfter =
          index == helpers.length - 1 || helpers[index + 1].isEmpty;

      if (!hasNoLineAfter && !info.isOverriden) {
        _connectSimilarLineWidth(
          isCenterAlign: isCenterAlign,
          info: info,
          radius: radius,
          index: index,
          helpers: helpers,
        );
      }

      bool roundTopRight =
          (!isRightAlign || hasNoLineBefore) && info.roundTopRight;
      bool roundTopLeft =
          (!isLeftAlign || hasNoLineBefore) && info.roundTopLeft;
      bool roundBottomRight =
          (!isRightAlign || hasNoLineAfter) && info.roundBottomRight;
      bool roundBottomLeft =
          (!isLeftAlign || hasNoLineAfter) && info.roundBottomLeft;

      final double startX = info.startX - paddingHorizontal;
      late final double endX;
      if (isRightAlign && !cutLines.contains(index)) {
        firstMaximalWidth ??= info.endX + paddingHorizontal;
        endX = firstMaximalWidth;
      } else {
        endX = info.endX + paddingHorizontal;
      }

      final double startY = info.startY - paddingVertical;
      final double endY = info.endY + paddingVertical;

      _drawBackgroundRectangle(
        path: path,
        startX: startX,
        startY: startY,
        endX: endX,
        endY: endY,
        radius: radius,
        roundTopRight: roundTopRight,
        roundTopLeft: roundTopLeft,
        roundBottomRight: roundBottomRight,
        roundBottomLeft: roundBottomLeft,
      );
      if (hasNoLineBefore) continue;

      if (!isLeftAlign) {
        _createInnerRoundingLeft(
          path: cornerPath,
          info: info,
          paddingHorizontal: paddingHorizontal,
          paddingVertical: paddingVertical,
          startY: startY,
          radius: radius,
          index: index,
          helpers: helpers,
        );
      }
      if (!isRightAlign) {
        _createInnerRoundingRight(
          path: cornerPath,
          info: info,
          paddingHorizontal: paddingHorizontal,
          paddingVertical: paddingVertical,
          startY: startY,
          radius: radius,
          index: index,
          helpers: helpers,
        );
      }
    }

    return Path.combine(PathOperation.union, path, cornerPath);
  }

  /// Narrows every line of [helpers] to the glyphs in [visible], and empties a
  /// line with none, so it draws no background. Returns the indices of the
  /// lines that were narrowed.
  Set<int> _cutToVisible(List<LineMetricsModel> helpers, TextRange visible) {
    final boxes = visible.isCollapsed
        ? const <TextBox>[]
        : painter.getBoxesForSelection(
            TextSelection(baseOffset: visible.start, extentOffset: visible.end),
          );
    final cut = <int>{};
    for (var i = 0; i < helpers.length; i++) {
      final line = helpers[i];
      double? left;
      double? right;
      for (final box in boxes) {
        final centerY = (box.top + box.bottom) / 2;
        if (centerY < line.startY || centerY > line.endY) continue;
        left = left == null ? box.left : min(left, box.left);
        right = right == null ? box.right : max(right, box.right);
      }
      if (left == null || right == null) {
        line.overrideWidth = 0;
        continue;
      }
      // A line drawn in full keeps its own metrics.
      const tolerance = 0.5;
      if (left <= line.startX + tolerance && right >= line.endX - tolerance) {
        continue;
      }
      line
        ..overrideX = left
        ..overrideWidth = right - left;
      cut.add(i);
    }
    return cut;
  }

  void _connectSimilarLineWidth({
    required bool isCenterAlign,
    required LineMetricsModel info,
    required double radius,
    required int index,
    required List<LineMetricsModel> helpers,
  }) {
    final maxLineDifference = radius * (isCenterAlign ? 4 : 2);

    bool shouldConnect(int index) {
      if (index >= helpers.length - 1) return false;

      final currentLine = helpers[index];
      final nextLine = helpers[index + 1];

      /// Check first if it's necessary to calculate the minimum width
      double lineDifference = currentLine.rawWidth - nextLine.rawWidth;
      bool shouldConnect = lineDifference.abs() < maxLineDifference;
      return shouldConnect;
    }

    if (!shouldConnect(index)) return;

    double minimumWidth = info.rawWidth;
    double minimumX = info.x;
    int endIndex = index;

    /// Find the minimum required width
    for (var i = index; i < helpers.length; i++) {
      final helper = helpers[i];
      if (helper.rawWidth > minimumWidth) {
        minimumWidth = helper.rawWidth;
        minimumX = helper.x;
      }
      if (!shouldConnect(i)) {
        endIndex = i;
        break;
      }
    }

    /// Apply changes
    for (var i = index; i <= endIndex; i++) {
      helpers[i]
        ..overrideX = minimumX
        ..overrideWidth = minimumWidth;

      if (i == index) {
        helpers[i]
          ..roundBottomLeft = false
          ..roundBottomRight = false;
      }
      if (i == endIndex) {
        helpers[i]
          ..roundTopLeft = false
          ..roundTopRight = false;
      }
    }
  }

  double _calculateAdaptiveRadius({
    required LineMetricsModel info,
    required int index,
    required double radius,
    required List<LineMetricsModel> helpers,
  }) {
    final lineBefore = helpers[index - 1];

    double lineDifference = (info.rawWidth - lineBefore.rawWidth).abs();

    if (textAlign == TextAlign.center) {
      lineDifference /= 4;
    } else {
      lineDifference /= 2;
    }

    return min(radius, lineDifference);
  }

  void _drawInnerRoundingPath({
    required Path path,
    required Offset from,
    required double lineToX,
    required Offset arcEnd,
    required double radius,
    required bool clockwise,
  }) {
    final radiusC = Radius.circular(radius);

    path
      ..moveTo(from.dx, from.dy)
      ..lineTo(lineToX, from.dy)
      ..arcToPoint(arcEnd, radius: radiusC, clockwise: clockwise)
      ..moveTo(from.dx, from.dy)
      ..lineTo(lineToX, from.dy)
      ..arcToPoint(
        arcEnd,
        radius: radiusC,
        clockwise: clockwise,
        largeArc: true,
      )
      ..close();
  }

  void _createInnerRoundingLeft({
    required Path path,
    required LineMetricsModel info,
    required double paddingHorizontal,
    required double paddingVertical,
    required double startY,
    required double radius,
    required int index,
    required List<LineMetricsModel> helpers,
  }) {
    final lineBefore = helpers[index - 1];
    if (lineBefore.isEmpty) return;

    final beforeStartX = lineBefore.startX - paddingHorizontal;
    final beforeY = lineBefore.endY + paddingVertical;
    final startX = info.startX - paddingHorizontal;
    final r = _calculateAdaptiveRadius(
      info: info,
      index: index,
      radius: radius,
      helpers: helpers,
    );

    if (info.rawWidth > lineBefore.rawWidth) {
      _drawInnerRoundingPath(
        path: path,
        from: Offset(beforeStartX, startY),
        lineToX: beforeStartX - r,
        arcEnd: Offset(beforeStartX, startY - r),
        radius: r,
        clockwise: false,
      );
    } else {
      _drawInnerRoundingPath(
        path: path,
        from: Offset(startX, beforeY),
        lineToX: startX - r,
        arcEnd: Offset(startX, beforeY + r),
        radius: r,
        clockwise: true,
      );
    }
  }

  void _createInnerRoundingRight({
    required Path path,
    required LineMetricsModel info,
    required double paddingHorizontal,
    required double paddingVertical,
    required double startY,
    required double radius,
    required int index,
    required List<LineMetricsModel> helpers,
  }) {
    final lineBefore = helpers[index - 1];
    if (lineBefore.isEmpty) return;

    final beforeEndX = lineBefore.endX + paddingHorizontal;
    final beforeY = lineBefore.endY + paddingVertical;
    final endX = info.endX + paddingHorizontal;
    final r = _calculateAdaptiveRadius(
      info: info,
      index: index,
      radius: radius,
      helpers: helpers,
    );

    if (info.rawWidth > lineBefore.rawWidth) {
      _drawInnerRoundingPath(
        path: path,
        from: Offset(beforeEndX, startY),
        lineToX: beforeEndX + r,
        arcEnd: Offset(beforeEndX, startY - r),
        radius: r,
        clockwise: true,
      );
    } else {
      _drawInnerRoundingPath(
        path: path,
        from: Offset(endX, beforeY),
        lineToX: endX + r,
        arcEnd: Offset(endX, beforeY + r),
        radius: r,
        clockwise: false,
      );
    }
  }

  void _drawBackgroundRectangle({
    required Path path,
    required double startX,
    required double startY,
    required double endX,
    required double endY,
    required double radius,
    required bool roundTopRight,
    required bool roundTopLeft,
    required bool roundBottomRight,
    required bool roundBottomLeft,
  }) {
    path
      ..moveTo(startX + (roundTopLeft ? radius : 0), startY)
      /// Top-Right edge
      ..lineTo(endX - radius, startY);
    if (roundTopRight) {
      path.arcToPoint(
        Offset(endX, startY + radius),
        radius: Radius.circular(radius),
      );
    } else {
      path.lineTo(endX, startY);
    }

    /// Bottom-Right edge
    path.lineTo(endX, endY - (roundBottomRight ? radius : 0));
    if (roundBottomRight) {
      path.arcToPoint(
        Offset(endX - radius, endY),
        radius: Radius.circular(radius),
      );
    } else {
      path.lineTo(endX - radius, endY);
    }

    /// Bottom edge
    path.lineTo(startX + (roundBottomLeft ? radius : 0), endY);
    if (roundBottomLeft) {
      path.arcToPoint(
        Offset(startX, endY - radius),
        radius: Radius.circular(radius),
      );
    } else {
      path.lineTo(startX, endY);
    }

    /// Left edge
    path.lineTo(startX, startY + (roundTopLeft ? radius : 0));
    if (roundTopLeft) {
      path.arcToPoint(
        Offset(startX + radius, startY),
        radius: Radius.circular(radius),
      );
    } else {
      path.lineTo(startX, startY);
    }

    path.close();
  }

  /// Horizontal bands of everything this paints, drawn shifted sideways,
  /// such as by a glitch; empty to paint it whole. See
  /// `RoundedBackgroundText.effectSlices`.
  final List<TextLayerEffectSlice> slices;

  /// An effect that draws the text itself, such as an app's look, or `null`
  /// to draw it as usual. See `RoundedBackgroundText.effectPaint`.
  final TextLayerEffectPaint? effectPaint;

  @override
  void paint(Canvas canvas, Size size) {
    // The background follows a highlight that is drawn on its own, except for
    // a box, which stays where it is.
    if (boxSize == null) _moveToLoneHighlight(canvas, hitBoxCorrectionOffset);
    final effectPaint = this.effectPaint;
    if (effectPaint != null && effectPaint.effect.paintsContent) {
      effectPaint.paintContent(canvas, size, _PainterContent(this));
      return;
    }
    if (effectPaint != null && effectPaint.effect.paintsText) {
      // The text moves the canvas to where it sits; the effect may draw it
      // again, or draw more, where it left the canvas.
      effectPaint.paint(canvas, size, (canvas) {
        canvas.save();
        _paintSlices(canvas, size);
        canvas.restore();
      });
      return;
    }
    _paintSlices(canvas, size);
  }

  /// Fills [canvas] with the map that tells where the text is glass, for the
  /// shader that bends the picture beneath it: opaque black, the shape of the
  /// letters in red and how thick they are in green, which is their shape
  /// blurred by the bevel of [glass].
  ///
  /// [paintMask] draws the mask the text shows through. It cuts the glass off
  /// without giving it an edge there.
  void paintGlassMap(
    Canvas canvas,
    TextLayerGlass glass, {
    void Function(Canvas canvas)? paintMask,
  }) {
    final content = _PainterContent(this);
    Paint channel(Color color) => Paint()
      ..colorFilter = ColorFilter.mode(color, BlendMode.srcIn)
      ..blendMode = BlendMode.plus;

    canvas
      ..drawColor(const Color(0xFF000000), BlendMode.src)
      ..saveLayer(null, channel(const Color(0xFFFF0000)));
    content.paintGlyphs(canvas);
    if (paintMask != null) {
      canvas.saveLayer(null, Paint()..blendMode = BlendMode.dstIn);
      paintMask(canvas);
      canvas.restore();
    }
    canvas
      ..restore()
      ..saveLayer(
        null,
        channel(const Color(0xFF00FF00))
          ..imageFilter = ui.ImageFilter.blur(
            sigmaX: glass.bevel,
            sigmaY: glass.bevel,
            tileMode: TileMode.decal,
          ),
      );
    content.paintGlyphs(canvas);
    canvas.restore();
  }

  /// The part of the text of [size] that [paintGlassMap] draws anything in.
  Rect glassBounds(Size size, TextLayerGlass glass) => (Offset.zero & size)
      .expandToInclude(_PainterContent(this).bounds)
      .inflate(glass.bevel * 3);

  /// Paints everything, in the bands of [slices] when there are any.
  void _paintSlices(Canvas canvas, Size size) {
    if (slices.isEmpty) {
      _paintContent(canvas, size);
      return;
    }
    // A band is cut only where it meets the next one. The outer bands reach
    // on past the bounds, so whatever paints there, such as the lines a box
    // shows past itself, still shows; and nothing is cut at the sides.
    const unbounded = Rect.largest;
    for (final slice in slices) {
      canvas
        ..save()
        ..clipRect(
          Rect.fromLTRB(
            unbounded.left,
            slice.top <= 0 ? unbounded.top : slice.top * size.height,
            unbounded.right,
            slice.bottom >= 1 ? unbounded.bottom : slice.bottom * size.height,
          ),
        )
        ..translate(slice.dx, 0);
      _paintContent(canvas, size);
      canvas.restore();
    }
  }

  void _paintContent(Canvas canvas, Size size) {
    final painter = Paint()..color = backgroundColor;

    if (boxSize case final boxSize?) {
      final box = Offset.zero & boxSize;
      canvas.save();
      if (clipToBox) canvas.clipRect(box);
      canvas
        ..drawRect(box, painter)
        ..translate(hitBoxCorrectionOffset.dx, hitBoxCorrectionOffset.dy);
      _moveToLoneHighlight(canvas, Offset.zero);
      _paintGlyphs(canvas);
      canvas.restore();
      return;
    }

    final background = _backgroundPath();
    // Only the background of the whole text serves hit testing.
    if (visibleRange == null) _cachedPath = background;
    canvas
      ..translate(hitBoxCorrectionOffset.dx, hitBoxCorrectionOffset.dy)
      ..drawPath(background, painter);
    _paintGlyphs(canvas);
  }

  /// Moves [canvas] so a [highlight] that is drawn on its own shows in the
  /// center of the text, which stands at [offset] on it.
  void _moveToLoneHighlight(Canvas canvas, Offset offset) {
    final highlight = this.highlight;
    if (highlight == null || !highlight.isAlone) return;
    canvas.translate(offset.dx, offset.dy);
    highlight.moveToCenter(canvas);
    canvas.translate(-offset.dx, -offset.dy);
  }

  /// Draws the text with the marks of [highlight] onto [canvas], which stands
  /// at the text.
  void _paintGlyphs(Canvas canvas) {
    final highlight = this.highlight;
    if (highlight != null &&
        highlight.resizesAmongText &&
        createLetters != null) {
      _paintResizedHighlight(canvas, highlight);
      return;
    }
    _paintSilhouetteShadows(canvas);
    _paintHighlightMarks(canvas);
    if (outlinePainter case final outline?) {
      _paintText(canvas, outline, Offset.zero);
    }
    _paintText(canvas, painter, Offset.zero);
  }

  /// Draws the box and the line of [highlight], bent along [curve].
  void _paintHighlightMarks(Canvas canvas) {
    final highlight = this.highlight;
    if (highlight == null) return;
    void draw(Path? path, Color? color) {
      if (path == null || color == null) return;
      canvas.drawPath(curve?.warp(path) ?? path, Paint()..color = color);
    }

    draw(highlight.boxPath, highlight.style.boxColor);
    draw(
      highlight.underlinePath(outlineWidth: outlineWidth),
      highlight.style.underlineColor,
    );
  }

  /// Draws the text with [highlight] in its own size on top of the rest, which
  /// moves apart for it.
  void _paintResizedHighlight(Canvas canvas, TextHighlightPlacement highlight) {
    final content = _PainterContent(this);
    final offset = hitBoxCorrectionOffset;
    bool isHighlighted(TextLayerEffectLetter letter) {
      final center = (letter.rect.shift(-offset)).center;
      return highlight.lines.any((line) => line.rect.contains(center));
    }

    for (final highlighted in const [false, true]) {
      if (highlighted) _paintHighlightMarks(canvas);
      canvas
        ..save()
        ..translate(-offset.dx, -offset.dy);
      content.paintLetters(
        canvas,
        where: (letter) => isHighlighted(letter) == highlighted,
        place: (canvas, letter) {
          canvas.translate(offset.dx, offset.dy);
          highlight.placeLetter(
            canvas,
            letter.rect.shift(-offset),
            isHighlighted: highlighted,
          );
          canvas.translate(-offset.dx, -offset.dy);
        },
      );
      canvas.restore();
    }
  }

  /// Draws every shadow of [silhouetteShadows] as the tinted, blurred
  /// silhouette of the outlined glyphs. The silhouette passes are merged in
  /// one layer first, so where they overlap a translucent shadow color is not
  /// applied twice.
  ///
  /// [paintSilhouette] draws one of the passes, moved by the offset it is
  /// given; [_paintText] by default. [staysInPlace] is whether it draws the
  /// letters where the text has them, so they can be cut to the text's box.
  void _paintSilhouetteShadows(
    Canvas canvas, {
    void Function(Canvas canvas, TextPainter textPainter, Offset offset)?
    paintSilhouette,
    bool staysInPlace = true,
  }) {
    if (silhouetteShadows.isEmpty || silhouettePainters.isEmpty) return;

    // Glyphs may paint beyond the line boxes, e.g. with a `height` below 1 or
    // an italic overhang, and the layer clips whatever lies outside it.
    final textBounds = (curvedBounds ?? Offset.zero & painter.size).inflate(
      painter.preferredLineHeight,
    );
    for (final shadow in silhouetteShadows) {
      final sigma = shadow.blurRadius > 0
          ? Shadow.convertRadiusToSigma(shadow.blurRadius)
          : 0.0;
      final bounds = textBounds
          .shift(shadow.offset)
          .inflate(outlineWidth + sigma * 3);

      canvas.saveLayer(
        staysInPlace ? bounds : null,
        Paint()
          ..colorFilter = ColorFilter.mode(shadow.color, BlendMode.srcIn)
          ..imageFilter = sigma > 0
              ? ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma)
              : null,
      );
      for (final silhouette in silhouettePainters) {
        (paintSilhouette ?? _paintText)(canvas, silhouette, shadow.offset);
      }
      canvas.restore();
    }
  }

  /// The background of the whole text, which [hitTest] reads.
  Path? _cachedPath;

  @override
  bool? hitTest(Offset position) {
    if (boxSize case final boxSize?) {
      final hasHit = (Offset.zero & boxSize).contains(position);
      onHitTestResult?.call(hasHit);
      return hasHit;
    }
    final path = _cachedPath ??= _backgroundPath(revealedOnly: false);

    bool hasHit = path.contains(position - hitBoxCorrectionOffset);

    onHitTestResult?.call(hasHit);
    return hasHit;
  }

  @override
  bool shouldRepaint(covariant RoundedBackgroundTextPainter oldDelegate) {
    _takeLetters(oldDelegate);
    final changed =
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.painter.width != painter.width ||
        oldDelegate.painter.height != painter.height ||
        oldDelegate.painter.ellipsis != painter.ellipsis ||
        oldDelegate.painter.plainText != painter.plainText ||
        oldDelegate.painter.text != painter.text ||
        (oldDelegate.outlinePainter == null) != (outlinePainter == null) ||
        oldDelegate.outlineWidth != outlineWidth ||
        oldDelegate.outlineColor != outlineColor ||
        !listEquals(oldDelegate.silhouetteShadows, silhouetteShadows) ||
        oldDelegate.painter.textAlign != painter.textAlign ||
        oldDelegate.painter.preferredLineHeight !=
            painter.preferredLineHeight ||
        oldDelegate.innerRadius != innerRadius ||
        oldDelegate.textAlign != textAlign ||
        oldDelegate.hitBoxCorrectionOffset != hitBoxCorrectionOffset ||
        oldDelegate.textDirection != textDirection ||
        oldDelegate.outerRadius != outerRadius ||
        oldDelegate.visibleRange != visibleRange ||
        oldDelegate.highlight != highlight ||
        oldDelegate.boxSize != boxSize ||
        oldDelegate.clipToBox != clipToBox ||
        !mapEquals(oldDelegate.scaledText, scaledText) ||
        oldDelegate.curve != curve ||
        oldDelegate.curvedBounds != curvedBounds ||
        !mapEquals(oldDelegate.curvedText, curvedText) ||
        !listEquals(oldDelegate.slices, slices) ||
        oldDelegate.effectPaint != effectPaint;

    if (changed) _cachedPath = null; // invalidate cache

    return changed;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is RoundedBackgroundTextPainter &&
        other.onHitTestResult == onHitTestResult &&
        other.backgroundColor == backgroundColor &&
        other.painter == painter &&
        other.textAlign == textAlign &&
        other.textDirection == textDirection &&
        other.cursorWidth == cursorWidth &&
        other.hitBoxCorrectionOffset == hitBoxCorrectionOffset &&
        other.innerRadius == innerRadius &&
        other.outerRadius == outerRadius &&
        other.outlinePainter == outlinePainter &&
        other.outlineWidth == outlineWidth &&
        other.outlineColor == outlineColor &&
        listEquals(other.silhouettePainters, silhouettePainters) &&
        listEquals(other.silhouetteShadows, silhouetteShadows) &&
        other.visibleRange == visibleRange &&
        other.highlight == highlight &&
        other.boxSize == boxSize &&
        other.clipToBox == clipToBox &&
        mapEquals(other.scaledText, scaledText) &&
        other.curve == curve &&
        other.curvedBounds == curvedBounds &&
        mapEquals(other.curvedText, curvedText) &&
        listEquals(other.slices, slices) &&
        other.effectPaint == effectPaint;
  }

  @override
  int get hashCode {
    return onHitTestResult.hashCode ^
        backgroundColor.hashCode ^
        painter.hashCode ^
        textAlign.hashCode ^
        textDirection.hashCode ^
        cursorWidth.hashCode ^
        hitBoxCorrectionOffset.hashCode ^
        innerRadius.hashCode ^
        outerRadius.hashCode ^
        outlinePainter.hashCode ^
        outlineWidth.hashCode ^
        outlineColor.hashCode ^
        Object.hashAll(silhouettePainters) ^
        Object.hashAll(silhouetteShadows) ^
        visibleRange.hashCode ^
        highlight.hashCode ^
        boxSize.hashCode ^
        clipToBox.hashCode ^
        Object.hashAllUnordered(scaledText.values) ^
        curve.hashCode ^
        curvedBounds.hashCode ^
        Object.hashAllUnordered(curvedText.values) ^
        Object.hashAll(slices) ^
        effectPaint.hashCode;
  }
}

/// The text a [RoundedBackgroundTextPainter] paints, taken apart for a look
/// that draws it from its parts.
class _PainterContent extends TextLayerEffectContent {
  const _PainterContent(this._painter);

  final RoundedBackgroundTextPainter _painter;

  /// Where the text stands in the coordinates of the canvas.
  Offset get _offset => _painter.hitBoxCorrectionOffset;

  /// Runs [draw] with the canvas moved to the text, and cut to the box that
  /// holds it as the text itself is.
  void _drawText(Canvas canvas, VoidCallback draw) {
    canvas.save();
    final boxSize = _painter.boxSize;
    if (boxSize != null && _painter.clipToBox) {
      canvas.clipRect(Offset.zero & boxSize);
    }
    canvas.translate(_offset.dx, _offset.dy);
    if (boxSize != null) _painter._moveToLoneHighlight(canvas, Offset.zero);
    draw();
    canvas.restore();
  }

  @override
  void paintBackground(Canvas canvas) {
    final paint = Paint()..color = _painter.backgroundColor;
    if (_painter.boxSize case final boxSize?) {
      canvas.drawRect(Offset.zero & boxSize, paint);
      _drawText(canvas, () => _painter._paintHighlightMarks(canvas));
      return;
    }
    final background = _painter._backgroundPath();
    // Only the background of the whole text serves hit testing.
    if (_painter.visibleRange == null) _painter._cachedPath = background;
    canvas.drawPath(background.shift(_offset), paint);
    _drawText(canvas, () => _painter._paintHighlightMarks(canvas));
  }

  @override
  void paintShadows(Canvas canvas) =>
      _drawText(canvas, () => _painter._paintSilhouetteShadows(canvas));

  @override
  void paintGlyphs(Canvas canvas) => _drawText(canvas, () {
    if (_painter.outlinePainter case final outline?) {
      _painter._paintText(canvas, outline, Offset.zero);
    }
    _painter._paintText(canvas, _painter.painter, Offset.zero);
  });

  @override
  void paintFill(Canvas canvas) => _drawText(
    canvas,
    () => _painter._paintText(canvas, _painter.painter, Offset.zero),
  );

  @override
  Rect get bounds {
    if (_painter.curvedBounds case final bent?) return bent.shift(_offset);
    Rect? bounds;
    for (final line in _painter.painter.computeLineMetrics()) {
      if (line.width <= 0) continue;
      final rect = _lineRect(line);
      bounds = bounds?.expandToInclude(rect) ?? rect;
    }
    return (bounds ?? Offset.zero & _painter.painter.size).shift(_offset);
  }

  static Rect _lineRect(ui.LineMetrics line) => Rect.fromLTWH(
    line.left,
    line.baseline - line.ascent,
    line.width,
    line.ascent + line.descent,
  );

  @override
  List<Rect> get lines {
    final helpers = [
      for (final metrics in _painter.painter.computeLineMetrics())
        LineMetricsModel(
          metrics: metrics,
          length: 1,
          textAlign: _painter.textAlign,
        ),
    ];
    if (_painter.visibleRange case final visible?) {
      _painter._cutToVisible(helpers, visible);
    }
    return [
      for (final line in helpers)
        if (!line.isEmpty)
          Rect.fromLTRB(
            line.startX,
            line.startY,
            line.endX,
            line.endY,
          ).shift(_offset),
    ];
  }

  @override
  Path bend(Path path) {
    final curve = _painter.curve;
    if (curve == null) return path;
    return curve.warp(path.shift(-_offset)).shift(_offset);
  }

  @override
  List<TextLayerEffectLetter> get letters => [
    for (var i = 0; i < _painter.pieces.length; i++) _letterAt(i),
  ];

  TextLayerEffectLetter _letterAt(int index) {
    final piece = _painter.pieces[index];
    return TextLayerEffectLetter(
      index: index,
      text: _painter.painter.plainText.substring(piece.start, piece.end),
      rect: piece.rect.shift(_offset),
      baseline: piece.line.baseline + _offset.dy,
    );
  }

  @override
  void paintLetters(
    Canvas canvas, {
    bool Function(TextLayerEffectLetter letter)? where,
    void Function(Canvas canvas, TextLayerEffectLetter letter)? place,
    String? Function(TextLayerEffectLetter letter)? replace,
    Color? fillColor,
  }) {
    final recolor = fillColor == null
        ? null
        : (Paint()..colorFilter = ColorFilter.mode(fillColor, BlendMode.srcIn));
    final runs = _painter._letters ??= _painter.createLetters?.call();
    if (runs == null) {
      paintShadows(canvas);
      paintGlyphs(canvas);
      if (recolor != null) {
        canvas.saveLayer(null, recolor);
        paintFill(canvas);
        canvas.restore();
      }
      return;
    }
    // Keyed by where a piece starts, which is unique in the text.
    final letters = {
      for (final (index, piece) in _painter.pieces.indexed)
        piece.start: _letterAt(index),
    };

    void paintPass(
      Canvas canvas,
      TextPainter textPainter,
      Offset offset, {
      bool? emoji,
    }) {
      bool showsEmoji(TextCurvePiece piece) {
        final replacement = replace?.call(letters[piece.start]!);
        return replacement == null
            ? piece.isEmoji
            : ScaledTextLines.isEmojiText(replacement);
      }

      runs[textPainter]?.paint(
        canvas,
        offset,
        where == null && emoji == null
            ? null
            : (piece) =>
                  (where?.call(letters[piece.start]!) ?? true) &&
                  (emoji == null || showsEmoji(piece) == emoji),
        place == null
            ? null
            : (canvas, piece) {
                // The letter is measured on the canvas of the effect, the
                // piece in the coordinates of the text.
                canvas.translate(-_offset.dx, -_offset.dy);
                place(canvas, letters[piece.start]!);
                canvas.translate(_offset.dx, _offset.dy);
              },
        replace == null ? null : (piece) => replace(letters[piece.start]!),
      );
    }

    _drawText(canvas, () {
      _painter._paintSilhouetteShadows(
        canvas,
        paintSilhouette: paintPass,
        staysInPlace: place == null && replace == null,
      );
      if (_painter.outlinePainter case final outline?) {
        paintPass(canvas, outline, Offset.zero);
      }
      final fill = _painter.painter;
      if (recolor == null) {
        paintPass(canvas, fill, Offset.zero);
        return;
      }
      canvas.saveLayer(null, recolor);
      paintPass(canvas, fill, Offset.zero, emoji: false);
      canvas.restore();
      paintPass(canvas, fill, Offset.zero, emoji: true);
    });
  }
}
