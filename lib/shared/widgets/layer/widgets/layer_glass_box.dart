import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '/core/models/layers/layer_mask.dart';
import '/core/models/layers/text_layer_glass.dart';
import '/features/text_editor/utils/rounded_background_painter.dart';
import '/shared/services/shader_manager.dart';
import '/shared/widgets/extended/repaint/extended_render_repaint_boundary.dart';
import 'invisible_but_painted.dart';
import 'layer_mask_box.dart';

/// Bends the picture beneath [child] through the letters of the text in it,
/// when that text wears a look that is glass (`TextLayerEffect.glassFor`), and
/// paints [child] on top.
///
/// Like any backdrop filter, the glass sees only what is painted into the same
/// compositing layer, so everything that fades, blends or masks the text
/// belongs inside this box. The box looks for the text in [child] and lets the
/// glass follow whatever moves, turns, scales, fades or masks it in between.
///
/// The glass stays flat, and the look alone shows, where the renderer does not
/// support filters with a shader, while the text is in flight in a hero, and
/// while something above the box paints it into a layer smaller than the
/// screen, such as an [Opacity] around a dialog.
class LayerGlassBox extends SingleChildRenderObjectWidget {
  /// Creates a [LayerGlassBox].
  const LayerGlassBox({super.key, required this.enabled, super.child});

  /// Whether to look for a text cut from glass; `false` paints [child] alone.
  final bool enabled;

  @override
  RenderLayerGlassBox createRenderObject(BuildContext context) =>
      RenderLayerGlassBox(enabled: enabled);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderLayerGlassBox renderObject,
  ) {
    renderObject.enabled = enabled;
  }
}

/// Where a glass lies in the picture it bends, and how it bends it.
@immutable
class LayerGlassPlacement {
  /// Creates a placement from its values.
  const LayerGlassPlacement({
    required this.toMap,
    required this.scale,
    required this.glass,
    required this.opacity,
    required this.targetSize,
  });

  /// The placement of a map over [bounds] of a text whose coordinates
  /// [toTarget] takes to the pixels of a target of [targetSize], for [glass]
  /// in the text's own pixels. `null` for a text squeezed to nothing.
  static LayerGlassPlacement? of({
    required Matrix4 toTarget,
    required Rect bounds,
    required TextLayerGlass glass,
    required double opacity,
    required Size targetSize,
  }) {
    final scale = math.sqrt(
      (toTarget.entry(0, 0) * toTarget.entry(1, 1) -
              toTarget.entry(0, 1) * toTarget.entry(1, 0))
          .abs(),
    );
    if (!scale.isFinite || scale <= 0 || bounds.isEmpty) return null;
    final fromMap = toTarget.clone()
      ..translateByDouble(bounds.left, bounds.top, 0, 1)
      ..scaleByDouble(bounds.width, bounds.height, 1, 1);
    final m = Matrix4.tryInvert(fromMap)?.storage;
    if (m == null) return null;
    return LayerGlassPlacement(
      toMap: [m[0], m[4], m[12], m[1], m[5], m[13]],
      scale: scale,
      glass: glass.scaled(scale),
      opacity: opacity,
      targetSize: targetSize,
    );
  }

  /// The two rows of the map from the pixels of the target to the unit square
  /// of the glass map.
  final List<double> toMap;

  /// How many pixels of the target a pixel of the text takes.
  final double scale;

  /// The glass in the pixels of the target.
  final TextLayerGlass glass;

  /// How much of the glass shows.
  final double opacity;

  /// The size of the target, in its pixels.
  final Size targetSize;

  /// The number of floats [writeTo] writes.
  static const int uniformLength = 14;

  /// Writes the placement to the uniforms of the glass shader from [index] on.
  void writeTo(ui.FragmentShader shader, int index) {
    final values = [
      targetSize.width,
      targetSize.height,
      ...toMap.sublist(0, 3),
      opacity,
      ...toMap.sublist(3),
      0.0,
      glass.refraction,
      glass.bevel,
      glass.blur,
      glass.dispersion,
    ];
    assert(values.length == uniformLength, 'uniforms of the shader');
    for (var i = 0; i < values.length; i++) {
      shader.setFloat(index + i, values[i]);
    }
  }

  @override
  bool operator ==(Object other) =>
      other is LayerGlassPlacement &&
      listEquals(other.toMap, toMap) &&
      other.scale == scale &&
      other.glass == glass &&
      other.opacity == opacity &&
      other.targetSize == targetSize;

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(toMap), scale, glass, opacity, targetSize);
}

/// The render object of a [LayerGlassBox].
///
/// The glass is placed when the scene is composed, after everything has been
/// laid out and painted, as its text may move without anything in the box
/// painting again.
class RenderLayerGlassBox extends RenderProxyBox {
  /// Creates a [RenderLayerGlassBox].
  RenderLayerGlassBox({required bool enabled})
    : // The setter loads the shader, which the field alone would not.
      // ignore: prefer_initializing_formals
      _enabled = enabled {
    if (enabled) _loadShader();
  }

  /// The longest side of the map, in pixels. Its shapes are smooth, so a text
  /// zoomed in further than this still has clean edges.
  static const double maxMapSide = 2048;

  bool _enabled;

  /// Whether to look for a text cut from glass.
  bool get enabled => _enabled;
  set enabled(bool value) {
    if (value == _enabled) return;
    _enabled = value;
    if (value) {
      _loadShader();
    } else {
      _dropMap();
    }
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  void _loadShader() {
    final manager = ShaderManager.instance;
    if (!manager.isShaderFilterSupported ||
        manager.programs.containsKey(ShaderMode.glass)) {
      return;
    }
    manager.loadShader(ShaderMode.glass).then((_) {
      if (attached) markNeedsPaint();
    }, onError: _reportShaderError);
  }

  static void _reportShaderError(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'pro_image_editor',
        context: ErrorDescription('while loading the glass shader'),
      ),
    );
  }

  final LayerHandle<_GlassLayer> _glassLayer = LayerHandle<_GlassLayer>();
  Offset _paintOffset = Offset.zero;

  ui.FragmentShader? _shader;
  ui.ImageFilter? _filter;
  LayerGlassPlacement? _filterPlacement;

  ui.Image? _map;
  _MapKey? _mapKey;
  double _mapPixelRatio = 0;

  @override
  bool get alwaysNeedsCompositing => _enabled && child != null;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_enabled || child == null) {
      _glassLayer.layer = null;
      super.paint(context, offset);
      return;
    }
    _paintOffset = offset;
    context.pushLayer(
      _glassLayer.layer ??= _GlassLayer(this),
      super.paint,
      offset,
    );
  }

  /// The text cut from glass in the box, with the mask, the clips and the
  /// opacity it shows through, or `null` when there is none to see.
  _GlassText? _findText() {
    _GlassText? visit(
      RenderObject node,
      double opacity,
      RenderLayerMaskBox? mask,
      Rect? clip,
    ) {
      switch (node) {
        case RenderInvisibleButPainted() || RenderOffstage(offstage: true):
          return null;
        case RenderOpacity(opacity: final own):
          opacity *= own;
        case RenderAnimatedOpacityMixin(opacity: final own):
          opacity *= own.value;
        case RenderLayerMaskBox():
          mask = node;
        case RenderCustomPaint(
          painter: final RoundedBackgroundTextPainter painter,
        ):
          final glass = painter.effectPaint?.glass;
          if (glass == null || opacity <= 0) return null;
          return _GlassText(
            box: node,
            painter: painter,
            glass: glass,
            opacity: opacity,
            mask: mask,
            clip: clip,
          );
      }
      _GlassText? found;
      node.visitChildren((child) {
        if (found != null) return;
        var shown = clip;
        if (_clipOf(node, child) case final own?) {
          final rect = MatrixUtils.transformRect(
            node.getTransformTo(this),
            own,
          );
          shown = shown?.intersect(rect) ?? rect;
        }
        found = visit(child, opacity, mask, shown);
      });
      return found;
    }

    final child = this.child;
    return child == null ? null : visit(child, 1, null, null);
  }

  /// The box around what [node] shows of [child], or `null` when it does not
  /// clip it. A clipper tells its own box only in [CustomClipper.getClip].
  static Rect? _clipOf(RenderObject node, RenderObject child) {
    return switch (node) {
      RenderClipRect(:final clipper?, clipBehavior: != Clip.none) =>
        clipper.getClip(node.size),
      RenderClipOval(:final clipper?, clipBehavior: != Clip.none) =>
        clipper.getClip(node.size),
      RenderClipRRect(:final clipper?, clipBehavior: != Clip.none) =>
        clipper.getClip(node.size).outerRect,
      RenderClipPath(:final clipper?, clipBehavior: != Clip.none) =>
        clipper.getClip(node.size).getBounds(),
      _ => node.describeApproximatePaintClip(child),
    };
  }

  /// The map from the coordinates of [box] to the pixels of what the scene
  /// being composed shows on, and the size of that: the screen, or the image
  /// an [ExtendedRenderRepaintBoundary] is captured into.
  ///
  /// `null` in a capture by other means, which does not tell where the image
  /// lies.
  ({Matrix4 transform, Size size})? _targetOf(RenderBox box) {
    final capture = ExtendedRenderRepaintBoundary.currentCapture;
    if (capture != null) {
      final ratio = capture.pixelRatio;
      final size = capture.bounds.size * ratio;
      return (
        transform: Matrix4.diagonal3Values(ratio, ratio, 1)
          ..translateByDouble(-capture.bounds.left, -capture.bounds.top, 0, 1)
          ..multiply(box.getTransformTo(capture.boundary)),
        size: Size(size.width.ceilToDouble(), size.height.ceilToDouble()),
      );
    }
    final view = owner?.rootNode;
    final viewChild = view is RenderView ? view.child : null;
    if (SchedulerBinding.instance.schedulerPhase !=
            SchedulerPhase.persistentCallbacks ||
        view is! RenderView ||
        viewChild == null) {
      return null;
    }
    final transform = Matrix4.identity();
    view.applyPaintTransform(viewChild, transform);
    return (
      transform: transform..multiply(box.getTransformTo(null)),
      size: view.flutterView.physicalSize,
    );
  }

  /// Where the glass lies in the scene being composed, with the part of the
  /// text its map holds, or `null` when no glass is to be seen.
  @visibleForTesting
  ({LayerGlassPlacement placement, Rect clip})? locateGlass() {
    final located = _locate();
    return located == null
        ? null
        : (placement: located.placement, clip: located.clip);
  }

  _LocatedGlass? _locate() {
    if (!attached || !hasSize) return null;
    final text = _findText();
    if (text == null || !text.box.hasSize) return null;
    final target = _targetOf(text.box);
    if (target == null) return null;
    final bounds = text.painter.glassBounds(text.box.size, text.glass);
    final placement = LayerGlassPlacement.of(
      toTarget: target.transform,
      bounds: bounds,
      glass: text.glass,
      opacity: text.opacity,
      targetSize: target.size,
    );
    if (placement == null) return null;
    // With the picture the edges show, so it is painted again along with the
    // glass when only a part of the screen is.
    final reach =
        text.glass.refraction.abs() * (1 + text.glass.dispersion) +
        text.glass.blur;
    var clip = MatrixUtils.transformRect(
      text.box.getTransformTo(this),
      bounds.inflate(reach),
    );
    if (text.clip case final shown?) clip = clip.intersect(shown);
    if (clip.isEmpty) return null;
    return _LocatedGlass(
      text: text,
      bounds: bounds,
      placement: placement,
      clip: _snapToPixels(clip),
    );
  }

  /// [clip] grown to whole pixels of the target.
  ///
  /// The renderer places what a filter draws at the corner of the clip, so one
  /// between two pixels would show the picture blurred and shifted. A box that
  /// is turned has no such corner.
  Rect _snapToPixels(Rect clip) {
    final toTarget = _targetOf(this)?.transform;
    if (toTarget == null) return clip;
    final m = toTarget.storage;
    bool isZero(double value) => value.abs() < 1e-6;
    final isUpright = isZero(m[1]) && isZero(m[4]);
    final isQuarterTurn = isZero(m[0]) && isZero(m[5]);
    if (!isUpright && !isQuarterTurn) return clip;
    final toBox = Matrix4.tryInvert(toTarget);
    if (toBox == null) return clip;
    final pixels = MatrixUtils.transformRect(toTarget, clip);
    // What is a pixel edge but for rounding stays one.
    const slack = 1e-3;
    return MatrixUtils.transformRect(
      toBox,
      Rect.fromLTRB(
        (pixels.left + slack).floorToDouble(),
        (pixels.top + slack).floorToDouble(),
        (pixels.right - slack).ceilToDouble(),
        (pixels.bottom - slack).ceilToDouble(),
      ),
    );
  }

  /// Adds the filter that bends what [builder] holds so far.
  void _addGlass(ui.SceneBuilder builder) {
    final manager = ShaderManager.instance;
    final program = manager.programs[ShaderMode.glass];
    if (program == null || !manager.isShaderFilterSupported) return;
    final located = _locate();
    if (located == null) return;

    final shader = _shader ??= program.fragmentShader();
    if (_updateMap(located) ||
        _filter == null ||
        _filterPlacement != located.placement) {
      _filterPlacement = located.placement..writeTo(shader, 2);
      shader.setImageSampler(1, _map!, filterQuality: FilterQuality.low);
      // A new one each time: the renderer keeps the uniforms a filter was
      // composed with.
      _filter = ui.ImageFilter.shader(shader);
    }
    builder
      ..pushClipRect(located.clip.shift(_paintOffset))
      ..pushBackdropFilter(_filter!)
      ..pop()
      ..pop();
  }

  /// Renders the map again when the text changed or got too large for it.
  /// Returns whether it did.
  bool _updateMap(_LocatedGlass located) {
    final text = located.text;
    final key = _MapKey(
      painter: text.painter,
      bounds: located.bounds,
      glass: text.glass,
      mask: text.mask?.shownMask,
      maskSize: text.mask?.size,
    );
    final longest = located.bounds.longestSide;
    final needed = math.min(located.placement.scale, maxMapSide / longest);
    final sameText = key == _mapKey;
    if (_map != null &&
        sameText &&
        _mapPixelRatio >= needed &&
        _mapPixelRatio <= needed * 2.5) {
      return false;
    }
    // A text that grows, such as one that zooms in, gets some room to grow.
    final ratio = sameText && _mapPixelRatio < needed
        ? math.min(needed * 1.5, maxMapSide / longest)
        : needed;
    _map?.dispose();
    _map = _renderMap(located, ratio);
    _mapKey = key;
    _mapPixelRatio = ratio;
    return true;
  }

  static ui.Image _renderMap(_LocatedGlass located, double pixelRatio) {
    final _LocatedGlass(:text, :bounds) = located;
    final width = math.max(1, (bounds.width * pixelRatio).round());
    final height = math.max(1, (bounds.height * pixelRatio).round());
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      // The image fills the bounds exactly, whatever its size rounds to.
      ..scale(width / bounds.width, height / bounds.height)
      ..translate(-bounds.left, -bounds.top);
    final mask = text.mask;
    final shown = mask?.shownMask;
    text.painter.paintGlassMap(
      canvas,
      text.glass,
      paintMask: mask == null || shown == null
          ? null
          : (canvas) {
              canvas
                ..save()
                ..transform(mask.getTransformTo(text.box).storage);
              shown.paint(canvas, mask.size);
              canvas.restore();
            },
    );
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(width, height);
    } finally {
      picture.dispose();
    }
  }

  void _dropMap() {
    _map?.dispose();
    _map = null;
    _mapKey = null;
    _filter = null;
    _filterPlacement = null;
  }

  @override
  void dispose() {
    _glassLayer.layer = null;
    _dropMap();
    _shader?.dispose();
    _shader = null;
    super.dispose();
  }
}

/// A text cut from glass in a [RenderLayerGlassBox].
class _GlassText {
  const _GlassText({
    required this.box,
    required this.painter,
    required this.glass,
    required this.opacity,
    required this.mask,
    required this.clip,
  });

  final RenderBox box;
  final RoundedBackgroundTextPainter painter;
  final TextLayerGlass glass;
  final double opacity;
  final RenderLayerMaskBox? mask;

  /// What the clips around the text leave of it, in the coordinates of the
  /// glass box, or `null` when nothing clips it.
  final Rect? clip;
}

class _LocatedGlass {
  const _LocatedGlass({
    required this.text,
    required this.bounds,
    required this.placement,
    required this.clip,
  });

  final _GlassText text;

  /// The part of the text the map holds, in the coordinates of the text.
  final Rect bounds;

  final LayerGlassPlacement placement;

  /// The part of the glass box to bend: the box around [bounds] and what the
  /// glass shows from beyond it, as far as the text is not clipped, grown to
  /// whole pixels.
  final Rect clip;
}

/// What a map shows, apart from its resolution.
@immutable
class _MapKey {
  const _MapKey({
    required this.painter,
    required this.bounds,
    required this.glass,
    required this.mask,
    required this.maskSize,
  });

  final RoundedBackgroundTextPainter painter;
  final Rect bounds;
  final TextLayerGlass glass;
  final LayerMask? mask;
  final Size? maskSize;

  @override
  bool operator ==(Object other) =>
      other is _MapKey &&
      identical(other.painter, painter) &&
      other.bounds == bounds &&
      other.glass == glass &&
      other.mask == mask &&
      other.maskSize == maskSize;

  @override
  int get hashCode =>
      Object.hash(identityHashCode(painter), bounds, glass, mask, maskSize);
}

/// Adds the glass of a [RenderLayerGlassBox] under what its child paints.
class _GlassLayer extends ContainerLayer {
  _GlassLayer(this._box);

  final RenderLayerGlassBox _box;

  /// The glass follows its text through every transform above it, none of
  /// which has to repaint this layer.
  @override
  bool get alwaysNeedsAddToScene => true;

  @override
  void addToScene(ui.SceneBuilder builder) {
    _box._addGlass(builder);
    addChildrenToScene(builder);
  }
}
