import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Shows a layer inside what `LayerInteractionWidgets.layerBuilder` puts
/// around it, and the layer alone while a picture of the canvas is taken.
///
/// The wrapper stays in the tree for the picture and is only not painted, so
/// neither the layer nor an animation in the wrapper loses its state.
class LayerWrapper extends SingleChildRenderObjectWidget {
  /// Creates a [LayerWrapper] around [child], which holds a [WrappedLayer].
  const LayerWrapper({
    super.key,
    required this.isCaptured,
    required Widget super.child,
  });

  /// Whether a picture of the canvas is being taken.
  final bool isCaptured;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLayerWrapper(isCaptured);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderLayerWrapper).isCaptured = isCaptured;
  }
}

/// Marks the layer inside a [LayerWrapper].
class WrappedLayer extends SingleChildRenderObjectWidget {
  /// Creates a [WrappedLayer] with the layer as its [child].
  const WrappedLayer({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderWrappedLayer();
}

/// A repaint boundary, so that it can be painted from anywhere above it.
class _RenderWrappedLayer extends RenderProxyBox {
  @override
  bool get isRepaintBoundary => true;
}

class _RenderLayerWrapper extends RenderProxyBox {
  _RenderLayerWrapper(this._isCaptured);

  bool _isCaptured;
  set isCaptured(bool value) {
    if (value == _isCaptured) return;
    _isCaptured = value;
    // A repaint boundary in the wrapper would otherwise show again without the
    // layer, whose picture went to this render object.
    if (!value) _wrappedLayer?.parent?.markNeedsPaint();
    markNeedsPaint();
  }

  _RenderWrappedLayer? get _wrappedLayer {
    _RenderWrappedLayer? layer;
    void visit(RenderObject object) {
      if (layer != null) return;
      if (object is _RenderWrappedLayer) {
        layer = object;
      } else {
        object.visitChildren(visit);
      }
    }

    visitChildren(visit);
    return layer;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final layer = _isCaptured ? _wrappedLayer : null;
    if (layer != null && layer.hasSize) {
      context.paintChild(layer, offset);
    } else {
      super.paint(context, offset);
    }
  }
}
