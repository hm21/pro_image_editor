import 'package:flutter/widgets.dart';

import '/features/paint_editor/enums/paint_editor_enum.dart';
import '/features/paint_editor/models/path_builder/custom_path_builder.dart';
import '../../custom_widgets/paint_editor_widgets.dart';
import '../../icons/paint_editor_icons.dart';
import '../../styles/paint_editor_style.dart';
import '../utils/base_editor_layer_configs.dart';
import '../utils/base_sub_editor_configs.dart';
import '../utils/editor_safe_area.dart';
import '../utils/zoom_configs.dart';
import 'censor_configs.dart';
import 'onion_skin_configs.dart';

export '/features/paint_editor/models/path_builder/custom_path_builder.dart';
export '/features/paint_editor/models/path_builder/path_builder_base.dart';
export '/features/paint_editor/models/path_builder/path_builder_freestyle.dart';
export '../../custom_widgets/paint_editor_widgets.dart';
export '../../icons/paint_editor_icons.dart';
export '../../styles/paint_editor_style.dart';
export 'censor_configs.dart';
export 'onion_skin_configs.dart';

/// Configuration options for a paint editor.
///
/// `PaintEditorConfigs` allows you to define settings for a paint editor,
/// including whether the editor is enabled, which drawing tools are available,
/// initial settings for drawing, and more.
class PaintEditorConfigs extends ZoomConfigs
    implements BaseEditorLayerConfigs, BaseSubEditorConfigs {
  /// Creates an instance of PaintEditorConfigs with optional settings.
  ///
  /// By default, the editor is enabled, and most drawing tools are enabled.
  /// Other properties are set to reasonable defaults.
  const PaintEditorConfigs({
    super.enableZoom,
    super.editorMinScale,
    super.editorMaxScale,
    super.enableDoubleTapZoom,
    super.doubleTapZoomFactor,
    super.doubleTapZoomDuration,
    super.doubleTapZoomCurve,
    super.boundaryMargin,
    super.invertTrackpadDirection,
    this.layerFractionalOffset = const Offset(-0.5, -0.5),
    this.enableGesturePop = true,
    this.enableEdit = true,
    this.enableKeyboardShortcuts = true,
    this.mergeNewLayersOnDone = false,
    this.onionSkin = const OnionSkinConfigs(),
    this.tools = const [
      PaintMode.moveAndZoom,
      PaintMode.freeStyle,
      PaintMode.arrow,
      PaintMode.line,
      PaintMode.rect,
      PaintMode.circle,
      PaintMode.dashLine,
      PaintMode.dashDotLine,
      PaintMode.hexagon,
      PaintMode.polygon,
      PaintMode.pixelate,
      PaintMode.blur,
      PaintMode.eraser,
    ],
    this.showToggleFillButton = true,
    this.showLineWidthAdjustmentButton = true,
    this.showOpacityAdjustmentButton = true,
    this.isInitiallyFilled = false,
    this.showLayers = true,
    this.enableShareZoomMatrix = true,
    this.enableZoomWhileDrawing = false,
    this.polygonConnectionThreshold = 20,
    this.minStrokeWidth = 1.0,
    this.maxStrokeWidth = 40.0,
    this.divisionsStrokeWidth = 39,
    this.minOpacity = 0.0,
    this.maxOpacity = 1.0,
    this.divisionsOpacity = 100,
    this.minScale = double.negativeInfinity,
    this.maxScale = double.infinity,
    this.initialPaintMode = PaintMode.freeStyle,
    this.eraserMode = EraserMode.partial,
    this.eraserSize = 8.0,
    this.dashLineSpacingFactor = 2,
    this.dashLineWidthFactor = 2.5,
    this.dashDotLineSpacingFactor = 2,
    this.dashDotLineWidthFactor = 2.5,
    this.censorConfigs = const CensorConfigs(),
    this.safeArea = const EditorSafeArea(),
    this.style = const PaintEditorStyle(),
    this.icons = const PaintEditorIcons(),
    this.widgets = const PaintEditorWidgets(),
    this.customPathBuilders = const {},
    this.freeStyleCustomModes = const {},
  }) : assert(
         maxScale >= minScale,
         'maxScale must be greater than or equal to minScale',
       ),
       assert(
         editorMaxScale > editorMinScale,
         'editorMaxScale must be greater than editorMinScale',
       ),
       assert(
         editorMinScale >= 0,
         'editorMinScale must be greater than or equal to 0',
       ),
       assert(
         maxOpacity >= minOpacity,
         'maxOpacity must be greater than or equal to minOpacity',
       ),
       assert(
         minOpacity >= 0 && minOpacity <= 1,
         'minOpacity must be between 0 and 1',
       ),
       assert(maxOpacity <= 1, 'maxOpacity must be less than or equal to 1'),
       assert(
         maxStrokeWidth >= minStrokeWidth,
         'maxStrokeWidth must be greater than or equal to minStrokeWidth',
       ),
       assert(
         minStrokeWidth >= 0,
         'minStrokeWidth must be greater than or equal to 0',
       );

  /// {@macro layerFractionalOffset}
  @override
  final Offset layerFractionalOffset;

  /// {@macro enableGesturePop}
  @override
  final bool enableGesturePop;

  /// Indicating whether created layers can be edited.
  final bool enableEdit;

  /// Whether physical keyboard shortcuts are enabled in the paint editor.
  ///
  /// When `true` (default), `Ctrl`/`Cmd`+`Z` controls undo/redo. Set it to
  /// `false` to disable the built-in shortcuts.
  ///
  /// Individual events can also be intercepted with
  /// [PaintEditorCallbacks.onKeyboardEvent].
  final bool enableKeyboardShortcuts;

  /// Whether the strokes drawn in one paint editor session are returned as a
  /// single [PaintLayer] when the editor closes, instead of one layer per
  /// stroke.
  ///
  /// The new layers are merged with [PaintLayerMergeManager.merge], so the
  /// drawing looks the same and can be moved, scaled and timed as one. A
  /// censor area (blur or pixelate) stays a layer of its own and splits the
  /// strokes drawn before it from those drawn after it, which keeps the
  /// stacking order. Layers that existed before the editor opened, such as
  /// one the eraser changed, are returned as they are.
  ///
  /// Use [PaintLayerSplitManager.split] or
  /// [ProImageEditorState.splitSelectedLayers] to break a drawing back into
  /// its strokes. Defaults to `false`.
  final bool mergeNewLayersOnDone;

  /// Shows the drawings next to the video position faintly beneath the
  /// canvas while a hand-drawn animation is drawn frame by frame.
  ///
  /// Off by default. See [OnionSkinConfigs], `PaintEditorState.setOnionSkin`
  /// and `PaintEditorState.setDrawingTimeRange`.
  final OnionSkinConfigs onionSkin;

  /// Defines which paint tools are available in the editor.
  ///
  /// The order of the tools in this list determines the order in the UI.
  /// Simply include the tools you want and leave out the ones you don’t.
  ///
  /// Example:
  /// ```dart
  /// PaintEditorConfigs(
  ///   tools: [
  ///     PaintMode.freeStyle,
  ///     PaintMode.arrow,
  ///     PaintMode.line,
  ///     PaintMode.rect,
  ///     PaintMode.circle,
  ///     PaintMode.blur,
  ///   ],
  /// )
  /// ```
  final List<PaintMode> tools;

  /// Whether to show a button for toggle the fill state.
  final bool showToggleFillButton;

  /// Whether to show a button for adjusting the line width.
  final bool showLineWidthAdjustmentButton;

  /// Whether to show a button for adjusting the opacity.
  final bool showOpacityAdjustmentButton;

  /// Indicates the initial fill state.
  final bool isInitiallyFilled;

  /// Show the layers from the main-editor.
  final bool showLayers;

  /// Shares the zoom matrix between the main and paint editor.
  final bool enableShareZoomMatrix;

  /// Whether pinch, trackpad, pointer-scroll and secondary/middle mouse
  /// buttons may navigate while a drawing tool is active.
  ///
  /// Primary click-drag still draws. Secondary and middle mouse buttons pan
  /// instead of drawing. If the view moves while a stroke is in progress,
  /// that stroke is discarded so path coordinates stay in one transform
  /// space. Has no effect when [enableZoom] is `false`.
  ///
  /// Defaults to `false` (viewport stays frozen until
  /// [PaintMode.moveAndZoom] is selected). Set to `true` to navigate while
  /// drawing.
  final bool enableZoomWhileDrawing;

  /// Indicates the initial paint mode.
  final PaintMode initialPaintMode;

  /// Indicates the eraser mode.
  final EraserMode eraserMode;

  /// The initial size of the eraser tool in pixels.
  ///
  /// This value determines the radius of the eraser when removing
  /// painted content from the canvas. A larger value creates a bigger eraser
  /// that removes more content at once, while a smaller value provides more
  /// precise erasing capabilities.
  final double eraserSize;

  /// Configuration settings for the censor tool in the paint editor.
  ///
  /// This property holds an instance of [CensorConfigs] which contains
  /// various settings and options for the censoring functionality within
  /// the paint editor.
  final CensorConfigs censorConfigs;

  /// The minimum scale factor from the layer.
  final double minScale;

  /// The maximum scale factor from the layer.
  final double maxScale;

  /// Minimum stroke width selectable by the user.
  final double minStrokeWidth;

  /// Maximum stroke width selectable by the user.
  final double maxStrokeWidth;

  /// Number of divisions for the stroke width slider.
  final int divisionsStrokeWidth;

  /// Minimum opacity value (0.0 = fully transparent).
  final double minOpacity;

  /// Maximum opacity value (1.0 = fully opaque).
  final double maxOpacity;

  /// Number of divisions for the opacity slider.
  final int divisionsOpacity;

  /// The maximum distance between the first and last point to be auto
  /// connected when drawing polygons.
  final double polygonConnectionThreshold;

  /// The spacing multiplier for dashed lines.
  ///
  /// The actual spacing is calculated as:
  /// `spacing = dashLineSpacingFactor * strokeWidth`
  ///
  /// This ensures the visual ratio of the dashed pattern stays consistent
  /// when the user changes the stroke width.
  final double dashLineSpacingFactor;

  /// The width multiplier for dashed line segments.
  ///
  /// The actual dash width is calculated as:
  /// `dashWidth = dashLineWidthFactor * strokeWidth`
  ///
  /// Keeps the dashed line’s visual proportions stable when stroke width
  /// changes.
  final double dashLineWidthFactor;

  /// The spacing multiplier for dash-dot lines.
  ///
  /// The actual spacing is calculated as:
  /// `spacing = dashDotLineSpacingFactor * strokeWidth`
  ///
  /// Ensures the dash-dot pattern maintains its aspect ratio when
  /// the user changes the stroke width.
  final double dashDotLineSpacingFactor;

  /// The width multiplier for dash-dot line segments.
  ///
  /// The actual dash width is calculated as:
  /// `dashWidth = dashDotLineWidthFactor * strokeWidth`
  ///
  /// Keeps the dash-dot line appearance consistent across different stroke
  /// widths.
  final double dashDotLineWidthFactor;

  /// Defines the safe area configuration for the editor.
  final EditorSafeArea safeArea;

  /// Style configuration for the paint editor.
  final PaintEditorStyle style;

  /// Icons used in the paint editor.
  final PaintEditorIcons icons;

  /// Widgets associated with the paint editor.
  final PaintEditorWidgets widgets;

  /// A map of custom path builders for specific paint modes.
  ///
  /// Users can provide their own [PathBuilderBase] implementations to
  /// override the default behavior of existing paint modes or to create
  /// custom drawing tools with unique rendering logic.
  ///
  /// Example:
  /// ```dart
  /// PaintEditorConfigs(
  ///   customPathBuilders: {
  ///     PaintMode.arrow: ({
  ///       required item,
  ///       required scale,
  ///       required paintEditorConfigs,
  ///     }) =>
  ///         MyCustomArrowBuilder(
  ///           item: item,
  ///           scale: scale,
  ///           paintEditorConfigs: paintEditorConfigs,
  ///         ),
  ///   },
  /// )
  /// ```
  final Map<PaintMode, CustomPathBuilderFactory> customPathBuilders;

  /// The custom paint modes that record every point of a drag, like
  /// [PaintMode.freeStyle], instead of only its start and end.
  ///
  /// Only [PaintMode.custom1], [PaintMode.custom2] and [PaintMode.custom3]
  /// take effect; their [customPathBuilders] then receive the whole stroke in
  /// [PaintedModel.offsets], so they can draw brushes rather than shapes.
  ///
  /// A brush can extend [PathBuilderFreestyle] to reuse its path and its hit
  /// test, which runs once per point instead of along the drawn length. One
  /// that overrides [PathBuilderBase.draw] with several draw calls paints them
  /// through [PathBuilderBase.drawInLayer], so the eraser clears all of them.
  ///
  /// Example:
  /// ```dart
  /// PaintEditorConfigs(
  ///   customPathBuilders: {PaintMode.custom1: NeonBrushBuilder.new},
  ///   freeStyleCustomModes: {PaintMode.custom1},
  /// )
  /// ```
  final Set<PaintMode> freeStyleCustomModes;

  /// Whether [mode] records every point of a drag: one of the built-in
  /// freehand modes or a mode in [freeStyleCustomModes].
  bool isFreeStyleMode(PaintMode mode) =>
      mode.isFreeStyleMode ||
      (mode.isCustomMode && freeStyleCustomModes.contains(mode));

  /// Creates a copy of this `PaintEditorConfigs` object with the given fields
  /// replaced with new values.
  ///
  /// The [copyWith] method allows you to create a new instance of
  /// [PaintEditorConfigs] with some properties updated while keeping the
  /// others unchanged.
  PaintEditorConfigs copyWith({
    Offset? layerFractionalOffset,
    bool? enableGesturePop,
    bool? enableEdit,
    bool? enableKeyboardShortcuts,
    bool? mergeNewLayersOnDone,
    OnionSkinConfigs? onionSkin,
    bool? showToggleFillButton,
    bool? showLineWidthAdjustmentButton,
    bool? showOpacityAdjustmentButton,
    bool? isInitiallyFilled,
    bool? showLayers,
    bool? enableShareZoomMatrix,
    bool? enableZoomWhileDrawing,
    PaintMode? initialPaintMode,
    EraserMode? eraserMode,
    double? eraserSize,
    CensorConfigs? censorConfigs,
    double? minScale,
    double? maxScale,
    EditorSafeArea? safeArea,
    PaintEditorStyle? style,
    PaintEditorIcons? icons,
    PaintEditorWidgets? widgets,
    bool? enableZoom,
    double? editorMinScale,
    double? editorMaxScale,
    double? polygonConnectionThreshold,
    EdgeInsets? boundaryMargin,
    bool? enableDoubleTapZoom,
    bool? invertTrackpadDirection,
    double? doubleTapZoomFactor,
    Duration? doubleTapZoomDuration,
    Curve? doubleTapZoomCurve,
    double? minStrokeWidth,
    double? maxStrokeWidth,
    int? divisionsStrokeWidth,
    double? minOpacity,
    double? maxOpacity,
    int? divisionsOpacity,
    List<PaintMode>? tools,
    double? dashLineSpacingFactor,
    double? dashLineWidthFactor,
    double? dashDotLineSpacingFactor,
    double? dashDotLineWidthFactor,
    Map<PaintMode, CustomPathBuilderFactory>? customPathBuilders,
    Set<PaintMode>? freeStyleCustomModes,
  }) {
    return PaintEditorConfigs(
      layerFractionalOffset:
          layerFractionalOffset ?? this.layerFractionalOffset,
      enableGesturePop: enableGesturePop ?? this.enableGesturePop,
      enableEdit: enableEdit ?? this.enableEdit,
      enableKeyboardShortcuts:
          enableKeyboardShortcuts ?? this.enableKeyboardShortcuts,
      mergeNewLayersOnDone: mergeNewLayersOnDone ?? this.mergeNewLayersOnDone,
      onionSkin: onionSkin ?? this.onionSkin,
      tools: tools ?? this.tools,
      showToggleFillButton: showToggleFillButton ?? this.showToggleFillButton,
      showLineWidthAdjustmentButton:
          showLineWidthAdjustmentButton ?? this.showLineWidthAdjustmentButton,
      showOpacityAdjustmentButton:
          showOpacityAdjustmentButton ?? this.showOpacityAdjustmentButton,
      isInitiallyFilled: isInitiallyFilled ?? this.isInitiallyFilled,
      showLayers: showLayers ?? this.showLayers,
      enableShareZoomMatrix:
          enableShareZoomMatrix ?? this.enableShareZoomMatrix,
      enableZoomWhileDrawing:
          enableZoomWhileDrawing ?? this.enableZoomWhileDrawing,
      initialPaintMode: initialPaintMode ?? this.initialPaintMode,
      eraserMode: eraserMode ?? this.eraserMode,
      eraserSize: eraserSize ?? this.eraserSize,
      censorConfigs: censorConfigs ?? this.censorConfigs,
      minScale: minScale ?? this.minScale,
      maxScale: maxScale ?? this.maxScale,
      safeArea: safeArea ?? this.safeArea,
      style: style ?? this.style,
      icons: icons ?? this.icons,
      widgets: widgets ?? this.widgets,
      enableZoom: enableZoom ?? this.enableZoom,
      editorMinScale: editorMinScale ?? this.editorMinScale,
      editorMaxScale: editorMaxScale ?? this.editorMaxScale,
      polygonConnectionThreshold:
          polygonConnectionThreshold ?? this.polygonConnectionThreshold,
      enableDoubleTapZoom: enableDoubleTapZoom ?? this.enableDoubleTapZoom,
      invertTrackpadDirection:
          invertTrackpadDirection ?? this.invertTrackpadDirection,
      doubleTapZoomFactor: doubleTapZoomFactor ?? this.doubleTapZoomFactor,
      doubleTapZoomDuration:
          doubleTapZoomDuration ?? this.doubleTapZoomDuration,
      doubleTapZoomCurve: doubleTapZoomCurve ?? this.doubleTapZoomCurve,
      boundaryMargin: boundaryMargin ?? this.boundaryMargin,
      minStrokeWidth: minStrokeWidth ?? this.minStrokeWidth,
      maxStrokeWidth: maxStrokeWidth ?? this.maxStrokeWidth,
      divisionsStrokeWidth: divisionsStrokeWidth ?? this.divisionsStrokeWidth,
      minOpacity: minOpacity ?? this.minOpacity,
      maxOpacity: maxOpacity ?? this.maxOpacity,
      divisionsOpacity: divisionsOpacity ?? this.divisionsOpacity,
      dashLineSpacingFactor:
          dashLineSpacingFactor ?? this.dashLineSpacingFactor,
      dashLineWidthFactor: dashLineWidthFactor ?? this.dashLineWidthFactor,
      dashDotLineSpacingFactor:
          dashDotLineSpacingFactor ?? this.dashDotLineSpacingFactor,
      dashDotLineWidthFactor:
          dashDotLineWidthFactor ?? this.dashDotLineWidthFactor,
      customPathBuilders: customPathBuilders ?? this.customPathBuilders,
      freeStyleCustomModes: freeStyleCustomModes ?? this.freeStyleCustomModes,
    );
  }
}
