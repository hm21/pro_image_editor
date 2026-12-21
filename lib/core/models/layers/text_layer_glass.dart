import 'package:flutter/foundation.dart';

/// How a text whose letters are cut from glass bends what lies beneath it,
/// see `CustomTextLayerEffect.glassFor`.
///
/// The letters are thickest in their middle and fall off towards their edges
/// over a [bevel]. Where they fall off, the picture beneath shows from
/// somewhere else; where they are flat, it shows as it is.
///
/// Every length is in logical pixels, for text at the font size it was asked
/// for. `LayerGlass` of `pro_video_editor` takes the same values and renders
/// the same glass into a video.
@immutable
class TextLayerGlass {
  /// Creates a glass.
  const TextLayerGlass({
    required this.refraction,
    required this.bevel,
    this.blur = 0,
    this.dispersion = 0,
  }) : assert(bevel > 0, '[bevel] must be greater than 0'),
       assert(blur >= 0, '[blur] must not be negative'),
       assert(
         dispersion >= 0 && dispersion <= 1,
         '[dispersion] must be between 0 and 1',
       );

  /// How far the steepest part of an edge moves the picture beneath it.
  ///
  /// Above `0` an edge shows what lies further inside the letter, as a
  /// magnifying glass does; below `0` it shows what lies beyond the edge.
  final double refraction;

  /// The width over which an edge is rounded, as the sigma of a gaussian.
  final double bevel;

  /// How far around a point the glass softens the picture; `0` for clear
  /// glass.
  final double blur;

  /// How far the colors part at the edges, as a fraction of [refraction]: red
  /// is bent this much less and blue this much more than green.
  final double dispersion;

  /// This glass for a text drawn [scale] times as large.
  TextLayerGlass scaled(double scale) => TextLayerGlass(
    refraction: refraction * scale,
    bevel: bevel * scale,
    blur: blur * scale,
    dispersion: dispersion,
  );

  @override
  bool operator ==(Object other) =>
      other is TextLayerGlass &&
      other.refraction == refraction &&
      other.bevel == bevel &&
      other.blur == blur &&
      other.dispersion == dispersion;

  @override
  int get hashCode => Object.hash(refraction, bevel, blur, dispersion);

  @override
  String toString() =>
      'TextLayerGlass(refraction: $refraction, bevel: $bevel, blur: $blur, '
      'dispersion: $dispersion)';
}
