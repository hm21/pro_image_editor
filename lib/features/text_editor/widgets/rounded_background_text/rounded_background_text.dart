import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '/core/models/layers/layer_mask.dart';
import '/core/models/layers/text_gradient.dart';
import '/core/models/layers/text_highlight_style.dart';
import '/core/models/layers/text_layer_box.dart';
import '/core/models/layers/text_layer_effect.dart';
import '/core/models/layers/text_layer_glass.dart';
import '../../utils/rounded_background_painter.dart';
import '../../utils/scaled_text_lines.dart';
import '../../utils/text_curve.dart';
import '../../utils/text_highlight_placement.dart';

/// Creates a [RoundedBackgroundText] widget with plain text and optional
/// styling.
///
/// The [text] parameter is a simple `String` which will be wrapped in a
/// [TextSpan].
class RoundedBackgroundText extends StatelessWidget {
  /// Creates a [RoundedBackgroundText] widget from a plain [String] with
  /// optional styling.
  ///
  /// This constructor converts the [text] into a [TextSpan] using the
  /// provided [style].
  ///
  /// Use this constructor when you don't need rich text formatting.
  RoundedBackgroundText(
    String text, {
    super.key,
    TextStyle? style,
    this.textAlign,
    this.backgroundColor,
    this.onHitTestResult,
    required this.maxTextWidth,
    this.maxWidth = double.infinity,
    this.softMaxWidth = double.infinity,
    this.cursorWidth = 0,
    this.enableHitBoxCorrection = false,
    this.leadingDistribution = TextLeadingDistribution.proportional,
    this.outlineWidth = 0,
    this.outlineColor = const Color(0xFF000000),
    this.reserveEffectSpace = false,
    this.paintShadows = true,
    this.visibleLength,
    this.box,
    this.gradient,
    this.curvature = 0,
    this.effectSlices = const [],
    this.effectPaint,
    this.effectReach = Offset.zero,
    this.highlights = const [],
    this.activeHighlight,
    this.highlightStyle = const TextHighlightStyle(),
  }) : text = TextSpan(text: text, style: style);

  /// Creates a [RoundedBackgroundText] widget with rich text using
  /// [InlineSpan].
  ///
  /// Use this constructor when you want to provide styled or nested spans via
  /// the [text] parameter.
  const RoundedBackgroundText.rich({
    super.key,
    required this.text,
    this.backgroundColor,
    this.textAlign,
    this.onHitTestResult,
    required this.maxTextWidth,
    this.maxWidth = double.infinity,
    this.softMaxWidth = double.infinity,
    this.cursorWidth = 0,
    this.enableHitBoxCorrection = false,
    this.leadingDistribution = TextLeadingDistribution.proportional,
    this.outlineWidth = 0,
    this.outlineColor = const Color(0xFF000000),
    this.reserveEffectSpace = false,
    this.paintShadows = true,
    this.visibleLength,
    this.box,
    this.gradient,
    this.curvature = 0,
    this.effectSlices = const [],
    this.effectPaint,
    this.effectReach = Offset.zero,
    this.highlights = const [],
    this.activeHighlight,
    this.highlightStyle = const TextHighlightStyle(),
  });

  /// A flag to enable or disable hitBox correction for the text.
  final bool enableHitBoxCorrection;

  /// The text content to be displayed, supporting rich formatting through
  /// [InlineSpan].
  final InlineSpan text;

  /// How the text should be aligned horizontally within its container.
  final TextAlign? textAlign;

  /// The optional background color behind the text.
  final Color? backgroundColor;

  /// The maximum width the text is allowed to occupy. If null, the text can
  /// expand freely.
  final double maxTextWidth;

  /// The widest the drawn text may be: its glyphs with their outline, and
  /// its background with the padding around the text when [backgroundColor]
  /// shows.
  ///
  /// Lines wrap to keep that within this width, and a word wider than this
  /// is broken. The widget itself may be wider by the transparent space it
  /// reserves for the hit box correction and the effects, and the fading
  /// edge of a shadow may reach past it, so text without a background can
  /// reach right up to this width. [maxTextWidth] still applies when it is
  /// narrower. Defaults to [double.infinity], which sets no limit.
  final double maxWidth;

  /// The widest this widget should lay out, measured like [maxWidth], as
  /// long as that keeps its words whole.
  ///
  /// Lines wrap between words to stay within this width, but the widget
  /// never gets narrower than its longest word for it; only [maxWidth]
  /// breaks a word. Defaults to [double.infinity], which sets no limit.
  final double softMaxWidth;

  /// The width of the text cursor when displayed.
  final double cursorWidth;

  /// Controls how extra leading is distributed above and below the text.
  ///
  /// Defaults to [TextLeadingDistribution.proportional].
  /// Set to [TextLeadingDistribution.even] to visually centre glyphs inside
  /// their rounded background rects when [TextStyle.height] > 1.0.
  final TextLeadingDistribution leadingDistribution;

  /// Callback function triggered with the result of a hit test.
  final Function(bool hasHit)? onHitTestResult;

  /// The thickness of the outline drawn around each glyph, measured outward
  /// from the glyph edge. `0` draws no outline.
  ///
  /// While an outline is drawn, the shadows of the text style are cast by
  /// the outlined glyphs rather than the bare ones.
  final double outlineWidth;

  /// The color of the outline.
  final Color outlineColor;

  /// Whether the widget grows by the space its outline and shadows paint
  /// beyond the glyphs, so a capture of its bounds does not cut them off.
  ///
  /// The space is added on both sides, so the text keeps its center.
  final bool reserveEffectSpace;

  /// Whether the shadows of [text] are painted.
  ///
  /// When this is `false` those shadows still reserve their space, so the
  /// text shrinks and sits where it would with them drawn, but this painter
  /// draws none of them. An outline still casts its own. Defaults to `true`.
  final bool paintShadows;

  /// How many UTF-16 code units of [text], counted from its start, are
  /// painted, or `null` to paint all of it.
  ///
  /// The rest is laid out as if it were there, so the widget keeps its size
  /// and its line breaks while it draws nothing of the hidden part — no
  /// glyphs, no outline, no shadows and no background behind it. A text that
  /// types itself out shows that way, its background growing with it.
  final int? visibleLength;

  /// A fixed box to lay the text out in, its size in logical pixels, or
  /// `null` to size the widget to its text.
  ///
  /// The widget then takes the size of the box, the text wraps at its width
  /// (less the padding and effect space) instead of [maxTextWidth],
  /// [maxWidth] and [softMaxWidth], and [backgroundColor] fills the whole
  /// box as one rectangle, which is also what hit testing reads. Text taller
  /// than the box is clipped or shrunk, as [TextLayerBox.overflow] says.
  final TextLayerBox? box;

  /// A color gradient that fills the glyphs in place of the color of the
  /// text style, or `null` to fill them with that color.
  ///
  /// It runs across the box around all the lines of [text], hidden ones
  /// included (see [visibleLength]), so a text that types itself out keeps
  /// each letter in the color it has once the whole text shows. Parts of
  /// [text] whose own style sets a color keep it, and the outline and the
  /// shadows are not filled. A gradient that is not [TextGradient.isValid] is
  /// ignored.
  final TextGradient? gradient;

  /// How far the text bends into an arc, from `-1` to `1`; `0` keeps it
  /// straight. See `TextLayer.curvature` for the shape it takes.
  ///
  /// The text is laid out straight first, so it wraps where it would
  /// unbent. Then each letter is placed on the curve, the background bends
  /// along with it, and the widget takes the size of the bent text, with
  /// room for the background when [enableHitBoxCorrection] is set and for
  /// the effects when [reserveEffectSpace] is. Hit testing reads the bent
  /// background. The [gradient] runs across the bent text as it shows.
  ///
  /// Text with a placeholder, or a line limit from the ambient
  /// [DefaultTextStyle], stays straight.
  final double curvature;

  /// Horizontal bands of the text drawn shifted sideways, such as by a
  /// glitch (see `TextLayerEffect.slicesAt`), or empty to draw it whole.
  ///
  /// Each band is cut out of everything the widget paints, background
  /// included, and the bands are measured against the height the widget
  /// paints at. Hit testing ignores the shift.
  final List<TextLayerEffectSlice> effectSlices;

  /// An effect that draws the text itself, such as an app's look (see
  /// `CustomTextLayerEffect.paint`), or `null` to draw it as usual.
  ///
  /// It draws everything the widget paints, background included, and may
  /// draw beyond the widget's bounds; [effectReach] keeps room for that.
  /// Hit testing ignores what it moves.
  final TextLayerEffectPaint? effectPaint;

  /// How far beyond the glyphs an effect draws that the shadows of [text]
  /// leave out, on each axis, such as [effectSlices] shifted sideways (see
  /// `TextLayerEffect.reachFor`).
  ///
  /// When [reserveEffectSpace] is set, the widget grows by at least this
  /// much, on top of its outline, so a capture of its bounds does not cut
  /// the effect off.
  final Offset effectReach;

  /// Every part of [text] that [activeHighlight] may become, in UTF-16 code
  /// units.
  ///
  /// The widget keeps the room the largest of them takes in [highlightStyle],
  /// so its size does not change with the active one.
  final List<TextRange> highlights;

  /// The part of [text] that stands out in [highlightStyle], or `null` for
  /// none. Its color comes from the spans of [text].
  final TextRange? activeHighlight;

  /// How [activeHighlight] stands out.
  final TextHighlightStyle highlightStyle;

  /// The part of [text] that is painted, see [visibleLength] and
  /// [TextHighlightStyle.visibility], or `null` when all of it is.
  TextRange? get _visibleRange {
    final active = activeHighlight;
    final highlighted = active != null && active.isValid && !active.isCollapsed
        ? switch (highlightStyle.visibility) {
            TextHighlightVisibility.all => null,
            TextHighlightVisibility.upToHighlight => TextRange(
              start: 0,
              end: active.end,
            ),
            TextHighlightVisibility.onlyHighlight => active,
          }
        : null;
    final length = visibleLength;
    if (length == null) return highlighted;
    if (highlighted == null) return TextRange(start: 0, end: max(0, length));
    return TextRange(
      start: highlighted.start,
      end: max(highlighted.start, min(highlighted.end, length)),
    );
  }

  bool get _hasOutline => outlineWidth > 0 && outlineColor.a > 0;

  /// Text with a font larger than this, in logical pixels, draws its glyphs
  /// from a copy set in a font of [_glyphFontSize], scaled up to its size.
  ///
  /// Impeller rasterizes every glyph into one atlas shared by all text, at
  /// the font size times the canvas scale, with the canvas scale capped at
  /// 48. That includes glyphs it then draws as paths, which it does above
  /// 250 device pixels. The glyphs of a huge font can need more room than the
  /// atlas has, and once growing it fails, Impeller draws every glyph added
  /// later from the wrong place, so new text anywhere in the app shows
  /// garbled until the engine restarts.
  ///
  /// Drawn from the smaller font, the atlas holds a glyph at no more than
  /// [_glyphFontSize] times 48 pixels. The text keeps its layout, and
  /// Impeller still draws it at its real size: from the atlas while that is
  /// small and as paths beyond, as it would draw the text in its own font.
  static const double _scaledGlyphThreshold = 64;

  /// The font size the glyphs of large text are drawn from, see
  /// [_scaledGlyphThreshold].
  ///
  /// Just above 250 / 48, so the canvas scale reaches Impeller's cap of 48
  /// where Impeller starts to draw the text as paths. Below that the atlas
  /// holds each glyph at the size it shows; above it, every size of the text
  /// shares the entries at the cap, so resizing a layer reuses them instead
  /// of adding a set of glyphs per frame. With a larger font, resizing
  /// outlined text that way left glyphs already in the atlas corrupted, on
  /// Metal and on Vulkan alike.
  static const double _glyphFontSize = 5.25;

  /// The font size the emoji of large text are drawn from.
  ///
  /// A color emoji font sets emoji wider for their size below about 24
  /// points (Apple Color Emoji by a quarter), so emoji are drawn from a size
  /// at which they keep their proportions. They are rasterized into an atlas
  /// of their own, apart from the rest of the text.
  static const double _emojiGlyphFontSize = 32;

  /// The font size Flutter uses for a style that sets none.
  static const double _defaultFontSize = 14;

  /// About how much of a font's ascent its capitals fill.
  static const double _capHeightShare = 0.7;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = _layout(context, constraints);
        return CustomPaint(
          // A raster cached picture is drawn at whole pixels and the live one
          // at the text's exact position, so the text shifts slightly once
          // the engine starts caching it, e.g. on the first hover after it
          // is painted.
          willChange: true,
          painter: layout.painter,
          size: layout.size,
        );
      },
    );
  }

  /// Paints this text into an image the way it paints on screen when laid
  /// out at [size], at [pixelRatio] device pixels per logical pixel.
  ///
  /// [context] supplies the inherited text style and direction, exactly as it
  /// does in [build], so it must be a context the widget could be built in.
  /// The result matches what `RenderRepaintBoundary.toImage` reads from a
  /// boundary directly around this widget, without the widget having to be
  /// on screen in that state.
  ///
  /// [bounds] is the part of the text the image holds, in the coordinates
  /// of [size], such as one grown by lines a [box] shows past itself.
  /// Defaults to `Offset.zero & size`.
  ///
  /// With [glass], the image holds the map of the text cut from it instead,
  /// see [RoundedBackgroundTextPainter.paintGlassMap], showing only through
  /// [glassMask] when there is one.
  Future<ui.Image> toImage(
    BuildContext context, {
    required Size size,
    required double pixelRatio,
    Rect? bounds,
    TextLayerGlass? glass,
    LayerMask? glassMask,
  }) async {
    final area = bounds ?? Offset.zero & size;
    final painter = _layout(context, BoxConstraints.loose(size)).painter;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(pixelRatio)
      ..translate(-area.left, -area.top);
    if (glass == null) {
      painter.paint(canvas, size);
    } else {
      painter.paintGlassMap(
        canvas,
        glass,
        paintMask: glassMask == null
            ? null
            : (canvas) => glassMask.paint(canvas, size),
      );
    }

    final picture = recorder.endRecording();
    try {
      return await picture.toImage(
        (area.width * pixelRatio).ceil(),
        (area.height * pixelRatio).ceil(),
      );
    } finally {
      picture.dispose();
      _disposeTextPainters(painter);
    }
  }

  /// Whether [maxWidth] or [softMaxWidth] wrap the text onto more lines than
  /// it takes without them.
  ///
  /// [context] supplies the inherited text style and direction, as it does
  /// for [toImage]. Text in a [box] wraps at the box, so neither width ever
  /// wraps it.
  bool wrapsAtMaxWidth(BuildContext context) {
    if (box != null) return false;
    if (maxWidth == double.infinity && softMaxWidth == double.infinity) {
      return false;
    }
    const constraints = BoxConstraints();
    // A curve does not change where the lines break.
    final limited = _layout(context, constraints, bendLines: false).painter;
    final unlimited = _layout(
      context,
      constraints,
      applyWidthLimits: false,
      bendLines: false,
    ).painter;
    try {
      return limited.painter.computeLineMetrics().length >
          unlimited.painter.computeLineMetrics().length;
    } finally {
      _disposeTextPainters(limited);
      _disposeTextPainters(unlimited);
    }
  }

  static void _disposeTextPainters(RoundedBackgroundTextPainter painter) {
    painter.disposeLetters();
    for (final lines in painter.scaledText.values) {
      lines.dispose();
    }
    for (final runs in painter.curvedText.values) {
      runs.dispose();
    }
    painter.painter.dispose();
    painter.outlinePainter?.dispose();
    for (final silhouette in painter.silhouettePainters) {
      silhouette.dispose();
    }
  }

  /// Lays the text out within [constraints] and returns the painter that
  /// draws it together with the size it paints at.
  ///
  /// Without [applyWidthLimits], [maxWidth] and [softMaxWidth] are ignored,
  /// and without [bendLines] the text stays straight whatever [curvature]
  /// says.
  ({RoundedBackgroundTextPainter painter, Size size}) _layout(
    BuildContext context,
    BoxConstraints constraints, {
    bool applyWidthLimits = true,
    bool bendLines = true,
  }) {
    final defaultTextStyle = DefaultTextStyle.of(context);
    final style = text.style ?? defaultTextStyle.style;
    final align = textAlign ?? defaultTextStyle.textAlign ?? TextAlign.start;
    final rootStyle = TextStyle(
      leadingDistribution: leadingDistribution,
    ).merge(style);
    final shadows = style.shadows ?? const <Shadow>[];
    final hasOutline = _hasOutline;
    final maxLines = defaultTextStyle.maxLines;
    final visibleRange = _visibleRange;
    final bend = curvature.isNaN ? 0.0 : curvature.clamp(-1.0, 1.0);
    // Only text spans can be cut into pieces, and the ellipsis of a line
    // limit is not part of the text.
    final canSplit = maxLines == null && _isPlainText(text);
    final curved = bendLines && bend != 0 && canSplit;

    // Below 1 while a box shrinks its text to fit, which the outline and the
    // shadows follow.
    var textScale = 1.0;

    InlineSpan buildSpan(
      TextStyle Function(TextStyle style)? restyle, {
      Paint? fill,
    }) {
      var content = restyle == null ? text : _restyleSpan(text, restyle);
      var root = restyle == null ? rootStyle : restyle(rootStyle);
      if (fill != null) {
        content = _fillWith(content, fill);
        root = root.copyWith(foreground: fill);
      }
      // Hidden last, so no pass, the outline's included, paints that part.
      if (visibleRange case final visible?) {
        content = _hideOutside(content, visible);
      }
      return TextSpan(children: [content], style: root);
    }

    TextPainter createPainter(TextStyle Function(TextStyle style)? restyle) {
      return TextPainter(
        text: buildSpan(restyle),
        textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
        maxLines: defaultTextStyle.maxLines,
        textAlign: align,
        textWidthBasis: defaultTextStyle.textWidthBasis,
        textHeightBehavior: defaultTextStyle.textHeightBehavior,
        textScaler: textScale == 1
            ? TextScaler.noScaling
            : TextScaler.linear(textScale),
      );
    }

    TextStyle Function(TextStyle style) paintWith(Paint paint) {
      return (style) => style.copyWith(
        foreground: paint,
        shadows: const [],
        decoration: TextDecoration.none,
      );
    }

    Paint strokePaint(Color color) => Paint()
      ..style = PaintingStyle.stroke
      // Half of the stroke lies inside the glyph, under the fill.
      ..strokeWidth = outlineWidth * 2 * textScale
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = color;

    final effectSpace = reserveEffectSpace
        ? _effectSpace(
            outlineWidth: hasOutline ? outlineWidth : 0,
            shadows: shadows,
            reach: effectReach,
          )
        : Offset.zero;

    final box = this.box;
    if (box != null && box.overflow == TextLayerBoxOverflow.shrink) {
      textScale = _shrinkFactor(createPainter(null), box.size, effectSpace);
    }
    List<Shadow>? scaleShadows(List<Shadow>? shadows) => textScale == 1
        ? shadows
        : shadows?.map((shadow) => shadow.scale(textScale)).toList();
    final glyphScale = _glyphScale(
      style,
      textScale: textScale,
      // Pieces placed on a curve are copied one by one, so a justified line
      // keeps the place it stretched each of them to.
      textAlign: curved ? TextAlign.start : align,
      maxLines: maxLines,
    );

    // With an outline, the shadows are cast by the outlined glyphs, which the
    // painter draws from opaque silhouettes; the passes themselves draw none.
    // Glyphs drawn from a smaller font cast them from silhouettes too: the
    // blur of a text shadow does not shrink in step with its font.
    // [paintShadows] keeps the same space while leaving the drawing to a
    // caller that paints the shadows itself.
    // Bent text casts them from silhouettes as well, so every letter casts
    // its shadow the same way instead of turning it with the letter.
    final scaledShadows = glyphScale != 1 && paintShadows;
    final curvedShadows = curved && paintShadows;
    // An effect that draws the text from its parts gets the shadows as a part
    // of their own, apart from the glyphs. So does glass, whose shape is that
    // of the glyphs alone.
    final drawsParts = effectPaint?.effect.paintsContent ?? false;
    // A highlight in another size is drawn letter by letter, apart from the
    // rest of the text. That goes by the style rather than by the active
    // highlight, so the shadows look the same with and without one.
    final showsHighlightAlone =
        highlightStyle.visibility == TextHighlightVisibility.onlyHighlight;
    final resizesHighlight =
        canSplit &&
        highlights.isNotEmpty &&
        highlightStyle.isScaled &&
        !showsHighlightAlone;
    // The box and the line of a highlight lie between the shadows and the
    // glyphs, so they get them apart as well.
    final marksHighlight = highlights.isNotEmpty && highlightStyle.hasMark;
    final partedShadows =
        (drawsParts ||
            resizesHighlight ||
            marksHighlight ||
            effectPaint?.glass != null) &&
        paintShadows;
    final castsSilhouetteShadows =
        shadows.isNotEmpty &&
        (hasOutline || scaledShadows || curvedShadows || partedShadows);
    final TextStyle Function(TextStyle style)? fillRestyle =
        hasOutline ||
            !paintShadows ||
            scaledShadows ||
            curvedShadows ||
            partedShadows
        ? (style) => style.copyWith(shadows: const [])
        : textScale == 1
        ? null
        : (style) => style.copyWith(shadows: scaleShadows(style.shadows));
    final painter = createPainter(fillRestyle);

    // The gradient runs across the lines, which are only known once the text
    // is laid out. Only the paint changes, so the layout is kept.
    void fillWithGradient(double minWidth, double maxWidth) {
      final gradient = this.gradient;
      if (gradient == null || !gradient.isValid) return;
      final shader = gradient.createShader(_linesBounds(painter));
      painter
        ..text = buildSpan(fillRestyle, fill: Paint()..shader = shader)
        ..layout(minWidth: minWidth, maxWidth: maxWidth);
    }

    final outlinePainter = hasOutline
        ? createPainter(paintWith(strokePaint(outlineColor)))
        : null;
    final silhouettePainters = castsSilhouetteShadows
        ? [
            if (hasOutline)
              createPainter(paintWith(strokePaint(const Color(0xFF000000)))),
            createPainter(paintWith(Paint()..color = const Color(0xFF000000))),
          ]
        : const <TextPainter>[];

    final emojiScale = glyphScale == 1
        ? 1.0
        : max(1.0, glyphScale * _glyphFontSize / _emojiGlyphFontSize);

    // Built once the passes are laid out, see [_scaledGlyphThreshold].
    Map<TextPainter, ScaledTextLines> scaleGlyphs() {
      if (glyphScale == 1 || curved) return const {};
      final gradient = this.gradient;
      final scaled = <TextPainter, ScaledTextLines>{};
      for (final textPainter in [
        painter,
        ?outlinePainter,
        ...silhouettePainters,
      ]) {
        final lines = ScaledTextLines.create(
          textPainter,
          scale: glyphScale,
          emojiScale: emojiScale,
          gradient:
              identical(textPainter, painter) && (gradient?.isValid ?? false)
              ? gradient
              : null,
          gradientBounds: _linesBounds(painter),
        );
        if (lines != null) scaled[textPainter] = lines;
      }
      return scaled;
    }

    double height = painter.preferredLineHeight;

    double horizontalSpace = enableHitBoxCorrection ? height * 0.3 : 0;
    double verticalSpace = enableHitBoxCorrection ? height * 0.1 : 0;

    // The letters of the laid out text, which a curve bends and an effect may
    // draw one by one. A highlight that is drawn apart from the rest starts
    // and ends with a piece of its own, whichever is active, so the pieces
    // stay the same.
    List<TextCurvePiece> splitLetters() => TextCurvePiece.split(
      painter,
      keepSpaces: _drawsSpaces(text, rootStyle),
      breaks: resizesHighlight || showsHighlightAlone
          ? {
              for (final range in highlights) ...[range.start, range.end],
            }
          : const {},
    );

    /// Leaves out the pieces that do not show yet.
    List<TextCurvePiece> shown(List<TextCurvePiece> pieces) {
      final visible = visibleRange;
      if (visible == null) return pieces;
      return pieces
          .where(
            (piece) => piece.start < visible.end && piece.end > visible.start,
          )
          .toList();
    }

    // Copied only when an effect asks for its letters.
    Map<TextPainter, CurvedTextRuns> copyLetters(List<TextCurvePiece> pieces) {
      final gradient = this.gradient;
      return {
        for (final textPainter in [
          painter,
          ?outlinePainter,
          ...silhouettePainters,
        ])
          textPainter: CurvedTextRuns.create(
            textPainter,
            curve: null,
            pieces: shown(pieces),
            scale: glyphScale,
            emojiScale: emojiScale,
            gradient:
                identical(textPainter, painter) && (gradient?.isValid ?? false)
                ? gradient
                : null,
            gradientBounds: _linesBounds(painter),
          ),
      };
    }

    // Built once the passes are laid out: the curve follows the lines, and
    // the gradient the bent glyphs.
    _BentText? bendText() {
      if (!curved) return null;
      final pieces = splitLetters();
      if (pieces.isEmpty) return null;

      // The line nearest the center keeps its spacing where its letters face
      // the center: the baseline of the last line of an arch, the top of the
      // capitals of the first line of a bowl. The letters spread from there.
      var reference = pieces.first.line;
      for (final piece in pieces) {
        final line = piece.line;
        if (bend > 0
            ? line.baseline > reference.baseline
            : line.baseline < reference.baseline) {
          reference = line;
        }
      }
      // What is drawn on the side of that line facing the center, glyphs,
      // background and effects, keeps clear of the center.
      final effects = _effectSpace(
        outlineWidth: hasOutline ? outlineWidth : 0,
        shadows: shadows,
        reach: effectReach,
      );
      final lineHeight = painter.preferredLineHeight;
      final referenceY = bend > 0
          ? reference.baseline
          : reference.baseline - reference.unscaledAscent * _capHeightShare;
      final inward =
          (bend > 0
              ? reference.baseline + reference.descent - referenceY
              : referenceY - (reference.baseline - reference.ascent)) +
          lineHeight * 0.1 +
          effects.dy;
      final lines = _linesBounds(painter);
      final curve = TextCurve.create(
        curvature: bend,
        width: lines.width,
        centerX: lines.center.dx,
        referenceY: referenceY,
        minRadius: inward + lineHeight * 0.25,
      );
      if (curve == null) return null;

      var bounds = curve.placeRect(pieces.first.pivot, pieces.first.rect);
      for (final piece in pieces) {
        bounds = bounds.expandToInclude(
          curve.placeRect(piece.pivot, piece.rect),
        );
      }
      // Hidden pieces count for the bounds and the gradient, so a text
      // that types itself out keeps its size and colors, but draw nothing.
      final drawn = shown(pieces);
      final gradient = this.gradient;
      return _BentText(
        curve: curve,
        bounds: bounds,
        pieces: pieces,
        runs: {
          for (final textPainter in [
            painter,
            ?outlinePainter,
            ...silhouettePainters,
          ])
            textPainter: CurvedTextRuns.create(
              textPainter,
              curve: curve,
              pieces: drawn,
              scale: glyphScale,
              emojiScale: emojiScale,
              gradient:
                  identical(textPainter, painter) &&
                      (gradient?.isValid ?? false)
                  ? gradient
                  : null,
              gradientBounds: bounds,
            ),
        },
      );
    }

    // Only what shows counts against [maxWidth]: the background's padding,
    // which RoundedBackgroundTextPainter makes 0.3 lines wide, or else the
    // outline or the box of a highlight. The hit box padding and the effect
    // space are transparent.
    final hasBackground = (backgroundColor?.a ?? 0) > 0;
    final highlightMargin = max(
      hasOutline ? outlineWidth * textScale : 0.0,
      highlights.isNotEmpty && highlightStyle.boxColor != null
          ? height * TextHighlightPlacement.boxPadding
          : 0.0,
    );
    final drawnMargin = max(
      hasBackground ? height * 0.3 : 0.0,
      highlightMargin,
    );

    /// Where [range] stands out in the laid out text, as large as fits
    /// [maxWidth], or `null` when it shows like the rest but for its color.
    TextHighlightPlacement? placeHighlight(
      TextRange? range, {
      required double maxWidth,
      _BentText? bent,
    }) {
      if (range == null || highlightStyle == const TextHighlightStyle()) {
        return null;
      }
      return TextHighlightPlacement.create(
        painter,
        range: range,
        style: highlightStyle,
        maxWidth: maxWidth,
        // The background grows with a highlight that is drawn alone, except
        // for a box, which stays as it is.
        margin: showsHighlightAlone && box == null
            ? drawnMargin
            : highlightMargin,
        canResize: resizesHighlight,
        curve: bent?.curve,
      );
    }

    final overflowsBox = box?.overflow == TextLayerBoxOverflow.visible;
    RoundedBackgroundTextPainter createBackgroundPainter(
      Offset textOffset, {
      required double highlightMaxWidth,
      Size? boxSize,
      _BentText? bent,
    }) {
      final highlight = placeHighlight(
        activeHighlight,
        maxWidth: highlightMaxWidth,
        bent: bent,
      );
      final takesApart =
          canSplit && (drawsParts || (highlight?.resizesAmongText ?? false));
      final pieces = takesApart
          ? bent?.pieces ?? splitLetters()
          : const <TextCurvePiece>[];
      return RoundedBackgroundTextPainter(
        backgroundColor: backgroundColor ?? Colors.transparent,
        painter: painter,
        outlinePainter: outlinePainter,
        outlineWidth: hasOutline ? outlineWidth : 0,
        outlineColor: outlineColor,
        silhouettePainters: silhouettePainters,
        silhouetteShadows: castsSilhouetteShadows
            ? scaleShadows(shadows)!
            : const [],
        onHitTestResult: onHitTestResult,
        textAlign: align,
        cursorWidth: cursorWidth,
        textDirection: Directionality.of(context),
        hitBoxCorrectionOffset: textOffset,
        visibleRange: visibleRange,
        highlight: highlight,
        boxSize: boxSize,
        clipToBox: !overflowsBox,
        effectSpace: overflowsBox
            ? _effectSpace(
                outlineWidth: hasOutline ? outlineWidth : 0,
                shadows: shadows,
                reach: effectReach,
              )
            : Offset.zero,
        scaledText: bent == null ? scaleGlyphs() : const {},
        curve: bent?.curve,
        curvedText: bent?.runs ?? const {},
        curvedBounds: bent?.bounds,
        slices: effectSlices,
        effectPaint: effectPaint,
        pieces: pieces,
        createLetters: !takesApart
            ? null
            : () => bent?.runs ?? copyLetters(pieces),
        // Bent letters are copied with the text.
        lettersKey: !takesApart || bent != null
            ? null
            : (
                // The passes leave out the shadows, which may move alone.
                text: _restyleRoot(
                  text as TextSpan,
                  rootStyle.copyWith(shadows: const []),
                ),
                castsShadows: castsSilhouetteShadows,
                outline: hasOutline ? (outlineWidth, outlineColor) : null,
                gradient: gradient,
                visibleRange: visibleRange,
                direction: painter.textDirection,
                textScale: textScale,
                heightBehavior: painter.textHeightBehavior,
              ),
      );
    }

    /// The space around [room] that shows every highlight whole, whichever is
    /// active. [room] is what the text takes up without one, and its middle is
    /// [center].
    Offset spaceAround(
      Rect room, {
      required Offset center,
      required double highlightMaxWidth,
      _BentText? bent,
    }) {
      var reach = Offset.zero;
      for (final range in highlights) {
        final placed =
            placeHighlight(
              range,
              maxWidth: highlightMaxWidth,
              bent: bent,
            )?.reachPast(
              room,
              center: center,
              padding: Offset(horizontalSpace, verticalSpace),
              effects: effectSpace,
              outlineWidth: hasOutline ? outlineWidth : 0,
            );
        if (placed == null) continue;
        reach = Offset(max(reach.dx, placed.dx), max(reach.dy, placed.dy));
      }
      return Offset(reach.dx.ceilToDouble(), reach.dy.ceilToDouble());
    }

    final inset = Offset(horizontalSpace, verticalSpace) + effectSpace;
    if (box != null) {
      final room = _boxRoom(box.size, inset);

      /// How far below the top of the room [text] starts, aligned by its
      /// height, with space for a larger highlight as far as the box has any.
      double alignText(Rect text, {_BentText? bent}) {
        final free = max(0.0, room.height - text.height);
        final space = spaceAround(
          _expand(text, inset),
          center: text.center,
          highlightMaxWidth: room.width,
          bent: bent,
        );
        final margin = min(space.dy, free / 2);
        return (free * box.verticalAlign.factor).clamp(margin, free - margin);
      }

      final textPainters = [painter, ?outlinePainter, ...silhouettePainters];
      for (final textPainter in textPainters) {
        textPainter.layout(minWidth: room.width, maxWidth: room.width);
      }
      fillWithGradient(room.width, room.width);
      if (bendText() case final bent?) {
        // The text keeps its place across the box and is aligned in it by
        // the height it takes bent.
        final glyphs = bent.bounds;
        final shift = inset.translate(
          0,
          alignText(glyphs, bent: bent) - glyphs.top,
        );
        return (
          painter: createBackgroundPainter(
            shift,
            highlightMaxWidth: room.width,
            boxSize: box.size,
            bent: bent,
          ),
          size: constraints.constrain(box.size),
        );
      }
      return (
        painter: createBackgroundPainter(
          inset.translate(0, alignText(Offset.zero & painter.size)),
          highlightMaxWidth: room.width,
          boxSize: box.size,
        ),
        size: constraints.constrain(box.size),
      );
    }

    final maxWidth = applyWidthLimits ? this.maxWidth : double.infinity;
    final softMaxWidth = applyWidthLimits ? this.softMaxWidth : double.infinity;
    var textMaxWidth = min(maxTextWidth, max(0.0, maxWidth - drawnMargin * 2));
    final textSoftMaxWidth = max(0.0, softMaxWidth - drawnMargin * 2);
    if (textSoftMaxWidth < textMaxWidth) {
      // The longest word only reads after a layout; rounding up keeps it on
      // one line when the text is laid out at exactly that width.
      painter.layout();
      final longestWord = painter.minIntrinsicWidth.ceilToDouble();
      textMaxWidth = min(textMaxWidth, max(textSoftMaxWidth, longestWord));
    }
    painter.layout(maxWidth: textMaxWidth);

    // The room the text has whatever its lines wrap at.
    final highlightMaxWidth = max(
      0.0,
      min(maxWidth, softMaxWidth) - drawnMargin * 2,
    );
    // Lines that a larger highlight would push past that room wrap earlier,
    // the same ones whichever highlight is active.
    if (resizesHighlight &&
        highlightStyle.scale > 1 &&
        highlightMaxWidth.isFinite) {
      final longestWord = painter.minIntrinsicWidth.ceilToDouble();
      while (true) {
        var growth = 0.0;
        var overflows = false;
        for (final range in highlights) {
          final placed = placeHighlight(
            range,
            maxWidth: double.infinity,
          )?.growthWithin(highlightMaxWidth, margin: highlightMargin);
          if (placed == null) continue;
          growth = max(growth, placed.growth);
          overflows |= placed.overflows;
        }
        final narrower = max(longestWord, highlightMaxWidth - growth);
        if (!overflows || narrower >= textMaxWidth) break;
        textMaxWidth = narrower;
        painter.layout(maxWidth: textMaxWidth);
      }
    }
    fillWithGradient(0, textMaxWidth);
    outlinePainter?.layout(maxWidth: textMaxWidth);
    for (final silhouette in silhouettePainters) {
      silhouette.layout(maxWidth: textMaxWidth);
    }

    if (bendText() case final bent?) {
      // The widget takes the size of the bent text, with the room around
      // it the straight text keeps: its background, which hit testing
      // reads, and its effects.
      var bounds = bent.bounds;
      if (enableHitBoxCorrection) {
        bounds = bounds.expandToInclude(
          createBackgroundPainter(
            Offset.zero,
            highlightMaxWidth: highlightMaxWidth,
            bent: bent,
          ).backgroundBounds,
        );
      }
      bounds = _expand(bounds, effectSpace);
      bounds = _expand(
        bounds,
        spaceAround(
          bounds,
          center: bent.bounds.center,
          highlightMaxWidth: highlightMaxWidth,
          bent: bent,
        ),
      );
      return (
        painter: createBackgroundPainter(
          -bounds.topLeft,
          highlightMaxWidth: highlightMaxWidth,
          bent: bent,
        ),
        size: Size(
          bounds.width.clamp(0, constraints.maxWidth),
          bounds.height.clamp(0, constraints.maxHeight),
        ),
      );
    }

    final textBounds = Offset.zero & painter.size;
    final space =
        inset +
        spaceAround(
          _expand(textBounds, inset),
          center: textBounds.center,
          highlightMaxWidth: highlightMaxWidth,
        );
    return (
      painter: createBackgroundPainter(
        space,
        highlightMaxWidth: highlightMaxWidth,
      ),
      size: Size(
        painter.width.clamp(0, constraints.maxWidth) + space.dx * 2,
        painter.height.clamp(0, constraints.maxHeight) + space.dy * 2,
      ),
    );
  }

  /// How many times larger than [_glyphFontSize] the largest font of the
  /// text is drawn, once that is above [_scaledGlyphThreshold], or 1 when the
  /// glyphs are drawn from the text's own font.
  ///
  /// [textScale] is the factor a box shrinks the text by.
  double _glyphScale(
    TextStyle rootStyle, {
    required double textScale,
    required TextAlign textAlign,
    required int? maxLines,
  }) {
    var largest = rootStyle.fontSize ?? _defaultFontSize;
    void visit(InlineSpan span) {
      final size = span.style?.fontSize;
      if (size != null && size > largest) largest = size;
      if (span is TextSpan) span.children?.forEach(visit);
    }

    visit(text);
    final size = largest * textScale;
    if (size <= _scaledGlyphThreshold) return 1;
    final canDraw = ScaledTextLines.canDraw(
      text,
      textAlign: textAlign,
      maxLines: maxLines,
    );
    return canDraw ? size / _glyphFontSize : 1;
  }

  /// [rect] grown by [space] on either side of each axis.
  static Rect _expand(Rect rect, Offset space) => Rect.fromLTRB(
    rect.left - space.dx,
    rect.top - space.dy,
    rect.right + space.dx,
    rect.bottom + space.dy,
  );

  /// The room a box of [size] leaves for its text inside [inset] on every
  /// side.
  static Size _boxRoom(Size size, Offset inset) {
    return Size(
      max(0.0, size.width - inset.dx * 2),
      max(0.0, size.height - inset.dy * 2),
    );
  }

  /// How far an outline of [outlineWidth] and [shadows] paint beyond the
  /// glyphs on each axis.
  static Offset effectExtent({
    required double outlineWidth,
    required List<Shadow> shadows,
  }) {
    return _effectSpace(outlineWidth: outlineWidth, shadows: shadows);
  }

  /// The scale at which [text] in [style] fits a box of [boxSize], down to
  /// [TextLayerBox.minShrinkFactor], matching what this widget paints for
  /// [TextLayerBoxOverflow.shrink].
  static double scaleForBox({
    required InlineSpan text,
    required TextStyle style,
    required Size boxSize,
    required bool enableHitBoxCorrection,
    double outlineWidth = 0,
    TextAlign textAlign = TextAlign.start,
    TextLeadingDistribution leadingDistribution =
        TextLeadingDistribution.proportional,
    TextDirection textDirection = TextDirection.ltr,
  }) {
    final effectSpace = _effectSpace(
      outlineWidth: outlineWidth,
      shadows: style.shadows ?? const <Shadow>[],
    );
    final painter = TextPainter(
      text: TextSpan(
        children: [text],
        style: TextStyle(leadingDistribution: leadingDistribution).merge(style),
      ),
      textAlign: textAlign,
      textDirection: textDirection,
    );
    return shrinkToBox(
      probe: painter,
      boxSize: boxSize,
      effectSpace: effectSpace,
      enableHitBoxCorrection: enableHitBoxCorrection,
    );
  }

  /// The largest text scale, down to [TextLayerBox.minShrinkFactor], at
  /// which the text of [probe] fits a box of [boxSize] whose text keeps
  /// [effectSpace] to its edges. Disposes [probe].
  static double shrinkToBox({
    required TextPainter probe,
    required Size boxSize,
    required Offset effectSpace,
    required bool enableHitBoxCorrection,
  }) {
    bool fits(double factor) {
      probe.textScaler = TextScaler.linear(factor);
      // The padding follows the line height, which shrinks with the text.
      final lineHeight = probe.preferredLineHeight;
      final inset = enableHitBoxCorrection
          ? Offset(lineHeight * 0.3, lineHeight * 0.1) + effectSpace
          : effectSpace;
      final room = _boxRoom(boxSize, inset);
      probe.layout(maxWidth: room.width);
      return probe.height <= room.height;
    }

    try {
      if (fits(1)) return 1;
      var low = TextLayerBox.minShrinkFactor;
      if (!fits(low)) return low;
      var high = 1.0;
      // Ten halvings settle the size within a thousandth of the range.
      for (var i = 0; i < 10; i++) {
        final middle = (low + high) / 2;
        if (fits(middle)) {
          low = middle;
        } else {
          high = middle;
        }
      }
      return low;
    } finally {
      probe.dispose();
    }
  }

  /// The largest text scale, down to [TextLayerBox.minShrinkFactor], at
  /// which the text of [probe] fits a box of [boxSize] whose text keeps
  /// [effectSpace] to its edges. Disposes [probe].
  double _shrinkFactor(TextPainter probe, Size boxSize, Offset effectSpace) {
    return shrinkToBox(
      probe: probe,
      boxSize: boxSize,
      effectSpace: effectSpace,
      enableHitBoxCorrection: enableHitBoxCorrection,
    );
  }

  /// How far the outline and the shadows paint beyond the glyphs on each
  /// axis.
  static Offset _effectSpace({
    required double outlineWidth,
    required List<Shadow> shadows,
    Offset reach = Offset.zero,
  }) {
    double dx = outlineWidth + reach.dx.abs();
    double dy = outlineWidth + reach.dy.abs();
    for (final shadow in shadows) {
      // A gaussian blur fades out within three sigma.
      final blur = shadow.blurRadius > 0
          ? Shadow.convertRadiusToSigma(shadow.blurRadius) * 3
          : 0.0;
      dx = max(dx, outlineWidth + shadow.offset.dx.abs() + blur);
      dy = max(dy, outlineWidth + shadow.offset.dy.abs() + blur);
    }
    return Offset(dx.ceilToDouble(), dy.ceilToDouble());
  }

  /// The box around the lines [painter] laid out: from the left edge of the
  /// line that starts furthest left to the right edge of the one that ends
  /// furthest right, over the full height of the text.
  ///
  /// Empty lines are left out. Without any glyphs, the box is the size of
  /// [painter].
  static Rect _linesBounds(TextPainter painter) {
    var left = double.infinity;
    var right = double.negativeInfinity;
    for (final line in painter.computeLineMetrics()) {
      if (line.width <= 0) continue;
      left = min(left, line.left);
      right = max(right, line.left + line.width);
    }
    if (right <= left) return Offset.zero & painter.size;
    return Rect.fromLTRB(left, 0, right, painter.height);
  }

  /// Whether [span] holds only text spans, which a curve can cut into
  /// pieces.
  static bool _isPlainText(InlineSpan span) {
    if (span is! TextSpan) return false;
    return span.children?.every(_isPlainText) ?? true;
  }

  /// [span] in [style] instead of its own.
  static TextSpan _restyleRoot(TextSpan span, TextStyle style) => TextSpan(
    text: span.text,
    style: style,
    children: span.children,
    locale: span.locale,
    spellOut: span.spellOut,
  );

  /// Whether [span], in [rootStyle], draws a decoration such as an underline
  /// or a background, which spaces draw too.
  static bool _drawsSpaces(InlineSpan span, TextStyle rootStyle) {
    bool draws(TextStyle? style) {
      if (style == null) return false;
      final decoration = style.decoration;
      return (decoration != null && decoration != TextDecoration.none) ||
          style.background != null ||
          (style.backgroundColor?.a ?? 0) > 0;
    }

    var found = draws(rootStyle);
    void visit(InlineSpan span) {
      if (found) return;
      if (draws(span.style)) found = true;
      if (span is TextSpan) span.children?.forEach(visit);
    }

    visit(span);
    return found;
  }

  /// A copy of [span] filled with [paint]: its own style takes [paint] as its
  /// foreground, which every descendant inherits unless it sets a color of
  /// its own.
  ///
  /// Such a color is turned into a foreground as well, because a foreground
  /// set on an ancestor would otherwise paint over it.
  static InlineSpan _fillWith(InlineSpan span, Paint paint) {
    if (span is! TextSpan) return span;

    TextStyle keepOwnColor(TextStyle style) {
      final color = style.color;
      if (color == null || style.foreground != null) return style;
      return style.copyWith(foreground: Paint()..color = color);
    }

    return TextSpan(
      text: span.text,
      style: (span.style ?? const TextStyle()).copyWith(foreground: paint),
      children: span.children
          ?.map((child) => _restyleSpan(child, keepOwnColor))
          .toList(),
      recognizer: span.recognizer,
      mouseCursor: span.mouseCursor,
      onEnter: span.onEnter,
      onExit: span.onExit,
      semanticsLabel: span.semanticsLabel,
      semanticsIdentifier: span.semanticsIdentifier,
      locale: span.locale,
      spellOut: span.spellOut,
    );
  }

  /// The style a hidden part of the text is laid out in: it keeps every
  /// metric of the style it is merged into and paints nothing.
  static final TextStyle _hiddenStyle = TextStyle(
    foreground: Paint()..color = const Color(0x00000000),
    background: Paint()..color = const Color(0x00000000),
    shadows: const [],
    decoration: TextDecoration.none,
  );

  /// A copy of [span] whose text outside [visible], a range of UTF-16 code
  /// units, is laid out in [_hiddenStyle].
  ///
  /// The hidden style is merged into the style of every span it reaches,
  /// however deep, because a child's own paint would otherwise win over a
  /// parent's. A placeholder counts as one code unit and is left as it is.
  static InlineSpan _hideOutside(InlineSpan span, TextRange visible) {
    var offset = 0;

    TextStyle hidden(TextStyle? style) =>
        (style ?? const TextStyle()).merge(_hiddenStyle);

    InlineSpan walk(InlineSpan span) {
      if (span is! TextSpan) {
        offset += 1;
        return span;
      }
      final text = span.text ?? '';
      final children = span.children;
      final start = (visible.start - offset).clamp(0, text.length);
      final end = (visible.end - offset).clamp(start, text.length);
      offset += text.length;
      if (start == 0 &&
          end == text.length &&
          (children == null || children.isEmpty)) {
        return span;
      }

      return TextSpan(
        style: span.style,
        children: [
          if (start > 0)
            TextSpan(text: text.substring(0, start), style: hidden(span.style)),
          if (end > start) TextSpan(text: text.substring(start, end)),
          if (end < text.length)
            TextSpan(text: text.substring(end), style: hidden(span.style)),
          for (final child in children ?? const <InlineSpan>[]) walk(child),
        ],
        recognizer: span.recognizer,
        mouseCursor: span.mouseCursor,
        onEnter: span.onEnter,
        onExit: span.onExit,
        semanticsLabel: span.semanticsLabel,
        semanticsIdentifier: span.semanticsIdentifier,
        locale: span.locale,
        spellOut: span.spellOut,
      );
    }

    return walk(span);
  }

  /// A copy of [span] whose own styles, where set, are passed through
  /// [restyle], so a paint applied to the root reaches spans that set their
  /// own color.
  static InlineSpan _restyleSpan(
    InlineSpan span,
    TextStyle Function(TextStyle style) restyle,
  ) {
    if (span is! TextSpan) return span;
    return TextSpan(
      text: span.text,
      style: span.style == null ? null : restyle(span.style!),
      children: span.children
          ?.map((child) => _restyleSpan(child, restyle))
          .toList(),
      recognizer: span.recognizer,
      mouseCursor: span.mouseCursor,
      onEnter: span.onEnter,
      onExit: span.onExit,
      semanticsLabel: span.semanticsLabel,
      semanticsIdentifier: span.semanticsIdentifier,
      locale: span.locale,
      spellOut: span.spellOut,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);

    properties
      ..add(DiagnosticsProperty<InlineSpan>('text', text))
      ..add(EnumProperty<TextAlign>('textAlign', textAlign, defaultValue: null))
      ..add(
        ColorProperty('backgroundColor', backgroundColor, defaultValue: null),
      )
      ..add(DoubleProperty('maxTextWidth', maxTextWidth))
      ..add(DoubleProperty('maxWidth', maxWidth, defaultValue: double.infinity))
      ..add(
        DoubleProperty(
          'softMaxWidth',
          softMaxWidth,
          defaultValue: double.infinity,
        ),
      )
      ..add(DoubleProperty('cursorWidth', cursorWidth, defaultValue: 0))
      ..add(
        FlagProperty(
          'enableHitBoxCorrection',
          value: enableHitBoxCorrection,
          ifTrue: 'hitBoxCorrection enabled',
        ),
      )
      ..add(
        FlagProperty(
          'hasOnHitTestResult',
          value: onHitTestResult != null,
          ifTrue: 'callback set',
        ),
      )
      ..add(
        EnumProperty<TextLeadingDistribution>(
          'leadingDistribution',
          leadingDistribution,
          defaultValue: TextLeadingDistribution.proportional,
        ),
      )
      ..add(DoubleProperty('outlineWidth', outlineWidth, defaultValue: 0))
      ..add(ColorProperty('outlineColor', outlineColor))
      ..add(IntProperty('visibleLength', visibleLength, defaultValue: null))
      ..add(DoubleProperty('curvature', curvature, defaultValue: 0))
      ..add(
        IterableProperty<TextLayerEffectSlice>(
          'effectSlices',
          effectSlices,
          ifEmpty: 'whole',
        ),
      )
      ..add(
        DiagnosticsProperty<TextLayerEffectPaint>(
          'effectPaint',
          effectPaint,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<Offset>(
          'effectReach',
          effectReach,
          defaultValue: Offset.zero,
        ),
      )
      ..add(
        DiagnosticsProperty<TextGradient>(
          'gradient',
          gradient,
          defaultValue: null,
        ),
      )
      ..add(
        FlagProperty(
          'reserveEffectSpace',
          value: reserveEffectSpace,
          ifTrue: 'effect space reserved',
        ),
      )
      ..add(
        FlagProperty(
          'paintShadows',
          value: paintShadows,
          ifFalse: 'shadows not painted',
          defaultValue: true,
        ),
      );
  }
}

/// Text bent along [curve]: its glyphs placed on it by [runs], one entry for
/// each pass that draws them, and the box around them in the coordinates of
/// the curve.
class _BentText {
  const _BentText({
    required this.curve,
    required this.pieces,
    required this.runs,
    required this.bounds,
  });

  final TextCurve curve;

  /// The letters of the whole text, the ones that do not show yet included.
  final List<TextCurvePiece> pieces;
  final Map<TextPainter, CurvedTextRuns> runs;
  final Rect bounds;
}
