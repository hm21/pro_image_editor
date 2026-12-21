import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '/core/constants/int_constants.dart';
import '/shared/extensions/color_extension.dart';
import '/shared/extensions/num_extension.dart';
import '/shared/utils/parser/double_parser.dart';
import '/shared/utils/parser/int_parser.dart';
import 'text_gradient.dart';
import 'text_layer_effect_content.dart';
import 'text_layer_glass.dart';

/// What a [TextLayerEffect] does to the glyphs of a `TextLayer`.
enum TextLayerEffectType {
  /// A neon tube: a bright, tight halo in [TextLayerEffect.color] that fades
  /// into a wide one. Reads best on light text.
  neon,

  /// A soft halo of light in [TextLayerEffect.color] that blooms out from
  /// the glyphs; its strength widens it.
  glow,

  /// A solid block extruded down and to the right in
  /// [TextLayerEffect.color], darkening with depth, so the text stands out
  /// in 3D.
  block,

  /// A red copy shifted to the left and a cyan one to the right, as when the
  /// color channels of a screen slip apart. Ignores [TextLayerEffect.color].
  rgbSplit,

  /// The text breaks up digitally: it shows a slight color split most of the
  /// time, and in short bursts the split jumps and bands of the text slide
  /// sideways. Animated; ignores [TextLayerEffect.color].
  glitch,

  /// A band of light in [TextLayerEffect.color] sweeps across the glyphs,
  /// then rests before the next sweep. Animated.
  shine,

  /// A look the app draws with its own code: the [CustomTextLayerEffect]
  /// registered under [TextLayerEffect.customId].
  custom,
}

/// A look for the glyphs of a `TextLayer` that an app draws with its own
/// code, without a new version of this package.
///
/// Register it once with [TextLayerEffect.registerCustom], before a layer
/// that uses it is drawn or loaded, and put it on a layer with
/// [TextLayerEffect.custom]. A layer stores only its [id], color and
/// intensity, so the look has to be registered again whenever the app
/// starts; a layer whose look is not registered draws no effect.
///
/// Every method has a default that draws nothing, so a look overrides only
/// what it changes. Sizes are measured against the rendered font size, so
/// the look grows with the text when the layer is scaled.
abstract class CustomTextLayerEffect {
  /// Creates a look.
  const CustomTextLayerEffect();

  /// The name the look is registered and stored under: not empty, unique
  /// among the registered looks and stable across versions of the app.
  String get id;

  /// How many frames a second the look plays at, or `0` for a look that
  /// does not change. See [TextLayerEffect.frameRate].
  ///
  /// The look plays only with a [frameRate] above `0` and a [frameCount]
  /// above `1`; otherwise it does not change and is drawn at frame `0`.
  int get frameRate => 0;

  /// How many frames the loop of an animated look has, or `1` for one that
  /// does not change. See [TextLayerEffect.frameCount].
  int get frameCount => 1;

  /// The frame shown where time does not move, such as under reduced
  /// motion, taken into the loop. See [TextLayerEffect.stillFrame].
  int get stillFrame => 0;

  /// The shadows the look casts behind the glyphs of a text at [fontSize]
  /// at [frame], in the order they are painted, after the text's own. See
  /// [TextLayerEffect.shadowsAt].
  ///
  /// Each frame must reach no further than [reachFor] allows, so the frames
  /// of the loop share one size.
  List<Shadow> shadowsAt(TextLayerEffect effect, double fontSize, int frame) =>
      const [];

  /// The gradient that fills the glyphs at [frame], given the [gradient]
  /// they have, or [textColor] when they have none. Returns [gradient] to
  /// leave the fill as it is. See [TextLayerEffect.gradientAt].
  TextGradient? gradientAt(
    TextLayerEffect effect,
    int frame, {
    required Color textColor,
    TextGradient? gradient,
  }) => gradient;

  /// The outline the text draws, given the [width] and [color] of its own,
  /// for text at [fontSize]. See [TextLayerEffect.outlineFor].
  ({double width, Color color}) outlineFor(
    TextLayerEffect effect,
    double fontSize, {
    required double width,
    required Color color,
  }) => (width: width, color: color);

  /// How far beyond the glyphs the look draws at its widest frame, on each
  /// axis, for text at [fontSize]. See [TextLayerEffect.reachFor].
  ///
  /// The text keeps room for the shadows of the frame it shows, its own and
  /// those of [shadowsAt], and for at least this much, on top of its
  /// outline. Return the most any frame needs, so every frame of the loop
  /// has the same size: shadows that reach further at another frame, and
  /// glyphs that [paint] moves together with the text's own [shadows].
  Offset reachFor(
    TextLayerEffect effect,
    double fontSize, {
    List<Shadow> shadows = const [],
  }) => Offset.zero;

  /// Whether the look draws the text itself in [paint]. When `false`, the
  /// text is drawn as usual and [paint] is never called.
  bool get paintsText => false;

  /// Draws the text of [size] onto [canvas] at [frame], for text at
  /// [fontSize]: [paintText] draws everything the text shows, its background
  /// and outline included, and may be called any number of times, such as
  /// shifted, clipped or inside a layer with a filter or a shader, also on
  /// another canvas, such as one that records a picture. It leaves the
  /// canvas it draws on as it found it.
  ///
  /// Only called when [paintsText] is `true`. Hit testing ignores what it
  /// moves. See [TextLayerEffect.paint].
  void paint(
    TextLayerEffect effect,
    Canvas canvas,
    Size size, {
    required double fontSize,
    required int frame,
    required void Function(Canvas canvas) paintText,
  }) => paintText(canvas);

  /// Whether the look draws the text itself in [paintContent], where it can
  /// take it apart, rather than in [paint]. When `true`, [paintsText] is not
  /// read and [paint] is never called.
  bool get paintsContent => false;

  /// Draws the text of [size] onto [canvas] at [frame], for text at
  /// [fontSize], from the parts of [content]: its background, its shadows, the
  /// shape of its letters, or its letters one by one.
  ///
  /// Only called when [paintsContent] is `true`. As with [paint], hit testing
  /// ignores what it moves, and [reachFor] keeps room for what it draws beyond
  /// the text.
  void paintContent(
    TextLayerEffect effect,
    Canvas canvas,
    Size size, {
    required double fontSize,
    required int frame,
    required TextLayerEffectContent content,
  }) => content.paint(canvas);

  /// The glass the letters of a text at [fontSize] are cut from, or `null`
  /// for a look that is not glass, which it then must be for every font size.
  ///
  /// The editor bends the picture beneath the text through the shape of its
  /// letters, as [TextLayerEffectContent.paintGlyphs] draws them, and draws
  /// the look on top. So [paint] or [paintContent] adds what the glass shows
  /// on its own, such as its light edges, and leaves the letters see-through.
  /// It should also read as glass without the bend: the glass stays flat
  /// where the renderer does not support filters with a shader
  /// (`ImageFilter.isShaderFilterSupported`), such as on the web.
  ///
  /// An exported layer carries the glass in `ExportedLayer.glass`.
  TextLayerGlass? glassFor(TextLayerEffect effect, double fontSize) => null;
}

/// A [TextLayerEffect] drawn at one frame of its loop, for text at
/// [fontSize], as a text painter takes it.
@immutable
class TextLayerEffectPaint {
  /// Creates [effect] drawn at [frame], for text at [fontSize].
  const TextLayerEffectPaint({
    required this.effect,
    required this.fontSize,
    required this.frame,
  });

  /// The effect to draw.
  final TextLayerEffect effect;

  /// The font size the text renders at.
  final double fontSize;

  /// The frame of the effect's loop.
  final int frame;

  /// The glass the letters are cut from, see [TextLayerEffect.glassFor].
  TextLayerGlass? get glass => effect.glassFor(fontSize);

  /// Draws the text of [size] onto [canvas] with the effect, see
  /// [TextLayerEffect.paint].
  void paint(Canvas canvas, Size size, void Function(Canvas canvas) paintText) {
    effect.paint(
      canvas,
      size,
      fontSize: fontSize,
      frame: frame,
      paintText: paintText,
    );
  }

  /// Draws the text of [size] onto [canvas] with the effect, from the parts of
  /// [content], see [TextLayerEffect.paintContent].
  void paintContent(Canvas canvas, Size size, TextLayerEffectContent content) {
    effect.paintContent(
      canvas,
      size,
      fontSize: fontSize,
      frame: frame,
      content: content,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TextLayerEffectPaint &&
      other.effect == effect &&
      other.fontSize == fontSize &&
      other.frame == frame;

  @override
  int get hashCode => Object.hash(effect, fontSize, frame);

  @override
  String toString() =>
      'TextLayerEffectPaint($effect, fontSize: $fontSize, frame: $frame)';
}

/// A horizontal band of a text that a [TextLayerEffect] draws shifted
/// sideways, see [TextLayerEffect.slicesAt].
@immutable
class TextLayerEffectSlice {
  /// Creates a band from [top] to [bottom], shifted by [dx].
  const TextLayerEffectSlice({
    required this.top,
    required this.bottom,
    required this.dx,
  });

  /// Where the band starts, as a fraction of the drawn text's height.
  final double top;

  /// Where the band ends, as a fraction of the drawn text's height.
  final double bottom;

  /// How far the band is shifted to the right, in logical pixels; negative
  /// to the left.
  final double dx;

  @override
  bool operator ==(Object other) =>
      other is TextLayerEffectSlice &&
      other.top == top &&
      other.bottom == bottom &&
      other.dx == dx;

  @override
  int get hashCode => Object.hash(top, bottom, dx);

  @override
  String toString() =>
      'TextLayerEffectSlice(top: $top, bottom: $bottom, dx: $dx)';
}

/// A look drawn on the glyphs of a `TextLayer` on top of its fill, outline
/// and shadows: a neon halo, a glow, a 3D block, a color split, a glitch, a
/// shine, or a look the app draws itself (see [CustomTextLayerEffect]). See
/// [TextLayerEffectType].
///
/// Every size the effect draws is measured against the rendered font size,
/// so it grows with the text when the layer is scaled.
///
/// An [isAnimated] effect plays as a loop of [frameCount] frames at
/// [frameRate], counted from the layer's `Layer.startTime`. A video editor
/// draws the frame the playback position is on; elsewhere the layer shows
/// [stillFrame]. An exported layer carries every frame in
/// `ExportedLayer.effectFrames`.
@immutable
class TextLayerEffect {
  /// Creates an effect of [type] in [color] at [intensity].
  const TextLayerEffect({
    required this.type,
    this.color = const Color(0xFFFFFFFF),
    this.intensity = 0.5,
  }) : customId = null,
       assert(
         type != TextLayerEffectType.custom,
         'Use TextLayerEffect.custom for a look of the app',
       );

  /// Creates the look the app registered under [id] (see
  /// [registerCustom]), in [color] at [intensity].
  const TextLayerEffect.custom(
    String id, {
    this.color = const Color(0xFFFFFFFF),
    this.intensity = 0.5,
  }) : type = TextLayerEffectType.custom,
       customId = id,
       assert(
         id != '',
         'A look of the app needs the id it is registered under',
       );

  /// Reads an effect from a map written by [toMap], or `null` when the map
  /// names no known [TextLayerEffectType], or a
  /// [TextLayerEffectType.custom] without an id, so data from a newer
  /// version loads without its effect rather than throwing.
  ///
  /// An app's look is read whether or not it is registered, so it is kept
  /// when the layer is saved again; it draws nothing until it is.
  static TextLayerEffect? fromMap(Map<String, dynamic> map) {
    final typeName = map['type'];
    TextLayerEffectType? type;
    for (final value in TextLayerEffectType.values) {
      if (value.name == typeName) type = value;
    }
    if (type == null) return null;
    final rawColor = map['color'];
    final rawIntensity = tryParseDouble(map['intensity']);
    final color = rawColor != null
        ? Color(safeParseInt(rawColor))
        : const Color(0xFFFFFFFF);
    final intensity = rawIntensity == null || rawIntensity.isNaN
        ? 0.5
        : rawIntensity.clamp(0.0, 1.0);
    if (type == TextLayerEffectType.custom) {
      final id = map['id'];
      if (id is! String || id.isEmpty) return null;
      return TextLayerEffect.custom(id, color: color, intensity: intensity);
    }
    return TextLayerEffect(type: type, color: color, intensity: intensity);
  }

  /// The looks the app registered, by [CustomTextLayerEffect.id].
  static final Map<String, CustomTextLayerEffect> _customEffects = {};

  /// Registers [effect], so layers whose effect is
  /// [TextLayerEffect.custom] with its id draw it. Replaces a look
  /// registered under the same id.
  static void registerCustom(CustomTextLayerEffect effect) {
    final id = effect.id;
    assert(id.isNotEmpty, 'A look of the app needs an id that is not empty');
    _customEffects[id] = effect;
  }

  /// Removes the look registered under [id]; layers using it then draw no
  /// effect.
  static void unregisterCustom(String id) => _customEffects.remove(id);

  /// The look registered under [id], or `null` for none.
  static CustomTextLayerEffect? customEffect(String id) => _customEffects[id];

  /// Every look the app registered, as they are now: looks registered or
  /// removed later, also while this is read, do not change it.
  static Iterable<CustomTextLayerEffect> get customEffects =>
      List.unmodifiable(_customEffects.values);

  /// What the effect draws.
  final TextLayerEffectType type;

  /// The id of the app's look for a [TextLayerEffectType.custom] effect, or
  /// `null` for any other.
  final String? customId;

  /// The app's look this effect draws, or `null` for a built-in effect or a
  /// look that is not registered (see [registerCustom]).
  CustomTextLayerEffect? get custom {
    final id = customId;
    return id == null ? null : _customEffects[id];
  }

  /// The color the effect draws in. [TextLayerEffectType.rgbSplit] and
  /// [TextLayerEffectType.glitch] draw in red and cyan instead.
  final Color color;

  /// How strong the effect is, from `0`, subtle, to `1`, at its strongest.
  /// Even `0` draws the effect.
  final double intensity;

  /// The red of [TextLayerEffectType.rgbSplit] and
  /// [TextLayerEffectType.glitch].
  static const Color splitRed = Color(0xFFFF2A55);

  /// The cyan of [TextLayerEffectType.rgbSplit] and
  /// [TextLayerEffectType.glitch].
  static const Color splitCyan = Color(0xFF00E5FF);

  /// The direction the shine's band sweeps in across a text without a
  /// gradient, clockwise from left to right, in radians. Across a gradient
  /// it follows the gradient's own direction.
  static const double shineAngle = 0.3;

  /// Frames of the glitch that burst, with how hard: the split jumps and
  /// bands of the text slide sideways. The other frames show only a slight
  /// split.
  static const Map<int, double> _glitchBursts = {
    2: 0.7,
    3: 1,
    9: 0.5,
    14: 0.8,
    15: 1,
    16: 0.6,
    21: 0.9,
  };

  /// The frames a shine's band takes to cross the text; it rests for the
  /// rest of the loop.
  static const int _shineSweepFrames = 24;

  /// Whether the effect changes over time; see [frameCount].
  bool get isAnimated => switch (type) {
    TextLayerEffectType.glitch || TextLayerEffectType.shine => true,
    TextLayerEffectType.custom => _customLoop.frameCount > 1,
    _ => false,
  };

  /// How many frames a second an [isAnimated] effect plays at, or `0` for one
  /// that does not change.
  ///
  /// The glitch steps at a stuttering 12 frames a second; the shine sweeps
  /// at 30.
  int get frameRate => switch (type) {
    TextLayerEffectType.glitch => 12,
    TextLayerEffectType.shine => 30,
    TextLayerEffectType.custom => _customLoop.frameRate,
    _ => 0,
  };

  /// How many frames the loop of an [isAnimated] effect has, or `1` for one
  /// that does not change. The loop of a built-in effect lasts two seconds.
  int get frameCount => switch (type) {
    TextLayerEffectType.glitch => 24,
    TextLayerEffectType.shine => 60,
    TextLayerEffectType.custom => _customLoop.frameCount,
    _ => 1,
  };

  /// The loop of the app's look: still, with no frame rate and one frame,
  /// unless the look has both a frame rate and more than one frame.
  ({int frameRate, int frameCount}) get _customLoop {
    final custom = this.custom;
    if (custom == null) return (frameRate: 0, frameCount: 1);
    final frameRate = custom.frameRate;
    final frameCount = custom.frameCount;
    if (frameRate <= 0 || frameCount <= 1) {
      return (frameRate: 0, frameCount: 1);
    }
    return (frameRate: frameRate, frameCount: frameCount);
  }

  /// How long one frame shows.
  Duration get frameDuration => frameRate == 0
      ? Duration.zero
      : Duration(microseconds: Duration.microsecondsPerSecond ~/ frameRate);

  /// The frame shown where time does not move, such as in an image editor or
  /// under reduced motion: a strong burst of the glitch, and the shine's band
  /// across the middle of the text. `0` for an effect that does not change.
  int get stillFrame => switch (type) {
    TextLayerEffectType.glitch => 3,
    TextLayerEffectType.shine => _shineSweepFrames ~/ 2,
    TextLayerEffectType.custom =>
      isAnimated ? (custom?.stillFrame ?? 0) % frameCount : 0,
    _ => 0,
  };

  /// The frame of the loop that shows [elapsed] after the layer starts.
  ///
  /// Always `0` for an effect that does not change. Before the start the
  /// loop shows its first frame.
  int frameAt(Duration elapsed) {
    if (!isAnimated || elapsed <= Duration.zero) return 0;
    final frame = elapsed.inMicroseconds * frameRate ~/ 1000000;
    return frame % frameCount;
  }

  /// The shadows that draw the effect behind the glyphs at [frame], for text
  /// at [fontSize], in the order they are painted.
  ///
  /// The shadows of a text are cast by its outline when it has one, so the
  /// effect wraps the outline as well.
  List<Shadow> shadowsAt(double fontSize, {int frame = 0}) {
    final k = intensity.clamp(0.0, 1.0);
    double lerp(double a, double b) => a + (b - a) * k;
    switch (type) {
      case TextLayerEffectType.neon:
        return [
          Shadow(color: color, blurRadius: fontSize * lerp(0.22, 0.45)),
          Shadow(color: color, blurRadius: fontSize * lerp(0.08, 0.18)),
          Shadow(color: color, blurRadius: fontSize * lerp(0.02, 0.05)),
        ];
      case TextLayerEffectType.glow:
        // One wide shadow thins out as it widens and barely shows over
        // video, so a tight core and stacked soft layers keep it bright.
        return [
          Shadow(color: color, blurRadius: fontSize * lerp(0.06, 0.12)),
          Shadow(color: color, blurRadius: fontSize * lerp(0.15, 0.3)),
          Shadow(color: color, blurRadius: fontSize * lerp(0.25, 0.6)),
          Shadow(color: color, blurRadius: fontSize * lerp(0.25, 0.6)),
        ];
      case TextLayerEffectType.block:
        final depth = fontSize * lerp(0.05, 0.18);
        // Steps close enough that the copies merge into one solid block.
        final step = (fontSize * 0.012).clamp(0.5, 2.0);
        final count = (depth / step).ceil().clamp(2, 32);
        const direction = Offset(math.sqrt1_2, math.sqrt1_2);
        return [
          for (var i = count; i >= 1; i--)
            Shadow(
              color: Color.lerp(
                color,
                const Color(0xFF000000),
                0.35 * i / count,
              )!,
              offset: direction * (depth * i / count),
            ),
        ];
      case TextLayerEffectType.rgbSplit:
        final offset = fontSize * lerp(0.025, 0.09);
        return _split(offset, 0);
      case TextLayerEffectType.glitch:
        final step = frame % frameCount;
        final burst = _glitchBursts[step];
        if (burst == null) return _split(fontSize * lerp(0.012, 0.03), 0);
        final offset = fontSize * lerp(0.03, 0.09) * (0.6 + 0.4 * burst);
        // The two copies jump apart by different amounts, at times crossed.
        final jitter = _noise(step, 1) * 2 - 1;
        final crossed = _noise(step, 2) < 0.3;
        return _split(offset * (crossed ? -1 : 1), offset * 0.4 * jitter);
      case TextLayerEffectType.shine:
        return const [];
      case TextLayerEffectType.custom:
        return custom?.shadowsAt(this, fontSize, frame % frameCount) ??
            const [];
    }
  }

  /// A red copy shifted left by [offset] and a cyan one shifted right by it,
  /// the cyan one moved [extra] further.
  static List<Shadow> _split(double offset, double extra) => [
    Shadow(color: splitRed, offset: Offset(-offset, 0)),
    Shadow(color: splitCyan, offset: Offset(offset + extra, 0)),
  ];

  /// The bands of the text drawn shifted sideways at [frame], for text at
  /// [fontSize]; empty while nothing is shifted.
  ///
  /// The bands cover the whole height of the drawn text without gaps.
  List<TextLayerEffectSlice> slicesAt(double fontSize, int frame) {
    if (type != TextLayerEffectType.glitch) return const [];
    final step = frame % frameCount;
    final burst = _glitchBursts[step];
    if (burst == null) return const [];
    final k = intensity.clamp(0.0, 1.0);
    final maxShift = fontSize * (0.06 + 0.16 * k) * burst;

    final count = 3 + (_noise(step, 3) * 3).floor();
    final cuts = <double>[
      for (var i = 0; i < count - 1; i++) 0.1 + _noise(step, 10 + i) * 0.8,
    ]..sort();
    final edges = [0.0, ...cuts, 1.0];
    return [
      for (var i = 0; i < edges.length - 1; i++)
        if (edges[i + 1] > edges[i])
          TextLayerEffectSlice(
            top: edges[i],
            bottom: edges[i + 1],
            // About a third of the bands stay in place.
            dx: _noise(step, 20 + i) < 0.35
                ? 0
                : maxShift * (_noise(step, 30 + i) * 2 - 1),
          ),
    ];
  }

  /// How far beyond the glyphs the effect draws at its widest frame, on each
  /// axis, for text at [fontSize]: its shadows and its [slicesAt] together.
  /// `Offset.zero` for an effect that only draws its [shadowsAt], whose room
  /// the text reserves for every shadow anyway. An app's look tells it
  /// with [CustomTextLayerEffect.reachFor].
  ///
  /// The bands of [slicesAt] slide the text's own [shadows] along with the
  /// glyphs, so their reach is counted as well.
  ///
  /// The text reserves at least this much room on each side, on top of its
  /// outline, so every frame of the loop has the same size.
  Offset reachFor(double fontSize, {List<Shadow> shadows = const []}) {
    if (type == TextLayerEffectType.custom) {
      final own =
          custom?.reachFor(this, fontSize, shadows: shadows) ?? Offset.zero;
      final glass = glassFor(fontSize);
      if (glass == null) return own;
      // The rounded edges of glass fade out within three sigma, and an export
      // needs them whole.
      final edge = glass.bevel * 3;
      return Offset(math.max(own.dx.abs(), edge), math.max(own.dy.abs(), edge));
    }
    if (type != TextLayerEffectType.glitch) return Offset.zero;
    final k = intensity.clamp(0.0, 1.0);
    var cast = fontSize * (0.03 + 0.06 * k) * 1.4;
    for (final shadow in shadows) {
      // A gaussian blur fades out within three sigma.
      final blur = shadow.blurRadius > 0
          ? Shadow.convertRadiusToSigma(shadow.blurRadius) * 3
          : 0.0;
      cast = math.max(cast, shadow.offset.dx.abs() + blur);
    }
    final shift = fontSize * (0.06 + 0.16 * k);
    return Offset((cast + shift).ceilToDouble(), 0);
  }

  /// The gradient that fills the glyphs at [frame], given the [gradient] they
  /// have, or [textColor] when they have none.
  ///
  /// The shine lays its band into the fill: across [gradient] along its
  /// direction, or across [textColor] at [shineAngle]. Every other effect, and
  /// the shine while its band rests or lies outside the text, leaves the fill
  /// as it is and returns [gradient].
  TextGradient? gradientAt(
    int frame, {
    required Color textColor,
    TextGradient? gradient,
  }) {
    if (type == TextLayerEffectType.custom) {
      final custom = this.custom;
      if (custom == null) return gradient;
      return custom.gradientAt(
        this,
        frame % frameCount,
        textColor: textColor,
        gradient: gradient,
      );
    }
    if (type != TextLayerEffectType.shine) return gradient;
    final step = frame % frameCount;
    if (step >= _shineSweepFrames) return gradient;

    final base = gradient != null && gradient.isValid
        ? gradient
        : TextGradient(colors: [textColor, textColor], angle: shineAngle);
    final halfWidth = 0.06 + 0.14 * intensity.clamp(0.0, 1.0);
    // The band enters and leaves the text completely.
    final center =
        -halfWidth + (1 + halfWidth * 2) * step / (_shineSweepFrames - 1);
    if (center + halfWidth <= 0 || center - halfWidth >= 1) return gradient;

    final baseStops =
        base.stops ??
        [
          for (var i = 0; i < base.colors.length; i++)
            i / (base.colors.length - 1),
        ];
    Color baseAt(double position) {
      if (position <= baseStops.first) return base.colors.first;
      for (var i = 1; i < baseStops.length; i++) {
        if (position <= baseStops[i]) {
          final span = baseStops[i] - baseStops[i - 1];
          final t = span <= 0 ? 1.0 : (position - baseStops[i - 1]) / span;
          return Color.lerp(base.colors[i - 1], base.colors[i], t)!;
        }
      }
      return base.colors.last;
    }

    Color shineAt(double position) {
      final reach = 1 - (position - center).abs() / halfWidth;
      final color = baseAt(position);
      if (reach <= 0) return color;
      return Color.lerp(color, this.color, reach.clamp(0.0, 1.0))!;
    }

    final positions = <double>{
      0,
      1,
      for (final stop in baseStops) stop.clamp(0.0, 1.0),
      for (final edge in [center - halfWidth, center, center + halfWidth])
        edge.clamp(0.0, 1.0),
    }.toList()..sort();
    return TextGradient(
      colors: [for (final position in positions) shineAt(position)],
      stops: positions,
      angle: base.angle,
    );
  }

  /// The outline the text draws with this effect, given the [width] and
  /// [color] of its own, for text at [fontSize]. A built-in effect keeps the
  /// text's own; an app's look may change it with
  /// [CustomTextLayerEffect.outlineFor].
  ({double width, Color color}) outlineFor(
    double fontSize, {
    required double width,
    required Color color,
  }) {
    final custom = this.custom;
    if (custom == null) return (width: width, color: color);
    return custom.outlineFor(this, fontSize, width: width, color: color);
  }

  /// The glass the letters of a text at [fontSize] are cut from, or `null`
  /// for an effect that is not glass. Only an app's look can be, see
  /// [CustomTextLayerEffect.glassFor].
  TextLayerGlass? glassFor(double fontSize) => custom?.glassFor(this, fontSize);

  /// Whether the effect cuts the letters from glass, see [glassFor].
  bool get isGlass => glassFor(kDefaultFontSize) != null;

  /// Whether the effect draws the text itself, in [paint] or in
  /// [paintContent], as an app's look may (see
  /// [CustomTextLayerEffect.paintsText] and
  /// [CustomTextLayerEffect.paintsContent]).
  bool get paintsText => paintsContent || (custom?.paintsText ?? false);

  /// Whether the effect draws the text from its parts in [paintContent], as an
  /// app's look may (see [CustomTextLayerEffect.paintsContent]).
  bool get paintsContent => custom?.paintsContent ?? false;

  /// Draws the text of [size] onto [canvas] at [frame], for text at
  /// [fontSize], where [paintText] draws everything the text shows.
  ///
  /// An app's look that [paintsText] draws it its own way; any other effect
  /// calls [paintText] once.
  void paint(
    Canvas canvas,
    Size size, {
    required double fontSize,
    required int frame,
    required void Function(Canvas canvas) paintText,
  }) {
    final custom = this.custom;
    if (custom == null || !custom.paintsText) {
      paintText(canvas);
      return;
    }
    custom.paint(
      this,
      canvas,
      size,
      fontSize: fontSize,
      frame: frame % frameCount,
      paintText: paintText,
    );
  }

  /// Draws the text of [size] onto [canvas] at [frame], for text at
  /// [fontSize], from the parts of [content].
  ///
  /// An app's look that [paintsContent] draws it its own way; one that only
  /// [paintsText] draws it with [paint], and any other effect draws it as it
  /// is.
  void paintContent(
    Canvas canvas,
    Size size, {
    required double fontSize,
    required int frame,
    required TextLayerEffectContent content,
  }) {
    final custom = this.custom;
    if (custom == null || !custom.paintsContent) {
      paint(
        canvas,
        size,
        fontSize: fontSize,
        frame: frame,
        paintText: content.paint,
      );
      return;
    }
    custom.paintContent(
      this,
      canvas,
      size,
      fontSize: fontSize,
      frame: frame % frameCount,
      content: content,
    );
  }

  /// A number from `0` to below `1` that looks random but is always the same
  /// for the same [frame] and [salt].
  static double _noise(int frame, int salt) {
    var hash = (frame * 73856093) ^ (salt * 19349663);
    hash = (hash ^ (hash >> 13)) & 0x7fffffff;
    hash = (hash * 1103515245 + 12345) & 0x7fffffff;
    hash = (hash ^ (hash >> 16)) & 0x7fffffff;
    return hash / 0x80000000;
  }

  /// Converts the effect to a map, readable by [TextLayerEffect.fromMap],
  /// with its numbers rounded to [maxDecimalPlaces].
  Map<String, dynamic> toMap({int maxDecimalPlaces = kMaxSafeDecimalPlaces}) =>
      <String, dynamic>{
        'type': type.name,
        'id': ?customId,
        'color': color.toHex(),
        'intensity': intensity.roundSmart(maxDecimalPlaces),
      };

  /// Creates a copy with the given fields replaced.
  ///
  /// An app's look keeps its [customId]; a [type] other than
  /// [TextLayerEffectType.custom] makes a built-in effect. A built-in effect
  /// has no id to turn into an app's look with, so use
  /// [TextLayerEffect.custom] for that.
  TextLayerEffect copyWith({
    TextLayerEffectType? type,
    Color? color,
    double? intensity,
  }) {
    final newType = type ?? this.type;
    if (newType == TextLayerEffectType.custom) {
      assert(
        customId != null,
        'A built-in effect cannot become a look of the app through copyWith; '
        'use TextLayerEffect.custom with the id of the look',
      );
      return TextLayerEffect.custom(
        customId ?? '',
        color: color ?? this.color,
        intensity: intensity ?? this.intensity,
      );
    }
    return TextLayerEffect(
      type: newType,
      color: color ?? this.color,
      intensity: intensity ?? this.intensity,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TextLayerEffect &&
        other.type == type &&
        other.customId == customId &&
        other.color == color &&
        other.intensity == intensity;
  }

  @override
  int get hashCode => Object.hash(type, customId, color, intensity);

  @override
  String toString() =>
      'TextLayerEffect(type: $type, '
      '${customId == null ? '' : 'customId: $customId, '}'
      'color: $color, intensity: $intensity)';
}
