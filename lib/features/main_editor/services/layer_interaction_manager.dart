// Dart imports:
import 'dart:async';
import 'dart:math';

// Flutter imports:
import 'package:material_ui/material_ui.dart';

// Project imports:
import '/core/models/editor_callbacks/main_editor/helper_lines/helper_lines_callbacks.dart';
import '/core/models/editor_configs/pro_image_editor_configs.dart';
import '/core/models/history/last_layer_interaction_position.dart';
import '/core/models/layers/layer.dart';
import '/features/main_editor/services/layer_copy_manager.dart';
import '/shared/utils/debounce.dart';
import '/shared/utils/unique_id_generator.dart';

/// A helper class responsible for managing layer interactions in the editor.
///
/// The `LayerInteractionManager` class provides methods for handling various
/// interactions with layers in an image editing environment, including
/// scaling, rotating, flipping, and zooming. It also manages the display of
/// helper lines and provides haptic feedback when interacting with these lines
/// to enhance the user experience.
class LayerInteractionManager {
  /// Creates an instance of [LayerInteractionManager].
  ///
  /// - [helperLinesCallbacks]: An optional instance of [HelperLinesCallbacks]
  ///   to handle helper line hit events.
  LayerInteractionManager({
    required this.helperLinesCallbacks,
    required this.configs,
    this.onSelectedLayerChanged,
    required this.onSelectedLayersChanged,
    this.keyframeTime,
  });

  /// An optional instance of [HelperLinesCallbacks] that defines callback
  ///  functions for handling helper line interactions.
  final HelperLinesCallbacks? helperLinesCallbacks;

  /// The configuration settings for the Pro Image Editor.
  ///
  /// This object contains various customizable options and parameters
  /// that define the behavior and appearance of the image editor.
  final ProImageEditorConfigs configs;

  /// Callback function to be called when the selected layer changes.
  final ValueChanged<String>? onSelectedLayerChanged;

  /// Callback function to be called when the selected layer changes.
  final ValueChanged<Set<String>>? onSelectedLayersChanged;

  /// The playback position layers with [Layer.keyframes] are drawn at, or
  /// `null` outside the video editor. Other layers align to them there.
  final Duration? Function()? keyframeTime;

  /// How the keyframes of [layer] move, grow and turn it at [keyframeTime]
  /// away from where it is laid out, or `null` when it is drawn there.
  ({Offset shift, double growth, double rotation})? _keyframeShown(
    Layer layer,
  ) {
    final time = keyframeTime?.call();
    if (time == null) return null;
    final placement = layer.keyframePlacementAt(time);
    if (placement == null) return null;
    return (
      shift: placement.offset - layer.offset,
      growth: layer.scale == 0 ? 1.0 : placement.scale / layer.scale,
      rotation: placement.rotation,
    );
  }

  /// Debounce for scaling actions in the editor.
  late Debounce scaleDebounce;

  /// Y-coordinate of the rotation helper line.
  double rotationHelperLineY = 0;

  /// X-coordinate of the rotation helper line.
  double rotationHelperLineX = 0;

  /// Rotation angle of the rotation helper line.
  double rotationHelperLineDeg = 0;

  /// A list that stores the layers selected at the start of a scaling
  /// operation.
  /// This is used to keep track of the initial state of the selected layers
  /// before any scaling transformations are applied.
  List<Layer> selectedLayersScaleStart = [];

  /// The base scale factor from the layer;
  final Map<String, double> _baseScaleFactor = {};

  /// The base angle factor from the layer;
  final Map<String, double> _baseAngleFactor = {};

  /// Initial rotation angle when snapping started.
  final Map<String, double> _snapStartRotation = {};

  /// Last recorded rotation angle during snapping.
  final Map<String, double> _snapLastRotation = {};

  /// X-coordinate where snapping started.
  double snapStartPosX = 0;

  /// Y-coordinate where snapping started.
  double snapStartPosY = 0;

  /// Flag indicating if vertical helper lines should be displayed.
  bool showVerticalHelperLine = false;

  /// Flag indicating if horizontal helper lines should be displayed.
  bool showHorizontalHelperLine = false;

  /// Flag indicating if rotation helper lines should be displayed.
  bool showRotationHelperLine = false;

  /// Whether to show the vertical alignment line for the active layer.
  bool isVerticalGuideVisible = false;

  /// Whether to show the horizontal alignment line for the active layer.
  bool isHorizontalGuideVisible = false;

  /// Offset of the horizontal alignment line relative to the editor center.
  Offset horizontalGuideOffset = Offset.zero;

  /// Offset of the vertical alignment line relative to the editor center.
  Offset verticalGuideOffset = Offset.zero;

  /// Whether the currently visible vertical guide is an app-defined custom
  /// guide (drawn with [HelperLineStyle.customGuideColor]) rather than a
  /// layer-alignment guide.
  bool isVerticalGuideCustom = false;

  /// Whether the currently visible horizontal guide is an app-defined custom
  /// guide.
  bool isHorizontalGuideCustom = false;

  /// Flag indicating if rotation helper lines have started.
  bool _rotationStartedHelper = false;

  /// Flag indicating if helper lines should be displayed.
  bool showHelperLines = false;

  /// Flag indicating if the remove button is hovered.
  bool hoverRemoveBtn = false;

  /// Enables or disables hit detection.
  /// When `true`, allows detecting user interactions with the painted layer.
  bool enabledHitDetection = true;

  /// Flag indicating if the scaling tool is active.
  bool _activeScale = false;

  /// Tracks whether any layer has been transformed (moved, scaled, rotated)
  /// during the current editing session.
  bool layerWasTransformed = false;

  /// Checks if there are any selected layers.
  ///
  /// Returns `true` if the list of selected layer IDs is not empty,
  /// indicating that at least one layer is selected. Otherwise, returns
  /// `false`.
  bool get hasSelectedLayers => selectedLayerIds.isNotEmpty;

  double _getLayerBaseScale(String layerId) {
    return _baseScaleFactor[layerId] ?? 1;
  }

  double _getLayerBaseAngle(String layerId) {
    return _baseAngleFactor[layerId] ?? 0;
  }

  double _getLayerSnapStartRotation(String layerId) {
    return _snapStartRotation[layerId] ?? 0;
  }

  double _getLayerSnapLastRotation(String layerId) {
    return _snapLastRotation[layerId] ?? 0;
  }

  /// The set of currently selected layer IDs (for multi-select support).
  final Set<String> selectedLayerIds = <String>{};

  /// Returns the currently selected layer ID.
  ///
  /// If multiple layers are selected, this returns the **last one inserted**.
  /// Returns an empty string if no layer is selected.
  String get selectedLayerId =>
      selectedLayerIds.isNotEmpty ? selectedLayerIds.first : '';

  /// Sets the [selectedLayerIds] to a single [id], replacing any existing
  /// selection.
  ///
  /// This is useful when only single selection is needed.
  set selectedLayerId(String id) {
    selectedLayerIds
      ..clear()
      ..add(id);
    _notifySelectionChanged();
  }

  /// Add a layer to the selection set.
  void addSelectedLayer(String id) {
    selectedLayerIds.add(id);
    _notifySelectionChanged();
  }

  /// Adds multiple layer IDs to the set of selected layers.
  ///
  /// This method takes a set of layer IDs and adds each ID to the
  /// `selectedLayerIds` collection. After updating the selection,
  /// it triggers a notification to indicate that the selection has changed.
  ///
  /// [value] A set of layer IDs to be added to the selection.
  void addMultipleSelectedLayers(Set<String> value) {
    for (final id in value) {
      selectedLayerIds.add(id);
    }
    _notifySelectionChanged();
  }

  /// Remove a layer from the selection set.
  void removeSelectedLayer(String id) {
    selectedLayerIds.remove(id);
    _notifySelectionChanged();
  }

  /// Removes multiple layers from the selection based on the provided set
  /// of layer IDs.
  ///
  /// This method iterates through the given set of layer IDs and removes each
  /// one from the `selectedLayerIds` collection. After the removal process,
  /// it triggers a notification to indicate that the selection has changed.
  ///
  /// [value] A set of layer IDs to be removed from the selection.
  void removeMultipleSelectedLayers(Set<String> value) {
    for (final id in value) {
      selectedLayerIds.remove(id);
    }
    _notifySelectionChanged();
  }

  /// Clear all selected layers.
  void clearSelectedLayers() {
    selectedLayerIds.clear();
    _notifySelectionChanged();
  }

  /// Set selected layers to a specific set.
  void setSelectedLayers(Iterable<String> ids) {
    selectedLayerIds
      ..clear()
      ..addAll(ids);
    _notifySelectionChanged();
  }

  /// Notifies selection change callbacks, both single and multi-select.
  void _notifySelectionChanged() {
    onSelectedLayerChanged?.call(selectedLayerId);
    onSelectedLayersChanged?.call(selectedLayerIds);
  }

  /// Groups the currently selected layers by assigning them a common groupId.
  ///
  /// This method creates a group from all currently selected layers by giving
  /// them the same unique groupId. After grouping, whenever any layer in the
  /// group is selected, all layers in the group will be automatically selected.
  ///
  /// [activeLayers] The list of all active layers in the editor.
  /// [onHistoryChanged] Callback to trigger when the layer history
  /// needs to be updated.
  ///
  /// Returns the groupId that was assigned to the layers, or null
  /// if no layers were selected.
  String? groupSelectedLayers(
    List<Layer> activeLayers,
    Function(List<Layer> layers) onHistoryChanged,
  ) {
    if (selectedLayerIds.isEmpty) return null;

    // Generate a unique group ID
    final groupId = generateUniqueId();

    // Create a copy of the layers list for history
    final updatedLayers = <Layer>[];
    for (final layer in activeLayers) {
      final layerCopy = _copyLayer(layer);
      if (selectedLayerIds.contains(layer.id)) {
        // Assign the new groupId to selected layers
        layerCopy.groupId = groupId;
      }
      updatedLayers.add(layerCopy);
    }

    // Update history with the modified layers
    onHistoryChanged(updatedLayers);

    return groupId;
  }

  /// Ungroups the specified layer by removing its groupId.
  ///
  /// This method removes the groupId from the specified layer and all other
  /// layers that share the same groupId, effectively breaking the group.
  ///
  /// [layer] The layer to ungroup.
  /// [activeLayers] The list of all active layers in the editor.
  /// [onHistoryChanged] Callback to trigger when the layer history
  /// needs to be updated.
  ///
  /// Returns true if any layers were ungrouped, false otherwise.
  bool ungroupLayer(
    Layer layer,
    List<Layer> activeLayers,
    Function(List<Layer> layers) onHistoryChanged,
  ) {
    if (layer.groupId == null) return false;

    final groupIdToRemove = layer.groupId!;

    // Create a copy of the layers list for history
    final updatedLayers = <Layer>[];
    bool hasChanges = false;

    for (final currentLayer in activeLayers) {
      final layerCopy = _copyLayer(currentLayer);
      if (currentLayer.groupId == groupIdToRemove) {
        // Remove the groupId from layers in the group
        layerCopy.groupId = null;
        hasChanges = true;
      }
      updatedLayers.add(layerCopy);
    }

    if (hasChanges) {
      // Update history with the modified layers
      onHistoryChanged(updatedLayers);
    }

    return hasChanges;
  }

  /// Creates a copy of a layer with all its properties, keeping its id and
  /// key.
  ///
  /// [LayerCopyManager] copies every field, including the time range,
  /// animations and keyframes, which a field list of its own here once left
  /// out, so grouping or ungrouping a layer dropped them.
  Layer _copyLayer(Layer originalLayer) {
    final copy = _layerCopyManager.copyLayer(originalLayer);
    if (!identical(copy, originalLayer)) return copy;

    // The copy manager hands a plain [Layer] back as it is.
    return originalLayer.copyWith()
      ..key = originalLayer.key
      ..keyInternalSize = originalLayer.keyInternalSize
      ..repaintBoundaryKey = originalLayer.repaintBoundaryKey;
  }

  final _layerCopyManager = LayerCopyManager();

  /// Helper variable for scaling during rotation of a layer.
  double? rotateScaleLayerScaleHelper;

  /// Helper variable for storing the size of a layer during rotation and
  /// scaling operations.
  Size? rotateScaleLayerSizeHelper;

  /// The edge or corner of the box of [activeInteractionLayer] a drag
  /// resizes, or `null` while no box is resized.
  ///
  /// Set by [startTextBoxResize] when the user presses a box handle of the
  /// selection overlay; the editor's scale gesture then resizes the box
  /// instead of moving the layer (see [calculateTextBoxResize]).
  TextLayerBoxHandle? textBoxResizeHandle;

  /// Whether a drag resizes the box of a text layer.
  bool get isResizingTextBox => textBoxResizeHandle != null;

  String? _boxResizeLayerId;
  TextLayerBox? _boxResizeStartBox;
  Offset? _boxResizeStartOffset;
  Offset? _boxResizeStartPointer;

  /// Lets the next drag resize the box of [layer] at [handle].
  ///
  /// [pointerPosition] is where the handle was pressed, in global
  /// coordinates; the drag is measured from there. Without it, the drag is
  /// measured from the first update, which loses the distance the gesture
  /// needed to start.
  void startTextBoxResize(
    TextLayer layer,
    TextLayerBoxHandle handle, {
    Offset? pointerPosition,
  }) {
    if (layer.box == null) return;
    activeInteractionLayer = layer;
    textBoxResizeHandle = handle;
    _boxResizeLayerId = layer.id;
    _boxResizeStartPointer = pointerPosition;
  }

  /// Ends the box resize [startTextBoxResize] began.
  void endTextBoxResize() {
    textBoxResizeHandle = null;
    _boxResizeLayerId = null;
    _boxResizeStartBox = null;
    _boxResizeStartOffset = null;
    _boxResizeStartPointer = null;
  }

  /// Resizes the box of the layer [startTextBoxResize] was called with to
  /// follow the pointer of [details], keeping the edges opposite
  /// [textBoxResizeHandle] in place, and returns that layer.
  ///
  /// The layer is looked up by id in [layers]: the history step the gesture
  /// starts with copies the layers, and the copies are the ones shown. Its
  /// box and offset are taken at the first update, once a layer with
  /// keyframes has been laid out where they show it. The drag is measured on
  /// screen and divided by [editorScaleFactor], the zoom of the canvas.
  TextLayer? calculateTextBoxResize({
    required ScaleUpdateDetails details,
    required double editorScaleFactor,
    required List<Layer> layers,
  }) {
    final layer = layers
        .where((layer) => layer.id == _boxResizeLayerId)
        .firstOrNull;
    final handle = textBoxResizeHandle;
    if (layer is! TextLayer || handle == null) return null;
    final startBox = _boxResizeStartBox ??= layer.box;
    final startOffset = _boxResizeStartOffset ??= layer.offset;
    if (startBox == null) return null;

    final pointer = details.focalPoint;
    final startPointer = _boxResizeStartPointer ??= pointer;

    final resized = TextLayerBox.resize(
      size: startBox.size,
      offset: startOffset,
      handle: handle,
      delta: (pointer - startPointer) / editorScaleFactor,
      scale: layer.scale,
      rotation: layer.rotation,
      flipX: layer.flipX,
      flipY: layer.flipY,
      fractionalOffset: _getFractionalLayerOffset(layer),
    );
    layer
      ..box = startBox.copyWith(size: resized.size)
      ..offset = resized.offset;
    return layer;
  }

  /// Represents the layer being interacted with during a
  /// scale or rotate gesture.
  ///
  /// This is set when the user drags the scale/rotate button from the
  /// selection overlay.
  Layer? activeInteractionLayer;

  /// Last recorded X-axis position for layers.
  LayerLastPosition lastPositionX = LayerLastPosition.center;

  /// Last recorded Y-axis position for layers.
  LayerLastPosition lastPositionY = LayerLastPosition.center;

  /// Local offset of the edge that was closest to the vertical center line in
  /// the previous move frame. Used to detect when the closest edge switches so
  /// the center-line snap is not falsely triggered by the resulting jump in the
  /// tracked position.
  double? _activeClosestLocalOffsetX;

  /// Local offset of the edge that was closest to the horizontal center line in
  /// the previous move frame.
  double? _activeClosestLocalOffsetY;

  Offset? _rotateScaleButtonStartPosition;
  final _horizontalSnapHelper = _LayerAlignGuideHelper();
  final _verticalSnapHelper = _LayerAlignGuideHelper();

  /// Whether [_updateAlignmentGuides] has set up its per-drag state yet.
  bool _alignmentGuidesInitialized = false;

  /// X-axis snap targets the active layer already coincided with when the drag
  /// started. Smart layer targets use `(position, active-anchor kind)` so a
  /// left edge at the same coordinate cannot release a held center. Flag-off
  /// matching and custom guides use `(position, null)` to keep the original
  /// position-only suppression. Held until that key's distance exceeds the
  /// release threshold.
  final Set<(double, _SnapKind?)> _heldAlignXTargets = {};

  /// Y-axis counterpart of [_heldAlignXTargets].
  final Set<(double, _SnapKind?)> _heldAlignYTargets = {};

  /// Pointer-driven offset for the active drag, before helper-line snapping.
  ///
  /// Snap may rewrite [Layer.offset] for display; this value keeps accumulating
  /// the finger/mouse delta so release can be measured from the intended
  /// position rather than the glued snapped position.
  ///
  /// It is also where [LayerInteraction.bounds] measure a layer from, so it
  /// follows the finger again once the finger is back, and where a pinch
  /// found it, so it moves back once it is small enough again.
  final Map<String, Offset> _unconstrainedOffsets = {};

  /// The size of each layer with [LayerInteraction.bounds] at a scale of 1,
  /// measured by [measureLayerSizes] when the running gesture started.
  final Map<String, Size> _unitSizes = {};

  /// Optional override for helper line configuration at runtime.
  ///
  /// When set, this takes precedence over [configs.helperLines], allowing
  /// helper lines to be toggled without recreating the editor widget.
  HelperLineConfigs? helperLinesOverride;

  /// Configuration settings for displaying and managing helper lines within
  /// the editor.
  HelperLineConfigs get helperLineConfigs =>
      helperLinesOverride ?? configs.helperLines;

  /// Resets the state of the layer interaction manager by:
  ///
  /// - Setting `_rotateScaleButtonStartPosition` to `null`.
  /// - Setting `_rotationStartedHelper` to `false`.
  /// - Enabling the display of helper lines by setting `showHelperLines` to
  /// `true`.
  void reset() {
    _rotateScaleButtonStartPosition = null;
    _rotationStartedHelper = false;
    showHelperLines = true;
  }

  Offset _getFractionalLayerOffset(Layer layer) {
    if (layer.isTextLayer) {
      return configs.textEditor.layerFractionalOffset;
    } else if (layer.isEmojiLayer) {
      return configs.emojiEditor.layerFractionalOffset;
    } else if (layer.isWidgetLayer) {
      return configs.stickerEditor.layerFractionalOffset;
    } else if (layer.isPaintLayer) {
      return configs.paintEditor.layerFractionalOffset;
    }
    return const Offset(-0.5, -0.5);
  }

  /// Returns the anchor whose position sits closest to the canvas center
  /// (position `0`). Used by the canvas helper lines.
  _LayerSnapAnchor _closestAnchor(List<_LayerSnapAnchor> anchors) {
    return anchors.reduce(
      (a, b) => a.position.abs() <= b.position.abs() ? a : b,
    );
  }

  /// Returns the anchor whose position sits closest to [target].
  _LayerSnapAnchor _nearestAnchorTo(
    List<_LayerSnapAnchor> anchors,
    double target,
  ) {
    return anchors.reduce(
      (a, b) =>
          (a.position - target).abs() <= (b.position - target).abs() ? a : b,
    );
  }

  /// Center-kind anchor, falling back to [_closestAnchor] if none is tagged.
  _LayerSnapAnchor _centerAnchor(List<_LayerSnapAnchor> anchors) {
    for (final anchor in anchors) {
      if (anchor.kind == _SnapKind.center) return anchor;
    }
    return _closestAnchor(anchors);
  }

  /// Anchor used by the canvas center helper lines.
  ///
  /// Smart alignment snaps the layer center only, so a wide text box does not
  /// hit the page midline three times (left, then center, then right).
  _LayerSnapAnchor _canvasSnapAnchor(List<_LayerSnapAnchor> anchors) {
    if (helperLineConfigs.enableSmartAlignment) {
      return _centerAnchor(anchors);
    }
    return _closestAnchor(anchors);
  }

  _SnapFamily _snapFamily(Layer layer) {
    if (layer is TextLayer) return _SnapFamily.text;
    if (layer is PaintLayer) return _SnapFamily.paint;
    return _SnapFamily.other;
  }

  /// The center of [layer], where it is drawn at the playback position when
  /// [shown] is set.
  Offset _snapLayerCenter(Layer layer, {bool shown = false}) {
    final center = layer.computeOffsetFromCenterFraction(
      _getFractionalLayerOffset(layer),
    );
    if (!shown) return center;
    return center + (_keyframeShown(layer)?.shift ?? Offset.zero);
  }

  List<Layer> _nearestSnapLayers(Layer active, List<Layer> others) {
    final limit = helperLineConfigs.smartAlignmentNeighborLimit;
    if (limit <= 0) return const [];
    if (others.length <= limit) return others;

    // Measure every candidate once; the comparator runs O(n log n) times.
    final activeCenter = _snapLayerCenter(active);
    final distances = <String, double>{
      for (final layer in others)
        layer.id:
            (_snapLayerCenter(layer, shown: true) - activeCenter).distance,
    };
    final ranked = [...others]
      ..sort((a, b) {
        final cmp = distances[a.id]!.compareTo(distances[b.id]!);
        if (cmp != 0) return cmp;
        return a.id.compareTo(b.id);
      });
    return ranked.sublist(0, limit);
  }

  _LayerSnapAnchor? _anchorForTarget({
    required List<_LayerSnapAnchor> activeAnchors,
    required _SnapGuideTarget target,
    required Layer activeLayer,
  }) {
    if (activeAnchors.isEmpty) return null;
    if (!helperLineConfigs.enableSmartAlignment || target.isCustom) {
      return _nearestAnchorTo(activeAnchors, target.position);
    }
    if (target.family == _snapFamily(activeLayer)) {
      for (final anchor in activeAnchors) {
        if (anchor.kind == target.kind) return anchor;
      }
      return null;
    }
    if (target.kind != _SnapKind.center) return null;
    for (final anchor in activeAnchors) {
      if (anchor.kind == _SnapKind.center) return anchor;
    }
    return null;
  }

  /// Suppression key for a target the active layer is currently matching.
  ///
  /// Smart layer-to-layer targets include the matched active-anchor kind so
  /// coincident edges cannot release each other. Legacy matching and custom
  /// guides stay position-only, matching the original hold behavior.
  (double, _SnapKind?) _heldAlignKey(
    _SnapGuideTarget target,
    _LayerSnapAnchor anchor,
  ) {
    if (helperLineConfigs.enableSmartAlignment && !target.isCustom) {
      return (target.position, anchor.kind);
    }
    return (target.position, null);
  }

  /// Returns the axis-aligned bounding size of [size] rotated by [rotation]
  /// (radians). Equals [size] when the rotation is a multiple of 180°.
  Size _rotatedBoundingSize(Size size, double rotation) {
    if (rotation == 0) return size;
    final double cosR = cos(rotation).abs();
    final double sinR = sin(rotation).abs();
    return Size(
      size.width * cosR + size.height * sinR,
      size.width * sinR + size.height * cosR,
    );
  }

  /// Layer types that expose their edges - not just their center - as snap
  /// anchors.
  ///
  /// Text and paint layers can be aligned by their visible edges (left/center/
  /// right and top/center/bottom); all other layer types expose only their
  /// configured center anchor.
  bool _supportsEdgeSnapping(Layer layer) =>
      helperLineConfigs.enableEdgeSnapping &&
      (layer is TextLayer ||
          (layer is PaintLayer && helperLineConfigs.enablePaintLayerSnapping));

  bool _excludePaintFromLayerAlign(Layer layer) =>
      !helperLineConfigs.enablePaintLayerSnapping && layer is PaintLayer;

  /// Returns the candidate horizontal snap anchors for [layer] in
  /// center-relative editor coordinates.
  ///
  /// Layers that support edge snapping expose their left, center and right
  /// edges; all others expose only their configured anchor.
  ///
  /// With [shown], [layer] is measured where its keyframes draw it at
  /// [keyframeTime] rather than where it is laid out.
  List<_LayerSnapAnchor> _horizontalSnapAnchors(
    Layer layer, {
    bool shown = false,
  }) {
    final fractionalOffset = _getFractionalLayerOffset(layer);
    final keyframed = shown ? _keyframeShown(layer) : null;
    final double center =
        layer.computeOffsetFromCenterFraction(fractionalOffset).dx +
        (keyframed?.shift.dx ?? 0);
    final double localCenter = layer
        .computeLocalCenterOffset(fractionalOffset)
        .dx;

    final centerAnchor = _LayerSnapAnchor(
      position: center,
      localOffset: localCenter,
    );

    if (!_supportsEdgeSnapping(layer)) return [centerAnchor];

    // [renderSize] already reflects the on-screen (scaled) size - the layer's
    // content is rendered at its scaled size, not scaled by a Transform - so it
    // must not be multiplied by [scale] again.
    final size = layer.renderSize;
    if (size == null || size.isEmpty) return [centerAnchor];

    // Use the rotated axis-aligned bounding box so the edges still match a
    // rotated layer (collapses to width/2 when the layer is not rotated).
    final double halfWidth =
        _rotatedBoundingSize(
          size * (keyframed?.growth ?? 1),
          keyframed?.rotation ?? layer.rotation,
        ).width /
        2;
    return [
      _LayerSnapAnchor(
        position: center - halfWidth,
        localOffset: localCenter - halfWidth,
        kind: _SnapKind.start,
      ),
      centerAnchor,
      _LayerSnapAnchor(
        position: center + halfWidth,
        localOffset: localCenter + halfWidth,
        kind: _SnapKind.end,
      ),
    ];
  }

  /// Returns the candidate vertical snap anchors for [layer] in center-relative
  /// editor coordinates.
  ///
  /// Layers that support edge snapping expose their top, center and bottom
  /// edges; all others expose only their configured anchor.
  ///
  /// With [shown], [layer] is measured where its keyframes draw it at
  /// [keyframeTime] rather than where it is laid out.
  List<_LayerSnapAnchor> _verticalSnapAnchors(
    Layer layer, {
    bool shown = false,
  }) {
    final fractionalOffset = _getFractionalLayerOffset(layer);
    final keyframed = shown ? _keyframeShown(layer) : null;
    final double center =
        layer.computeOffsetFromCenterFraction(fractionalOffset).dy +
        (keyframed?.shift.dy ?? 0);
    final double localCenter = layer
        .computeLocalCenterOffset(fractionalOffset)
        .dy;

    final centerAnchor = _LayerSnapAnchor(
      position: center,
      localOffset: localCenter,
    );

    if (!_supportsEdgeSnapping(layer)) return [centerAnchor];

    // [renderSize] already reflects the on-screen (scaled) size, so it must not
    // be multiplied by [scale] again.
    final size = layer.renderSize;
    if (size == null || size.isEmpty) return [centerAnchor];

    // Use the rotated axis-aligned bounding box so the edges still match a
    // rotated layer (collapses to height/2 when the layer is not rotated).
    final double halfHeight =
        _rotatedBoundingSize(
          size * (keyframed?.growth ?? 1),
          keyframed?.rotation ?? layer.rotation,
        ).height /
        2;
    return [
      _LayerSnapAnchor(
        position: center - halfHeight,
        localOffset: localCenter - halfHeight,
        kind: _SnapKind.start,
      ),
      centerAnchor,
      _LayerSnapAnchor(
        position: center + halfHeight,
        localOffset: localCenter + halfHeight,
        kind: _SnapKind.end,
      ),
    ];
  }

  /// Determines if layers are selectable based on the configuration and device
  /// type.
  bool layersAreSelectable(ProImageEditorConfigs configs) {
    if (configs.layerInteraction.selectable ==
        LayerInteractionSelectable.auto) {
      return isDesktop;
    }
    return configs.layerInteraction.selectable ==
        LayerInteractionSelectable.enabled;
  }

  /// Calculates scaling and rotation based on user interactions.
  void calculateInteractiveButtonScaleRotate({
    required double editorScaleFactor,
    required Offset editorScaleOffset,
    required ProImageEditorConfigs configs,
    required ScaleUpdateDetails details,
    required List<Layer> selectedLayers,
    required Size editorSize,
    required LayerInteractionStyle layerTheme,
  }) {
    /// Calculates the rotation angle (in radians) for a button moved to a
    /// new position.
    /// [oldPosition] is the initial button position,
    /// [newPosition] is the final button position.
    double calculateRotation(Offset oldPosition, Offset newPosition) {
      // Calculate the vectors from the origin to the old and new positions
      Offset oldVector = oldPosition;
      Offset newVector = newPosition;

      // Get the angle of each vector relative to the x-axis
      double oldAngle = atan2(oldVector.dy, oldVector.dx);
      double newAngle = atan2(newVector.dy, newVector.dx);

      // Calculate the rotation angle
      double rotation = newAngle - oldAngle;

      // Normalize the rotation angle to be between -pi and pi
      if (rotation > pi) rotation -= 2 * pi;
      if (rotation < -pi) rotation += 2 * pi;

      return rotation; // In radians
    }

    /// Calculates the scale factor based on the movement of a button.
    /// [oldPosition] is the initial button position,
    /// [newPosition] is the final button position.
    double calculateScale(Offset oldPosition, Offset newPosition) {
      // Calculate distances from the origin to the old and new positions
      double oldDistance = (oldPosition).distance;
      double newDistance = (newPosition).distance;

      // Calculate the scale factor
      if (oldDistance == 0 || newDistance == 0) {
        return 1;
      }

      return newDistance / oldDistance;
    }

    for (Layer layer in selectedLayers) {
      /// Optionally, this could be extended to allow multiple layers to be
      /// transformed using a single layer interaction button.
      if (activeInteractionLayer?.id != layer.id) continue;

      // Turned around where the gesture found the layer, which its bounds
      // may have pushed it away from since.
      Offset layerOffset = layer.interaction.bounds != null
          ? _unconstrainedOffsets[layer.id] ?? layer.offset
          : layer.offset;

      Offset realTouchPosition =
          (details.localFocalPoint - editorScaleOffset) / editorScaleFactor;

      Offset touchPositionFromLayerCenter =
          realTouchPosition - editorSize.center(Offset.zero) - layerOffset;

      if (layer.flipX) {
        touchPositionFromLayerCenter = Offset(
          -touchPositionFromLayerCenter.dx,
          touchPositionFromLayerCenter.dy,
        );
      }
      if (layer.flipY) {
        touchPositionFromLayerCenter = Offset(
          touchPositionFromLayerCenter.dx,
          -touchPositionFromLayerCenter.dy,
        );
      }

      _rotateScaleButtonStartPosition ??= touchPositionFromLayerCenter;

      if (layer.interaction.enableScale) {
        layer.scale =
            _getLayerBaseScale(layer.id) *
            calculateScale(
              _rotateScaleButtonStartPosition!,
              touchPositionFromLayerCenter,
            );
        _setMinMaxScaleFactor(configs, layer);
      }

      if (layer.interaction.enableRotate) {
        layer.rotation =
            _getLayerBaseAngle(layer.id) +
            calculateRotation(
              _rotateScaleButtonStartPosition!,
              touchPositionFromLayerCenter,
            );

        checkRotationLine(
          layer: layer,
          editorSize: editorSize,
          editorScaleFactor: editorScaleFactor,
        );
      }

      _keepTransformedLayerInBounds(layer, editorSize);
    }
  }

  /// Calculates movement of a layer based on user interactions, considering
  /// various conditions such as hit areas and screen boundaries.
  void calculateMovement({
    required double editorScaleFactor,
    required BuildContext context,
    required ScaleUpdateDetails detail,
    required List<Layer> selectedLayers,
    required List<Layer> layerList,
    required GlobalKey removeAreaKey,
    required Function(bool value) onHoveredRemoveChanged,
    required StreamController<void> helperLineCtrl,
    required Size editorBodySize,
  }) {
    if (_activeScale) return;

    _checkLayerHoverRemoveArea(
      detail: detail,
      onHoveredRemoveChanged: onHoveredRemoveChanged,
      removeAreaKey: removeAreaKey,
    );

    final canSnap = _canSnapAt(detail.focalPoint);

    bool hasMultiSelection = selectedLayers.length > 1;
    if (!layerWasTransformed) {
      layerWasTransformed = selectedLayers.isNotEmpty;
    }
    for (Layer layer in selectedLayers) {
      if (!layer.interaction.enableMove) continue;

      final pointerDelta = Offset(
        detail.focalPointDelta.dx / editorScaleFactor,
        detail.focalPointDelta.dy / editorScaleFactor,
      );
      if (helperLineConfigs.enableSmartAlignment) {
        final intended =
            (_unconstrainedOffsets[layer.id] ?? layer.offset) + pointerDelta;
        _unconstrainedOffsets[layer.id] = intended;
        layer.offset = intended;
      } else if (layer.interaction.bounds != null) {
        // Moved on from where the finger put it rather than from where its
        // bounds stopped it.
        layer.offset =
            (_unconstrainedOffsets[layer.id] ?? layer.offset) + pointerDelta;
      } else {
        layer.offset = Offset(
          layer.offset.dx + pointerDelta.dx,
          layer.offset.dy + pointerDelta.dy,
        );
      }

      if (!canSnap) {
        _releaseHelperLines(layer, helperLineCtrl);
        _keepMovedLayerInBounds(layer, editorBodySize);
        continue;
      }

      if (hasMultiSelection ||
          (editorScaleFactor > 1 && helperLineConfigs.isDisabledAtZoom) ||
          _excludePaintFromLayerAlign(layer)) {
        _keepMovedLayerInBounds(layer, editorBodySize);
        continue;
      }

      /// Text and paint layers expose their edges as snap anchors; the edge
      /// currently closest to a center line is the one that snaps to it. The
      /// same closest anchor is computed in [onScaleStart] so the snapping
      /// hysteresis starts from a consistent state (avoiding an immediate
      /// jump). Smart alignment always uses the center so a wide box does not
      /// hit the page midline three times.
      final closestX = _canvasSnapAnchor(_horizontalSnapAnchors(layer));
      final closestY = _canvasSnapAnchor(_verticalSnapAnchors(layer));

      /// When the closest edge switches (e.g. from the left edge to the center)
      /// the tracked position flips discontinuously; suppress a new snap on
      /// that frame so only a genuine crossing snaps to the center line.
      final bool anchorSwitchedX =
          _activeClosestLocalOffsetX != null &&
          _activeClosestLocalOffsetX != closestX.localOffset;
      final bool anchorSwitchedY =
          _activeClosestLocalOffsetY != null &&
          _activeClosestLocalOffsetY != closestY.localOffset;
      _activeClosestLocalOffsetX = closestX.localOffset;
      _activeClosestLocalOffsetY = closestY.localOffset;

      final releaseThreshold = helperLineConfigs.releaseThreshold;
      bool hasLineHit = false;
      double posX = closestX.position;
      double posY = closestY.position;

      bool hitAreaX =
          detail.focalPoint.dx >= snapStartPosX - releaseThreshold &&
          detail.focalPoint.dx <= snapStartPosX + releaseThreshold;
      bool hitAreaY =
          detail.focalPoint.dy >= snapStartPosY - releaseThreshold &&
          detail.focalPoint.dy <= snapStartPosY + releaseThreshold;

      bool helperGoNearLineLeft =
          posX >= 0 && lastPositionX == LayerLastPosition.left;
      bool helperGoNearLineRight =
          posX <= 0 && lastPositionX == LayerLastPosition.right;
      bool helperGoNearLineTop =
          posY >= 0 && lastPositionY == LayerLastPosition.top;
      bool helperGoNearLineBottom =
          posY <= 0 && lastPositionY == LayerLastPosition.bottom;

      /// Calc vertical helper line
      if (helperLineConfigs.showVerticalLine) {
        if ((!anchorSwitchedX &&
                !showVerticalHelperLine &&
                (helperGoNearLineLeft || helperGoNearLineRight)) ||
            (showVerticalHelperLine && hitAreaX)) {
          if (!showVerticalHelperLine) {
            hasLineHit = true;
            snapStartPosX = detail.focalPoint.dx;
          }
          showVerticalHelperLine = true;
          layer.offset = Offset(-closestX.localOffset, layer.offset.dy);
          lastPositionX = LayerLastPosition.center;
        } else {
          showVerticalHelperLine = false;
          lastPositionX = posX <= 0
              ? LayerLastPosition.left
              : LayerLastPosition.right;
        }
      }

      if (helperLineConfigs.showHorizontalLine) {
        /// Calc horizontal helper line
        if ((!anchorSwitchedY &&
                !showHorizontalHelperLine &&
                (helperGoNearLineTop || helperGoNearLineBottom)) ||
            (showHorizontalHelperLine && hitAreaY)) {
          if (!showHorizontalHelperLine) {
            hasLineHit = true;
            snapStartPosY = detail.focalPoint.dy;
          }
          showHorizontalHelperLine = true;
          layer.offset = Offset(layer.offset.dx, -closestY.localOffset);
          lastPositionY = LayerLastPosition.center;
        } else {
          showHorizontalHelperLine = false;
          lastPositionY = posY <= 0
              ? LayerLastPosition.top
              : LayerLastPosition.bottom;
        }
      }

      _updateAlignmentGuides(
        detail: detail,
        layerList: layerList,
        activeLayer: layer,
        helperLineCtrl: helperLineCtrl,
        editorScaleFactor: editorScaleFactor,
        editorBodySize: editorBodySize,
      );

      if (hasLineHit) {
        if (showHorizontalHelperLine) {
          helperLinesCallbacks?.handleHorizontalLineHit();
        }
        if (showVerticalHelperLine) {
          helperLinesCallbacks?.handleVerticalLineHit();
        }
      }
    }
  }

  void _addSharedAxisTargets({
    required List<Layer> others,
    required double snapThreshold,
    required void Function(double pos, _SnapKind kind, _SnapFamily? family)
    addX,
    required void Function(double pos, _SnapKind kind, _SnapFamily? family)
    addY,
  }) {
    void addClusters({
      required bool horizontal,
      required void Function(double pos, _SnapKind kind, _SnapFamily? family)
      add,
    }) {
      final edgeBuckets = <(_SnapFamily, _SnapKind), List<double>>{};
      final centerPositions = <double>[];
      for (final layer in others) {
        final family = _snapFamily(layer);
        final anchors = horizontal
            ? _horizontalSnapAnchors(layer, shown: true)
            : _verticalSnapAnchors(layer, shown: true);
        for (final anchor in anchors) {
          if (anchor.kind == _SnapKind.center) {
            centerPositions.add(anchor.position);
          } else {
            edgeBuckets
                .putIfAbsent((family, anchor.kind), () => [])
                .add(anchor.position);
          }
        }
      }

      final sharedMin = helperLineConfigs.smartAlignmentSharedAxisMin;

      void emit(List<double> positions, _SnapKind kind, _SnapFamily? family) {
        final sorted = [...positions]..sort();
        var i = 0;
        while (i < sorted.length) {
          var j = i + 1;
          var sum = sorted[i];
          while (j < sorted.length && sorted[j] - sorted[i] <= snapThreshold) {
            sum += sorted[j];
            j++;
          }
          if (j - i >= sharedMin) {
            // Snap to the real edge closest to the cluster's mean instead of
            // the mean itself, so the guide always overlays an actual layer
            // edge rather than a position no layer sits on.
            final mean = sum / (j - i);
            var best = sorted[i];
            for (var k = i + 1; k < j; k++) {
              if ((sorted[k] - mean).abs() < (best - mean).abs()) {
                best = sorted[k];
              }
            }
            add(best, kind, family);
          }
          i = j;
        }
      }

      // Centers count across layer types so a token and a label on the same
      // X still form a global column. Edges stay type-specific (text lefts
      // do not mix with paint lefts).
      emit(centerPositions, _SnapKind.center, null);
      for (final entry in edgeBuckets.entries) {
        emit(entry.value, entry.key.$2, entry.key.$1);
      }
    }

    addClusters(horizontal: true, add: addX);
    addClusters(horizontal: false, add: addY);
  }

  /// Whether a layer may snap to a helper line while the finger is at
  /// [globalPosition]. Over a remove area it is about to go, not to be lined
  /// up.
  bool _canSnapAt(Offset globalPosition) =>
      !hoverRemoveBtn &&
      (helperLineConfigs.canSnapAt?.call(globalPosition) ?? true);

  /// Lets [layer] go from every helper line it is snapped to, and notes which
  /// side of the canvas lines it is on, so it does not snap to one that it
  /// crossed in the meantime.
  void _releaseHelperLines(Layer layer, StreamController<void> helperLineCtrl) {
    final closestX = _canvasSnapAnchor(_horizontalSnapAnchors(layer));
    final closestY = _canvasSnapAnchor(_verticalSnapAnchors(layer));
    _activeClosestLocalOffsetX = closestX.localOffset;
    _activeClosestLocalOffsetY = closestY.localOffset;
    lastPositionX = closestX.position <= 0
        ? LayerLastPosition.left
        : LayerLastPosition.right;
    lastPositionY = closestY.position <= 0
        ? LayerLastPosition.top
        : LayerLastPosition.bottom;

    final wasShown =
        showVerticalHelperLine ||
        showHorizontalHelperLine ||
        showRotationHelperLine ||
        isVerticalGuideVisible ||
        isHorizontalGuideVisible;
    showVerticalHelperLine = false;
    showHorizontalHelperLine = false;
    showRotationHelperLine = false;
    isVerticalGuideVisible = false;
    isHorizontalGuideVisible = false;
    if (wasShown) helperLineCtrl.add(null);
  }

  void _checkLayerHoverRemoveArea({
    required ScaleUpdateDetails detail,
    required GlobalKey removeAreaKey,
    required Function(bool value) onHoveredRemoveChanged,
  }) {
    RenderBox? box =
        removeAreaKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null) {
      Offset position = box.localToGlobal(Offset.zero);
      bool hit = Rect.fromLTWH(
        position.dx,
        position.dy,
        box.size.width,
        box.size.height,
      ).contains(detail.focalPoint);
      if (hoverRemoveBtn != hit) {
        hoverRemoveBtn = hit;
        onHoveredRemoveChanged.call(hoverRemoveBtn);
      }
    }
  }

  /// Calculates scaling and rotation of a layer based on user interactions.
  void calculateScaleRotate({
    required ProImageEditorConfigs configs,
    required ScaleUpdateDetails detail,
    required List<Layer> selectedLayers,
    required Size editorSize,
    required double editorScaleFactor,
    required EdgeInsets screenPaddingHelper,
  }) {
    _activeScale = true;
    bool enableMobilePinchScale =
        configs.layerInteraction.enableMobilePinchScale;
    bool enableMobilePinchRotate =
        configs.layerInteraction.enableMobilePinchRotate;

    if (enableMobilePinchScale || enableMobilePinchRotate) {
      if (!layerWasTransformed) {
        layerWasTransformed = selectedLayers.isNotEmpty;
      }
      for (Layer layer in selectedLayers) {
        if (layer.interaction.enableScale && enableMobilePinchScale) {
          layer.scale = _getLayerBaseScale(layer.id) * detail.scale;
          _setMinMaxScaleFactor(configs, layer);
        }
        if (layer.interaction.enableRotate && enableMobilePinchRotate) {
          layer.rotation = _getLayerBaseAngle(layer.id) + detail.rotation;

          if (selectedLayers.length <= 1) {
            checkRotationLine(
              layer: layer,
              editorSize: editorSize,
              editorScaleFactor: editorScaleFactor,
              canSnap: _canSnapAt(detail.focalPoint),
            );
          }
        }
        _keepTransformedLayerInBounds(layer, editorSize);
      }
    }

    scaleDebounce(() => _activeScale = false);
  }

  /// Checks the rotation line based on user interactions, adjusting rotation
  /// accordingly.
  ///
  /// Without [canSnap] the layer keeps the angle the fingers give it.
  void checkRotationLine({
    required Layer layer,
    required Size editorSize,
    required double editorScaleFactor,
    bool canSnap = true,
  }) {
    if (!helperLineConfigs.showRotateLine ||
        (editorScaleFactor > 1 && helperLineConfigs.isDisabledAtZoom)) {
      return;
    }
    if (!canSnap) {
      showRotationHelperLine = false;
      _snapLastRotation[layer.id] = layer.rotation * 180 / pi;
      return;
    }

    double rotation = layer.rotation - _getLayerBaseAngle(layer.id);
    double hitSpanX = helperLineConfigs.releaseThreshold / 2;
    double deg = layer.rotation * 180 / pi;
    double degChange = rotation * 180 / pi;
    double degHit = (_getLayerSnapStartRotation(layer.id) + degChange) % 45;

    bool hitAreaBelow = degHit <= hitSpanX;
    bool hitAreaAfter = degHit >= 45 - hitSpanX;
    bool hitArea = hitAreaBelow || hitAreaAfter;

    double lastRotation = _getLayerSnapLastRotation(layer.id);

    if ((!showRotationHelperLine &&
            ((degHit > 0 && degHit <= hitSpanX && lastRotation < deg) ||
                (degHit < 45 &&
                    degHit >= 45 - hitSpanX &&
                    lastRotation > deg))) ||
        (showRotationHelperLine && hitArea)) {
      if (_rotationStartedHelper) {
        layer.rotation =
            (deg - (degHit > 45 - hitSpanX ? degHit - 45 : degHit)) / 180 * pi;
        rotationHelperLineDeg = layer.rotation;

        final Offset fractionalOffset = _getFractionalLayerOffset(layer);
        layer.computeLocalCenterOffset(fractionalOffset);
        final Offset layerCenterOffset = layer.computeOffsetFromCenterFraction(
          fractionalOffset,
        );

        double posY = layerCenterOffset.dy;
        double posX = layerCenterOffset.dx;

        rotationHelperLineX = posX + editorSize.width / 2;
        rotationHelperLineY = posY + editorSize.height / 2;
        if (!showRotationHelperLine) {
          helperLinesCallbacks?.handleRotateLineHit();
        }
        showRotationHelperLine = true;
      }
      _snapLastRotation[layer.id] = deg;
    } else {
      showRotationHelperLine = false;
      _rotationStartedHelper = true;
    }
  }

  /// Handles the initialization logic when a scaling gesture starts on a layer.
  void onScaleStart({
    required ScaleStartDetails details,
    required List<Layer> selectedLayers,
  }) {
    selectedLayersScaleStart = selectedLayers;
    snapStartPosX = details.focalPoint.dx;
    snapStartPosY = details.focalPoint.dy;

    _alignmentGuidesInitialized = false;
    _heldAlignXTargets.clear();
    _heldAlignYTargets.clear();
    _horizontalSnapHelper.reset();
    _verticalSnapHelper.reset();
    _unconstrainedOffsets.clear();

    for (Layer layer in selectedLayers) {
      _unconstrainedOffsets[layer.id] = layer.offset;
      if (!_unitSizes.containsKey(layer.id)) measureLayerSizes([layer]);
      _baseScaleFactor[layer.id] = layer.scale;
      _baseAngleFactor[layer.id] = layer.rotation;
      _snapStartRotation[layer.id] = layer.rotation * 180 / pi;
      _snapLastRotation[layer.id] = _getLayerSnapStartRotation(layer.id);
      reset();

      // Initialize the snap hysteresis from the same canvas-line anchor that
      // [calculateMovement] evaluates, so dragging never starts with an
      // immediate jump to a center line.
      final closestX = _canvasSnapAnchor(_horizontalSnapAnchors(layer));
      final closestY = _canvasSnapAnchor(_verticalSnapAnchors(layer));
      double posX = closestX.position;
      double posY = closestY.position;
      _activeClosestLocalOffsetX = closestX.localOffset;
      _activeClosestLocalOffsetY = closestY.localOffset;

      final releaseThreshold = helperLineConfigs.releaseThreshold;

      lastPositionY = posY <= -releaseThreshold
          ? LayerLastPosition.top
          : posY >= releaseThreshold
          ? LayerLastPosition.bottom
          : LayerLastPosition.center;
      lastPositionX = posX <= -releaseThreshold
          ? LayerLastPosition.left
          : posX >= releaseThreshold
          ? LayerLastPosition.right
          : LayerLastPosition.center;
    }
  }

  /// Handles cleanup and resets various flags and states after scaling
  /// interaction ends.
  void onScaleEnd() {
    _baseScaleFactor.clear();
    _baseAngleFactor.clear();
    _snapStartRotation.clear();
    _snapLastRotation.clear();

    selectedLayersScaleStart.clear();
    enabledHitDetection = true;
    layerWasTransformed = false;
    showHorizontalHelperLine = false;
    showVerticalHelperLine = false;
    showRotationHelperLine = false;
    isVerticalGuideVisible = false;
    isHorizontalGuideVisible = false;
    isVerticalGuideCustom = false;
    isHorizontalGuideCustom = false;
    showHelperLines = false;
    hoverRemoveBtn = false;
    _activeClosestLocalOffsetX = null;
    _activeClosestLocalOffsetY = null;
    _alignmentGuidesInitialized = false;
    _heldAlignXTargets.clear();
    _heldAlignYTargets.clear();
    _unconstrainedOffsets.clear();
    _unitSizes.clear();
  }

  /// Rotate a layer.
  ///
  /// This method rotates a layer based on various factors, including flip and
  /// angle.
  void rotateLayer({
    required Layer layer,
    required bool beforeIsFlipX,
    required double newImgW,
    required double newImgH,
    required double rotationScale,
    required double rotationRadian,
    required double rotationAngle,
  }) {
    if (beforeIsFlipX) {
      layer.rotation -= rotationRadian;
    } else {
      layer.rotation += rotationRadian;
    }

    if (rotationAngle == 90) {
      layer
        ..scale /= rotationScale
        ..offset = Offset(
          newImgW - layer.offset.dy / rotationScale,
          layer.offset.dx / rotationScale,
        );
    } else if (rotationAngle == 180) {
      layer.offset = Offset(
        newImgW - layer.offset.dx,
        newImgH - layer.offset.dy,
      );
    } else if (rotationAngle == 270) {
      layer
        ..scale /= rotationScale
        ..offset = Offset(
          layer.offset.dy / rotationScale,
          newImgH - layer.offset.dx / rotationScale,
        );
    }
  }

  /// Handles zooming of a layer.
  ///
  /// This method calculates the zooming of a layer based on the specified
  /// parameters.
  /// It checks if the layer should be zoomed and performs the necessary
  /// transformations.
  ///
  /// Returns `true` if the layer was zoomed, otherwise `false`.
  bool zoomedLayer({
    required Layer layer,
    required double scale,
    required double scaleX,
    required double oldFullH,
    required double oldFullW,
    required double pixelRatio,
    required Rect cropRect,
    required bool isHalfPi,
  }) {
    var paddingTop = cropRect.top / pixelRatio;
    var paddingLeft = cropRect.left / pixelRatio;
    var paddingRight = oldFullW - cropRect.right;
    var paddingBottom = oldFullH - cropRect.bottom;

    // important to check with < 1 and >-1 cuz crop-editor has rounding bugs
    if (paddingTop > 0.1 ||
        paddingTop < -0.1 ||
        paddingLeft > 0.1 ||
        paddingLeft < -0.1 ||
        paddingRight > 0.1 ||
        paddingRight < -0.1 ||
        paddingBottom > 0.1 ||
        paddingBottom < -0.1) {
      var initialIconX = (layer.offset.dx - paddingLeft) * scaleX;
      var initialIconY = (layer.offset.dy - paddingTop) * scaleX;
      layer
        ..offset = Offset(initialIconX, initialIconY)
        ..scale *= scale;
      return true;
    }
    return false;
  }

  /// Flip a layer horizontally or vertically.
  ///
  /// This method flips a layer either horizontally or vertically based on the
  /// specified parameters.
  void flipLayer({
    required Layer layer,
    required bool flipX,
    required bool flipY,
    required bool isHalfPi,
    required double imageWidth,
    required double imageHeight,
  }) {
    if (flipY) {
      if (isHalfPi) {
        layer.flipY = !layer.flipY;
      } else {
        layer.flipX = !layer.flipX;
      }
      layer.offset = Offset(imageWidth - layer.offset.dx, layer.offset.dy);
    }
    if (flipX) {
      layer
        ..flipX = !layer.flipX
        ..offset = Offset(layer.offset.dx, imageHeight - layer.offset.dy);
    }
  }

  void _setMinMaxScaleFactor(ProImageEditorConfigs configs, Layer layer) {
    final (minScale, maxScale) = _scaleLimits(configs, layer);
    layer.scale = layer.scale.clamp(minScale, maxScale);
  }

  /// The smallest and the largest scale a gesture may give [layer]: the
  /// limits of its [LayerInteraction], or else those of its type.
  (double, double) _scaleLimits(ProImageEditorConfigs configs, Layer layer) {
    final (typeMin, typeMax) = switch (layer) {
      PaintLayer() => (
        configs.paintEditor.minScale,
        configs.paintEditor.maxScale,
      ),
      TextLayer() => (configs.textEditor.minScale, configs.textEditor.maxScale),
      EmojiLayer() => (
        configs.emojiEditor.minScale,
        configs.emojiEditor.maxScale,
      ),
      WidgetLayer() => (
        configs.stickerEditor.minScale,
        configs.stickerEditor.maxScale,
      ),
      _ => (double.negativeInfinity, double.infinity),
    };
    final interaction = layer.interaction;
    var minScale = interaction.minScale ?? typeMin;
    var maxScale = interaction.maxScale ?? typeMax;
    // A limit of the layer wins over the one of its type it crosses.
    if (minScale > maxScale) {
      if (interaction.maxScale == null) {
        maxScale = minScale;
      } else {
        minScale = maxScale;
      }
    }
    return (minScale, maxScale);
  }

  /// Remembers how large [layers] are laid out now, so their
  /// [LayerInteraction.bounds] can hold them at any scale and rotation a
  /// gesture gives them before they are laid out again.
  ///
  /// The editor calls this when a gesture starts, before the history step it
  /// adds copies the layers, as the copies are laid out only a frame later.
  /// The sizes are kept until [onScaleEnd]. Layers without bounds are
  /// skipped.
  void measureLayerSizes(Iterable<Layer> layers) {
    for (final layer in layers) {
      if (layer.interaction.bounds == null) continue;
      final size = layer.renderSize;
      if (size == null || size.isEmpty || layer.scale <= 0) continue;
      _unitSizes[layer.id] = size / layer.scale;
    }
  }

  /// Keeps [layer] within the limits of its [Layer.interaction]: scales it
  /// into [LayerInteraction.minScale] and [LayerInteraction.maxScale], and
  /// moves it inside [LayerInteraction.bounds], shrinking it first when it is
  /// larger than they are.
  ///
  /// The gestures of the editor keep layers within their limits on their
  /// own. Call this after changing a layer from code to do the same, such as
  /// after adding one once it is laid out: the bounds measure the layer from
  /// its layout, so a layer that is not laid out yet is only scaled.
  /// [editorBodySize] is the size of the main editor's body, which the
  /// bounds are measured in. [laidOutScale] is the scale the layer was laid
  /// out at, when its scale changed since; it defaults to its scale.
  void applyLayerLimits(
    Layer layer, {
    required Size editorBodySize,
    double? laidOutScale,
  }) {
    final interaction = layer.interaction;
    if (interaction.minScale case final minScale? when layer.scale < minScale) {
      layer.scale = minScale;
    }
    if (interaction.maxScale case final maxScale? when layer.scale > maxScale) {
      layer.scale = maxScale;
    }
    _keepInsideBounds(layer, editorBodySize, laidOutScale: laidOutScale);
  }

  /// Keeps [layer], which a drag moved, inside its [LayerInteraction.bounds]
  /// and returns how far they moved it.
  ///
  /// The place the drag put it is kept, so the next step of the drag moves
  /// on from there; with smart alignment it is kept already. A canvas helper
  /// line the layer was snapped to is hidden once the bounds move it off.
  Offset _keepMovedLayerInBounds(Layer layer, Size editorBodySize) {
    if (layer.interaction.bounds == null) return Offset.zero;
    if (!helperLineConfigs.enableSmartAlignment) {
      _unconstrainedOffsets[layer.id] = layer.offset;
    }
    final shift = _keepInsideBounds(layer, editorBodySize);
    if (shift.dx != 0) showVerticalHelperLine = false;
    if (shift.dy != 0) showHorizontalHelperLine = false;
    return shift;
  }

  /// Keeps [layer], which a pinch or the scale button scaled or rotated,
  /// inside its [LayerInteraction.bounds].
  ///
  /// It is placed where the gesture found it first, so it moves back once it
  /// is small enough again, and the rotation helper line moves with it.
  void _keepTransformedLayerInBounds(Layer layer, Size editorBodySize) {
    if (layer.interaction.bounds == null) return;
    // Where the previous step left it, which the rotation helper line was
    // placed at.
    final shownOffset = layer.offset;
    layer.offset = _unconstrainedOffsets[layer.id] ?? layer.offset;
    _keepInsideBounds(layer, editorBodySize);
    if (showRotationHelperLine) {
      rotationHelperLineX += layer.offset.dx - shownOffset.dx;
      rotationHelperLineY += layer.offset.dy - shownOffset.dy;
    }
  }

  /// Moves [layer] inside its [LayerInteraction.bounds], after shrinking it
  /// to their size when it is larger, though not below its smallest scale,
  /// and returns how far it moved.
  ///
  /// The layer covers the box it is drawn in at its scale, turned by its
  /// rotation. That box is measured by [measureLayerSizes] for a running
  /// gesture, or else from the layer's layout at [laidOutScale]. Does nothing
  /// for a layer without bounds, or before it or the body is laid out.
  Offset _keepInsideBounds(
    Layer layer,
    Size editorBodySize, {
    double? laidOutScale,
  }) {
    final boundsOf = layer.interaction.bounds;
    if (boundsOf == null ||
        editorBodySize.isEmpty ||
        !editorBodySize.isFinite) {
      return Offset.zero;
    }
    var unitSize = _unitSizes[layer.id];
    if (unitSize == null) {
      final size = layer.renderSize;
      final scale = laidOutScale ?? layer.scale;
      if (size == null || size.isEmpty || scale <= 0) return Offset.zero;
      unitSize = size / scale;
    }
    final bounds = boundsOf(editorBodySize);

    final unitCover = _rotatedBoundingSize(unitSize, layer.rotation);
    if (!bounds.isEmpty && unitCover.width > 0 && unitCover.height > 0) {
      final fitScale = min(
        bounds.width / unitCover.width,
        bounds.height / unitCover.height,
      );
      if (layer.scale > fitScale) {
        layer.scale = max(fitScale, _scaleLimits(configs, layer).$1);
      }
    }

    final size = unitSize * layer.scale;
    final cover = _rotatedBoundingSize(size, layer.rotation);
    final fractionalOffset = _getFractionalLayerOffset(layer);
    final center =
        editorBodySize.center(layer.offset) +
        Offset(
          size.width * (fractionalOffset.dx + 0.5),
          size.height * (fractionalOffset.dy + 0.5),
        );

    double keepInside(
      double center,
      double halfLength,
      double from,
      double to,
    ) {
      // Centered along a side it does not fit.
      if (to - from <= halfLength * 2) return (from + to) / 2;
      return center.clamp(from + halfLength, to - halfLength);
    }

    final shift = Offset(
      keepInside(center.dx, cover.width / 2, bounds.left, bounds.right) -
          center.dx,
      keepInside(center.dy, cover.height / 2, bounds.top, bounds.bottom) -
          center.dy,
    );
    if (shift != Offset.zero) layer.offset += shift;
    return shift;
  }

  void _updateAlignmentGuides({
    required List<Layer> layerList,
    required Layer activeLayer,
    required ScaleUpdateDetails detail,
    required StreamController<void> helperLineCtrl,
    required double editorScaleFactor,
    required Size editorBodySize,
  }) {
    final showLayerAlign = helperLineConfigs.showLayerAlignLine;
    final customGuides = helperLineConfigs.customGuides;
    if (!showLayerAlign && customGuides.isEmpty) {
      _keepMovedLayerInBounds(activeLayer, editorBodySize);
      return;
    }

    final snapThreshold = 3.0 / editorScaleFactor;
    final releaseThreshold = helperLineConfigs.releaseThreshold;
    final holdUntil = max(snapThreshold, releaseThreshold);

    final wasHorizontalGuideVisible = isHorizontalGuideVisible;
    final wasVerticalGuideVisible = isVerticalGuideVisible;

    // Reset guide visibility
    isHorizontalGuideVisible = false;
    isVerticalGuideVisible = false;

    final xTargets = <_SnapGuideTarget>[];
    final yTargets = <_SnapGuideTarget>[];

    void addTarget(
      List<_SnapGuideTarget> list,
      double pos, {
      bool isCustom = false,
      _SnapKind kind = _SnapKind.center,
      _SnapFamily? family,
    }) {
      if (list.any((t) {
        if ((t.position - pos).abs() >= snapThreshold) return false;
        // Custom guides are added first and always own that line.
        if (t.isCustom) return true;
        if (!helperLineConfigs.enableSmartAlignment) return true;
        return t.isCustom == isCustom && t.kind == kind && t.family == family;
      })) {
        return;
      }
      list.add(
        _SnapGuideTarget(
          position: pos,
          isCustom: isCustom,
          kind: kind,
          family: family,
        ),
      );
    }

    void addLayerAnchors(Layer layer) {
      final family = _snapFamily(layer);
      for (final anchor in _horizontalSnapAnchors(layer, shown: true)) {
        addTarget(xTargets, anchor.position, kind: anchor.kind, family: family);
      }
      for (final anchor in _verticalSnapAnchors(layer, shown: true)) {
        addTarget(yTargets, anchor.position, kind: anchor.kind, family: family);
      }
    }

    // App-defined custom guides take priority over layer-alignment guides.
    final halfWidth = editorBodySize.width / 2;
    final halfHeight = editorBodySize.height / 2;
    for (final guide in customGuides) {
      final pos = guide.resolvePosition(editorBodySize);
      if (guide.axis == Axis.vertical) {
        addTarget(xTargets, pos - halfWidth, isCustom: true);
      } else {
        addTarget(yTargets, pos - halfHeight, isCustom: true);
      }
    }

    if (showLayerAlign && !_excludePaintFromLayerAlign(activeLayer)) {
      final others = <Layer>[
        for (final layer in layerList)
          if (layer != activeLayer && !_excludePaintFromLayerAlign(layer))
            layer,
      ];
      if (helperLineConfigs.enableSmartAlignment) {
        for (final layer in _nearestSnapLayers(activeLayer, others)) {
          addLayerAnchors(layer);
        }
        _addSharedAxisTargets(
          others: others,
          snapThreshold: snapThreshold,
          addX: (pos, kind, family) =>
              addTarget(xTargets, pos, kind: kind, family: family),
          addY: (pos, kind, family) =>
              addTarget(yTargets, pos, kind: kind, family: family),
        );
      } else {
        for (final layer in others) {
          addLayerAnchors(layer);
        }
      }
    }

    final intended = helperLineConfigs.enableSmartAlignment
        ? _unconstrainedOffsets[activeLayer.id]
        : null;
    final displayOffset = activeLayer.offset;
    if (intended != null) {
      activeLayer.offset = intended;
    }
    final activeXAnchors = _horizontalSnapAnchors(activeLayer);
    final activeYAnchors = _verticalSnapAnchors(activeLayer);
    if (intended != null) {
      activeLayer.offset = displayOffset;
    }

    (double, _SnapKind?)? heldKeyIfCoincident(
      _SnapGuideTarget target,
      List<_LayerSnapAnchor> anchors,
    ) {
      final anchor = _anchorForTarget(
        activeAnchors: anchors,
        target: target,
        activeLayer: activeLayer,
      );
      if (anchor == null) return null;
      if ((anchor.position - target.position).abs() > snapThreshold) {
        return null;
      }
      return _heldAlignKey(target, anchor);
    }

    if (!_alignmentGuidesInitialized) {
      _alignmentGuidesInitialized = true;
      // Remember the target+anchor pairs the active layer already sat on when
      // the drag begins, so they don't immediately trap it. Without this a
      // layer that shares its position with others (e.g. a stack of overlapping
      // layers) is held in place by their coincident alignment guides and
      // can't be dragged away until the pointer travels past every pair.
      _heldAlignXTargets
        ..clear()
        ..addAll([
          for (final t in xTargets) ?heldKeyIfCoincident(t, activeXAnchors),
        ]);
      _heldAlignYTargets
        ..clear()
        ..addAll([
          for (final t in yTargets) ?heldKeyIfCoincident(t, activeYAnchors),
        ]);
    }

    _SnapGuideTarget? matchedX;
    _LayerSnapAnchor? matchedXAnchor;
    for (final target in xTargets) {
      final anchor = _anchorForTarget(
        activeAnchors: activeXAnchors,
        target: target,
        activeLayer: activeLayer,
      );
      if (anchor == null) continue;

      final double distanceX = (anchor.position - target.position).abs();
      final key = _heldAlignKey(target, anchor);

      if (_heldAlignXTargets.contains(key)) {
        if (distanceX <= holdUntil) {
          continue;
        }
        _heldAlignXTargets.remove(key);
        continue;
      }

      if (distanceX <= snapThreshold &&
          (helperLineConfigs.enableSmartAlignment ||
              _verticalSnapHelper.maybeSnap(
                focal: detail.focalPoint.dx,
                focalDelta: detail.focalPointDelta.dx,
                // Encode the snapping edge so every edge can reach the same
                // target.
                offset: Offset(target.position, anchor.localOffset),
                threshold: snapThreshold,
                releaseThreshold: releaseThreshold,
                positiveDirection: LayerLastPosition.left,
                negativeDirection: LayerLastPosition.right,
              ))) {
        matchedX = target;
        matchedXAnchor = anchor;
        break;
      }
    }

    _SnapGuideTarget? matchedY;
    _LayerSnapAnchor? matchedYAnchor;
    for (final target in yTargets) {
      final anchor = _anchorForTarget(
        activeAnchors: activeYAnchors,
        target: target,
        activeLayer: activeLayer,
      );
      if (anchor == null) continue;

      final double distanceY = (anchor.position - target.position).abs();
      final key = _heldAlignKey(target, anchor);

      if (_heldAlignYTargets.contains(key)) {
        if (distanceY <= holdUntil) {
          continue;
        }
        _heldAlignYTargets.remove(key);
        continue;
      }

      if (distanceY <= snapThreshold &&
          (helperLineConfigs.enableSmartAlignment ||
              _horizontalSnapHelper.maybeSnap(
                focal: detail.focalPoint.dy,
                focalDelta: detail.focalPointDelta.dy,
                // Encode the snapping edge so every edge can reach the same
                // target.
                offset: Offset(anchor.localOffset, target.position),
                threshold: snapThreshold,
                releaseThreshold: releaseThreshold,
                positiveDirection: LayerLastPosition.top,
                negativeDirection: LayerLastPosition.bottom,
              ))) {
        matchedY = target;
        matchedYAnchor = anchor;
        break;
      }
    }

    // Handle vertical snapping
    if (matchedX != null) {
      verticalGuideOffset = Offset(matchedX.position, 0);
      isVerticalGuideVisible = true;
      isVerticalGuideCustom = matchedX.isCustom;

      activeLayer.offset = Offset(
        matchedX.position - matchedXAnchor!.localOffset,
        activeLayer.offset.dy,
      );
    }

    // Handle horizontal snapping
    if (matchedY != null) {
      horizontalGuideOffset = Offset(0, matchedY.position);
      isHorizontalGuideVisible = true;
      isHorizontalGuideCustom = matchedY.isCustom;

      activeLayer.offset = Offset(
        activeLayer.offset.dx,
        matchedY.position - matchedYAnchor!.localOffset,
      );
    }

    // The bounds win over a guide: one the layer cannot stay on is not
    // shown, and it does not signal a hit on every step of the drag.
    final boundsShift = _keepMovedLayerInBounds(activeLayer, editorBodySize);
    if (boundsShift.dx != 0) isVerticalGuideVisible = false;
    if (boundsShift.dy != 0) isHorizontalGuideVisible = false;

    // Notify UI only if something changed
    final hasChanged =
        isHorizontalGuideVisible != wasHorizontalGuideVisible ||
        isVerticalGuideVisible != wasVerticalGuideVisible;

    if (hasChanged) {
      helperLineCtrl.add(null);

      if ((isHorizontalGuideVisible && !wasHorizontalGuideVisible) ||
          (isVerticalGuideVisible && !wasVerticalGuideVisible)) {
        helperLinesCallbacks?.handleLayerAlignLineHit();
      }
    }
  }
}

enum _SnapKind { start, center, end }

enum _SnapFamily { text, paint, other }

/// A single snap anchor of a layer, expressed in center-relative editor
/// coordinates together with the offset of that anchor from `layer.offset`.
class _LayerSnapAnchor {
  const _LayerSnapAnchor({
    required this.position,
    required this.localOffset,
    this.kind = _SnapKind.center,
  });

  /// Anchor position in center-relative editor coordinates.
  final double position;

  /// Offset of the anchor from `layer.offset` along the same axis.
  final double localOffset;

  /// Which edge of the layer this anchor represents.
  final _SnapKind kind;
}

/// A snap target line in center-relative editor coordinates.
class _SnapGuideTarget {
  const _SnapGuideTarget({
    required this.position,
    required this.isCustom,
    this.kind = _SnapKind.center,
    this.family,
  });

  /// Target position in center-relative editor coordinates.
  final double position;

  /// Whether this target originates from an app-defined custom guide.
  final bool isCustom;

  /// Which edge produced this target. Ignored for custom guides.
  final _SnapKind kind;

  /// Layer family that produced this target. Null for custom guides.
  final _SnapFamily? family;
}

class _LayerAlignGuideHelper {
  LayerLastPosition _lastSnapPosition = LayerLastPosition.center;
  Offset _lastSnapOffset = Offset.infinite;
  double? _lastSnapFocal;

  /// Clears the snapping hysteresis so a new drag gesture starts fresh and
  /// doesn't inherit stale state from a previous interaction.
  void reset() {
    _lastSnapPosition = LayerLastPosition.center;
    _lastSnapOffset = Offset.infinite;
    _lastSnapFocal = null;
  }

  /// Returns true if snapping should occur, otherwise false
  bool maybeSnap({
    required double focal,
    required double focalDelta,
    required Offset offset,
    required double threshold,
    required double releaseThreshold,
    required LayerLastPosition positiveDirection,
    required LayerLastPosition negativeDirection,
  }) {
    final diff = (_lastSnapFocal ?? focal) - focal;

    if (_lastSnapFocal == null || diff.abs() < releaseThreshold) {
      final newPosition = focalDelta > 0
          ? positiveDirection
          : negativeDirection;

      if (newPosition != _lastSnapPosition || _lastSnapOffset != offset) {
        _lastSnapFocal ??= focal;
        _lastSnapOffset = offset;
        _lastSnapPosition = LayerLastPosition.center;
        return true;
      }
    } else if (diff.abs() > releaseThreshold) {
      _lastSnapPosition = focal > _lastSnapFocal!
          ? positiveDirection
          : negativeDirection;
      _lastSnapFocal = null;
    }

    return false;
  }
}
