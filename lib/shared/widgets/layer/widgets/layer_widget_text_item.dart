import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '/core/models/editor_configs/text_editor_configs.dart';
import '/core/models/layers/layer_mask.dart';
import '/core/models/layers/text_highlight.dart';
import '/core/models/layers/text_layer.dart';
import '/core/models/layers/text_layer_effect.dart';
import '/core/models/layers/text_layer_glass.dart';
import '/shared/extensions/text_style_extension.dart';
import '../../../../features/text_editor/inline_text_edit_session.dart';
import '../../../../features/text_editor/widgets/rounded_background_text/rounded_background_text.dart';
import '../../../../features/text_editor/widgets/rounded_background_text/rounded_background_text_field.dart';

/// A widget representing a text layer in the sticker editor.
class LayerWidgetTextItem extends StatefulWidget {
  /// Creates a [LayerWidgetTextItem] with the given text layer and editor
  /// configurations.
  const LayerWidgetTextItem({
    super.key,
    required this.layer,
    required this.textEditorConfigs,
    this.inlineEdit,
    required this.showMoveCursor,
    this.onHitChanged,
    this.playTimeNotifier,
    this.mainBodySize = Size.zero,
    this.mainEditorLayer,
  });

  /// The text layer represented by this widget.
  final TextLayer layer;

  /// Configuration settings for the text editor.
  final TextEditorConfigs textEditorConfigs;

  /// The edit in progress when [layer] is being typed into on the canvas,
  /// or `null` while it is only painted.
  final InlineTextEditSession? inlineEdit;

  /// Notifies whether the move cursor should be shown.
  final ValueNotifier<bool> showMoveCursor;

  /// Callback function that is triggered when a hit status changes.
  ///
  /// The [onHitChanged] function takes a boolean parameter [hasHit] which
  /// indicates whether a hit has occurred (true) or not (false).
  final Function(bool hasHit)? onHitChanged;

  /// The video playback position, which decides the active entry of
  /// [TextLayer.highlights] and how much of a revealing text shows (see
  /// [TextLayer.revealedLengthAt]). Without it no highlight is shown and the
  /// whole text is.
  final ValueListenable<Duration>? playTimeNotifier;

  /// The size of the main editor's body, which
  /// [TextEditorConfigs.layerBounds] derives the area the layer stays inside
  /// from. An empty size sets no limit.
  final Size mainBodySize;

  /// The layer [layer] was copied from, as the main editor places it in
  /// [mainBodySize], when [layer] is drawn in another space, such as the
  /// crop editor's preview of the uncropped image.
  ///
  /// The lines then wrap where they wrap in the main editor. Defaults to
  /// [layer].
  final TextLayer? mainEditorLayer;

  /// The font size the text of [layer] renders at.
  static double _renderedFontSize(
    TextLayer layer,
    TextEditorConfigs textEditorConfigs,
  ) => textEditorConfigs.initFontSize * layer.scale * layer.fontScale;

  /// The glass the letters of [layer] are cut from at the size they render
  /// at, or `null` when its look is not glass.
  static TextLayerGlass? glassOf(
    TextLayer layer,
    TextEditorConfigs textEditorConfigs,
  ) => layer.effect?.glassFor(_renderedFontSize(layer, textEditorConfigs));

  /// Renders [layer] laid out at [size] with the entry of
  /// [TextLayer.highlights] at [highlightIndex] active, or with none when
  /// [highlightIndex] is `null`, and only the first [revealedLength] UTF-16
  /// code units of its text drawn, or all of it when that is `null`.
  ///
  /// This is what a capture reads instead of the on-screen boundary, which
  /// shows whichever highlight the playback position happens to be on.
  /// [bounds] is the part of the layer the image holds, see
  /// [RoundedBackgroundText.toImage].
  ///
  /// [TextLayer.effect] is drawn at [effectFrame], or at its
  /// `TextLayerEffect.stillFrame` when that is `null`.
  ///
  /// With [asGlassMap], the image is the map of the glass the letters are cut
  /// from, showing through [glassMask] when there is one; see [glassOf].
  static Future<ui.Image> renderContent(
    BuildContext context, {
    required TextLayer layer,
    required TextEditorConfigs textEditorConfigs,
    required Size size,
    required double pixelRatio,
    Rect? bounds,
    Size mainBodySize = Size.zero,
    TextLayer? mainEditorLayer,
    int? highlightIndex,
    int? revealedLength,
    int? effectFrame,
    bool asGlassMap = false,
    LayerMask? glassMask,
  }) {
    return _buildText(
      layer: layer,
      textEditorConfigs: textEditorConfigs,
      mainBodySize: mainBodySize,
      mainEditorLayer: mainEditorLayer,
      highlightIndex: highlightIndex,
      revealedLength: revealedLength,
      effectFrame: effectFrame ?? layer.effect?.stillFrame ?? 0,
    ).toImage(
      context,
      size: size,
      pixelRatio: pixelRatio,
      bounds: bounds,
      glass: asGlassMap ? glassOf(layer, textEditorConfigs) : null,
      glassMask: glassMask,
    );
  }

  /// Whether [TextEditorConfigs.layerBounds] wrap [layer], placed in
  /// [mainBodySize], onto more lines than it takes without them.
  ///
  /// `false` for a layer that does not [TextLayer.wrapAtLayerBounds], since
  /// the bounds then do not limit it.
  static bool wrapsAtLayerBounds(
    BuildContext context, {
    required TextLayer layer,
    required TextEditorConfigs textEditorConfigs,
    required Size mainBodySize,
  }) {
    return _buildText(
      layer: layer,
      textEditorConfigs: textEditorConfigs,
      mainBodySize: mainBodySize,
      mainEditorLayer: null,
      highlightIndex: null,
    ).wrapsAtMaxWidth(context);
  }

  /// How wide [layer] may be within [TextEditorConfigs.layerBounds], which
  /// sets no limit for a layer that does not [TextLayer.wrapAtLayerBounds].
  ///
  /// `max` is the longest line the bounds hold along the text, `soft` the
  /// room around the center of the layer before its lines reach an edge.
  /// Both are measured on [mainEditorLayer] in [mainBodySize] and are
  /// [double.infinity] when nothing limits the layer.
  static ({double max, double soft}) _widthLimits(
    TextLayer layer,
    TextEditorConfigs textEditorConfigs,
    Size mainBodySize,
    TextLayer? mainEditorLayer,
  ) {
    final layerBounds = textEditorConfigs.layerBounds;
    // The body has no size before its first layout.
    if (layerBounds == null ||
        !layer.wrapAtLayerBounds ||
        mainBodySize.isEmpty ||
        !mainBodySize.isFinite) {
      return (max: double.infinity, soft: double.infinity);
    }
    final placed = mainEditorLayer ?? layer;
    // A copy drawn in another space is scaled along with its widths.
    final copyScale = placed.scale == 0 ? 1.0 : layer.scale / placed.scale;
    final bounds = layerBounds(mainBodySize);
    return (
      max: _lineLength(bounds, bounds.center, placed.rotation) * copyScale,
      soft:
          _lineLength(
            bounds,
            mainBodySize.center(placed.offset),
            placed.rotation,
          ) *
          copyScale,
    );
  }

  /// The longest line at [angle] that is centered on [point] and stays
  /// inside [bounds], or `0` when [point] lies outside them.
  static double _lineLength(Rect bounds, Offset point, double angle) {
    final cosine = cos(angle).abs();
    final sine = sin(angle).abs();
    var halfLength = double.infinity;
    // A line parallel to an axis never reaches the edges across it.
    if (cosine > precisionErrorTolerance) {
      final room = min(point.dx - bounds.left, bounds.right - point.dx);
      halfLength = min(halfLength, room / cosine);
    }
    if (sine > precisionErrorTolerance) {
      final room = min(point.dy - bounds.top, bounds.bottom - point.dy);
      halfLength = min(halfLength, room / sine);
    }
    return max(0.0, halfLength * 2);
  }

  static RoundedBackgroundText _buildText({
    required TextLayer layer,
    required TextEditorConfigs textEditorConfigs,
    required Size mainBodySize,
    required TextLayer? mainEditorLayer,
    required int? highlightIndex,
    int? revealedLength,
    int effectFrame = 0,
    Function(bool hasHit)? onHitTestResult,
  }) {
    var style = TextStyle(
      fontSize: _renderedFontSize(layer, textEditorConfigs),
      color: layer.color,
      overflow: TextOverflow.ellipsis,
    );

    final maxTextWidth = layer.maxTextWidth;
    final widthLimits = _widthLimits(
      layer,
      textEditorConfigs,
      mainBodySize,
      mainEditorLayer,
    );

    // Shadows, the outline and the letter and word spacing are measured at
    // the unscaled font size, so they grow with the text when the layer is
    // scaled.
    final effectScale = layer.scale * layer.fontScale;

    // Get the full style including shadows
    TextStyle finalStyle;
    if (layer.textStyle != null) {
      finalStyle = layer.textStyle!
          .scaleLayerEffects(effectScale)
          .copyWith(
            fontSize: style.fontSize,
            fontWeight: layer.textStyle!.fontWeight ?? style.fontWeight,
            color: style.color,
            fontFamily: layer.textStyle!.fontFamily ?? style.fontFamily,
          );
    } else {
      finalStyle = style;
    }

    // The effect is measured against the font size the text renders at, so
    // it grows with the text.
    final effect = layer.effect;
    final renderedFontSize = style.fontSize!;
    // The shadows the text casts on its own, which a glitch slides sideways
    // along with the glyphs.
    final ownShadows = finalStyle.shadows ?? const <Shadow>[];
    final ownOutline = (
      width: layer.outlineWidth * effectScale,
      color: layer.outlineColor,
    );
    final outline =
        effect?.outlineFor(
          renderedFontSize,
          width: ownOutline.width,
          color: ownOutline.color,
        ) ??
        ownOutline;
    if (effect != null) {
      final effectShadows = effect.shadowsAt(
        renderedFontSize,
        frame: effectFrame,
      );
      if (effectShadows.isNotEmpty) {
        finalStyle = finalStyle.copyWith(
          shadows: [...?finalStyle.shadows, ...effectShadows],
        );
      }
    }

    final box = layer.box;

    return RoundedBackgroundText.rich(
      enableHitBoxCorrection: true,
      // The box is in the layer's units, like maxTextWidth.
      box: box?.copyWith(size: box.size * layer.scale),
      maxTextWidth: maxTextWidth == null
          ? double.infinity
          : maxTextWidth * layer.scale,
      maxWidth: widthLimits.max,
      softMaxWidth: widthLimits.soft,
      onHitTestResult: onHitTestResult,
      text: _highlightedSpan(layer, finalStyle, highlightIndex),
      backgroundColor: layer.background,
      textAlign: layer.align,
      leadingDistribution: textEditorConfigs.style.leadingDistribution,
      outlineWidth: outline.width,
      outlineColor: outline.color,
      gradient:
          effect?.gradientAt(
            effectFrame,
            textColor: layer.color,
            gradient: layer.gradient,
          ) ??
          layer.gradient,
      curvature: layer.curvature,
      reserveEffectSpace: true,
      visibleLength: revealedLength,
      effectSlices: effect?.slicesAt(renderedFontSize, effectFrame) ?? const [],
      effectPaint: effect != null && (effect.paintsText || effect.isGlass)
          ? TextLayerEffectPaint(
              effect: effect,
              fontSize: renderedFontSize,
              frame: effectFrame,
            )
          : null,
      effectReach:
          effect?.reachFor(renderedFontSize, shadows: ownShadows) ??
          Offset.zero,
      highlights: [
        for (final highlight in layer.highlights)
          if (highlight.isValid) _highlightRange(layer, highlight),
      ],
      activeHighlight:
          highlightIndex != null && highlightIndex < layer.highlights.length
          ? _highlightRange(layer, layer.highlights[highlightIndex])
          : null,
      highlightStyle: layer.highlightStyle,
    );
  }

  /// The text of [layer] in [style], with the highlight at [highlightIndex]
  /// drawn in [TextLayer.highlightColor].
  ///
  /// Only the color changes, so the layout, and with it the layer's size, is
  /// the same whichever highlight is active. What else makes it stand out,
  /// see [TextLayer.highlightStyle], is painted by [RoundedBackgroundText].
  static TextSpan _highlightedSpan(
    TextLayer layer,
    TextStyle style,
    int? highlightIndex,
  ) {
    final text = layer.displayText;
    if (highlightIndex == null || highlightIndex >= layer.highlights.length) {
      return TextSpan(text: text, style: style);
    }

    final TextRange(:start, :end) = _highlightRange(
      layer,
      layer.highlights[highlightIndex],
    );
    if (start == end) return TextSpan(text: text, style: style);

    return TextSpan(
      style: style,
      children: [
        TextSpan(text: text.substring(0, start)),
        TextSpan(
          text: text.substring(start, end),
          style: TextStyle(color: layer.highlightColor),
        ),
        TextSpan(text: text.substring(end)),
      ],
    );
  }

  /// The part of the drawn text of [layer] that [highlight] covers.
  static TextRange _highlightRange(TextLayer layer, TextHighlight highlight) {
    final length = layer.displayText.length;
    final start = highlight.start.clamp(0, length);
    return TextRange(start: start, end: highlight.end.clamp(start, length));
  }

  @override
  State<LayerWidgetTextItem> createState() => _LayerWidgetTextItemState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    layer.debugFillProperties(properties);
  }
}

class _LayerWidgetTextItemState extends State<LayerWidgetTextItem> {
  int? _highlightIndex;
  int? _revealedLength;
  int _effectFrame = 0;

  @override
  void initState() {
    super.initState();
    widget.playTimeNotifier?.addListener(_onPlayTimeChanged);
    _highlightIndex = _resolveHighlightIndex();
    _revealedLength = _resolveRevealedLength();
    _effectFrame = _resolveEffectFrame();
  }

  @override
  void didUpdateWidget(covariant LayerWidgetTextItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playTimeNotifier != widget.playTimeNotifier) {
      oldWidget.playTimeNotifier?.removeListener(_onPlayTimeChanged);
      widget.playTimeNotifier?.addListener(_onPlayTimeChanged);
    }
    _highlightIndex = _resolveHighlightIndex();
    _revealedLength = _resolveRevealedLength();
    _effectFrame = _resolveEffectFrame();
  }

  @override
  void dispose() {
    widget.playTimeNotifier?.removeListener(_onPlayTimeChanged);
    super.dispose();
  }

  /// The playback position moves every frame while a highlight stays on for a
  /// whole word, so this only rebuilds when the active highlight, the
  /// revealed part of the text or the frame of an animated effect changes.
  void _onPlayTimeChanged() {
    final index = _resolveHighlightIndex();
    final revealed = _resolveRevealedLength();
    final effectFrame = _resolveEffectFrame();
    if (index != _highlightIndex ||
        revealed != _revealedLength ||
        effectFrame != _effectFrame) {
      setState(() {
        _highlightIndex = index;
        _revealedLength = revealed;
        _effectFrame = effectFrame;
      });
    }
  }

  /// The frame of the layer's effect the playback position is on, or its
  /// still frame without a playback position.
  int _resolveEffectFrame() {
    final playTime = widget.playTimeNotifier;
    if (playTime == null) return widget.layer.effect?.stillFrame ?? 0;
    return widget.layer.effectFrameAt(playTime.value);
  }

  int? _resolveRevealedLength() {
    final playTime = widget.playTimeNotifier;
    if (playTime == null) return null;
    return widget.layer.revealedLengthAt(playTime.value);
  }

  int? _resolveHighlightIndex() {
    final playTime = widget.playTimeNotifier;
    if (playTime == null) return null;
    return widget.layer.highlightIndexAt(playTime.value);
  }

  void _handleLayerHit(bool hasHit) {
    final layer = widget.layer;
    final showMoveCursor = widget.showMoveCursor;
    // Update hit detection and cursor visibility state.
    if (layer.hit != hasHit || showMoveCursor.value != hasHit) {
      layer.hit = hasHit;
      showMoveCursor.value = hasHit;
    }
    layer.hit = hasHit;
    widget.onHitChanged?.call(hasHit);
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.inlineEdit;
    if (session != null) return _buildInline(session);
    return LayerWidgetTextItem._buildText(
      layer: widget.layer,
      textEditorConfigs: widget.textEditorConfigs,
      mainBodySize: widget.mainBodySize,
      mainEditorLayer: widget.mainEditorLayer,
      highlightIndex: _highlightIndex,
      revealedLength: _revealedLength,
      effectFrame: _effectFrame,
      onHitTestResult: _handleLayerHit,
    );
  }

  /// The layer's text as a field, at the same size the painted layer uses.
  Widget _buildInline(InlineTextEditSession session) {
    final layer = widget.layer;
    final configs = widget.textEditorConfigs;
    final fontSize = configs.initFontSize * layer.scale * session.fontScale;
    final effectScale = layer.scale * session.fontScale;
    final effect = layer.effect;
    var style = session.selectedTextStyle
        .scaleLayerEffects(effectScale)
        .copyWith(fontSize: fontSize, color: session.textColor);
    final effectShadows =
        effect?.shadowsAt(fontSize, frame: _effectFrame) ?? const <Shadow>[];
    if (effectShadows.isNotEmpty) {
      style = style.copyWith(shadows: [...?style.shadows, ...effectShadows]);
    }
    final ownOutline = (
      width: session.outlineWidth * effectScale,
      color: session.outlineColor,
    );
    final outline =
        effect?.outlineFor(
          fontSize,
          width: ownOutline.width,
          color: ownOutline.color,
        ) ??
        ownOutline;
    final box = session.editingBox(layer);
    final scaledBox = box?.copyWith(size: box.size * layer.scale);
    final wrapWidth = layer.maxTextWidth == null
        ? null
        : layer.maxTextWidth! * layer.scale;

    Widget field = RoundedBackgroundTextField(
      key: ValueKey('inline-text-${layer.id}'),
      controller: session.textCtrl,
      focusNode: session.focusNode,
      configs: configs,
      style: style,
      backgroundColor: session.backgroundColor,
      textAlign: session.align,
      // Wraps where the painted layer wraps, so the lines keep their breaks.
      textWrapWidth: wrapWidth,
      cursorWidth: 2,
      cursorHeight: fontSize,
      outlineWidth: outline.width,
      outlineColor: outline.color,
      gradient:
          effect?.gradientAt(
            _effectFrame,
            textColor: session.textColor,
            gradient: session.gradient,
          ) ??
          session.gradient,
      curvature: session.curvature,
      effectPaint: effect != null && (effect.paintsText || effect.isGlass)
          ? TextLayerEffectPaint(
              effect: effect,
              fontSize: fontSize,
              frame: _effectFrame,
            )
          : null,
      box: scaledBox,
      // The editor ends the edit on a click outside the layer. Any other
      // click, on the padding, a handle or a format bar, keeps typing.
      onTapOutside: (_) {},
    );
    if (scaledBox == null) field = IntrinsicWidth(child: field);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): session.cancel,
        if (configs.enableSubmitShortcut) ...{
          const SingleActivator(LogicalKeyboardKey.enter, control: true):
              session.done,
          const SingleActivator(LogicalKeyboardKey.enter, meta: true):
              session.done,
          const SingleActivator(LogicalKeyboardKey.numpadEnter, control: true):
              session.done,
          const SingleActivator(LogicalKeyboardKey.numpadEnter, meta: true):
              session.done,
        },
      },
      child: Listener(
        behavior: HitTestBehavior.deferToChild,
        onPointerDown: (_) => session.pointerOnText = true,
        child: field,
      ),
    );
  }
}
