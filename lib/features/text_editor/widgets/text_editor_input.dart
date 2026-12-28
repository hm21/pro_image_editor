import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '/core/models/editor_callbacks/text_editor_callbacks.dart';
import '/core/models/editor_configs/pro_image_editor_configs.dart';
import '/core/models/layers/layer.dart';
import '/shared/extensions/text_style_extension.dart';
import '/shared/widgets/layer/widgets/layer_glass_box.dart';
import '/shared/widgets/layer/widgets/layer_widget_text_item.dart';
import 'rounded_background_text/rounded_background_text_field.dart';

/// A widget for managing the text input in the text editor, providing a
/// customizable input area with styling and configuration options.
class TextEditorInput extends StatefulWidget {
  /// Creates a `TextEditorInput` widget with the required configurations,
  /// callbacks, and styling for text input management.
  ///
  /// - [callbacks]: Optional callbacks for text editor interactions.
  /// - [configs]: Configuration settings for the text editor.
  /// - [i18n]: Localization strings for tooltips and labels.
  /// - [heroTag]: Optional tag for hero animations during transitions.
  /// - [selectedTextStyle]: The text style applied to the input text.
  /// - [align]: The alignment of the text in the input field.
  /// - [textFontSize]: The font size of the input text.
  /// - [textColor]: The color of the input text.
  /// - [backgroundColor]: The background color of the text input field.
  /// - [layer]: The text layer being edited, if applicable.
  /// - [focusNode]: The focus node for managing input focus.
  /// - [textCtrl]: The text editing controller for managing input content.
  /// - [outlineWidth]: The outline thickness at [textFontSize].
  /// - [outlineColor]: The color of the outline.
  /// - [gradient]: The color gradient that fills the glyphs, if any.
  /// - [curvature]: How far the text bends into an arc.
  /// - [effect]: The look drawn on the glyphs, if any.
  const TextEditorInput({
    super.key,
    required this.callbacks,
    required this.configs,
    required this.heroTag,
    required this.focusNode,
    required this.i18n,
    required this.selectedTextStyle,
    required this.align,
    required this.textFontSize,
    required this.scaleFactor,
    required this.textColor,
    required this.backgroundColor,
    required this.layer,
    required this.textCtrl,
    required this.maxWidth,
    required this.cursorWidth,
    this.outlineWidth = 0,
    this.outlineColor = const Color(0xFF000000),
    this.gradient,
    this.curvature = 0,
    this.effect,
  });

  /// Optional callbacks for text editor interactions.
  final TextEditorCallbacks? callbacks;

  /// Configuration settings for the text editor.
  final TextEditorConfigs configs;

  /// Localization strings for tooltips and labels.
  final I18nTextEditor i18n;

  /// Optional tag for hero animations during transitions.
  final String? heroTag;

  /// The text style applied to the input text.
  final TextStyle selectedTextStyle;

  /// The alignment of the text in the input field.
  final TextAlign align;

  /// The font size of the input text.
  final double textFontSize;

  /// The width of the text cursor in the text editor input, measured in
  /// logical pixels.
  final double cursorWidth;

  /// The maximum width available for the text before the text will overflow.
  final double maxWidth;

  /// The scale factor to transform the textfield
  final double scaleFactor;

  /// The color of the input text.
  final Color textColor;

  /// The background color of the text input field.
  final Color backgroundColor;

  /// The text layer being edited, if applicable.
  final TextLayer? layer;

  /// The focus node for managing input focus.
  final FocusNode focusNode;

  /// The text editing controller for managing input content.
  final TextEditingController textCtrl;

  /// The thickness of the outline around each glyph at [textFontSize].
  final double outlineWidth;

  /// The color of the outline.
  final Color outlineColor;

  /// A color gradient that fills the glyphs in place of [textColor], or
  /// `null` to fill them with [textColor].
  final TextGradient? gradient;

  /// How far the text bends into an arc, from `-1` to `1`; `0` keeps it
  /// straight. The field shows the bend while it does not have
  /// [focusNode]. See [TextLayer.curvature].
  final double curvature;

  /// The look drawn on the glyphs, or `null` for none. See
  /// [TextLayer.effect]. An animated one plays in a loop.
  final TextLayerEffect? effect;

  @override
  State<TextEditorInput> createState() => _TextEditorInputState();
}

class _TextEditorInputState extends State<TextEditorInput>
    with SingleTickerProviderStateMixin {
  /// Plays an animated [TextEditorInput.effect] in a loop.
  late final Ticker _effectTicker = createTicker(_onEffectTick);

  /// The frame of [TextEditorInput.effect] the field shows.
  int _effectFrame = 0;

  /// Keeps the field, with its focus and the keyboard, as it moves in and out
  /// of the place [_buildPlaceholder] holds for it.
  final _fieldKey = GlobalKey();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncEffectTicker();
  }

  @override
  void didUpdateWidget(covariant TextEditorInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.effect != widget.effect) _syncEffectTicker();
  }

  @override
  void dispose() {
    _effectTicker.dispose();
    super.dispose();
  }

  /// Plays an animated effect, unless motion is reduced, when the field
  /// holds the effect's still frame, as it does for one that does not move.
  void _syncEffectTicker() {
    final effect = widget.effect;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (effect != null && effect.isAnimated && !reduceMotion) {
      if (!_effectTicker.isActive) _effectTicker.start();
      return;
    }
    if (_effectTicker.isActive) _effectTicker.stop();
    _effectFrame = effect?.stillFrame ?? 0;
  }

  void _onEffectTick(Duration elapsed) {
    final frame = widget.effect?.frameAt(elapsed) ?? 0;
    if (frame != _effectFrame) setState(() => _effectFrame = frame);
  }

  /// The selected style with its shadows and its letter and word spacing
  /// grown with the font size, as the finished layer grows them (see
  /// `LayerWidgetTextItem`).
  TextStyle get _layerStyle => widget.selectedTextStyle.scaleLayerEffects(
    widget.textFontSize / widget.configs.initFontSize,
  );

  Widget _flightShuttleBuilder(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection flightDirection,
    BuildContext fromHeroContext,
    BuildContext toHeroContext,
  ) {
    final isOpening = flightDirection == HeroFlightDirection.push;
    if (isOpening) {
      // The field itself stays where it is, so it can be typed into at once.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.focusNode.requestFocus();
      });
    }

    final layerContext = isOpening ? fromHeroContext : toHeroContext;
    final text = _layerText(layerContext);
    if (text == null) return (layerContext.widget as Hero).child;

    // The font sizes are what has to match at both ends. The boxes the text
    // flies between do not say, as a selected layer has space around its text.
    final fieldScale = widget.scaleFactor / text.layer.scale;
    final layerScale = _scaleOnScreen(layerContext, flightContext);

    return AnimatedBuilder(
      animation: animation,
      builder: (_, child) {
        final share = 1 - animation.value;
        final scale = lerpDouble(fieldScale, layerScale, share)!;
        return Transform(
          alignment: Alignment.center,
          transform: _turnTowardsLayer(share)
            ..scaleByDouble(scale, scale, scale, 1),
          child: child,
        );
      },
      child: OverflowBox(
        minWidth: 0,
        minHeight: 0,
        maxWidth: double.infinity,
        maxHeight: double.infinity,
        child: InheritedTheme.captureAll(layerContext, text),
      ),
    );
  }

  /// The text the layer in [heroContext] shows.
  LayerWidgetTextItem? _layerText(BuildContext heroContext) {
    LayerWidgetTextItem? text;
    void visit(Element element) {
      if (text != null) return;
      if (element.widget case final LayerWidgetTextItem item) {
        text = item;
      } else {
        element.visitChildren(visit);
      }
    }

    // The layer's page is not being built while the flight starts.
    (heroContext as Element).visitChildren(visit);
    return text;
  }

  /// How much larger than laid out [heroContext] shows where the text flies,
  /// such as in an editor that is zoomed in or fitted into its place.
  double _scaleOnScreen(BuildContext heroContext, BuildContext flightContext) {
    final box = heroContext.findRenderObject();
    final overlay = Overlay.maybeOf(flightContext)?.context.findRenderObject();
    return box?.getTransformTo(overlay).getMaxScaleOnAxis() ?? 1;
  }

  /// Holds the place of the text while it flies.
  ///
  /// The field is there already as the text flies to it, only not to be seen,
  /// so it has the focus and the keyboard opens right away. It goes as soon as
  /// the text leaves it, and the keyboard with it.
  Widget _buildPlaceholder(BuildContext context, Size size, Widget child) {
    final isLeaving = !(ModalRoute.isCurrentOf(context) ?? true);
    return isLeaving
        ? SizedBox.fromSize(size: size)
        : Opacity(opacity: 0, child: child);
  }

  /// How the text is turned at [share] of the way from the field, where it is
  /// upright, to its layer, which can be rotated and flipped.
  Matrix4 _turnTowardsLayer(double share) {
    final layer = widget.layer;
    if (layer == null) return Matrix4.identity();
    // The short way around.
    final rotation = atan2(sin(layer.rotation), cos(layer.rotation));
    return Matrix4.identity()
      ..setEntry(3, 2, 0.001)
      ..rotateX(layer.flipY ? pi * share : 0)
      ..rotateY(layer.flipX ? pi * share : 0)
      ..rotateZ(rotation * share);
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: widget.configs.inputTextFieldAlign,
      child: Padding(
        padding: widget.configs.style.textFieldPadding,
        child: SingleChildScrollView(
          clipBehavior: Clip.none,
          scrollDirection: Axis.horizontal,
          padding: widget.configs.style.textFieldMargin,
          child: IntrinsicWidth(
            child: SingleChildScrollView(
              clipBehavior: Clip.none,
              padding: widget.configs.enableAutoOverflow
                  ? null
                  : const EdgeInsets.symmetric(horizontal: 16.0),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: widget.maxWidth),
                child: LayerGlassBox(
                  enabled: widget.effect?.isGlass ?? false,
                  child: _buildInputField(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInputField() {
    final layerStyle = _layerStyle;
    final effect = widget.effect;
    final shadows = widget.configs.style.inputShadows ?? layerStyle.shadows;
    final effectShadows =
        effect?.shadowsAt(widget.textFontSize, frame: _effectFrame) ??
        const <Shadow>[];
    final ownOutline = (width: widget.outlineWidth, color: widget.outlineColor);
    final outline =
        effect?.outlineFor(
          widget.textFontSize,
          width: ownOutline.width,
          color: ownOutline.color,
        ) ??
        ownOutline;
    return Transform.scale(
      scale: widget.scaleFactor,
      child: Hero(
        flightShuttleBuilder: _flightShuttleBuilder,
        placeholderBuilder: _buildPlaceholder,
        tag: widget.heroTag ?? 'Text-Image-Editor-Empty-Hero',
        child: Container(
          key: _fieldKey,
          padding: widget.configs.style.inputTextFieldPadding,
          decoration: BoxDecoration(
            color: widget.configs.style.inputTextFieldBackground,
            border: Border.all(
              color: widget.configs.style.inputTextFieldBorderColor,
              width: 1,
            ),
            borderRadius: widget.configs.style.inputTextFieldBorderRadius,
          ),
          child: RoundedBackgroundTextField(
            key: const ValueKey('rounded-background-text-editor-field'),
            maxTextWidth: widget.maxWidth,
            controller: widget.textCtrl,
            focusNode: widget.focusNode,
            onChanged: (value) {
              widget.callbacks?.handleChanged(value);
              setState(() {});
            },
            onEditingComplete: widget.callbacks?.handleEditingComplete,
            onSubmitted: widget.callbacks?.handleSubmitted,
            textAlign: widget.textCtrl.text.isEmpty
                ? TextAlign.center
                : widget.align,
            configs: widget.configs,
            cursorHeight: widget.textFontSize,
            cursorWidth: widget.cursorWidth,
            hint: widget.i18n.inputHintText,
            hintStyle: widget.selectedTextStyle.copyWith(
              color: widget.configs.style.inputHintColor,
              fontSize: widget.textFontSize,
              letterSpacing: widget.configs.style.inputLetterSpacing,
              shadows: widget.configs.style.inputShadows ?? layerStyle.shadows,
            ),
            backgroundColor: widget.backgroundColor,
            // The spacing and the decoration of the layer's own style show
            // while it is typed, as the finished layer draws them.
            style: layerStyle.copyWith(
              color: widget.textColor,
              fontSize: widget.textFontSize,
              letterSpacing:
                  layerStyle.letterSpacing ??
                  widget.configs.style.inputLetterSpacing,
              shadows: effectShadows.isEmpty
                  ? shadows
                  : [...?shadows, ...effectShadows],
              decoration: layerStyle.decoration ?? TextDecoration.none,
            ),
            outlineWidth: outline.width,
            outlineColor: outline.color,
            effectPaint: effect != null && (effect.paintsText || effect.isGlass)
                ? TextLayerEffectPaint(
                    effect: effect,
                    fontSize: widget.textFontSize,
                    frame: _effectFrame,
                  )
                : null,
            gradient: effect == null
                ? widget.gradient
                : effect.gradientAt(
                    _effectFrame,
                    textColor: widget.textColor,
                    gradient: widget.gradient,
                  ),
            curvature: widget.curvature,
            // A layer's text gets the focus as it flies in.
            autofocus: widget.layer == null,
          ),
        ),
      ),
    );
  }
}
