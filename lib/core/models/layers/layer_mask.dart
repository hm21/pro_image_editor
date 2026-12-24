import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show immutable, listEquals;
import 'package:flutter/painting.dart';
import 'package:flutter/widgets.dart' show Matrix4;

import 'layer.dart';

/// The shape a [LayerMask] lets its layer show through.
enum LayerMaskShape {
  /// An ellipse filling the mask's box; a circle when that box is square.
  ellipse,

  /// A rectangle filling the mask's box, its corners rounded by
  /// [LayerMask.cornerRadius].
  rectangle,

  /// A heart filling the mask's box, its tip at the bottom while unturned.
  heart,

  /// A five-pointed star filling the mask's box, a point at the top while
  /// unturned.
  star,

  /// A triangle filling the mask's box, its tip at the middle of the top and
  /// its base along the bottom while unturned; equilateral when the box is
  /// about 1.15 times as wide as it is high.
  triangle,

  /// A diamond filling the mask's box, its corners on the middle of each side
  /// of the box.
  diamond,

  /// A hexagon filling the mask's box, a corner at the top and one at the
  /// bottom while unturned; regular when the box is about 0.87 times as wide
  /// as it is high.
  hexagon,

  /// A speech bubble filling the mask's box: a rounded body with a tail
  /// pointing down from its bottom left while unturned.
  speechBubble,

  /// A straight edge through [LayerMask.center], turned by
  /// [LayerMask.rotation].
  ///
  /// The layer shows on one side of it: above the edge while it is unturned.
  /// [LayerMask.size] does not apply; [LayerMask.feather] turns the edge into
  /// a gradient that fades the layer out.
  linear,

  /// A shape of its own: the closed outline through [LayerMask.points], its
  /// corners rounded by [LayerMask.cornerRadius].
  custom,
}

/// Shows a [Layer] only inside a shape, or fades it out through a soft edge.
///
/// Everything is measured in fractions of the layer's own box — the content
/// before the layer's [Layer.scale], [Layer.rotation] and flips — so the mask
/// moves, grows and turns with the layer, and the same mask fits the layer
/// however large it is drawn.
///
/// The mask decides how much of the layer shows at every point: fully inside
/// the shape, not at all outside, and partly across a [feather]ed edge.
/// [invert] swaps inside and outside. On the canvas it is applied by
/// `LayerWidget`, and [Layer.captureAsPng] bakes it into the captured image.
///
/// With [keyframes] the shape changes over time, on its own and on top of the
/// layer's motion: it moves, grows, turns and softens from one keyframe to the
/// next, so it can reveal the layer or wipe across it. [at] gives the still
/// mask the keyframes make at one moment.
@immutable
class LayerMask {
  /// Creates a [LayerMask].
  ///
  /// [keyframes] must be sorted by [LayerMaskKeyframe.time];
  /// [withKeyframes] sorts them.
  const LayerMask({
    required this.shape,
    this.center = const Offset(0.5, 0.5),
    this.size = const Size(0.5, 0.5),
    this.rotation = 0,
    this.feather = 0,
    this.cornerRadius = 0,
    this.points = const [],
    this.invert = false,
    this.keyframes = const [],
  }) : assert(feather >= 0, '[feather] must not be negative'),
       assert(
         cornerRadius >= 0 && cornerRadius <= 1,
         '[cornerRadius] must be between 0 and 1',
       );

  /// Creates a [LayerMask] from a map written by [toMap].
  ///
  /// A shape this version does not know falls back to
  /// [LayerMaskShape.ellipse], so a layer saved by a newer version still shows
  /// inside a shape rather than failing to load.
  factory LayerMask.fromMap(Map<String, dynamic> map) {
    final shapeName = map['shape'];
    return LayerMask(
      shape: LayerMaskShape.values.firstWhere(
        (shape) => shape.name == shapeName,
        orElse: () => LayerMaskShape.ellipse,
      ),
      center: Offset(
        (map['x'] as num?)?.toDouble() ?? 0.5,
        (map['y'] as num?)?.toDouble() ?? 0.5,
      ),
      size: Size(
        (map['width'] as num?)?.toDouble() ?? 0.5,
        (map['height'] as num?)?.toDouble() ?? 0.5,
      ),
      rotation: (map['rotation'] as num?)?.toDouble() ?? 0,
      feather: math.max(0, (map['feather'] as num?)?.toDouble() ?? 0),
      cornerRadius: ((map['cornerRadius'] as num?)?.toDouble() ?? 0).clamp(
        0.0,
        1.0,
      ),
      points: _pointsFrom(map['points']),
      invert: map['invert'] == true,
      keyframes: sortLayerMaskKeyframes([
        for (final keyframe in map['keyframes'] as List? ?? const [])
          if (keyframe is Map)
            LayerMaskKeyframe.fromMap(Map<String, dynamic>.from(keyframe)),
      ]),
    );
  }

  /// The shape the layer shows through.
  final LayerMaskShape shape;

  /// The centre of the shape, in fractions of the layer's box: `(0, 0)` is its
  /// top-left corner and `(1, 1)` its bottom-right one.
  final Offset center;

  /// The size of the shape's box before it is turned, in fractions of the
  /// layer's box: `Size(1, 1)` is as large as the layer.
  ///
  /// Not used by [LayerMaskShape.linear].
  final Size size;

  /// How far the shape is turned around [center], clockwise, in radians.
  final double rotation;

  /// How soft the edge is, in fractions of the shorter side of the layer's
  /// box.
  ///
  /// The layer fades from fully shown to hidden over about this distance,
  /// across the edge. `0` is a hard edge.
  final double feather;

  /// How round the corners of a [LayerMaskShape.rectangle] are, from `0`
  /// (square) to `1` (a radius of half the shorter side of its box), and those
  /// of a [LayerMaskShape.custom] shape, from `0` (straight edges from point
  /// to point) to `1` (one smooth curve that touches the middle of every
  /// edge).
  final double cornerRadius;

  /// The corners of a [LayerMaskShape.custom] shape, in the order its outline
  /// runs through them, in fractions of the shape's box: `(0, 0)` is the
  /// top-left corner of the box [size] describes and `(1, 1)` its bottom-right
  /// one, before it is turned.
  ///
  /// A point may lie outside the box, which only sets what the shape turns and
  /// grows around. The outline is closed from the last point to the first, so
  /// do not repeat the first one: a point on top of its neighbor stays a sharp
  /// corner. Where the outline crosses itself, everything it goes around shows,
  /// except where it does so as often one way as the other, which leaves a
  /// hole. With fewer than three points there is no shape, so nothing shows, or
  /// everything when the mask is [invert]ed.
  ///
  /// Pass a new list to change the points. A mask compares them by value, so
  /// adding to a list that two masks share changes both, and neither the
  /// preview nor the history sees a difference. [copyWith] takes a copy.
  ///
  /// Not used by any other shape.
  final List<Offset> points;

  /// Whether the layer shows outside the shape instead of inside it.
  final bool invert;

  /// How the shape changes over time, sorted by [LayerMaskKeyframe.time].
  ///
  /// When not empty, the keyframes set the [center], [size], [rotation] and
  /// [feather] at every point of the layer's time range, and the mask's own
  /// values only apply while it has none. The shape, its [points], its corners
  /// and whether it is inverted stay as they are. [outline], [area], [paint]
  /// and the images this mask renders draw its own values; draw [at] a moment
  /// to show the mask the keyframes make there.
  final List<LayerMaskKeyframe> keyframes;

  /// Whether the mask has [keyframes].
  bool get hasKeyframes => keyframes.isNotEmpty;

  /// The still mask the [keyframes] make [time] after the time they are
  /// measured from (see [LayerMaskKeyframe.time]), or this mask itself when it
  /// has none.
  LayerMask at(Duration time) {
    final keyframe = layerMaskKeyframeAt(keyframes, time);
    if (keyframe == null) return this;
    return LayerMask(
      shape: shape,
      center: keyframe.center,
      size: keyframe.size,
      rotation: keyframe.rotation,
      feather: keyframe.feather,
      cornerRadius: cornerRadius,
      points: points,
      invert: invert,
    );
  }

  /// This mask without its [keyframes].
  LayerMask get still => hasKeyframes ? withKeyframes(const []) : this;

  /// Index of the keyframe at [time], or `-1` when there is none.
  ///
  /// A keyframe up to [tolerance] away counts as at [time], so a playback
  /// position a frame's rounding off still finds it.
  int keyframeIndexAt(
    Duration time, {
    Duration tolerance = kLayerKeyframeTolerance,
  }) {
    var best = -1;
    Duration? bestDistance;
    for (var i = 0; i < keyframes.length; i++) {
      final distance = (keyframes[i].time - time).abs();
      if (distance > tolerance) continue;
      if (bestDistance == null || distance < bestDistance) {
        best = i;
        bestDistance = distance;
      }
    }
    return best;
  }

  /// A copy whose keyframe at [time] (see [keyframeIndexAt]) holds the center,
  /// size, rotation and softness of [geometry], adding one there when there is
  /// none.
  ///
  /// [geometry] defaults to this mask's own values; its shape, points, corners
  /// and inversion are taken over too, so the mask shows [geometry] at [time].
  /// A new keyframe takes [curve], or else the curve of the keyframe before it,
  /// so the change on either side keeps its easing; a replaced one keeps its
  /// own time and curve unless [curve] is given.
  LayerMask withKeyframeAt(
    Duration time, {
    LayerMask? geometry,
    AnimationCurve? curve,
    Duration tolerance = kLayerKeyframeTolerance,
  }) {
    final value = geometry ?? this;
    final index = keyframeIndexAt(time, tolerance: tolerance);
    if (index >= 0) {
      final existing = keyframes[index];
      return _withShapeOf(value).withKeyframes([
        ...keyframes.sublist(0, index),
        existing.withGeometryOf(value).copyWith(curve: curve),
        ...keyframes.sublist(index + 1),
      ]);
    }

    AnimationCurve? previousCurve;
    for (final keyframe in keyframes) {
      if (keyframe.time > time) break;
      previousCurve = keyframe.curve;
    }
    return _withShapeOf(value).withKeyframes([
      ...keyframes,
      LayerMaskKeyframe.fromMask(
        value,
        time: time,
        curve: curve ?? previousCurve ?? AnimationCurve.linear,
      ),
    ]);
  }

  /// A copy without the keyframe at [time] (see [keyframeIndexAt]), or this
  /// mask when there is none there.
  ///
  /// Removing the last keyframe leaves the mask as it showed at [time], rather
  /// than with the values it had before its first keyframe.
  LayerMask withoutKeyframeAt(
    Duration time, {
    Duration tolerance = kLayerKeyframeTolerance,
  }) {
    final index = keyframeIndexAt(time, tolerance: tolerance);
    if (index < 0) return this;
    if (keyframes.length == 1) return at(time);
    return withKeyframes([...keyframes]..removeAt(index));
  }

  /// A copy whose keyframes are [keyframes], sorted by
  /// [LayerMaskKeyframe.time].
  LayerMask withKeyframes(List<LayerMaskKeyframe> keyframes) => LayerMask(
    shape: shape,
    center: center,
    size: size,
    rotation: rotation,
    feather: feather,
    cornerRadius: cornerRadius,
    points: points,
    invert: invert,
    keyframes: sortLayerMaskKeyframes(keyframes),
  );

  /// This mask with the values of [other], its keyframes kept.
  LayerMask _withShapeOf(LayerMask other) => LayerMask(
    shape: other.shape,
    center: other.center,
    size: other.size,
    rotation: other.rotation,
    feather: other.feather,
    cornerRadius: other.cornerRadius,
    points: other.points,
    invert: other.invert,
    keyframes: keyframes,
  );

  /// The Material Design heart (24 dp `favorite` icon), fitted to a unit box.
  static Path _unitHeart() => Path()
    ..moveTo(0.5, 1)
    ..lineTo(0.4275, 0.92807)
    ..cubicTo(0.17, 0.67357, 0, 0.50572, 0, 0.29973)
    ..cubicTo(0, 0.13188, 0.121, 0, 0.275, 0)
    ..cubicTo(0.362, 0, 0.4455, 0.04414, 0.5, 0.1139)
    ..cubicTo(0.5545, 0.04414, 0.638, 0, 0.725, 0)
    ..cubicTo(0.879, 0, 1, 0.13188, 1, 0.29973)
    ..cubicTo(1, 0.50572, 0.83, 0.67357, 0.5725, 0.92861)
    ..close();

  /// The corners of a five-pointed star, a point at the top, fitted to a
  /// unit box.
  ///
  /// The inner corners lie at a little under half the radius of the points,
  /// as on the Material Design star: plumper than a pentagram, so more of the
  /// layer shows.
  static final List<Offset> _unitStar = () {
    const innerRadius = 0.455;
    final corners = [
      for (var i = 0; i < 10; i++)
        Offset.fromDirection(
          -math.pi / 2 + i * math.pi / 5,
          i.isEven ? 1 : innerRadius,
        ),
    ];
    // The points reach the top and both sides of the circle around the star,
    // but the two at the bottom stop short of it.
    final bounds = Rect.fromPoints(
      Offset(corners[8].dx, corners[0].dy),
      Offset(corners[2].dx, corners[4].dy),
    );
    return [
      for (final corner in corners)
        Offset(
          (corner.dx - bounds.left) / bounds.width,
          (corner.dy - bounds.top) / bounds.height,
        ),
    ];
  }();

  /// The corners of a triangle, its tip at the top, in a unit box.
  static const List<Offset> _unitTriangle = [
    Offset(0.5, 0),
    Offset(1, 1),
    Offset(0, 1),
  ];

  /// The corners of a diamond in a unit box.
  static const List<Offset> _unitDiamond = [
    Offset(0.5, 0),
    Offset(1, 0.5),
    Offset(0.5, 1),
    Offset(0, 0.5),
  ];

  /// The corners of a hexagon with a corner at the top, in a unit box.
  static const List<Offset> _unitHexagon = [
    Offset(0.5, 0),
    Offset(1, 0.25),
    Offset(1, 0.75),
    Offset(0.5, 1),
    Offset(0, 0.75),
    Offset(0, 0.25),
  ];

  /// [corners], in fractions of [rect], joined into a closed outline.
  static Path _polygon(List<Offset> corners, Rect rect) => Path()
    ..addPolygon([
      for (final corner in corners)
        Offset(
          rect.left + corner.dx * rect.width,
          rect.top + corner.dy * rect.height,
        ),
    ], true);

  /// The closed outline through [points], in fractions of [rect], each corner
  /// rounded by [roundness], from 0 to 1.
  ///
  /// A corner is cut off [roundness] of the way to the middle of the edges on
  /// either side of it and bridged with a quadratic curve that bends towards
  /// it. At 1 the curves meet in the middle of every edge and run into each
  /// other smoothly. Measured along the edges rather than as a radius, so the
  /// shape keeps its look when its box is stretched.
  static Path _customOutline(List<Offset> points, double roundness, Rect rect) {
    if (points.length < 3) return Path();
    if (roundness <= 0) return _polygon(points, rect);
    final corners = [
      for (final point in points)
        Offset(
          rect.left + point.dx * rect.width,
          rect.top + point.dy * rect.height,
        ),
    ];
    final path = Path();
    for (var i = 0; i < corners.length; i++) {
      final corner = corners[i];
      final previous = corners[(i - 1 + corners.length) % corners.length];
      final next = corners[(i + 1) % corners.length];
      final from = Offset.lerp(corner, previous, roundness / 2)!;
      final to = Offset.lerp(corner, next, roundness / 2)!;
      if (i == 0) {
        path.moveTo(from.dx, from.dy);
      } else {
        path.lineTo(from.dx, from.dy);
      }
      path.quadraticBezierTo(corner.dx, corner.dy, to.dx, to.dy);
    }
    return path..close();
  }

  /// The points in [raw], written by [toMap] one coordinate after the other.
  static List<Offset> _pointsFrom(Object? raw) {
    if (raw is! List) return const [];
    final values = [
      for (final value in raw)
        if (value is num) value.toDouble(),
    ];
    return List.unmodifiable([
      for (var i = 0; i + 1 < values.length; i += 2)
        Offset(values[i], values[i + 1]),
    ]);
  }

  /// A speech bubble filling [rect]: a body with round corners over its top
  /// four fifths, and below it a tail from the body's bottom edge, near its
  /// left end, down to the bottom of [rect].
  ///
  /// Built at [rect]'s own size rather than stretched from a unit box, so the
  /// corners stay round when the box is not square. A [rect] with a negative
  /// width or height mirrors the bubble, as it mirrors the other shapes,
  /// instead of turning its corners inside out.
  static Path _speechBubble(Rect rect) {
    final width = rect.width.abs();
    final height = rect.height.abs();
    final bodyBottom = height * 0.8;
    // At most a fifth of the body's width, so a corner never reaches the
    // tail.
    final r = math.min(width, bodyBottom) * 0.2;
    final radius = Radius.circular(r);
    final bubble = Path()
      ..moveTo(r, 0)
      ..lineTo(width - r, 0)
      ..arcToPoint(Offset(width, r), radius: radius)
      ..lineTo(width, bodyBottom - r)
      ..arcToPoint(Offset(width - r, bodyBottom), radius: radius)
      ..lineTo(width * 0.42, bodyBottom)
      ..lineTo(width * 0.12, height)
      ..lineTo(width * 0.2, bodyBottom)
      ..lineTo(r, bodyBottom)
      ..arcToPoint(Offset(0, bodyBottom - r), radius: radius)
      ..lineTo(0, r)
      ..arcToPoint(Offset(r, 0), radius: radius)
      ..close();
    final place = Matrix4.identity()
      ..translateByDouble(rect.left, rect.top, 0, 1)
      ..scaleByDouble(rect.width.sign, rect.height.sign, 1, 1);
    return bubble.transform(place.storage);
  }

  /// The box [size] describes on a layer of [layerSize], centred on [center]
  /// and not yet turned.
  Rect shapeRect(Size layerSize) {
    return Rect.fromCenter(
      center: Offset(center.dx * layerSize.width, center.dy * layerSize.height),
      width: size.width * layerSize.width,
      height: size.height * layerSize.height,
    );
  }

  /// The point on a layer of [layerSize] the shape is centred on and turns
  /// around.
  Offset _pivot(Size layerSize) =>
      Offset(center.dx * layerSize.width, center.dy * layerSize.height);

  /// Turns by [rotation] around [pivot].
  Matrix4 _turn(Offset pivot) => Matrix4.identity()
    ..translateByDouble(pivot.dx, pivot.dy, 0, 1)
    ..rotateZ(rotation)
    ..translateByDouble(-pivot.dx, -pivot.dy, 0, 1);

  /// How far a linear edge reaches from [pivot] on either side: to the
  /// farthest corner of a layer of [layerSize], so it crosses the whole layer
  /// even when [center] lies outside it.
  static double _reach(Size layerSize, Offset pivot) {
    final bounds = Offset.zero & layerSize;
    return [
      bounds.topLeft,
      bounds.topRight,
      bounds.bottomLeft,
      bounds.bottomRight,
    ].map((corner) => (corner - pivot).distance).reduce(math.max);
  }

  /// The outline of the shape on a layer of [layerSize], turned by
  /// [rotation], in the layer's own coordinates.
  ///
  /// For [LayerMaskShape.linear] this is the edge itself: a line through
  /// [center] that crosses the whole layer. Useful to draw the mask while it
  /// is edited.
  Path outline(Size layerSize) {
    final pivot = _pivot(layerSize);
    final turn = _turn(pivot);

    if (shape == LayerMaskShape.linear) {
      final reach = _reach(layerSize, pivot);
      return (Path()
            ..moveTo(pivot.dx - reach, pivot.dy)
            ..lineTo(pivot.dx + reach, pivot.dy))
          .transform(turn.storage);
    }
    return _shapePath(shapeRect(layerSize)).transform(turn.storage);
  }

  /// The part of a layer of [layerSize] the mask shows, in the layer's own
  /// coordinates, with its edge taken as hard whatever [feather] is.
  ///
  /// With [feather] `0` this is exactly what [paint] fills. `LayerMaskBox`
  /// clips a hard-edged mask to it, so the edge stays sharp however large
  /// the layer is drawn or captured.
  Path area(Size layerSize) {
    final pivot = _pivot(layerSize);
    final Path shown;
    if (shape == LayerMaskShape.linear) {
      final reach = _reach(layerSize, pivot);
      shown = Path()
        ..addRect(
          Rect.fromLTRB(
            pivot.dx - reach,
            pivot.dy - reach,
            pivot.dx + reach,
            pivot.dy,
          ),
        );
    } else {
      shown = _shapePath(shapeRect(layerSize));
    }
    return Path.combine(
      invert ? PathOperation.difference : PathOperation.intersect,
      Path()..addRect(Offset.zero & layerSize),
      shown.transform(_turn(pivot).storage),
    );
  }

  Path _shapePath(Rect rect) {
    switch (shape) {
      case LayerMaskShape.ellipse:
        return Path()..addOval(rect);
      case LayerMaskShape.rectangle:
        final radius = cornerRadius * rect.shortestSide / 2;
        return Path()
          ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
      case LayerMaskShape.heart:
        final scale = Matrix4.identity()
          ..translateByDouble(rect.left, rect.top, 0, 1)
          ..scaleByDouble(rect.width, rect.height, 1, 1);
        return _unitHeart().transform(scale.storage);
      case LayerMaskShape.star:
        return _polygon(_unitStar, rect);
      case LayerMaskShape.triangle:
        return _polygon(_unitTriangle, rect);
      case LayerMaskShape.diamond:
        return _polygon(_unitDiamond, rect);
      case LayerMaskShape.hexagon:
        return _polygon(_unitHexagon, rect);
      case LayerMaskShape.speechBubble:
        return _speechBubble(rect);
      case LayerMaskShape.linear:
        return Path()..addRect(rect);
      case LayerMaskShape.custom:
        return _customOutline(points, cornerRadius, rect);
    }
  }

  /// Paints the mask over a layer of [layerSize] into [canvas], from its
  /// origin.
  ///
  /// Draws opaque white where the layer shows and leaves the rest
  /// transparent, with partly transparent white across a [feather]ed edge.
  /// Composite it over the layer's content with [BlendMode.dstIn] to apply
  /// it; only its alpha matters.
  void paint(Canvas canvas, Size layerSize) {
    if (layerSize.isEmpty) return;
    final featherPx = feather * layerSize.shortestSide;
    if (featherPx <= 0) {
      canvas.drawPath(
        area(layerSize),
        Paint()..color = const Color(0xFFFFFFFF),
      );
      return;
    }

    final bounds = Offset.zero & layerSize;
    final pivot = _pivot(layerSize);
    canvas
      ..save()
      ..clipRect(bounds);

    if (shape == LayerMaskShape.linear) {
      const shown = Color(0xFFFFFFFF);
      const hidden = Color(0x00FFFFFF);
      final reach = _reach(layerSize, pivot);
      canvas
        ..translate(pivot.dx, pivot.dy)
        ..rotate(rotation)
        ..drawRect(
          Rect.fromLTRB(-reach, -reach, reach, reach),
          Paint()
            ..shader = ui.Gradient.linear(
              Offset(0, -featherPx / 2),
              Offset(0, featherPx / 2),
              invert ? const [hidden, shown] : const [shown, hidden],
            ),
        )
        ..restore();
      return;
    }

    // A Gaussian edge goes from about 10 % to 90 % over 2.56 sigma, which is
    // the distance [feather] promises.
    final shapePaint = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, featherPx / 2.56);

    if (invert) {
      canvas
        ..saveLayer(bounds, Paint())
        ..drawRect(bounds, Paint()..color = const Color(0xFFFFFFFF));
      shapePaint.blendMode = BlendMode.dstOut;
    }
    canvas
      ..translate(pivot.dx, pivot.dy)
      ..rotate(rotation)
      ..translate(-pivot.dx, -pivot.dy)
      ..drawPath(_shapePath(shapeRect(layerSize)), shapePaint);
    if (invert) canvas.restore();
    canvas.restore();
  }

  /// The whole pixels an image of a layer of [layerSize] at [pixelRatio]
  /// takes.
  static Size _pixelSize(Size layerSize, double pixelRatio) => Size(
    math.max(1, (layerSize.width * pixelRatio).ceil()).toDouble(),
    math.max(1, (layerSize.height * pixelRatio).ceil()).toDouble(),
  );

  /// Records the mask over an image of [pixels].
  ///
  /// Painted at the image's own size rather than scaled by the pixel ratio:
  /// the size is rounded up to whole pixels, and a mask scaled into it would
  /// leave the last row and column half covered. Over a layer that shows as
  /// a thin line of the layer along the edge of an inverted mask, and as a
  /// faint line of video under a timeline clip's cover. Every measure of the
  /// mask is a fraction of the layer, so painting at the image's size draws
  /// the same shape.
  ui.Picture _record(Size pixels) {
    final recorder = ui.PictureRecorder();
    paint(Canvas(recorder), pixels);
    return recorder.endRecording();
  }

  /// Renders the mask over a layer of [layerSize] into an image of
  /// `layerSize * pixelRatio` pixels, rounded up; see [paint] for what it
  /// holds. The mask fills the image exactly, edge pixels included.
  ///
  /// A video renderer can stretch the image over the layer as an alpha
  /// matte.
  Future<ui.Image> toImage(Size layerSize, {double pixelRatio = 1}) async {
    final pixels = _pixelSize(layerSize, pixelRatio);
    final picture = _record(pixels);
    try {
      return await picture.toImage(pixels.width.toInt(), pixels.height.toInt());
    } finally {
      picture.dispose();
    }
  }

  /// Renders the mask like [toImage], synchronously.
  ui.Image toImageSync(Size layerSize, {double pixelRatio = 1}) {
    final pixels = _pixelSize(layerSize, pixelRatio);
    final picture = _record(pixels);
    try {
      return picture.toImageSync(pixels.width.toInt(), pixels.height.toInt());
    } finally {
      picture.dispose();
    }
  }

  /// [image] with this mask applied, as a new image of the same size.
  ///
  /// [image] is taken to show the whole layer, so the mask is stretched over
  /// it.
  Future<ui.Image> applyTo(ui.Image image) async {
    final size = Size(image.width.toDouble(), image.height.toDouble());
    final bounds = Offset.zero & size;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, bounds)
      ..saveLayer(bounds, Paint())
      ..drawImage(image, Offset.zero, Paint())
      ..saveLayer(bounds, Paint()..blendMode = BlendMode.dstIn);
    paint(canvas, size);
    canvas
      ..restore()
      ..restore();
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(image.width, image.height);
    } finally {
      picture.dispose();
    }
  }

  /// Converts the mask to a map, readable by [LayerMask.fromMap].
  Map<String, dynamic> toMap() => <String, dynamic>{
    'shape': shape.name,
    'x': center.dx,
    'y': center.dy,
    'width': size.width,
    'height': size.height,
    'rotation': rotation,
    'feather': feather,
    'cornerRadius': cornerRadius,
    if (points.isNotEmpty)
      'points': [
        for (final point in points) ...[point.dx, point.dy],
      ],
    'invert': invert,
    if (keyframes.isNotEmpty)
      'keyframes': [for (final keyframe in keyframes) keyframe.toMap()],
  };

  /// Creates a copy with the given fields replaced.
  ///
  /// [keyframes] are sorted by [LayerMaskKeyframe.time].
  LayerMask copyWith({
    LayerMaskShape? shape,
    Offset? center,
    Size? size,
    double? rotation,
    double? feather,
    double? cornerRadius,
    List<Offset>? points,
    bool? invert,
    List<LayerMaskKeyframe>? keyframes,
  }) {
    return LayerMask(
      shape: shape ?? this.shape,
      center: center ?? this.center,
      size: size ?? this.size,
      rotation: rotation ?? this.rotation,
      feather: feather ?? this.feather,
      cornerRadius: cornerRadius ?? this.cornerRadius,
      points: points == null ? this.points : List.unmodifiable(points),
      invert: invert ?? this.invert,
      keyframes: keyframes == null
          ? this.keyframes
          : sortLayerMaskKeyframes(keyframes),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LayerMask &&
        other.shape == shape &&
        other.center == center &&
        other.size == size &&
        other.rotation == rotation &&
        other.feather == feather &&
        other.cornerRadius == cornerRadius &&
        listEquals(other.points, points) &&
        other.invert == invert &&
        listEquals(other.keyframes, keyframes);
  }

  @override
  int get hashCode => Object.hash(
    shape,
    center,
    size,
    rotation,
    feather,
    cornerRadius,
    Object.hashAll(points),
    invert,
    Object.hashAll(keyframes),
  );

  @override
  String toString() =>
      'LayerMask(shape: ${shape.name}, center: $center, size: $size, '
      'rotation: $rotation, feather: $feather, cornerRadius: $cornerRadius, '
      'points: $points, invert: $invert, keyframes: $keyframes)';
}
