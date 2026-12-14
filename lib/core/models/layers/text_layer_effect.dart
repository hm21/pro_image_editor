import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '/core/constants/int_constants.dart';
import '/shared/extensions/color_extension.dart';
import '/shared/extensions/num_extension.dart';
import '/shared/utils/parser/double_parser.dart';
import '/shared/utils/parser/int_parser.dart';
import 'text_gradient.dart';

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
/// and shadows: a neon halo, a glow, a 3D block, a color split, a glitch or
/// a shine. See [TextLayerEffectType].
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
  });

  /// Reads an effect from a map written by [toMap], or `null` when the map
  /// names no known [TextLayerEffectType], so data from a newer version
  /// loads without its effect rather than throwing.
  static TextLayerEffect? fromMap(Map<String, dynamic> map) {
    final typeName = map['type'];
    TextLayerEffectType? type;
    for (final value in TextLayerEffectType.values) {
      if (value.name == typeName) type = value;
    }
    if (type == null) return null;
    final color = map['color'];
    final intensity = tryParseDouble(map['intensity']);
    return TextLayerEffect(
      type: type,
      color: color != null
          ? Color(safeParseInt(color))
          : const Color(0xFFFFFFFF),
      intensity: intensity == null || intensity.isNaN
          ? 0.5
          : intensity.clamp(0.0, 1.0),
    );
  }

  /// What the effect draws.
  final TextLayerEffectType type;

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
  bool get isAnimated =>
      type == TextLayerEffectType.glitch || type == TextLayerEffectType.shine;

  /// How many frames a second an [isAnimated] effect plays at, or `0` for one
  /// that does not change.
  ///
  /// The glitch steps at a stuttering 12 frames a second; the shine sweeps
  /// at 30.
  int get frameRate => switch (type) {
    TextLayerEffectType.glitch => 12,
    TextLayerEffectType.shine => 30,
    _ => 0,
  };

  /// How many frames the loop of an [isAnimated] effect has, or `1` for one
  /// that does not change. Each loop lasts two seconds.
  int get frameCount => switch (type) {
    TextLayerEffectType.glitch => 24,
    TextLayerEffectType.shine => 60,
    _ => 1,
  };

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
  /// the text reserves for every shadow anyway.
  ///
  /// The bands of [slicesAt] slide the text's own [shadows] along with the
  /// glyphs, so their reach is counted as well.
  ///
  /// The text reserves at least this much room on each side, on top of its
  /// outline, so every frame of the loop has the same size.
  Offset reachFor(double fontSize, {List<Shadow> shadows = const []}) {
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
        'color': color.toHex(),
        'intensity': intensity.roundSmart(maxDecimalPlaces),
      };

  /// Creates a copy with the given fields replaced.
  TextLayerEffect copyWith({
    TextLayerEffectType? type,
    Color? color,
    double? intensity,
  }) {
    return TextLayerEffect(
      type: type ?? this.type,
      color: color ?? this.color,
      intensity: intensity ?? this.intensity,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TextLayerEffect &&
        other.type == type &&
        other.color == color &&
        other.intensity == intensity;
  }

  @override
  int get hashCode => Object.hash(type, color, intensity);

  @override
  String toString() =>
      'TextLayerEffect(type: $type, color: $color, intensity: $intensity)';
}
