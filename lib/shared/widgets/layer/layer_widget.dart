// Dart imports:
import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

// Flutter imports:
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '/core/constants/editor_various_constants.dart';
import '/core/mixins/converted_configs.dart';
import '/core/mixins/editor_configs_mixin.dart';
import '/core/models/editor_callbacks/pro_image_editor_callbacks.dart';
import '/core/models/editor_configs/pro_image_editor_configs.dart';
import '/core/models/layers/layer.dart';
import '/core/services/gesture_manager.dart';
import '/features/main_editor/services/layer_interaction_manager.dart';
import '/features/main_editor/services/main_editor_layers_service.dart';
import '/features/main_editor/services/paint_layer_raster_cache.dart';
import '/features/paint_editor/enums/paint_editor_enum.dart';
import '/features/text_editor/inline_text_edit_session.dart';
import '/shared/services/content_recorder/controllers/content_recorder_controller.dart';
import '/shared/services/content_recorder/widgets/content_recorder.dart';
import '/shared/widgets/layer/enums/layer_widget_type_enum.dart';
import '/shared/widgets/layer/services/layer_widget_context_menu.dart';
import '/shared/widgets/layer/widgets/layer_widget_censor_item.dart';
import '/shared/widgets/layer/widgets/layer_widget_emoji_item.dart';
import '/shared/widgets/layer/widgets/layer_widget_paint_item.dart';
import '/shared/widgets/layer/widgets/layer_widget_text_item.dart';
import 'interaction_helper/layer_interaction_helper_widget.dart';
import 'layer_timeline_visibility.dart';
import 'widgets/invisible_but_painted.dart';
import 'widgets/layer_blend_mode_box.dart';
import 'widgets/layer_glass_box.dart';
import 'widgets/layer_mask_box.dart';
import 'widgets/layer_repaint_boundary.dart';
import 'widgets/layer_widget_custom_item.dart';

/// A widget representing a layer within a design canvas.
class LayerWidget extends StatefulWidget with SimpleConfigsAccess {
  /// Creates a [LayerWidget] with the specified properties.
  const LayerWidget({
    super.key,
    required this.editorBodySize,
    required this.configs,
    required this.layer,
    this.layersService,
    this.layerInteractionManager,
    this.onContextMenuToggled,
    this.onDuplicate,
    this.isInteractive = false,
    this.enableMouseCursor = true,
    this.callbacks = const ProImageEditorCallbacks(),
    this.playTimeNotifier,
    this.isRasterCached = false,
    this.mainBodySize,
    this.mainEditorLayer,
  });
  @override
  final ProImageEditorConfigs configs;

  @override
  final ProImageEditorCallbacks callbacks;

  /// Service for managing editor layers such as adding, removing, or
  /// updating them.
  final MainEditorLayersService? layersService;

  /// Handles user interactions with layers, like selecting or dragging them.
  final LayerInteractionManager? layerInteractionManager;

  /// The size of the editor's body area in logical pixels.
  final Size editorBodySize;

  /// The size of the main editor's body, which
  /// [TextEditorConfigs.layerBounds] is measured in. Defaults to
  /// [editorBodySize].
  ///
  /// Sub-editors lay the layers out in their own body and scale them onto
  /// the image, while the layers keep the main editor's units, so they pass
  /// the main editor's body for text layers to wrap as they do there.
  final Size? mainBodySize;

  /// The layer [layer] was copied from, as the main editor places it in
  /// [mainBodySize], when [layer] is drawn in another space, such as the
  /// crop editor's preview of the uncropped image.
  ///
  /// A text layer then wraps its lines where the main editor wraps them.
  /// Defaults to [layer].
  final Layer? mainEditorLayer;

  /// Data for the layer.
  final Layer layer;

  /// Callback when the context menu open/close
  final Function(bool isOpen)? onContextMenuToggled;

  /// Callback triggered when a layer should be copied.
  final Function()? onDuplicate;

  /// Indicates whether the layer is interactive.
  final bool isInteractive;

  /// A flag indicating whether the mouse cursor should be enabled for this
  /// widget.
  final bool enableMouseCursor;

  /// Notifier providing the current video playback position.
  ///
  /// When non-null and the layer has [Layer.startTime] / [Layer.endTime],
  /// the layer is animated in/out based on the current time.
  final ValueNotifier<Duration>? playTimeNotifier;

  /// Whether this paint layer's pixels currently come from the shared raster
  /// cache, so its own painter must draw nothing.
  ///
  /// Everything else — hit-testing, selection, the interaction overlay, the
  /// repaint-boundary key — stays live. Only meaningful for paint layers; other
  /// layer types ignore it.
  final bool isRasterCached;

  @override
  State<LayerWidget> createState() => _LayerWidgetState();
}

class _LayerWidgetState extends State<LayerWidget>
    with ImageEditorConvertedConfigs, SimpleConfigsAccessState {
  late LayerWidgetType _layerType;

  late final _layersService = widget.layersService;
  late final _layerInteractionManager = widget.layerInteractionManager;

  /// Indicates whether the layer is selected.
  bool get _isSelected =>
      _layerInteractionManager?.selectedLayerIds.contains(_layer.id) ?? false;

  /// Flag to control the display of a move cursor.
  final _showMoveCursor = ValueNotifier(false);

  late final _contextManager = LayerWidgetContextMenu(
    i18nLayerInteraction: i18n.layerInteraction,
    layerInteractionIcons: layerInteraction.icons,
    onContextMenuToggled: widget.onContextMenuToggled,
    onEditTap: () => _layersService?.handleEditTap(_layer),
    onRemoveTap: () => _layersService?.handleRemoveLayer(_layer),
  );

  late final Offset _fractionalOffset;

  PointerEvent? _lastDownEvent;
  Offset? _lastLayerOffset;
  int? _temporaryLayerHash;

  DateTime _tapDownTimestamp = DateTime.now();
  Timer? _longPressTimer;
  final Duration _longPressThreshold = const Duration(milliseconds: 500);

  /// Keeps the state of the layer as the tree that
  /// [LayerInteractionWidgets.layerBuilder] puts around it changes.
  final _wrappedKey = GlobalKey();

  /// Raised while a picture of the canvas is taken. It shows the layer without
  /// [LayerInteractionWidgets.layerBuilder].
  LiveLayerRequests? _liveLayerRequests;

  /// Returns the current layer being displayed.
  Layer get _layer => widget.layer;

  Size get _halfBodySize => widget.editorBodySize / 2;

  /// Calculates the horizontal offset for the layer.
  double get offsetX => _layer.offset.dx + _halfBodySize.width;

  /// Calculates the vertical offset for the layer.
  double get offsetY => _layer.offset.dy + _halfBodySize.height;

  bool get _enableVisibleOverlay =>
      _layerInteractionManager?.layersAreSelectable(widget.configs) ?? false;

  @override
  void initState() {
    super.initState();

    if (_layer.isTextLayer) {
      _layerType = LayerWidgetType.text;
      _fractionalOffset = configs.textEditor.layerFractionalOffset;
    } else if (_layer.isEmojiLayer) {
      _layerType = LayerWidgetType.emoji;
      _fractionalOffset = configs.emojiEditor.layerFractionalOffset;
    } else if (_layer.isWidgetLayer) {
      _layerType = LayerWidgetType.widget;
      _fractionalOffset = configs.stickerEditor.layerFractionalOffset;
    } else if (_layer.isPaintLayer) {
      var layer = _layer as PaintLayer;
      _layerType =
          layer.item.mode == PaintMode.blur ||
              layer.item.mode == PaintMode.pixelate
          ? LayerWidgetType.censor
          : LayerWidgetType.canvas;
      _fractionalOffset = configs.paintEditor.layerFractionalOffset;
    } else {
      _layerType = LayerWidgetType.unknown;
      _fractionalOffset = const Offset(-0.5, -0.5);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _listenToCaptures();
  }

  @override
  void didUpdateWidget(LayerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    _listenToCaptures();
  }

  void _listenToCaptures() {
    final requests = layerInteraction.widgets.layerBuilder == null
        ? null
        : ContentRecorder.maybeControllerOf(context)?.liveLayerRequests;
    if (identical(requests, _liveLayerRequests)) return;
    _liveLayerRequests?.removeListener(_onCapture);
    _liveLayerRequests = requests?..addListener(_onCapture);
  }

  void _onCapture() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _liveLayerRequests?.removeListener(_onCapture);
    _showMoveCursor.dispose();
    _longPressTimer?.cancel();
    super.dispose();
  }

  /// Handles a secondary tap up event, typically for showing a context menu.
  void _onSecondaryTapUp(TapUpDetails details) {
    if (_isOutsideHitBox() || GestureManager.instance.isBlocked) return;
    // The field being typed into shows its own menu.
    if (_layersService?.state.inlineTextEdit?.layerId == _layer.id) return;

    _contextManager.open(
      context: context,
      details: details,
      enableEditButton:
          _layerType == LayerWidgetType.text && _layer.interaction.enableEdit,
      enableRemoveButton: true,
    );
  }

  /// Handles a pointer down event on the layer.
  void _onPointerDown(PointerDownEvent event) {
    final session = _layersService?.state.inlineTextEdit;
    if (session != null && session.layerId == _layer.id) {
      session.pointerOnLayer = true;
      return;
    }
    if (GestureManager.instance.isBlocked) return;
    if (_isPressClaimed(event)) return;
    bool isLayerSelected = _isSelected;

    _lastDownEvent = event;
    _lastLayerOffset = _layer.offset;
    _temporaryLayerHash = _layer.hashCode;
    _tapDownTimestamp = DateTime.now();

    if (_isOutsideHitBox()) return;
    if (!isDesktop || event.buttons != kSecondaryMouseButton) {
      _layersService?.handleTapDown(_layer, event);
    }
    // Start long press detection
    _longPressTimer?.cancel();
    // A press on a handle of the selection overlay reaches the layer too.
    if (_layersService?.isScaleInteractionActive ?? false) return;
    _longPressTimer = Timer(_longPressThreshold, () {
      if (_lastDownEvent == null ||
          _lastLayerOffset == null ||
          _temporaryLayerHash != _layer.hashCode) {
        return;
      }

      final offsetDistance = (_layer.offset - _lastLayerOffset!).distance;

      if (offsetDistance <= 0 && _layer.interaction.enableSelection) {
        _layersService?.handleLongPress(
          _layer,
          isSelected: isLayerSelected,
          areLayersSelectable: _enableVisibleOverlay,
        );
      }
    });
  }

  /// Handles a pointer up event on the layer.
  void _onPointerUp(PointerUpEvent event) {
    _longPressTimer?.cancel();
    final session = _layersService?.state.inlineTextEdit;
    if (session != null && session.layerId == _layer.id) return;
    if (GestureManager.instance.isBlocked) return;
    if (_isPressClaimed(event)) return;
    // Notify optional onTapUp callback
    _layersService?.handleTapUp(_layer);

    /// Important: To avoid gesture conflicts, we need to create our own
    /// onTap event using the Listener widget instead of GestureDetector.
    /// Below is a minimal example of how this can work. If anyone has
    /// issues with this, please open a new issue.

    // Cancel if down position is not set
    if (_lastDownEvent == null) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final interaction = _layer.interaction;
      final offsetDistance =
          (event.position - _lastDownEvent!.position).distance;
      final timeElapsed = DateTime.now()
          .difference(_tapDownTimestamp)
          .inMilliseconds;

      // Ignore if pointer moved too much (exceeds tap slop)
      if (offsetDistance >= tapSlop) return;

      // Ignore if tap took too long (not a quick tap)
      if (timeElapsed > tapTimeElapsed) return;

      // Fire onTap only if selection/edit is enabled and pointer is inside hit box
      final bool canSelect = interaction.enableSelection;
      final bool canEdit = interaction.enableEdit;
      final bool insideHitBox = !_isOutsideHitBox();
      final bool isStylus = event.kind == PointerDeviceKind.stylus;
      final bool isTextLayer = _layerType == LayerWidgetType.text;

      if (!(canSelect || canEdit)) {
        return;
      }

      // For stylus on TEXT layers only, bypass hit box check since it has
      // precision issues with stylus input
      // For paint layers: always use hit box validation (no bypass)
      // to ensure taps on empty space inside shapes don't trigger edit.
      final bool stylusTextBypass = isStylus && isTextLayer;

      if (insideHitBox || stylusTextBypass) {
        _layersService?.handleLayerTap(_layer, _lastDownEvent!);
      }
    });
  }

  /// Whether the press of [event] landed on a `GestureInterceptor`, which then
  /// keeps it from this layer wherever the two are in the paint order.
  bool _isPressClaimed(PointerEvent event) =>
      layerInteraction.interceptorsClaimPress &&
      GestureManager.instance.isPressClaimed(event);

  bool _isOutsideHitBox() {
    final bool hitOutsideCanvas = _isHitOutsideInCanvas();
    final bool hitOutsideText = _isHitOutsideInText();
    final bool isCensor = _layerType == LayerWidgetType.censor;
    final bool isSelected = _isSelected;

    return ((hitOutsideCanvas || hitOutsideText) && !isCensor) && !isSelected;
  }

  /// Checks if the hit is outside the canvas for certain types of layers.
  bool _isHitOutsideInCanvas() {
    return _layer.isPaintLayer && !(_layer as PaintLayer).isHit;
  }

  /// Checks if the hit is outside the canvas for certain types of layers.
  bool _isHitOutsideInText() {
    return _layer.isTextLayer && !(_layer as TextLayer).hit;
  }

  /// Calculates the transformation matrix for the layer's position and
  /// rotation.
  Matrix4 _calcTransformMatrix() {
    return Matrix4.identity()
      ..setEntry(3, 2, 0.001) // Add a small z-offset to avoid rendering issues
      ..rotateX(_layer.flipY ? pi : 0)
      ..rotateY(_layer.flipX ? pi : 0)
      ..rotateZ(_layer.rotation);
  }

  void _onHoverEnter() {
    if (((!_layer.isPaintLayer || _layerType == LayerWidgetType.censor) &&
            !_layer.isTextLayer) ||
        _isSelected) {
      _showMoveCursor.value = true;
    }
  }

  void _onHoverLeave() {
    if (_layer.isPaintLayer) {
      (_layer as PaintLayer).resetHit();
    } else if (_layer.isTextLayer) {
      (_layer as TextLayer).hit = false;
    }
    _showMoveCursor.value = false;
  }

  @override
  Widget build(BuildContext context) {
    Matrix4 transformMatrix = _calcTransformMatrix();

    final overlayPadding = _isSelected
        ? layerInteraction.style.overlayPadding
        : EdgeInsets.zero;

    final adjustedLeft =
        offsetX - overlayPadding.horizontal * (_fractionalOffset.dx + 0.5);
    final adjustedTop =
        offsetY - overlayPadding.vertical * (_fractionalOffset.dy + 0.5);

    Widget layerContent = Transform(
      transform: transformMatrix,
      alignment: Alignment.center,
      child: _buildInteractionHandlers(),
    );
    // A drawing bakes its own opacity into its strokes, and keyframes carry
    // the opacity of a layer that has them (see [LayerTimelineVisibility]).
    // Applied inside the hero so the layer keeps it while it flies to or
    // from a sub-editor, and like a hidden timed layer, an invisible one
    // lets touches through to the layers below.
    if (_layer.opacity < 1 && !_layer.isPaintLayer && !_layer.hasKeyframes) {
      layerContent = _layer.opacity <= 0
          ? IgnorePointer(child: InvisibleButPainted(child: layerContent))
          : Opacity(opacity: _layer.opacity, child: layerContent);
    }

    Widget content = FractionalTranslation(
      translation: _fractionalOffset,
      child: Hero(
        // Important that hero is above transform
        createRectTween: (begin, end) => RectTween(begin: begin, end: end),
        tag: _layer.id,
        child: layerContent,
      ),
    );

    final playTime = widget.playTimeNotifier;
    if (playTime != null &&
        (_layer.startTime != null ||
            _layer.endTime != null ||
            _layer.animations.isNotEmpty ||
            _layer.hasKeyframes)) {
      content = LayerTimelineVisibility(
        layer: _layer,
        playTimeNotifier: playTime,
        configs: configs.videoEditor.layerTimeline,
        canvasSize: widget.editorBodySize,
        layerCenter: Offset(offsetX, offsetY),
        layerFractionalOffset: _fractionalOffset,
        child: content,
      );
    }

    // Around everything that fades the layer, its opacity and its timeline
    // transitions, so it blends with the canvas beneath it rather than
    // inside their layers. The selection overlay is drawn in an overlay of
    // its own and stays unblended. A censor area is never blended: it blurs
    // or pixelates its backdrop, which inside the box is cleared, so it would
    // hide nothing.
    content = LayerBlendModeBox(
      blendMode: _layerType == LayerWidgetType.censor
          ? BlendMode.srcOver
          : _layer.blendMode,
      child: content,
    );

    // Around the blending as well: the glass bends the canvas beneath the
    // text, and the text is blended onto what the glass shows.
    if (_layer case TextLayer(:final effect)) {
      content = LayerGlassBox(
        enabled: effect?.isGlass ?? false,
        child: content,
      );
    }

    final shown = RepaintBoundary(key: _wrappedKey, child: content);
    final isCaptured = (_liveLayerRequests?.value ?? 0) > 0;
    final layerBuilder = isCaptured
        ? null
        : layerInteraction.widgets.layerBuilder;
    return Positioned(
      left: adjustedLeft,
      top: adjustedTop,
      child: layerBuilder?.call(context, _layer, shown) ?? shown,
    );
  }

  Widget _buildInteractionHandlers() {
    var interaction = _layer.interaction;
    final inline = _layersService?.state.inlineTextEdit;
    final editingThis = inline != null && inline.layerId == _layer.id
        ? inline
        : null;
    return LayerInteractionHelperWidget(
      layer: _layer,
      configs: configs,
      callbacks: callbacks,
      selected: _isSelected,
      suppressTextBoxResize: editingThis != null && !editingThis.boxEnabled,
      onEditLayer: () => _layersService?.handleEditTap(_layer),
      forceIgnoreGestures:
          !(interaction.enableSelection || interaction.enableEdit),
      isInteractive: widget.isInteractive,
      enableVisibleOverlay: _enableVisibleOverlay,
      onScaleRotateDown: (details) => _layersService?.handleScaleRotateDown(
        context.size ?? Size.zero,
        _layer,
      ),
      onScaleRotateUp: (_) => _layersService?.handleScaleRotateUp(),
      onTextBoxResizeDown: (event, handle) {
        final layer = _layer;
        if (layer is TextLayer) {
          _layersService?.handleTextBoxResizeDown(
            layer,
            handle,
            event.position,
          );
        }
      },
      onTextBoxResizeUp: (_) => _layersService?.handleTextBoxResizeUp(),
      onRemoveLayer: () => _layersService?.handleRemoveLayer(_layer),
      onDuplicate: widget.onDuplicate,
      onGroupLayers: _layersService?.handleGroupLayers,
      onUngroupLayers: () => _layersService?.handleUngroupLayers(_layer),
      child: _LayerCursorRegion(
        showMoveCursor: _showMoveCursor,
        enableMove: _layer.interaction.enableMove,
        enableMouseCursor: widget.enableMouseCursor,
        hoverCursor: layerInteraction.style.hoverCursor,
        onHoverEnter: _onHoverEnter,
        onHoverExit: _onHoverLeave,
        // Hovering in or out of the content must not rebuild it: the text's
        // layout builder would lay it out and paint it again, which makes it
        // shake on screen.
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onSecondaryTapUp: isDesktop ? _onSecondaryTapUp : null,
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: _onPointerDown,
            onPointerUp: _onPointerUp,
            child: Padding(
              padding: !_isSelected
                  ? EdgeInsets.zero
                  : layerInteraction.style.overlayPadding,
              child: FittedBox(
                key: _layer.keyInternalSize,
                child: _LayerContentItem(
                  layerType: _layerType,
                  layer: _layer,
                  inlineEdit: editingThis,
                  isSelected: _isSelected,
                  skipPaint: widget.isRasterCached,
                  playTimeNotifier: widget.playTimeNotifier,
                  mainBodySize: widget.mainBodySize ?? widget.editorBodySize,
                  mainEditorLayer: widget.mainEditorLayer,
                  enableHitDetection:
                      _layerInteractionManager?.enabledHitDetection ?? false,
                  showMoveCursor: _showMoveCursor,
                  emojiEditorConfigs: emojiEditorConfigs,
                  textEditorConfigs: textEditorConfigs,
                  stickerEditorConfigs: stickerEditorConfigs,
                  paintEditorConfigs: paintEditorConfigs,
                  designMode: designMode,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    _layer.debugFillProperties(properties);
  }
}

class _LayerCursorRegion extends StatelessWidget {
  const _LayerCursorRegion({
    required this.showMoveCursor,
    required this.enableMove,
    required this.enableMouseCursor,
    required this.hoverCursor,
    required this.onHoverEnter,
    required this.onHoverExit,
    required this.child,
  });

  final ValueNotifier<bool> showMoveCursor;
  final bool enableMove;
  final bool enableMouseCursor;
  final MouseCursor hoverCursor;
  final VoidCallback onHoverEnter;
  final VoidCallback onHoverExit;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: showMoveCursor,
      builder: (_, showCursor, child) {
        return MouseRegion(
          hitTestBehavior: HitTestBehavior.translucent,
          cursor: showCursor && enableMove && enableMouseCursor
              ? hoverCursor
              : MouseCursor.defer,
          onEnter: (event) => onHoverEnter(),
          onExit: (event) => onHoverExit(),
          child: child,
        );
      },
      child: child,
    );
  }
}

class _LayerContentItem extends StatelessWidget {
  const _LayerContentItem({
    required this.layerType,
    required this.layer,
    required this.inlineEdit,
    required this.isSelected,
    required this.enableHitDetection,
    this.skipPaint = false,
    required this.showMoveCursor,
    required this.emojiEditorConfigs,
    required this.textEditorConfigs,
    required this.stickerEditorConfigs,
    required this.paintEditorConfigs,
    required this.designMode,
    required this.mainBodySize,
    required this.mainEditorLayer,
    this.playTimeNotifier,
  });

  final LayerWidgetType layerType;
  final Layer layer;
  final InlineTextEditSession? inlineEdit;
  final bool isSelected;
  final bool enableHitDetection;
  final bool skipPaint;
  final ValueNotifier<bool> showMoveCursor;
  final EmojiEditorConfigs emojiEditorConfigs;
  final TextEditorConfigs textEditorConfigs;
  final StickerEditorConfigs stickerEditorConfigs;
  final PaintEditorConfigs paintEditorConfigs;
  final ImageEditorDesignMode designMode;
  final Size mainBodySize;
  final Layer? mainEditorLayer;
  final ValueNotifier<Duration>? playTimeNotifier;

  TextLayer? get _mainEditorTextLayer {
    final mainEditorLayer = this.mainEditorLayer;
    return mainEditorLayer is TextLayer ? mainEditorLayer : null;
  }

  @override
  Widget build(BuildContext context) {
    Widget? content;
    switch (layerType) {
      case LayerWidgetType.emoji:
        content = LayerWidgetEmojiItem(
          layer: layer as EmojiLayer,
          emojiEditorConfigs: emojiEditorConfigs,
          textEditorConfigs: textEditorConfigs,
          designMode: designMode,
        );
      case LayerWidgetType.text:
        content = LayerWidgetTextItem(
          layer: layer as TextLayer,
          textEditorConfigs: textEditorConfigs,
          inlineEdit: inlineEdit,
          showMoveCursor: showMoveCursor,
          playTimeNotifier: playTimeNotifier,
          mainBodySize: mainBodySize,
          mainEditorLayer: _mainEditorTextLayer,
        );
      case LayerWidgetType.widget:
        content = LayerWidgetCustomItem(
          layer: layer as WidgetLayer,
          stickerEditorConfigs: stickerEditorConfigs,
        );
      case LayerWidgetType.canvas:
        content = LayerWidgetPaintItem(
          layer: layer as PaintLayer,
          isSelected: isSelected,
          enableHitDetection: enableHitDetection,
          skipPaint: skipPaint,
          playTimeNotifier: playTimeNotifier,
          paintEditorConfigs: paintEditorConfigs,
        );
      case LayerWidgetType.censor:
        content = LayerWidgetCensorItem(
          layer: layer as PaintLayer,
          censorConfigs: paintEditorConfigs.censorConfigs,
        );
      default:
        return const SizedBox.shrink();
    }

    if (layer.boxConstraints != null) {
      content = ConstrainedBox(
        constraints: layer.boxConstraints!,
        child: content,
      );
    }

    final textLayer = layer is TextLayer ? layer as TextLayer : null;
    // Text whose look follows the playback position: its highlights, a
    // reveal or an animated effect change what the boundary shows.
    final timedText =
        textLayer != null &&
            (textLayer.highlights.isNotEmpty ||
                textLayer.animations.any((a) => a.isTextReveal) ||
                (textLayer.effect?.isAnimated ?? false))
        ? textLayer
        : null;
    Future<ui.Image> renderText(
      double pixelRatio, {
      int? highlightIndex,
      int? revealedLength,
      int? effectFrame,
      bool asGlassMap = false,
      LayerMask? glassMask,
    }) {
      final box =
          layer.repaintBoundaryKey.currentContext?.findRenderObject()
              as RenderBox?;
      return LayerWidgetTextItem.renderContent(
        context,
        layer: textLayer!,
        textEditorConfigs: textEditorConfigs,
        size: box?.size ?? Size.zero,
        pixelRatio: pixelRatio,
        // As much as a capture of the boundary itself reads.
        bounds: box is RenderLayerRepaintBoundary ? box.captureBounds : null,
        mainBodySize: mainBodySize,
        mainEditorLayer: _mainEditorTextLayer,
        highlightIndex: highlightIndex,
        revealedLength: revealedLength,
        effectFrame: effectFrame,
        asGlassMap: asGlassMap,
        glassMask: glassMask,
      );
    }

    // A drawing that draws itself shows only as much as the playback
    // position has drawn.
    final drawsOn = layer is PaintLayer && (layer as PaintLayer).drawsOn;
    Future<ui.Image> renderPaint(double pixelRatio, {double? drawnFraction}) =>
        PaintLayerRasterCache.renderLayerContent(
          layer as PaintLayer,
          pixelRatio: pixelRatio,
          paintEditorConfigs: paintEditorConfigs,
          drawnFraction: drawnFraction,
        );

    final glass = textLayer == null
        ? null
        : LayerWidgetTextItem.glassOf(textLayer, textEditorConfigs);
    // A mask that changes over time is left to the renderer, see
    // `Layer.captureAsPng`.
    final mask = layer.mask;
    final glassMask = mask == null || mask.hasKeyframes ? null : mask;

    // The mask sits outside the boundary: a capture reads the boundary or a
    // renderer below and bakes the mask in itself (see `Layer.captureAsPng`),
    // so masking inside would apply it twice.
    return LayerMaskBox(
      mask: layer.mask,
      playTime: playTimeNotifier,
      keyframeOrigin: layer.keyframeOrigin,
      child: LayerRepaintBoundary(
        key: layer.repaintBoundaryKey,
        // The painters draw nothing while the strokes come from the raster
        // cache, so a capture has to render them from the model instead.
        // Timed text and a drawing that draws itself are rendered from the
        // model as well: on screen they show whichever highlight, and however
        // much of a reveal or a drawing, the playback position is on.
        renderContent: skipPaint || drawsOn
            ? renderPaint
            : timedText != null
            ? renderText
            : null,
        renderHighlight: timedText != null
            ? (pixelRatio, highlightIndex) =>
                  renderText(pixelRatio, highlightIndex: highlightIndex)
            : null,
        renderTextState: timedText != null ? renderText : null,
        renderEffectFrame: timedText?.playsEffect ?? false
            ? (pixelRatio, frame) => renderText(pixelRatio, effectFrame: frame)
            : null,
        renderPaintState: drawsOn
            ? (pixelRatio, drawnFraction) =>
                  renderPaint(pixelRatio, drawnFraction: drawnFraction)
            : null,
        glass: glass,
        renderGlassMap: glass == null
            ? null
            : (pixelRatio, {highlightIndex, revealedLength}) => renderText(
                pixelRatio,
                highlightIndex: highlightIndex,
                revealedLength: revealedLength,
                asGlassMap: true,
                glassMask: glassMask,
              ),
        captureOverflow: layer.mask == null,
        child: content,
      ),
    );
  }
}
