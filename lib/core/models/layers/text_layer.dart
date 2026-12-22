import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '/core/constants/int_constants.dart';
import '/shared/extensions/color_extension.dart';
import '/shared/extensions/num_extension.dart';
import '/shared/utils/layer_animation_progress.dart';
import '/shared/utils/parser/double_parser.dart';
import '/shared/utils/parser/int_parser.dart';
import '/shared/utils/text_capitals.dart';
import 'enums/layer_background_mode.dart';
import 'layer.dart';
import 'layer_interaction.dart';

/// The [TextLayer.highlightColor] a layer gets when none is given: a warm
/// yellow that reads on light and dark text alike.
const Color kDefaultTextHighlightColor = Color(0xFFFFD60A);

/// Represents a text layer with customizable properties.
class TextLayer extends Layer {
  /// Creates a new text layer with customizable properties.
  ///
  /// The [text] parameter specifies the text content of the layer.
  /// The [colorMode] parameter sets the color mode for the text.
  /// The [color] parameter specifies the text color (default is Colors.white).
  /// The [background] parameter defines the background color for the text
  /// (default is Colors.transparent).
  /// The [align] parameter determines the text alignment within the layer
  /// (default is TextAlign.left).
  /// The [outlineWidth] and [outlineColor] parameters draw an outline around
  /// each glyph (no outline by default).
  /// The [gradient] parameter fills the glyphs with a color gradient in place
  /// of [color] (none by default).
  /// The [wrapAtLayerBounds] parameter lets the layer reach past
  /// `TextEditorConfigs.layerBounds` instead of wrapping its lines there
  /// (it wraps by default).
  /// The [curvature] parameter bends the text into an arc (straight by
  /// default).
  /// The [effect] parameter draws a look such as a glow or a glitch on the
  /// glyphs (none by default).
  /// The [uppercase] parameter draws the text in capital letters without
  /// changing [text] (off by default).
  /// The other optional parameters such as [textStyle], [offset], [rotation],
  /// [scale], [id], [flipX], and [flipY]
  /// can be used to customize the position, appearance, and behavior of the
  /// text layer.
  TextLayer({
    required this.text,
    this.customSecondaryColor = false,
    this.hit = false,
    this.textStyle,
    this.colorMode = LayerBackgroundMode.backgroundAndColor,
    this.color = const Color(0xFF000000),
    this.background = const Color(0xFFFFFFFF),
    this.align = TextAlign.left,
    this.fontScale = 1.0,
    this.maxTextWidth,
    this.box,
    this.outlineWidth = 0,
    this.outlineColor = _defaultOutlineColor,
    this.gradient,
    this.wrapAtLayerBounds = true,
    this.curvature = 0,
    this.effect,
    this.uppercase = false,
    List<TextHighlight>? highlights,
    this.highlightColor = kDefaultTextHighlightColor,
    this.highlightStyle = const TextHighlightStyle(),
    super.offset,
    super.rotation,
    super.scale,
    super.id,
    super.flipX,
    super.flipY,
    super.interaction,
    super.meta,
    super.boxConstraints,
    super.key,
    super.groupId,
    super.startTime,
    super.endTime,
    super.enterDuration,
    super.exitDuration,
    super.enterCurve,
    super.exitCurve,
    super.transitionBuilder,
    super.animations,
    super.keyframes,
    super.mask,
    super.blendMode,
    super.opacity,
  }) : highlights = highlights ?? <TextHighlight>[];

  /// Factory constructor for creating a TextLayer instance from a Layer
  /// instance and a map.
  factory TextLayer.fromMap(
    Layer layer,
    Map<String, dynamic> map, {
    Function(String key)? keyConverter,
  }) {
    keyConverter ??= (String key) => key;

    /// Helper function to determine the text decoration style from a string.
    TextDecoration getDecoration(String decoration) {
      if (decoration.contains('combine')) {
        /// List to hold multiple text decoration styles if combined.
        List<TextDecoration> decorations = [];

        /// Adds line-through decoration if specified.
        if (decoration.contains('lineThrough')) {
          decorations.add(TextDecoration.lineThrough);
        }

        /// Adds overline decoration if specified.
        if (decoration.contains('overline')) {
          decorations.add(TextDecoration.overline);
        }

        /// Adds underline decoration if specified.
        if (decoration.contains('underline')) {
          decorations.add(TextDecoration.underline);
        }

        /// Combines multiple decorations into a single TextDecoration.
        return TextDecoration.combine(decorations);
      } else {
        /// Checks and returns line-through decoration.
        if (decoration.contains('lineThrough')) {
          return TextDecoration.lineThrough;
        }
        /// Checks and returns overline decoration.
        else if (decoration.contains('overline')) {
          return TextDecoration.overline;
        }
        /// Checks and returns underline decoration.
        else if (decoration.contains('underline')) {
          return TextDecoration.underline;
        }
      }

      /// Returns no decoration if none is specified.
      return TextDecoration.none;
    }

    /// Optional properties for text styling from the map.
    String? fontFamily = map[keyConverter('fontFamily')] as String?;
    double? wordSpacing = tryParseDouble(map[keyConverter('wordSpacing')]);
    double? height = tryParseDouble(map[keyConverter('height')]);
    double? letterSpacing = tryParseDouble(map[keyConverter('letterSpacing')]);
    double? fontScale = tryParseDouble(map[keyConverter('fontScale')]) ?? 1.0;
    int? fontWeight = tryParseInt(map[keyConverter('fontWeight')]);
    String? fontStyle = map[keyConverter('fontStyle')] as String?;
    String? decoration = map[keyConverter('decoration')] as String?;

    // Parse shadows
    final shadows = List.from(map[keyConverter('shadows')] ?? []).map((raw) {
      final c = safeParseInt(raw['color']);
      final b = safeParseDouble(raw['blurRadius']);
      final ox = safeParseDouble(raw['offsetX']);
      final oy = safeParseDouble(raw['offsetY']);

      return Shadow(color: Color(c), blurRadius: b, offset: Offset(ox, oy));
    }).toList();

    final outlineColor = map[keyConverter('outlineColor')];
    final gradient = map[keyConverter('gradient')] is Map
        ? TextGradient.fromMap(
            Map<String, dynamic>.from(map[keyConverter('gradient')] as Map),
          )
        : null;
    final effect = map[keyConverter('effect')] is Map
        ? TextLayerEffect.fromMap(
            Map<String, dynamic>.from(map[keyConverter('effect')] as Map),
          )
        : null;

    /// Constructs and returns a TextLayer instance with properties derived
    /// from the map.
    return TextLayer(
      id: layer.id,
      flipX: layer.flipX,
      flipY: layer.flipY,
      interaction: layer.interaction,
      offset: layer.offset,
      rotation: layer.rotation,
      scale: layer.scale,
      meta: layer.meta,
      boxConstraints: layer.boxConstraints,
      groupId: layer.groupId,
      startTime: layer.startTime,
      endTime: layer.endTime,
      enterDuration: layer.enterDuration,
      exitDuration: layer.exitDuration,
      enterCurve: layer.enterCurve,
      exitCurve: layer.exitCurve,
      animations: layer.animations,
      keyframes: layer.keyframes,
      mask: layer.mask,
      blendMode: layer.blendMode,
      opacity: layer.opacity,
      text: map[keyConverter('text')] ?? '-',
      fontScale: fontScale,
      maxTextWidth: tryParseDouble(map[keyConverter('maxTextWidth')]),
      box: map[keyConverter('box')] is Map
          ? TextLayerBox.fromMap(
              Map<String, dynamic>.from(map[keyConverter('box')] as Map),
            )
          : null,
      outlineWidth: safeParseDouble(map[keyConverter('outlineWidth')]),
      outlineColor: outlineColor != null
          ? Color(safeParseInt(outlineColor))
          : _defaultOutlineColor,
      gradient: gradient != null && gradient.isValid ? gradient : null,
      wrapAtLayerBounds: map[keyConverter('wrapAtLayerBounds')] ?? true,
      curvature: clampCurvature(
        tryParseDouble(map[keyConverter('curvature')]) ?? 0,
      ),
      effect: effect,
      uppercase: map[keyConverter('uppercase')] ?? false,
      textStyle:
          fontFamily != null ||
              wordSpacing != null ||
              height != null ||
              letterSpacing != null ||
              fontWeight != null ||
              fontStyle != null ||
              decoration != null ||
              shadows.isNotEmpty
          ? TextStyle(
              fontFamily: fontFamily,
              height: height,
              wordSpacing: wordSpacing,
              letterSpacing: letterSpacing,
              decoration: decoration != null ? getDecoration(decoration) : null,
              fontStyle: fontStyle != null
                  ? FontStyle.values.firstWhere(
                      (element) => element.name == fontStyle,
                    )
                  : null,
              fontWeight: fontWeight != null
                  ? FontWeight.values.firstWhere(
                      (element) => element.value == fontWeight,
                    )
                  : null,
              shadows: shadows.isNotEmpty ? shadows : null,
            )
          : null,
      colorMode: LayerBackgroundMode.values.firstWhere(
        (element) => element.name == map[keyConverter!('colorMode')],
      ),
      color: Color(map[keyConverter('color')]),
      background: Color(map[keyConverter('background')]),
      align: TextAlign.values.firstWhere(
        (element) => element.name == map[keyConverter!('align')],
      ),
      customSecondaryColor: map[keyConverter('customSecondaryColor')] ?? false,
      highlights: (map[keyConverter('highlights')] as List<dynamic>?)
          ?.map(
            (e) => TextHighlight.fromMap(Map<String, dynamic>.from(e as Map)),
          )
          .where((highlight) => highlight.isValid)
          .toList(),
      highlightColor: map[keyConverter('highlightColor')] != null
          ? Color(safeParseInt(map[keyConverter('highlightColor')]))
          : kDefaultTextHighlightColor,
      highlightStyle: switch (map[keyConverter('highlightStyle')]) {
        final Map<dynamic, dynamic> style => TextHighlightStyle.fromMap(
          Map<String, dynamic>.from(style),
        ),
        _ => const TextHighlightStyle(),
      },
    );
  }

  /// Flag that indicates if the layers hit box is triggered.
  bool hit;

  /// The text content of the layer.
  String text;

  /// Whether the text is drawn in capital letters.
  ///
  /// [text] keeps the letters as they were typed, so turning it off brings
  /// them back. Each character keeps its length in capitals (see
  /// [displayText]), so [highlights] and the reveal animation point at the
  /// same characters either way.
  bool uppercase;

  /// The text as the layer draws it: [text], in capitals when [uppercase] is
  /// on. A character whose capital is longer than itself stays as it is,
  /// apart from `ß`, which becomes `ẞ`.
  String get displayText => uppercase ? textInCapitals(text) : text;

  /// The color mode for the text.
  LayerBackgroundMode colorMode;

  /// The text color.
  Color color;

  /// The background color for the text.
  Color background;

  /// This flag define if the secondary color is manually set.
  bool customSecondaryColor;

  /// The text alignment within the layer.
  TextAlign align;

  /// The font scale for text, to make text bigger or smaller.
  double fontScale;

  /// The maximum width that the text can occupy.
  ///
  /// If set, the text will be constrained to this width, and will wrap. If
  /// null, the text will not have a width constraint.
  double? maxTextWidth;

  /// A fixed box the text is laid out in, or `null` for a layer that grows
  /// with its text.
  ///
  /// The text wraps at the box width instead of [maxTextWidth], and the
  /// background fills the box. Set it to `null` to remove the box;
  /// [copyWith] cannot clear it.
  TextLayerBox? box;

  /// A custom text style for the text. Be careful the editor allow not to
  /// import and export this style.
  ///
  /// The offset and blur radius of its [TextStyle.shadows] are measured at a
  /// [fontScale] and [scale] of 1 and grow with the rendered font size.
  TextStyle? textStyle;

  /// The thickness of the outline drawn around each glyph, measured outward
  /// from the glyph edge.
  ///
  /// Like the shadows of [textStyle], it is measured at a [fontScale] and
  /// [scale] of 1 and grows with the rendered font size. `0` draws no
  /// outline.
  double outlineWidth;

  /// The color of the outline. Only drawn when [outlineWidth] is greater than
  /// `0`.
  Color outlineColor;

  static const _defaultOutlineColor = Color(0xFF000000);

  /// Whether the layer draws an outline around its glyphs.
  bool get hasOutline => outlineWidth > 0 && outlineColor.a > 0;

  /// A color gradient that fills the glyphs in place of [color], or `null`
  /// to fill them with [color].
  ///
  /// It spans the whole text, so a text that types itself out keeps each
  /// letter in its final color. An outline, the shadows and the active entry
  /// of [highlights] keep their own colors. Set it to `null` to remove the
  /// gradient; [copyWith] cannot clear it.
  TextGradient? gradient;

  /// Whether the glyphs are filled with [gradient] rather than [color].
  bool get hasGradient => gradient?.isValid ?? false;

  /// Whether the lines wrap where the layer would reach past
  /// `TextEditorConfigs.layerBounds`.
  ///
  /// When `false`, the layer keeps its line breaks however far it is scaled
  /// or moved, so large text can run past the edges of the bounds, where an
  /// export cuts it off. Without `layerBounds` it changes nothing.
  bool wrapAtLayerBounds;

  /// How far the text bends into an arc, from `-1` to `1`; `0` keeps it
  /// straight.
  ///
  /// A positive value bends it into an arch (`⌒`), its letters on the
  /// outside of a circle whose center lies below the text; a negative one
  /// into a bowl (`∪`), on the inside of a circle whose center lies above.
  ///
  /// The magnitude sets the angle the widest line sweeps around that circle,
  /// in proportion: `0.5` bends it through 150°, and `1` through 300°, most
  /// of the way around with a gap left between its ends. Text too short to
  /// sweep that far around the letters' own height bends less, so it does
  /// not crowd the center of the circle.
  ///
  /// All lines share the one center, as concentric arcs, each where its
  /// alignment puts it along the arc. The line nearest the center keeps its
  /// letter spacing; lines further out spread their letters in proportion
  /// to their distance from it, the way a bent block of text would. Each
  /// letter (grapheme cluster, so an emoji or a letter with its marks stays
  /// whole) is turned to stand upright on its arc; scripts whose letters
  /// join, such as Arabic or Devanagari, turn a word at a time so they stay
  /// joined.
  ///
  /// The background bends with the text into a band around each line. A
  /// [box] keeps its size and its rectangular background: the text is laid
  /// out in the box as straight text, then bent and placed inside the box by
  /// its vertical alignment; what the curve carries past the box is clipped
  /// like any overflowing text. Values outside `-1` to `1` are drawn as the
  /// nearest end of that range.
  double curvature;

  /// [value] kept within the range [curvature] allows, with anything that is
  /// not a number read as straight text.
  static double clampCurvature(double value) =>
      value.isNaN ? 0 : value.clamp(-1.0, 1.0);

  /// Whether the text is bent into an arc, see [curvature].
  bool get isCurved => clampCurvature(curvature) != 0;

  /// A look drawn on the glyphs, such as a neon halo, a 3D block or a
  /// glitch, or `null` for none. See [TextLayerEffect].
  ///
  /// It is drawn over the whole text, its outline included, and the layer
  /// grows by the room it takes, keeping its center. Set it to `null` to
  /// remove the effect; [copyWith] cannot clear it.
  ///
  /// An animated effect plays only while [playsEffect]; otherwise the layer
  /// shows its `TextLayerEffect.stillFrame`.
  TextLayerEffect? effect;

  /// Whether [effect] is animated and plays over time.
  ///
  /// A text with [highlights] or a text reveal already changes what it shows
  /// over time, so an animated effect on it holds its
  /// `TextLayerEffect.stillFrame` instead of playing.
  bool get playsEffect =>
      (effect?.isAnimated ?? false) &&
      highlights.isEmpty &&
      !animations.any((animation) => animation.isTextReveal);

  /// The frame of [effect] that shows [time] into the video, counted from
  /// [startTime], or its `TextLayerEffect.stillFrame` while it does not
  /// [playsEffect]. `0` without an effect.
  int effectFrameAt(Duration time) {
    final effect = this.effect;
    if (effect == null) return 0;
    if (!playsEffect) return effect.stillFrame;
    return effect.frameAt(time - (startTime ?? Duration.zero));
  }

  /// Parts of [text] that light up in [highlightColor] while the video plays
  /// through them, such as the words of a caption as they are spoken.
  ///
  /// Only a video editor, which knows the playback position, shows them. When
  /// more than one is active at the same time, the last one in the list wins.
  ///
  /// An exported layer carries an image per highlight in
  /// `ExportedLayer.highlightBytes`, and `ExportedLayer.frames` says which
  /// image to show when.
  List<TextHighlight> highlights;

  /// The text color of the active entry in [highlights].
  Color highlightColor;

  /// How the active entry in [highlights] stands out beyond its color: a box
  /// behind it, a line under it, a larger size, or by hiding the text around
  /// it. Nothing but the color changes by default.
  TextHighlightStyle highlightStyle;

  /// The index of the entry in [highlights] that is active [time] into the
  /// video, or `null` when none is.
  ///
  /// Highlight times are measured from [startTime], so [time] is converted
  /// first. Highlights are not clipped to the layer's own time range; the
  /// layer is simply not visible outside it.
  int? highlightIndexAt(Duration time) {
    final elapsed = time - (startTime ?? Duration.zero);
    for (var i = highlights.length - 1; i >= 0; i--) {
      if (highlights[i].isActiveAt(elapsed)) return i;
    }
    return null;
  }

  /// How much of [text] shows [time] into the video while a
  /// [LayerAnimationType.typewriter] or [LayerAnimationType.wordByWord]
  /// animation plays: the length, in UTF-16 code units, of the part from the
  /// start that is revealed, or `null` when all of it shows.
  ///
  /// A reveal at progress `p` (see `layerAnimationProgress`) shows the first
  /// `ceil(p × n)` of its `n` steps, so the first letter or word appears as
  /// soon as the animation starts and the text is whole only after the last
  /// step has had its share. An animation out runs the same way backwards:
  /// the first letter or word stays until it ends. Typewriter steps are the
  /// letters (grapheme clusters) apart from spaces and line breaks, word steps
  /// the runs between them. When several reveals play at once, the one
  /// showing the least wins.
  int? revealedLengthAt(Duration time) {
    int? revealed;
    for (final animation in animations) {
      if (!animation.isTextReveal) continue;
      final progress = layerAnimationProgress(
        animation,
        time,
        start: startTime,
        end: endTime,
      );
      if (progress == null) continue;
      final ends = revealStepEnds(animation.type);
      if (ends.isEmpty) continue;
      // The tolerance keeps a step whose share is exactly used up from
      // rounding into the next one.
      final steps = (progress.value * ends.length - 1e-9).ceil().clamp(
        0,
        ends.length,
      );
      if (steps == ends.length) continue;
      final length = steps == 0 ? 0 : ends[steps - 1];
      revealed = revealed == null ? length : math.min(revealed, length);
    }
    return revealed;
  }

  /// Where each step of a [type] reveal ends in [text], as UTF-16 offsets
  /// in ascending order: after each letter for a
  /// [LayerAnimationType.typewriter], after each word for a
  /// [LayerAnimationType.wordByWord]. Empty for any other type.
  @visibleForTesting
  List<int> revealStepEnds(LayerAnimationType type) {
    // The preview asks every frame and the export every sampled millisecond,
    // so the steps are only worked out again once the text changes.
    if (_revealStepsText != text) {
      _revealSteps.clear();
      _revealStepsText = text;
    }
    return _revealSteps[type] ??= List.unmodifiable(
      _findRevealStepEnds(text, type),
    );
  }

  /// The text [_revealSteps] were worked out for.
  String? _revealStepsText;
  final Map<LayerAnimationType, List<int>> _revealSteps = {};

  static List<int> _findRevealStepEnds(String text, LayerAnimationType type) {
    switch (type) {
      case LayerAnimationType.typewriter:
        final ends = <int>[];
        var offset = 0;
        for (final letter in text.characters) {
          offset += letter.length;
          if (letter.trim().isNotEmpty) ends.add(offset);
        }
        return ends;
      case LayerAnimationType.wordByWord:
        return [for (final word in _revealWord.allMatches(text)) word.end];
      default:
        return const [];
    }
  }

  static final _revealWord = RegExp(r'\S+');

  @override
  bool get isTextLayer => true;

  @override
  Map<String, dynamic> toMap({
    int maxDecimalPlaces = kMaxSafeDecimalPlaces,
    bool enableMinify = false,
  }) {
    final result = {
      ...super.toMap(
        maxDecimalPlaces: maxDecimalPlaces,
        enableMinify: enableMinify,
      ),
      'text': text,
      'colorMode': LayerBackgroundMode.values[colorMode.index].name,
      'color': color.toHex(),
      'background': background.toHex(),
      'align': align.name,
      'fontScale': fontScale.roundSmart(maxDecimalPlaces),
      'type': 'text',
      if (maxTextWidth != null)
        'maxTextWidth': maxTextWidth?.roundSmart(maxDecimalPlaces),
      if (box != null) 'box': box!.toMap(maxDecimalPlaces: maxDecimalPlaces),
      if (customSecondaryColor) 'customSecondaryColor': customSecondaryColor,
      if (highlights.isNotEmpty)
        'highlights': highlights.map((h) => h.toMap()).toList(),
      // Written without highlights as well: a later history step that only
      // adds highlights is stored as a diff and would import the default.
      if (highlightColor != kDefaultTextHighlightColor)
        'highlightColor': highlightColor.toHex(),
      if (highlightStyle != const TextHighlightStyle())
        'highlightStyle': highlightStyle.toMap(
          maxDecimalPlaces: maxDecimalPlaces,
        ),
      if (textStyle?.fontFamily != null) 'fontFamily': textStyle?.fontFamily,
      if (textStyle?.fontStyle != null) 'fontStyle': textStyle?.fontStyle!.name,
      if (textStyle?.fontWeight != null)
        'fontWeight': textStyle?.fontWeight!.value,
      if (textStyle?.letterSpacing != null)
        'letterSpacing': textStyle?.letterSpacing?.roundSmart(maxDecimalPlaces),
      if (textStyle?.height != null)
        'height': textStyle?.height?.roundSmart(maxDecimalPlaces),
      if (textStyle?.wordSpacing != null)
        'wordSpacing': textStyle?.wordSpacing?.roundSmart(maxDecimalPlaces),
      if (textStyle?.decoration != null)
        'decoration': textStyle?.decoration.toString(),
      if (textStyle?.shadows != null && textStyle!.shadows!.isNotEmpty)
        'shadows': _shadowsToList(textStyle!.shadows!),
      if (outlineWidth > 0)
        'outlineWidth': outlineWidth.roundSmart(maxDecimalPlaces),
      // Written without a width as well: a later history step that only
      // sets the width is stored as a diff and would import the default.
      if (outlineColor != _defaultOutlineColor)
        'outlineColor': outlineColor.toHex(),
      if (gradient != null)
        'gradient': gradient!.toMap(maxDecimalPlaces: maxDecimalPlaces),
      if (!wrapAtLayerBounds) 'wrapAtLayerBounds': wrapAtLayerBounds,
      if (isCurved)
        'curvature': clampCurvature(curvature).roundSmart(maxDecimalPlaces),
      if (effect != null)
        'effect': effect!.toMap(maxDecimalPlaces: maxDecimalPlaces),
      if (uppercase) 'uppercase': uppercase,
    };
    return result;
  }

  @override
  Map<String, dynamic> toMapFromReference(
    Layer layer, {
    int maxDecimalPlaces = kMaxSafeDecimalPlaces,
    bool enableMinify = false,
  }) {
    var paintLayer = layer as TextLayer;
    return {
      ...super.toMapFromReference(
        layer,
        maxDecimalPlaces: maxDecimalPlaces,
        enableMinify: enableMinify,
      ),
      if (paintLayer.text != text) 'text': text,
      if (paintLayer.fontScale != fontScale)
        'fontScale': fontScale.roundSmart(maxDecimalPlaces),
      if (paintLayer.color != color) 'color': color.toHex(),
      if (paintLayer.background != background) 'background': background.toHex(),
      if (paintLayer.colorMode.name != colorMode.name)
        'colorMode': LayerBackgroundMode.values[colorMode.index].name,
      if (paintLayer.align != align) 'align': align.name,
      if (paintLayer.customSecondaryColor != customSecondaryColor)
        'customSecondaryColor': customSecondaryColor,
      if (!listEquals(paintLayer.highlights, highlights))
        'highlights': highlights.map((h) => h.toMap()).toList(),
      if (paintLayer.highlightColor != highlightColor)
        'highlightColor': highlightColor.toHex(),
      // The default is written too, so a style that is taken away does not
      // come back from the previous step.
      if (paintLayer.highlightStyle != highlightStyle)
        'highlightStyle': highlightStyle.toMap(
          maxDecimalPlaces: maxDecimalPlaces,
        ),
      if (paintLayer.textStyle?.fontFamily != textStyle?.fontFamily)
        'fontFamily': textStyle?.fontFamily,
      // `null` is written when the style lost its value (here and for the
      // decoration), so the import does not keep the previous step's.
      if (paintLayer.textStyle?.fontStyle != textStyle?.fontStyle)
        'fontStyle': textStyle?.fontStyle?.name,
      if (paintLayer.textStyle?.fontWeight != textStyle?.fontWeight)
        'fontWeight': textStyle?.fontWeight?.value,
      if (paintLayer.textStyle?.letterSpacing != textStyle?.letterSpacing)
        'letterSpacing': textStyle?.letterSpacing?.roundSmart(maxDecimalPlaces),
      if (paintLayer.textStyle?.height != textStyle?.height)
        'height': textStyle?.height?.roundSmart(maxDecimalPlaces),
      if (paintLayer.textStyle?.wordSpacing != textStyle?.wordSpacing)
        'wordSpacing': textStyle?.wordSpacing?.roundSmart(maxDecimalPlaces),
      if (paintLayer.textStyle?.decoration != textStyle?.decoration)
        'decoration': textStyle?.decoration?.toString(),
      if (paintLayer.maxTextWidth != maxTextWidth)
        'maxTextWidth': maxTextWidth?.roundSmart(maxDecimalPlaces),
      // `null` is written too, so a removed box does not come back from the
      // previous step.
      if (paintLayer.box != box)
        'box': box?.toMap(maxDecimalPlaces: maxDecimalPlaces),
      // An empty list is written on purpose: the import merges each entry
      // over the previous state, so a missing key would restore shadows the
      // user removed.
      if (!listEquals(
        paintLayer.textStyle?.shadows ?? const [],
        textStyle?.shadows ?? const [],
      ))
        'shadows': _shadowsToList(textStyle?.shadows ?? const []),
      if (paintLayer.outlineWidth != outlineWidth)
        'outlineWidth': outlineWidth.roundSmart(maxDecimalPlaces),
      if (paintLayer.outlineColor != outlineColor)
        'outlineColor': outlineColor.toHex(),
      // `null` is written too, so a removed gradient does not come back from
      // the previous step.
      if (paintLayer.gradient != gradient)
        'gradient': gradient?.toMap(maxDecimalPlaces: maxDecimalPlaces),
      // `true` is written too, so wrapping that is turned back on does not
      // import the previous step's `false`.
      if (paintLayer.wrapAtLayerBounds != wrapAtLayerBounds)
        'wrapAtLayerBounds': wrapAtLayerBounds,
      // `0` is written too, so text straightened again does not import the
      // previous step's curve.
      if (clampCurvature(paintLayer.curvature) != clampCurvature(curvature))
        'curvature': clampCurvature(curvature).roundSmart(maxDecimalPlaces),
      // `null` is written too, so a removed effect does not come back from
      // the previous step.
      if (paintLayer.effect != effect)
        'effect': effect?.toMap(maxDecimalPlaces: maxDecimalPlaces),
      // `false` is written too, so capitals that are turned off do not
      // import the previous step's `true`.
      if (paintLayer.uppercase != uppercase) 'uppercase': uppercase,
    };
  }

  static List<Map<String, dynamic>> _shadowsToList(List<Shadow> shadows) {
    return shadows
        .map(
          (s) => {
            'color': s.color.toHex(),
            'blurRadius': s.blurRadius,
            'offsetX': s.offset.dx,
            'offsetY': s.offset.dy,
          },
        )
        .toList();
  }

  /// Creates a copy of this [TextLayer] with the given fields replaced with
  /// new values.
  @override
  TextLayer copyWith({
    String? text,
    Color? color,
    Color? background,
    LayerBackgroundMode? colorMode,
    TextAlign? align,
    TextStyle? textStyle,
    double? fontScale,
    Offset? offset,
    double? rotation,
    double? scale,
    double? maxTextWidth,
    TextLayerBox? box,
    double? outlineWidth,
    Color? outlineColor,
    TextGradient? gradient,
    bool? wrapAtLayerBounds,
    double? curvature,
    TextLayerEffect? effect,
    bool? uppercase,
    List<TextHighlight>? highlights,
    Color? highlightColor,
    TextHighlightStyle? highlightStyle,
    bool? hit,
    bool? flipX,
    bool? flipY,
    bool? customSecondaryColor,
    LayerInteraction? interaction,
    Map<String, dynamic>? meta,
    BoxConstraints? boxConstraints,
    String? id,
    String? groupId,
    Duration? startTime,
    Duration? endTime,
    Duration? enterDuration,
    Duration? exitDuration,
    Curve? enterCurve,
    Curve? exitCurve,
    LayerTimelineTransitionBuilder? transitionBuilder,
    List<LayerAnimation>? animations,
    List<LayerKeyframe>? keyframes,
    LayerMask? mask,
    BlendMode? blendMode,
    double? opacity,
  }) {
    return TextLayer(
      text: text ?? this.text,
      customSecondaryColor: customSecondaryColor ?? this.customSecondaryColor,
      hit: hit ?? this.hit,
      textStyle: textStyle ?? this.textStyle,
      colorMode: colorMode ?? this.colorMode,
      color: color ?? this.color,
      background: background ?? this.background,
      align: align ?? this.align,
      fontScale: fontScale ?? this.fontScale,
      maxTextWidth: maxTextWidth ?? this.maxTextWidth,
      box: box ?? this.box,
      outlineWidth: outlineWidth ?? this.outlineWidth,
      outlineColor: outlineColor ?? this.outlineColor,
      gradient: gradient ?? this.gradient,
      wrapAtLayerBounds: wrapAtLayerBounds ?? this.wrapAtLayerBounds,
      curvature: curvature ?? this.curvature,
      effect: effect ?? this.effect,
      uppercase: uppercase ?? this.uppercase,
      highlights: highlights ?? this.highlights,
      highlightColor: highlightColor ?? this.highlightColor,
      highlightStyle: highlightStyle ?? this.highlightStyle,
      offset: offset ?? this.offset,
      rotation: rotation ?? this.rotation,
      scale: scale ?? this.scale,
      id: id ?? this.id,
      flipX: flipX ?? this.flipX,
      flipY: flipY ?? this.flipY,
      interaction: interaction ?? this.interaction,
      meta: meta ?? this.meta,
      boxConstraints: boxConstraints ?? this.boxConstraints,
      groupId: groupId ?? this.groupId,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      enterDuration: enterDuration ?? this.enterDuration,
      exitDuration: exitDuration ?? this.exitDuration,
      enterCurve: enterCurve ?? this.enterCurve,
      exitCurve: exitCurve ?? this.exitCurve,
      transitionBuilder: transitionBuilder ?? this.transitionBuilder,
      animations: animations ?? this.animations,
      keyframes: keyframes ?? this.keyframes,
      mask: mask ?? this.mask,
      blendMode: blendMode ?? this.blendMode,
      opacity: opacity ?? this.opacity,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(StringProperty('text', text))
      ..add(EnumProperty<LayerBackgroundMode>('colorMode', colorMode))
      ..add(ColorProperty('color', color))
      ..add(ColorProperty('background', background))
      ..add(
        DiagnosticsProperty<bool>('customSecondaryColor', customSecondaryColor),
      )
      ..add(EnumProperty<TextAlign>('align', align))
      ..add(DoubleProperty('fontScale', fontScale))
      ..add(DoubleProperty('maxTextWidth', maxTextWidth))
      ..add(DiagnosticsProperty<TextLayerBox>('box', box))
      ..add(DoubleProperty('outlineWidth', outlineWidth))
      ..add(ColorProperty('outlineColor', outlineColor))
      ..add(DiagnosticsProperty<TextGradient>('gradient', gradient))
      ..add(DiagnosticsProperty<bool>('wrapAtLayerBounds', wrapAtLayerBounds))
      ..add(DoubleProperty('curvature', curvature, defaultValue: 0))
      ..add(DiagnosticsProperty<TextLayerEffect>('effect', effect))
      ..add(DiagnosticsProperty<bool>('uppercase', uppercase))
      ..add(DiagnosticsProperty<TextStyle>('textStyle', textStyle))
      ..add(IterableProperty<TextHighlight>('highlights', highlights))
      ..add(ColorProperty('highlightColor', highlightColor))
      ..add(
        DiagnosticsProperty<TextHighlightStyle>(
          'highlightStyle',
          highlightStyle,
          defaultValue: const TextHighlightStyle(),
        ),
      )
      ..add(DiagnosticsProperty<bool>('hasHit', hit));
  }
}
