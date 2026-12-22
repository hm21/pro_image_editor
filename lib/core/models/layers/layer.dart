// Dart imports:
import 'dart:math' as math;
import 'dart:ui' as ui;

// Flutter imports:
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '/core/constants/int_constants.dart';
import '/core/models/editor_configs/image_generation_configs/image_generation_configs.dart';
import '/core/models/editor_configs/video/layer_timeline_configs.dart';
import '/shared/extensions/box_constraints_extension.dart';
import '/shared/extensions/export_bool_extension.dart';
import '/shared/extensions/num_extension.dart';
import '/shared/services/content_recorder/controllers/content_recorder_controller.dart';
import '/shared/services/import_export/types/widget_loader.dart';
import '/shared/services/import_export/utils/key_minifier.dart';
import '/shared/utils/map_utils.dart';
import '/shared/utils/parser/animation_curve_parser.dart';
import '/shared/utils/parser/bool_parser.dart';
import '/shared/utils/parser/curve_parser.dart';
import '/shared/utils/parser/double_parser.dart';
import '/shared/utils/unique_id_generator.dart';
import '/shared/widgets/layer/widgets/layer_repaint_boundary.dart';
import '../editor_image.dart';
import 'emoji_layer.dart';
import 'exported_layer.dart';
import 'layer_animation.dart';
import 'layer_interaction.dart';
import 'layer_keyframe.dart';
import 'layer_mask.dart';
import 'paint_layer.dart';
import 'paint_layer_timeline.dart';
import 'text_highlight_style.dart';
import 'text_layer.dart';
import 'text_layer_timeline.dart';
import 'widget_layer.dart';

export '/core/models/editor_configs/video/layer_timeline_configs.dart'
    show LayerTimelineTransitionBuilder;
export 'emoji_layer.dart';
export 'layer_animation.dart';
export 'layer_keyframe.dart';
export 'layer_mask.dart';
export 'layer_mask_keyframe.dart';
export 'paint_layer.dart';
export 'text_gradient.dart';
export 'text_highlight.dart';
export 'text_highlight_style.dart';
export 'text_layer.dart';
export 'text_layer_box.dart';
export 'text_layer_effect.dart';
export 'text_layer_effect_content.dart';
export 'text_layer_glass.dart';
export 'widget_layer.dart';

/// Represents a layer with common properties for widgets.
class Layer {
  /// Creates a new layer with optional properties.
  Layer({
    GlobalKey? key,
    String? id,
    LayerInteraction? interaction,
    this.offset = Offset.zero,
    this.rotation = 0,
    this.scale = 1,
    this.flipX = false,
    this.flipY = false,
    this.meta,
    this.boxConstraints,
    this.groupId,
    this.startTime,
    this.endTime,
    this.enterDuration,
    this.exitDuration,
    this.enterCurve,
    this.exitCurve,
    this.transitionBuilder,
    List<LayerAnimation>? animations,
    this.opacity = 1,
    List<LayerKeyframe>? keyframes,
    this.mask,
    this.blendMode = BlendMode.srcOver,
  }) : key = key ??= GlobalKey(),
       keyInternalSize = GlobalKey(),
       repaintBoundaryKey = GlobalKey(),
       id = id ?? generateUniqueId(),
       interaction = interaction ?? LayerInteraction(),
       animations = animations ?? <LayerAnimation>[],
       _keyframes = _sortedUnmodifiable(keyframes ?? const []);

  /// Factory constructor for creating a Layer instance from a map and a list
  /// of stickers.
  factory Layer.fromMap(
    Map<String, dynamic> map, {
    List<Uint8List>? widgetRecords,
    WidgetLoader? widgetLoader,
    String? id,
    Function(EditorImage editorImage)? requirePrecache,
    EditorKeyMinifier? minifier,
  }) {
    var keyConverter = minifier?.convertLayerKey ?? (String key) => key;
    var keyInteractionConverter =
        minifier?.convertLayerInteractionKey ?? (String key) => key;

    BoxConstraints? boxConstraints;
    var constrainedMap = map[keyConverter('boxConstraints')];

    if (constrainedMap != null) {
      boxConstraints = BoxConstraints(
        minWidth: safeParseDouble(constrainedMap['minWidth']),
        minHeight: safeParseDouble(constrainedMap['minHeight']),
        maxWidth: safeParseDouble(
          constrainedMap['maxWidth'],
          fallback: double.infinity,
        ),
        maxHeight: safeParseDouble(
          constrainedMap['maxHeight'],
          fallback: double.infinity,
        ),
      );
    }

    Layer layer = Layer(
      id: id,
      flipX: safeParseBool(map[keyConverter('flipX')]),
      flipY: safeParseBool(map[keyConverter('flipY')]),
      interaction: LayerInteraction.fromMap(
        map[keyConverter('interaction')] ?? {},
        keyConverter: keyInteractionConverter,
      ),
      meta: map[keyConverter('meta')],
      offset: Offset(safeParseDouble(map['x']), safeParseDouble(map['y'])),
      rotation: safeParseDouble(map[keyConverter('rotation')]),
      scale: safeParseDouble(map[keyConverter('scale')], fallback: 1),
      boxConstraints: boxConstraints,
      groupId: map[keyConverter('groupId')],
      startTime: map[keyConverter('startTime')] != null
          ? Duration(milliseconds: map[keyConverter('startTime')] as int)
          : null,
      endTime: map[keyConverter('endTime')] != null
          ? Duration(milliseconds: map[keyConverter('endTime')] as int)
          : null,
      enterDuration: map[keyConverter('enterDuration')] != null
          ? Duration(milliseconds: map[keyConverter('enterDuration')] as int)
          : null,
      exitDuration: map[keyConverter('exitDuration')] != null
          ? Duration(milliseconds: map[keyConverter('exitDuration')] as int)
          : null,
      enterCurve: parseCurve(map[keyConverter('enterCurve')] as String?),
      exitCurve: parseCurve(map[keyConverter('exitCurve')] as String?),
      animations: (map[keyConverter('animations')] as List<dynamic>?)
          ?.map(
            (e) => LayerAnimation.fromMap(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
      opacity: safeParseDouble(map[keyConverter('opacity')], fallback: 1),
      keyframes: (map[keyConverter('keyframes')] as List<dynamic>?)
          ?.map(
            (e) => LayerKeyframe.fromMap(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
      mask: map[keyConverter('mask')] is Map
          ? LayerMask.fromMap(
              Map<String, dynamic>.from(map[keyConverter('mask')] as Map),
            )
          : null,
      blendMode: _parseBlendMode(map[keyConverter('blendMode')]),
    );

    /// Determines the layer type from the map and returns the appropriate
    /// LayerData subclass.
    switch (map[keyConverter('type')]) {
      case 'text':
        // Returns a TextLayer instance when type is 'text'.
        return TextLayer.fromMap(layer, map, keyConverter: keyConverter);
      case 'emoji':
        // Returns an EmojiLayer instance when type is 'emoji'.
        return EmojiLayer.fromMap(layer, map, keyConverter: keyConverter);
      case 'paint':
      case 'painting':
        // Returns a PaintLayer instance when type is 'paint'.
        return PaintLayer.fromMap(layer, map, minifier: minifier);
      case 'sticker':
      case 'widget':
        // Returns a WidgetLayer instance when type is 'widget' or 'sticker',
        // utilizing the widgets layer list.
        return WidgetLayer.fromMap(
          layer: layer,
          map: map,
          widgetRecords: widgetRecords ?? [],
          widgetLoader: widgetLoader,
          requirePrecache: requirePrecache,
          keyConverter: keyConverter,
        );
      default:
        // Returns the base Layer instance when type is unrecognized.
        return layer;
    }
  }

  /// Optional group identifier for grouping layers.
  String? groupId;

  /// The time at which this layer becomes visible.
  ///
  /// Only used in the video editor. When `null`, the layer is always visible.
  Duration? startTime;

  /// The time at which this layer stops being visible.
  ///
  /// The layer is shown up to, but not at, this time; see
  /// [isWithinTimeRange]. Only used in the video editor. When `null`, the
  /// layer is always visible.
  Duration? endTime;

  /// How long the fade-in animation lasts in **video time**.
  ///
  /// The transition starts at [startTime] and finishes at
  /// `startTime + enterDuration`. When `null`, no fade-in is applied.
  Duration? enterDuration;

  /// How long the fade-out animation lasts in **video time**.
  ///
  /// The transition starts at `endTime - exitDuration` and finishes at
  /// [endTime]. When `null`, no fade-out is applied.
  Duration? exitDuration;

  /// The curve applied to the fade-in animation for this layer.
  ///
  /// When `null`, falls back to [LayerTimelineConfigs.enterCurve].
  Curve? enterCurve;

  /// The curve applied to the fade-out animation for this layer.
  ///
  /// When `null`, falls back to [LayerTimelineConfigs.exitCurve].
  Curve? exitCurve;

  /// A builder that wraps this layer with an animated transition.
  ///
  /// When `null`, falls back to [LayerTimelineConfigs.transitionBuilder].
  ///
  /// Only used as the legacy fade convenience when [animations] is empty. When
  /// [animations] is not empty, the phase-aware fade/slide/scale composition
  /// takes over and this builder is ignored.
  LayerTimelineTransitionBuilder? transitionBuilder;

  /// Per-layer enter/leave animations for the video timeline.
  ///
  /// Each [LayerAnimation] drives a fade, slide, or scale effect during the
  /// layer's enter window (`[startTime, startTime + duration]`) and/or exit
  /// window (`[endTime - duration, endTime]`). Multiple animations can be
  /// combined on the same phase (e.g. a slide-in together with a fade-in).
  ///
  /// When empty, the layer falls back to the legacy fade convenience driven by
  /// [enterDuration] / [exitDuration] / [enterCurve] / [exitCurve] and
  /// [transitionBuilder].
  ///
  /// Mirrors the `animations` model in the sister package `pro_video_editor`
  /// so the in-editor preview matches the exported result.
  List<LayerAnimation> animations;

  /// How opaque the layer is, from 0 (invisible) to 1.
  ///
  /// Applies while the layer has no [keyframes]; once it has some, their
  /// opacity applies instead. A [PaintLayer] draws its strokes with it, so its
  /// captured image carries it, and so does the image [captureAsPng] returns
  /// for any other layer.
  double opacity;

  /// Shows the layer only inside a shape, or fades it out through a soft
  /// edge; `null` shows the whole layer.
  ///
  /// The mask is measured in the layer's own box, so it moves, grows and
  /// turns with the layer and its [keyframes]. It applies on the canvas and
  /// [captureAsPng] bakes it into the captured image, whether or not
  /// transforms are applied: unlike a turn or a flip, it changes the layer's
  /// content rather than how that content is placed. A mask with its own
  /// [LayerMask.keyframes] changes over time, measured from [keyframeOrigin]
  /// (see [maskAt]); the capture leaves it out, for a renderer to apply.
  ///
  /// Set it to `null` to remove the mask; [copyWith] cannot clear it.
  LayerMask? mask;

  /// How the layer is drawn onto what is beneath it: the image and the layers
  /// before it.
  ///
  /// [BlendMode.srcOver], the default, draws the layer over them. The other
  /// modes combine its colors with theirs, such as [BlendMode.multiply], which
  /// tints the picture with a colored layer, or [BlendMode.screen], which adds
  /// only the light of a layer recorded against black. The layer's [opacity],
  /// [mask], timeline transitions and [keyframes] fade it before it is
  /// blended, so a half transparent layer shows the picture halfway to the
  /// blended color. A mode that changes what is beneath even where the layer
  /// is transparent, such as [BlendMode.dstIn] or [BlendMode.clear], does so
  /// across the whole canvas, not only under the layer.
  ///
  /// A censor [PaintLayer], one that blurs or pixelates, is never blended: it
  /// shows a filtered copy of what is beneath it.
  ///
  /// It applies on the canvas, over a video [Texture] as well (see
  /// [LayerBlendModeBox]), and in the image the editor generates.
  /// [captureAsPng] leaves it out: the captured image is the layer's own
  /// content, which a renderer that composites the layers itself, such as a
  /// video exporter, draws with this mode.
  BlendMode blendMode;

  /// The layer's placement over time in the video editor.
  ///
  /// When not empty, the keyframes set where the layer is, how big it is, how
  /// far it is turned and how opaque it is at every point of its time range
  /// (see [LayerKeyframe]); [offset], [scale], [rotation] and [opacity] then
  /// only lay the layer out. A transform gesture on a layer with keyframes
  /// changes the keyframe at the playback position, adding one when there is
  /// none (see [setKeyframeAt]).
  ///
  /// Sorted by [LayerKeyframe.time], which is measured from [startTime]; a
  /// list assigned out of order is sorted. The list cannot be changed in
  /// place, only replaced, so copies of the layer never share a change.
  List<LayerKeyframe> get keyframes => _keyframes;
  set keyframes(List<LayerKeyframe> value) =>
      _keyframes = _sortedUnmodifiable(value);
  List<LayerKeyframe> _keyframes;

  static List<LayerKeyframe> _sortedUnmodifiable(
    Iterable<LayerKeyframe> keyframes,
  ) => List.unmodifiable(sortLayerKeyframes(keyframes));

  /// The [BlendMode] stored under its [Enum.name], or [BlendMode.srcOver] for
  /// a layer stored without one.
  static BlendMode _parseBlendMode(Object? name) =>
      (name is String ? BlendMode.values.asNameMap()[name] : null) ??
      BlendMode.srcOver;

  /// Whether the layer has [keyframes].
  bool get hasKeyframes => keyframes.isNotEmpty;

  /// How much larger than its own [scale] the [keyframes] make the layer at
  /// most, never below 1 and at most [kMaxKeyframeCaptureGrowth].
  ///
  /// [captureAsPng] captures a layer at this much more resolution when no
  /// pixel ratio is given, so one that grows over time stays sharp in the
  /// export instead of stretching the pixels of its smaller self.
  double get keyframeCaptureGrowth {
    if (keyframes.isEmpty || scale <= 0) return 1;
    final largest = keyframes.map((k) => k.scale).reduce(math.max);
    return (largest / scale).clamp(1.0, kMaxKeyframeCaptureGrowth);
  }

  /// The most [keyframeCaptureGrowth] raises a capture's resolution by, which
  /// bounds the memory one keyframed layer can take.
  static const double kMaxKeyframeCaptureGrowth = 4;

  /// Whether the layer shows at [videoTime]: from [startTime] up to, but not
  /// at, [endTime]. A missing bound does not limit that side.
  ///
  /// The range is half-open like a clip's in a composition, so a video
  /// renderer and this preview agree on the frame at [endTime], and a layer
  /// split into frames that touch shows exactly one of them at the seam.
  bool isWithinTimeRange(Duration videoTime) =>
      (startTime == null || videoTime >= startTime!) &&
      (endTime == null || videoTime < endTime!);

  /// The point in video time [LayerKeyframe.time] is measured from.
  Duration get keyframeOrigin => startTime ?? Duration.zero;

  /// The placement the [keyframes] give the layer at [videoTime], or `null`
  /// when it has none.
  LayerPlacement? keyframePlacementAt(Duration videoTime) =>
      layerKeyframePlacementAt(keyframes, videoTime - keyframeOrigin);

  /// The still mask the layer shows through at [videoTime]: [mask] as its
  /// [LayerMask.keyframes] make it then, which are measured from
  /// [keyframeOrigin] like the layer's own [keyframes]. `null` when the layer
  /// has no mask.
  LayerMask? maskAt(Duration videoTime) => mask?.at(videoTime - keyframeOrigin);

  /// The loop effects the [keyframes] play between them, placed on the
  /// video's timeline with their cycles fitted to their stretch. See
  /// [LayerKeyframe.effects].
  List<LayerKeyframeEffect> get keyframeEffects =>
      layerKeyframeEffects(keyframes, origin: keyframeOrigin);

  /// The placement the layer is laid out with: its own [offset], [scale],
  /// [rotation] and [opacity].
  LayerPlacement get restPlacement => LayerPlacement(
    offset: offset,
    scale: scale,
    rotation: rotation,
    opacity: opacity,
  );

  /// Index of the keyframe at [videoTime], or `-1` when there is none.
  ///
  /// A keyframe up to [tolerance] away counts as at [videoTime], so a
  /// playback position a frame's rounding off still finds it.
  int keyframeIndexAt(
    Duration videoTime, {
    Duration tolerance = kLayerKeyframeTolerance,
  }) {
    final time = videoTime - keyframeOrigin;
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

  /// Sets the layer's placement at [videoTime] as a keyframe.
  ///
  /// Replaces the keyframe at [videoTime] (see [keyframeIndexAt]) or adds one
  /// there. [placement] defaults to the layer's [restPlacement], with the
  /// opacity the keyframes give it there when it already has some. A new
  /// keyframe takes [curve], or else the curve of the keyframe before it, so
  /// the motion on either side keeps its easing; a replaced one keeps its own
  /// time and curve unless [curve] is given.
  void setKeyframeAt(
    Duration videoTime, {
    LayerPlacement? placement,
    AnimationCurve? curve,
    Duration tolerance = kLayerKeyframeTolerance,
  }) {
    final rest = restPlacement;
    final value =
        placement ??
        LayerPlacement(
          offset: rest.offset,
          scale: rest.scale,
          rotation: rest.rotation,
          opacity: keyframePlacementAt(videoTime)?.opacity ?? rest.opacity,
        );
    final index = keyframeIndexAt(videoTime, tolerance: tolerance);
    if (index >= 0) {
      final existing = keyframes[index];
      keyframes = [
        ...keyframes.sublist(0, index),
        existing.withPlacement(value).copyWith(curve: curve),
        ...keyframes.sublist(index + 1),
      ];
      return;
    }

    final time = videoTime - keyframeOrigin;
    AnimationCurve? previousCurve;
    for (final keyframe in keyframes) {
      if (keyframe.time > time) break;
      previousCurve = keyframe.curve;
    }
    keyframes = [
      ...keyframes,
      LayerKeyframe.fromPlacement(
        value,
        time: time,
        curve: curve ?? previousCurve ?? AnimationCurve.linear,
      ),
    ];
  }

  /// Removes the keyframe at [videoTime] (see [keyframeIndexAt]).
  ///
  /// Returns whether there was one. Removing the last keyframe leaves the
  /// layer where its [restPlacement] puts it, so callers usually park it on
  /// the removed keyframe's placement first (see [applyKeyframePlacement]).
  bool removeKeyframeAt(
    Duration videoTime, {
    Duration tolerance = kLayerKeyframeTolerance,
  }) {
    final index = keyframeIndexAt(videoTime, tolerance: tolerance);
    if (index < 0) return false;
    keyframes = [...keyframes]..removeAt(index);
    return true;
  }

  /// Lays the layer out at the placement its [keyframes] give it at
  /// [videoTime], so it shows the same while it is moved by hand.
  ///
  /// Does nothing when the layer has no keyframes. The opacity is taken over
  /// as well, so a layer whose last keyframe is removed afterwards keeps
  /// looking the same.
  void applyKeyframePlacement(Duration videoTime) {
    final placement = keyframePlacementAt(videoTime);
    if (placement == null) return;
    offset = placement.offset;
    scale = placement.scale;
    rotation = placement.rotation;
    opacity = placement.opacity;
  }

  /// Applies [transform], a change of the canvas the layer lies on, to every
  /// keyframe the way it is applied to the layer itself.
  ///
  /// [transform] gets a layer placed like the keyframe, with this layer's
  /// flips, and may change its [offset], [scale] and [rotation]. Call this
  /// wherever a canvas change moves the layer, as with [scaleSlideFrom].
  void transformKeyframes(void Function(Layer placement) transform) {
    if (keyframes.isEmpty) return;
    LayerKeyframe transformed(LayerKeyframe keyframe) {
      final probe = Layer(
        offset: keyframe.offset,
        scale: keyframe.scale,
        rotation: keyframe.rotation,
        flipX: flipX,
        flipY: flipY,
      );
      transform(probe);
      return keyframe.copyWith(
        offset: probe.offset,
        scale: probe.scale,
        rotation: probe.rotation,
      );
    }

    keyframes = keyframes.map(transformed).toList();
  }

  /// The animations effectively applied to this layer, deriving a fade from the
  /// legacy [enterDuration] / [exitDuration] when [animations] is empty.
  ///
  /// Returns [animations] unchanged when it is not empty. Otherwise synthesizes
  /// fade [AnimationPhase.animateIn] / [AnimationPhase.animateOut] entries from
  /// the legacy fade fields, so callers (e.g. exporters bridging to
  /// `pro_video_editor`) get a single, unified animation list.
  ///
  /// When [enterCurve] / [exitCurve] are `null`, the synthesized fades fall back
  /// to the same defaults the in-editor preview uses
  /// ([LayerTimelineConfigs.enterCurve] `Curves.easeIn` /
  /// [LayerTimelineConfigs.exitCurve] `Curves.easeOut`), so the exported result
  /// matches the preview for the common legacy case.
  List<LayerAnimation> get effectiveAnimations {
    if (animations.isNotEmpty) return animations;

    return [
      if (enterDuration != null && enterDuration! > Duration.zero)
        LayerAnimation(
          type: LayerAnimationType.fade,
          phase: AnimationPhase.animateIn,
          duration: enterDuration!,
          curve: animationCurveFromCurve(enterCurve ?? Curves.easeIn),
        ),
      if (exitDuration != null && exitDuration! > Duration.zero)
        LayerAnimation(
          type: LayerAnimationType.fade,
          phase: AnimationPhase.animateOut,
          duration: exitDuration!,
          curve: animationCurveFromCurve(exitCurve ?? Curves.easeOut),
        ),
    ];
  }

  /// Multiplies every [LayerAnimation.slideFrom] in [animations] by [scaleX]
  /// and [scaleY], the way [offset] is multiplied when the canvas is resized.
  ///
  /// `slideFrom` is measured in the same canvas pixels as [offset], so a
  /// resize that rescales the offset and not the point changes the distance
  /// the slide covers. Call this wherever [offset] is rescaled.
  ///
  /// [copyWith] shares the [animations] list between copies, so the list is
  /// replaced rather than mutated in place — a copy that is rescaled
  /// separately must not see the point scaled twice. Animations without a
  /// point are kept as they are.
  void scaleSlideFrom(double scaleX, double scaleY) {
    if (animations.every((animation) => animation.slideFrom == null)) return;

    animations = [
      for (final animation in animations)
        if (animation.slideFrom case final from?)
          animation.copyWith(
            slideFrom: Offset(from.dx * scaleX, from.dy * scaleY),
          )
        else
          animation,
    ];
  }

  /// Global key associated with the Layer instance, used for accessing the
  /// widget tree.
  GlobalKey key;

  /// A global key used to get the layer size.
  GlobalKey keyInternalSize;

  /// A global key attached to the layer's [RepaintBoundary].
  ///
  /// This key can be used to capture the layer's visual content as a PNG
  /// image via [captureAsPng].
  GlobalKey repaintBoundaryKey;

  /// The position offset of the widget.
  Offset offset;

  /// The rotation and scale values of the widget.
  double rotation, scale;

  /// Flags to control horizontal and vertical flipping.
  bool flipX, flipY;

  /// Optional constraints to temporarily limit the layer's dimensions.
  BoxConstraints? boxConstraints;

  /// The interaction settings for the layer.
  ///
  /// It holds the interaction properties, such as whether moving, scaling,
  /// rotating, or selecting the layer is enabled.
  LayerInteraction interaction;

  /// A unique identifier for the layer.
  String id;

  /// A map containing metadata associated with the layer.
  ///
  /// This can be used to store additional information about the layer
  /// that may be needed for processing or rendering.
  Map<String, dynamic>? meta;

  /// Indicates whether this layer is a [TextLayer].
  ///
  /// Subclasses can override this to return `true` if the layer represents
  /// a text-based element.
  bool get isTextLayer => false;

  /// Indicates whether this layer is a [PaintLayer].
  ///
  /// Subclasses can override this to return `true` if the layer contains
  /// freehand drawing or painted content.
  bool get isPaintLayer => false;

  /// Indicates whether this layer is an [EmojiLayer].
  ///
  /// Subclasses can override this to return `true` if the layer represents
  /// an emoji or similar symbolic element.
  bool get isEmojiLayer => false;

  /// Indicates whether this layer is a [WidgetLayer].
  ///
  /// Subclasses can override this to return `true` if the layer hosts a
  /// Flutter widget or sticker.
  bool get isWidgetLayer => false;

  /// Converts this transform object to a Map.
  ///
  /// Returns a Map representing the properties of this layer object,
  /// including the X and Y coordinates, rotation angle, scale factors, and
  /// flip flags.
  Map<String, dynamic> toMap({
    int maxDecimalPlaces = kMaxSafeDecimalPlaces,
    bool enableMinify = false,
  }) {
    return {
      'x': offset.dx.roundSmart(maxDecimalPlaces),
      'y': offset.dy.roundSmart(maxDecimalPlaces),
      'rotation': rotation.roundSmart(maxDecimalPlaces),
      'scale': scale.roundSmart(maxDecimalPlaces),
      'flipX': flipX.minify(enableMinify),
      'flipY': flipY.minify(enableMinify),
      'interaction': interaction.toMap(enableMinify: enableMinify),
      if (meta != null) 'meta': meta,
      'type': 'default',
      if (boxConstraints != null)
        'boxConstraints': boxConstraints!.toMap(
          maxDecimalPlaces: maxDecimalPlaces,
        ),
      if (groupId != null) 'groupId': groupId,
      if (startTime != null) 'startTime': startTime!.inMilliseconds,
      if (endTime != null) 'endTime': endTime!.inMilliseconds,
      if (enterDuration != null) 'enterDuration': enterDuration!.inMilliseconds,
      if (exitDuration != null) 'exitDuration': exitDuration!.inMilliseconds,
      if (enterCurve != null) 'enterCurve': curveToString(enterCurve!),
      if (exitCurve != null) 'exitCurve': curveToString(exitCurve!),
      if (animations.isNotEmpty)
        'animations': animations.map((a) => a.toMap()).toList(),
      if (opacity != 1) 'opacity': opacity.roundSmart(maxDecimalPlaces),
      if (keyframes.isNotEmpty)
        'keyframes': keyframes.map((k) => k.toMap()).toList(),
      if (mask != null) 'mask': mask!.toMap(),
      if (blendMode != BlendMode.srcOver) 'blendMode': blendMode.name,
    };
  }

  /// Converts the current layer to a map representation, comparing it with a
  /// reference layer.
  ///
  /// The resulting map will contain only the properties that differ from the
  /// reference layer.
  Map<String, dynamic> toMapFromReference(
    Layer layer, {
    int maxDecimalPlaces = kMaxSafeDecimalPlaces,
    bool enableMinify = false,
  }) {
    // Empty when only [LayerInteraction.bounds] changed, which is not stored.
    final interactionChanges = interaction.toMapFromReference(
      layer.interaction,
      enableMinify: enableMinify,
    );
    return {
      'id': id,
      if (layer.offset.dx != offset.dx)
        'x': offset.dx.roundSmart(maxDecimalPlaces),
      if (layer.offset.dy != offset.dy)
        'y': offset.dy.roundSmart(maxDecimalPlaces),
      if (layer.rotation != rotation)
        'rotation': rotation.roundSmart(maxDecimalPlaces),
      if (layer.scale != scale) 'scale': scale.roundSmart(maxDecimalPlaces),
      if (layer.flipX != flipX) 'flipX': flipX.minify(enableMinify),
      if (layer.flipY != flipY) 'flipY': flipY.minify(enableMinify),
      if (!mapIsEqual(layer.meta, meta)) 'meta': meta,
      if (interactionChanges.isNotEmpty) 'interaction': interactionChanges,
      // `null` is written too (here and for the fade curves), so removed
      // constraints do not come back from the previous step on import.
      if (layer.boxConstraints != boxConstraints)
        'boxConstraints': boxConstraints?.toMap(
          maxDecimalPlaces: maxDecimalPlaces,
        ),
      if (layer.groupId != groupId) 'groupId': groupId,
      if (layer.startTime != startTime) 'startTime': startTime?.inMilliseconds,
      if (layer.endTime != endTime) 'endTime': endTime?.inMilliseconds,
      if (layer.enterDuration != enterDuration)
        'enterDuration': enterDuration?.inMilliseconds,
      if (layer.exitDuration != exitDuration)
        'exitDuration': exitDuration?.inMilliseconds,
      if (layer.enterCurve != enterCurve)
        'enterCurve': enterCurve == null ? null : curveToString(enterCurve!),
      if (layer.exitCurve != exitCurve)
        'exitCurve': exitCurve == null ? null : curveToString(exitCurve!),
      if (!listEquals(layer.animations, animations))
        'animations': animations.map((a) => a.toMap()).toList(),
      if (layer.opacity != opacity)
        'opacity': opacity.roundSmart(maxDecimalPlaces),
      // An empty list is written too: the import merges this diff over the
      // previous step, which would otherwise keep the removed keyframes.
      if (!listEquals(layer.keyframes, keyframes))
        'keyframes': keyframes.map((k) => k.toMap()).toList(),
      // `null` is written too, so a removed mask does not come back from the
      // previous step on import.
      if (layer.mask != mask) 'mask': mask?.toMap(),
      // [BlendMode.srcOver] is written too, so a removed blend mode does not
      // come back from the previous step on import.
      if (layer.blendMode != blendMode) 'blendMode': blendMode.name,
    };
  }

  /// Captures the visual content of this layer as a PNG-encoded byte array.
  ///
  /// The layer must be mounted in the widget tree with its
  /// [repaintBoundaryKey] attached to a [RepaintBoundary]. A paint layer that
  /// is currently drawn from the editor's raster cache paints nothing into
  /// that boundary; its content is then rendered from the model, so the
  /// result is the same either way. The [pixelRatio] controls the resolution
  /// of the output image. When `null`, it defaults to [basePixelRatio], or
  /// the device pixel ratio, raised by [keyframeCaptureGrowth] for a layer
  /// whose keyframes grow it. [capturePixelRatio], when given, receives that
  /// ratio and returns the one the layer is captured at instead.
  ///
  /// The [format] controls the output byte format and defaults to PNG for
  /// backward compatibility.
  ///
  /// When [applyTransforms] is `true` (default), the layer's [rotation],
  /// [flipX], [flipY] and [opacity] are applied to the output image. Set it to
  /// `false` to get the raw, un-transformed content. A layer with [keyframes]
  /// is captured opaque, as their opacity changes over time; a [PaintLayer]
  /// always carries the opacity it draws its strokes with. A [mask] is
  /// applied either way, and the [blendMode] never: it combines the layer with
  /// what is beneath it, which the captured image does not hold. Neither is a
  /// mask with [LayerMask.keyframes], which changes over time: a renderer
  /// applies it to the image over the layer's box, frame by frame.
  ///
  /// A [TextLayer] with [TextLayer.highlights] or a text reveal is captured
  /// with no highlight active and its whole text shown, whatever the playback
  /// position shows; [captureAllLayers] captures the other states as well.
  /// One with an animated [TextLayer.effect] is captured with the effect at
  /// its `TextLayerEffect.stillFrame`.
  ///
  /// Returns `null` if the layer is not currently mounted.
  Future<Uint8List?> captureAsPng({
    double? pixelRatio,
    double? basePixelRatio,
    bool applyTransforms = true,
    ui.ImageByteFormat format = ui.ImageByteFormat.png,
    ContentRecorderController? recorder,
    LayerCapturePixelRatio? capturePixelRatio,
  }) {
    return _capture(
      pixelRatio: pixelRatio,
      basePixelRatio: basePixelRatio,
      applyTransforms: applyTransforms,
      format: format,
      recorder: recorder,
      capturePixelRatio: capturePixelRatio,
    );
  }

  /// Captures the layer like [captureAsPng], or a [TextLayer] with the entry
  /// of [TextLayer.highlights] at [highlightIndex] active and only the first
  /// [revealedLength] UTF-16 code units of its text drawn, when either is
  /// given, or a [PaintLayer] with its strokes drawn [drawnFraction] of the
  /// way, or a [TextLayer] with its effect at [effectFrame].
  ///
  /// With [asGlassMap], captures the map of the glass a [TextLayer] is cut
  /// from instead, see [ExportedLayerGlass.map].
  ///
  /// Returns `null` when the layer is not mounted, or when a text or paint
  /// state is given for a layer that has none to render.
  Future<Uint8List?> _capture({
    required double? pixelRatio,
    required double? basePixelRatio,
    required bool applyTransforms,
    required ui.ImageByteFormat format,
    required ContentRecorderController? recorder,
    required LayerCapturePixelRatio? capturePixelRatio,
    int? highlightIndex,
    int? revealedLength,
    double? drawnFraction,
    int? effectFrame,
    bool asGlassMap = false,
  }) async {
    final context = repaintBoundaryKey.currentContext;
    if (context == null) return null;

    final dpr =
        basePixelRatio ?? MediaQuery.maybeDevicePixelRatioOf(context) ?? 3.0;
    var effectivePixelRatio = pixelRatio ?? dpr * keyframeCaptureGrowth;
    if (capturePixelRatio != null) {
      final box = context.findRenderObject() as RenderBox?;
      final requested = capturePixelRatio(
        this,
        box is RenderLayerRepaintBoundary
            ? box.captureBounds.size
            : box?.size ?? Size.zero,
        effectivePixelRatio,
      );
      assert(
        requested > 0 && requested.isFinite,
        'capturePixelRatio must return a finite pixel ratio above 0, '
        'got $requested',
      );
      // A ratio derived from a zero-size layer, such as `720 / longestSide`,
      // would otherwise make the capture throw in release.
      if (requested > 0 && requested.isFinite) {
        effectivePixelRatio = requested;
      }
    }

    final boundaryWidget = repaintBoundaryKey.currentWidget;
    final boundary = boundaryWidget is LayerRepaintBoundary
        ? boundaryWidget
        : null;
    ui.Image rawImage;
    if (asGlassMap) {
      final renderGlassMap = boundary?.renderGlassMap;
      if (renderGlassMap == null) return null;
      rawImage = await renderGlassMap(
        effectivePixelRatio,
        highlightIndex: highlightIndex,
        revealedLength: revealedLength,
      );
    } else if (drawnFraction != null) {
      final renderPaintState = boundary?.renderPaintState;
      if (renderPaintState == null) return null;
      rawImage = await renderPaintState(effectivePixelRatio, drawnFraction);
    } else if (effectFrame != null) {
      final renderEffectFrame = boundary?.renderEffectFrame;
      if (renderEffectFrame == null) return null;
      rawImage = await renderEffectFrame(effectivePixelRatio, effectFrame);
    } else if (highlightIndex != null || revealedLength != null) {
      final renderTextState = boundary?.renderTextState;
      if (renderTextState == null) return null;
      rawImage = await renderTextState(
        effectivePixelRatio,
        highlightIndex: highlightIndex,
        revealedLength: revealedLength,
      );
    } else if (boundary?.renderContent case final renderContent?) {
      rawImage = await renderContent(effectivePixelRatio);
    } else {
      final renderObject = context.findRenderObject();
      if (renderObject is RenderLayerRepaintBoundary) {
        final image = renderObject.toImageOfLastPaint(
          pixelRatio: effectivePixelRatio,
        );
        if (image == null) return null;
        rawImage = await image;
      } else {
        rawImage = await (renderObject as RenderRepaintBoundary).toImage(
          pixelRatio: effectivePixelRatio,
        );
      }
    }

    // Every source above is unmasked — the canvas applies the mask outside
    // the boundary, and the renderers draw from the model — so it is baked in
    // here, before the image is turned, flipped or faded like the layer. A
    // mask that changes over time is left to the renderer. A map holds the
    // mask already.
    if (mask case final mask? when !mask.hasKeyframes && !asGlassMap) {
      final masked = await mask.applyTo(rawImage);
      rawImage.dispose();
      rawImage = masked;
    }

    final bool needsTransform =
        applyTransforms && (rotation != 0 || flipX || flipY);
    // A drawing paints its own opacity, and a keyframed layer's opacity is
    // the keyframes' to apply.
    final double bakedOpacity =
        applyTransforms && !isPaintLayer && !hasKeyframes
        ? opacity.clamp(0.0, 1.0)
        : 1.0;
    if (!needsTransform && bakedOpacity >= 1) {
      final bytes = await _encodeLayerImage(
        rawImage,
        format: format,
        recorder: recorder,
      );
      rawImage.dispose();
      return bytes;
    }

    final double w = rawImage.width.toDouble();
    final double h = rawImage.height.toDouble();

    final double turn = needsTransform ? rotation : 0;
    final double cosR = math.cos(turn).abs();
    final double sinR = math.sin(turn).abs();
    final double newW = w * cosR + h * sinR;
    final double newH = w * sinR + h * cosR;

    final pictureRecorder = ui.PictureRecorder();
    final canvas = Canvas(pictureRecorder, Rect.fromLTWH(0, 0, newW, newH));
    // A map is opaque, also in the corners a turned layer leaves free.
    if (asGlassMap) canvas.drawColor(const Color(0xFF000000), BlendMode.src);
    canvas.translate(newW / 2, newH / 2);
    if (needsTransform) {
      if (flipX) canvas.scale(-1, 1);
      if (flipY) canvas.scale(1, -1);
      canvas.rotate(rotation);
    }
    canvas
      ..translate(-w / 2, -h / 2)
      ..drawImage(
        rawImage,
        Offset.zero,
        asGlassMap
            // Less of the glass shows, but it stays as thick as it is.
            ? (Paint()
                ..filterQuality = FilterQuality.high
                ..colorFilter = ColorFilter.matrix([
                  ...[bakedOpacity, 0, 0, 0, 0],
                  ...[0, 1, 0, 0, 0],
                  ...[0, 0, 1, 0, 0],
                  ...[0, 0, 0, 1, 0],
                ]))
            : (Paint()
                ..filterQuality = FilterQuality.high
                ..color = Color.fromRGBO(0, 0, 0, bakedOpacity)),
      );

    final picture = pictureRecorder.endRecording();
    final transformed = await picture.toImage(newW.ceil(), newH.ceil());
    rawImage.dispose();
    picture.dispose();

    final bytes = await _encodeLayerImage(
      transformed,
      format: format,
      recorder: recorder,
    );
    transformed.dispose();

    return bytes;
  }

  /// Exports multiple layers in one run and reuses a single recorder for PNG
  /// encoding to avoid repeatedly creating and destroying isolate resources.
  ///
  /// If [format] is PNG and [recorder] is not provided, this method creates
  /// one recorder internally and reuses it for all layers.
  ///
  /// [capturePixelRatio] decides the pixel ratio of each layer, see
  /// [captureAsPng].
  static Future<List<Uint8List?>> captureAllLayersAsBytes({
    required List<Layer> layers,
    double? pixelRatio,
    double? basePixelRatio,
    bool applyTransforms = true,
    ui.ImageByteFormat format = ui.ImageByteFormat.png,
    ContentRecorderController? recorder,
    LayerCapturePixelRatio? capturePixelRatio,
  }) async {
    ContentRecorderController? localRecorder;
    ContentRecorderController? sharedRecorder = recorder;

    if (format == ui.ImageByteFormat.png && sharedRecorder == null) {
      sharedRecorder = _createPngRecorderController();
      localRecorder = sharedRecorder;
    }

    try {
      final bytes = <Uint8List?>[];
      for (final layer in layers) {
        bytes.add(
          await layer.captureAsPng(
            pixelRatio: pixelRatio,
            basePixelRatio: basePixelRatio,
            applyTransforms: applyTransforms,
            format: format,
            recorder: sharedRecorder,
            capturePixelRatio: capturePixelRatio,
          ),
        );
      }
      return bytes;
    } finally {
      if (localRecorder != null) {
        await localRecorder.destroy();
      }
    }
  }

  /// Exports multiple layers in one run and returns metadata per exported
  /// layer.
  ///
  /// A [TextLayer] with [TextLayer.highlights] is also captured once per
  /// highlight, into [ExportedLayer.highlightBytes], and one that reveals its
  /// text once per step of the reveal, into [ExportedLayer.revealBytes]; a
  /// [PaintLayer] that draws itself is captured once per frame at
  /// [drawOnFrameRate] while it draws, into [ExportedLayer.drawOnBytes].
  /// [ExportedLayer.frames] lays those images out along the layer's time
  /// range. A [TextLayer] whose effect plays ([TextLayer.playsEffect]) is
  /// captured once per frame of the effect's loop, into
  /// [ExportedLayer.effectFrames], and one whose letters are cut from glass
  /// with the map of that glass, into [ExportedLayer.glass].
  ///
  /// [capturePixelRatio] decides the pixel ratio of each layer, see
  /// [captureAsPng]. It changes only the resolution of the images:
  /// [ExportedLayer.logicalSize] stays the logical size of what is captured.
  static Future<List<ExportedLayer>> captureAllLayers({
    required List<Layer> layers,
    double? pixelRatio,
    double? basePixelRatio,
    bool applyTransforms = true,
    ui.ImageByteFormat format = ui.ImageByteFormat.png,
    ContentRecorderController? recorder,
    LayerCapturePixelRatio? capturePixelRatio,
    int drawOnFrameRate = 30,
  }) async {
    assert(drawOnFrameRate > 0, 'drawOnFrameRate must be greater than 0');
    ContentRecorderController? localRecorder;
    ContentRecorderController? sharedRecorder = recorder;

    if (format == ui.ImageByteFormat.png && sharedRecorder == null) {
      sharedRecorder = _createPngRecorderController();
      localRecorder = sharedRecorder;
    }

    try {
      return await _captureAllLayers(
        layers: layers,
        pixelRatio: pixelRatio,
        basePixelRatio: basePixelRatio,
        applyTransforms: applyTransforms,
        format: format,
        recorder: sharedRecorder,
        capturePixelRatio: capturePixelRatio,
        drawOnFrameRate: drawOnFrameRate,
      );
    } finally {
      if (localRecorder != null) {
        await localRecorder.destroy();
      }
    }
  }

  static Future<List<ExportedLayer>> _captureAllLayers({
    required List<Layer> layers,
    required double? pixelRatio,
    required double? basePixelRatio,
    required bool applyTransforms,
    required ui.ImageByteFormat format,
    required ContentRecorderController? recorder,
    required LayerCapturePixelRatio? capturePixelRatio,
    required int drawOnFrameRate,
  }) async {
    final logicalSizes = <Size>[];
    final boxSizes = <Size>[];
    for (var i = 0; i < layers.length; i++) {
      final layer = layers[i];
      final box =
          layer.repaintBoundaryKey.currentContext?.findRenderObject()
              as RenderBox?;
      // The size of what the capture reads, which text showing past its box
      // grows.
      var size = box is RenderLayerRepaintBoundary
          ? box.captureBounds.size
          : box?.size ?? Size.zero;

      boxSizes.add(size);
      if (applyTransforms && (layer.rotation != 0)) {
        final double cosR = math.cos(layer.rotation).abs();
        final double sinR = math.sin(layer.rotation).abs();
        size = Size(
          size.width * cosR + size.height * sinR,
          size.width * sinR + size.height * cosR,
        );
      }

      logicalSizes.add(size);
    }

    final allBytes = await captureAllLayersAsBytes(
      layers: layers,
      pixelRatio: pixelRatio,
      basePixelRatio: basePixelRatio,
      applyTransforms: applyTransforms,
      format: format,
      recorder: recorder,
      capturePixelRatio: capturePixelRatio,
    );

    final exported = <ExportedLayer>[];
    for (var i = 0; i < layers.length; i++) {
      final bytes = i < allBytes.length ? allBytes[i] : null;
      if (bytes == null) continue;
      final layer = layers[i];
      exported.add(
        ExportedLayer(
          layer: layer,
          bytes: bytes,
          logicalSize: logicalSizes[i],
          boxSize: boxSizes[i],
          // Only highlighted text pays for the extra captures, or even an
          // extra await: a layer without highlights completes exactly as
          // before.
          highlightBytes: layer is TextLayer && layer.highlights.isNotEmpty
              ? await layer._captureHighlights(
                  pixelRatio: pixelRatio,
                  basePixelRatio: basePixelRatio,
                  applyTransforms: applyTransforms,
                  format: format,
                  recorder: recorder,
                  capturePixelRatio: capturePixelRatio,
                )
              : const {},
          revealBytes:
              layer is TextLayer && layer.animations.any((a) => a.isTextReveal)
              ? await layer._captureReveal(
                  pixelRatio: pixelRatio,
                  basePixelRatio: basePixelRatio,
                  applyTransforms: applyTransforms,
                  format: format,
                  recorder: recorder,
                  capturePixelRatio: capturePixelRatio,
                )
              : const {},
          drawOnBytes: layer is PaintLayer && layer.drawsOn
              ? await layer._captureDrawOn(
                  pixelRatio: pixelRatio,
                  basePixelRatio: basePixelRatio,
                  applyTransforms: applyTransforms,
                  format: format,
                  recorder: recorder,
                  capturePixelRatio: capturePixelRatio,
                  frameRate: drawOnFrameRate,
                )
              : const {},
          drawOnFrameRate: drawOnFrameRate,
          effectFrames: layer is TextLayer && layer.playsEffect
              ? await layer._captureEffectFrames(
                  pixelRatio: pixelRatio,
                  basePixelRatio: basePixelRatio,
                  applyTransforms: applyTransforms,
                  format: format,
                  recorder: recorder,
                  capturePixelRatio: capturePixelRatio,
                )
              : const [],
          glass: layer is TextLayer && (layer.effect?.isGlass ?? false)
              ? await layer._captureGlass(
                  pixelRatio: pixelRatio,
                  basePixelRatio: basePixelRatio,
                  applyTransforms: applyTransforms,
                  format: format,
                  recorder: recorder,
                  capturePixelRatio: capturePixelRatio,
                  logicalSize: logicalSizes[i],
                  boxSize: boxSizes[i],
                )
              : null,
        ),
      );
    }

    return exported;
  }

  /// Captures the glass this text layer is cut from, once per part of its
  /// text a reveal shows, and once per highlight that moves or hides letters.
  /// `null` when a map cannot be captured.
  Future<ExportedLayerGlass?> _captureGlass({
    required double? pixelRatio,
    required double? basePixelRatio,
    required bool applyTransforms,
    required ui.ImageByteFormat format,
    required ContentRecorderController? recorder,
    required LayerCapturePixelRatio? capturePixelRatio,
    required Size logicalSize,
    required Size boxSize,
  }) async {
    final layer = this;
    final boundary = repaintBoundaryKey.currentWidget;
    final glass = boundary is LayerRepaintBoundary ? boundary.glass : null;
    if (layer is! TextLayer || glass == null) return null;

    // Most highlights change the color of the letters, not their shape, so the
    // states that differ only in one share a map.
    final style = layer.highlightStyle;
    final reshapes =
        style.isScaled || style.visibility != TextHighlightVisibility.all;
    final byShape = <ExportedTextState, Uint8List>{};
    Future<Uint8List?> captureMap([
      ExportedTextState state = const ExportedTextState(),
    ]) async {
      final shape = reshapes
          ? state
          : ExportedTextState(revealedLength: state.revealedLength);
      if (byShape[shape] case final map?) return map;
      final map = await _capture(
        pixelRatio: pixelRatio,
        basePixelRatio: basePixelRatio,
        applyTransforms: applyTransforms,
        format: format,
        recorder: recorder,
        capturePixelRatio: capturePixelRatio,
        highlightIndex: shape.highlightIndex,
        revealedLength: shape.revealedLength,
        asGlassMap: true,
      );
      if (map != null) byShape[shape] = map;
      return map;
    }

    final bytes = await captureMap();
    if (bytes == null) return null;

    final highlightBytes = <int, Uint8List>{};
    if (reshapes) {
      for (final (index, highlight) in layer.highlights.indexed) {
        if (!highlight.isValid) continue;
        final map = await captureMap(ExportedTextState(highlightIndex: index));
        if (map == null) return null;
        highlightBytes[index] = map;
      }
    }
    final revealBytes = <ExportedTextState, Uint8List>{};
    for (final state in _revealStates(layer)) {
      final map = await captureMap(state);
      if (map == null) return null;
      revealBytes[state] = map;
    }
    return ExportedLayerGlass(
      glass: glass,
      map: ExportedLayer(
        layer: layer,
        bytes: bytes,
        logicalSize: logicalSize,
        boxSize: boxSize,
        highlightBytes: highlightBytes,
        revealBytes: revealBytes,
      ),
    );
  }

  /// The states a text reveal of [layer] shows only part of the text in.
  static Set<ExportedTextState> _revealStates(TextLayer layer) {
    if (!layer.animations.any((a) => a.isTextReveal)) return const {};
    return {
      for (final span in textLayerTimeline(
        layer,
        highlights: layer.highlights.any((h) => h.isValid),
        reveals: true,
      ))
        if (span.state.revealedLength != null) span.state,
    };
  }

  /// Captures this text layer once per frame of its effect's loop, in order.
  /// Empty for any other layer, or when a frame cannot be captured.
  Future<List<Uint8List>> _captureEffectFrames({
    required double? pixelRatio,
    required double? basePixelRatio,
    required bool applyTransforms,
    required ui.ImageByteFormat format,
    required ContentRecorderController? recorder,
    required LayerCapturePixelRatio? capturePixelRatio,
  }) async {
    final layer = this;
    final effect = layer is TextLayer ? layer.effect : null;
    if (effect == null) return const [];

    final captured = <Uint8List>[];
    for (var frame = 0; frame < effect.frameCount; frame++) {
      final bytes = await _capture(
        pixelRatio: pixelRatio,
        basePixelRatio: basePixelRatio,
        applyTransforms: applyTransforms,
        format: format,
        recorder: recorder,
        capturePixelRatio: capturePixelRatio,
        effectFrame: frame,
      );
      // A loop with a frame missing would play out of step.
      if (bytes == null) return const [];
      captured.add(bytes);
    }
    return captured;
  }

  /// Captures this paint layer once per fraction its drawing is partly drawn
  /// at over the frames at [frameRate], as `ExportedLayer.frames` will look
  /// them up. Empty for any other layer.
  Future<Map<double, Uint8List>> _captureDrawOn({
    required double? pixelRatio,
    required double? basePixelRatio,
    required bool applyTransforms,
    required ui.ImageByteFormat format,
    required ContentRecorderController? recorder,
    required LayerCapturePixelRatio? capturePixelRatio,
    required int frameRate,
  }) async {
    final layer = this;
    if (layer is! PaintLayer) return const {};

    final fractions = {
      for (final span in paintLayerTimeline(layer, frameRate: frameRate))
        ?span.drawnFraction,
    };
    final captured = <double, Uint8List>{};
    for (final fraction in fractions) {
      final bytes = await _capture(
        pixelRatio: pixelRatio,
        basePixelRatio: basePixelRatio,
        applyTransforms: applyTransforms,
        format: format,
        recorder: recorder,
        capturePixelRatio: capturePixelRatio,
        drawnFraction: fraction,
      );
      if (bytes != null) captured[fraction] = bytes;
    }
    return captured;
  }

  /// Captures this text layer once per state its text reveal shows only
  /// part of the text in, as `ExportedLayer.frames` will look them up.
  /// Empty for any other layer.
  Future<Map<ExportedTextState, Uint8List>> _captureReveal({
    required double? pixelRatio,
    required double? basePixelRatio,
    required bool applyTransforms,
    required ui.ImageByteFormat format,
    required ContentRecorderController? recorder,
    required LayerCapturePixelRatio? capturePixelRatio,
  }) async {
    final layer = this;
    if (layer is! TextLayer) return const {};

    final captured = <ExportedTextState, Uint8List>{};
    for (final state in _revealStates(layer)) {
      final bytes = await _capture(
        pixelRatio: pixelRatio,
        basePixelRatio: basePixelRatio,
        applyTransforms: applyTransforms,
        format: format,
        recorder: recorder,
        capturePixelRatio: capturePixelRatio,
        highlightIndex: state.highlightIndex,
        revealedLength: state.revealedLength,
      );
      if (bytes != null) captured[state] = bytes;
    }
    return captured;
  }

  /// Captures this text layer once per valid entry of
  /// [TextLayer.highlights], keyed by the entry's index. Empty for any other
  /// layer.
  Future<Map<int, Uint8List>> _captureHighlights({
    required double? pixelRatio,
    required double? basePixelRatio,
    required bool applyTransforms,
    required ui.ImageByteFormat format,
    required ContentRecorderController? recorder,
    required LayerCapturePixelRatio? capturePixelRatio,
  }) async {
    final layer = this;
    if (layer is! TextLayer) return const {};

    final captured = <int, Uint8List>{};
    for (var i = 0; i < layer.highlights.length; i++) {
      if (!layer.highlights[i].isValid) continue;
      final bytes = await _capture(
        pixelRatio: pixelRatio,
        basePixelRatio: basePixelRatio,
        applyTransforms: applyTransforms,
        format: format,
        recorder: recorder,
        capturePixelRatio: capturePixelRatio,
        highlightIndex: i,
      );
      if (bytes != null) captured[i] = bytes;
    }
    return captured;
  }

  static ContentRecorderController _createPngRecorderController() {
    return ContentRecorderController(
      isVideoEditor: false,
      configs: const ImageGenerationConfigs(
        outputFormat: OutputFormat.png,
        // A PNG holds its colors apart from their opacity.
        captureImageByteFormat: ui.ImageByteFormat.rawStraightRgba,
        processorConfigs: ProcessorConfigs(
          processorMode: ProcessorMode.minimum,
        ),
      ),
    );
  }

  Future<Uint8List?> _encodeLayerImage(
    ui.Image image, {
    required ui.ImageByteFormat format,
    ContentRecorderController? recorder,
  }) async {
    if (format != ui.ImageByteFormat.png) {
      final byteData = await image.toByteData(format: format);
      return byteData?.buffer.asUint8List();
    }

    ContentRecorderController? localRecorder;
    final activeRecorder =
        recorder ?? (localRecorder = _createPngRecorderController());

    try {
      return await activeRecorder.convertRawImageData(
        image: image,
        id: generateUniqueId(),
        outputFormat: OutputFormat.png,
        cropToDrawingBounds: false,
      );
    } finally {
      if (localRecorder != null) {
        await localRecorder.destroy();
      }
    }
  }

  RenderBox? get _renderBox {
    final renderObj = keyInternalSize.currentContext?.findRenderObject();
    return renderObj is RenderBox ? renderObj : null;
  }

  /// The current rendered size of the layer's content in editor-body space, or
  /// `null` when the layer is not laid out yet.
  ///
  /// The content is rendered at its scaled size (it is not scaled by a
  /// surrounding `Transform`), so this already includes [scale]. Used to derive
  /// the edge snap anchors of a layer.
  Size? get renderSize => _renderBox?.size;

  /// Computes the global offset within the render box using a fractional
  /// position relative to the center of the box.
  ///
  /// The [fractionalOffset] is specified with values relative to the center:
  /// - (0, 0) represents the exact center of the box,
  /// - (-0.5, -0.5) represents the top-left corner,
  /// - (0.5, 0.5) represents the bottom-right corner.
  ///
  /// Returns the computed global [Offset] based on the size of the render box
  /// and the provided [offset] as the origin. If the render box is not
  /// available or the [fractionalOffset] equals `Offset(-0.5, -0.5)`, the
  /// method returns [offset] directly as a fallback.
  Offset computeOffsetFromCenterFraction(Offset fractionalOffset) {
    final renderBox = _renderBox;
    if (renderBox == null || fractionalOffset == const Offset(-0.5, -0.5)) {
      return offset;
    }

    final size = renderBox.size;
    final dx = offset.dx + size.width * (fractionalOffset.dx + 0.5);
    final dy = offset.dy + size.height * (fractionalOffset.dy + 0.5);

    return Offset(dx, dy);
  }

  /// Computes the local offset within the render box using a fractional
  /// position relative to the center of the box (excluding the global
  /// [offset]).
  ///
  /// The [fractionalOffset] is specified with values relative to the center:
  /// - (0, 0) represents the center of the box,
  /// - (-0.5, -0.5) represents the top-left corner,
  /// - (0.5, 0.5) represents the bottom-right corner.
  ///
  /// Returns the computed local [Offset] inside the render box. If the render
  /// box is not available or the [fractionalOffset] equals
  /// `Offset(-0.5, -0.5)`, the method returns [Offset.zero] as a fallback.
  Offset computeLocalCenterOffset(Offset fractionalOffset) {
    final renderBox = _renderBox;
    if (renderBox == null || fractionalOffset == const Offset(-0.5, -0.5)) {
      return Offset.zero;
    }

    final size = renderBox.size;
    final dx = size.width * (fractionalOffset.dx + 0.5);
    final dy = size.height * (fractionalOffset.dy + 0.5);

    return Offset(dx, dy);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is Layer &&
        other.id == id &&
        other.offset == offset &&
        other.rotation == rotation &&
        other.scale == scale &&
        other.flipX == flipX &&
        other.flipY == flipY &&
        other.interaction == interaction &&
        other.boxConstraints == boxConstraints &&
        other.groupId == groupId &&
        other.startTime == startTime &&
        other.endTime == endTime &&
        other.enterDuration == enterDuration &&
        other.exitDuration == exitDuration &&
        other.enterCurve == enterCurve &&
        other.exitCurve == exitCurve &&
        other.transitionBuilder == transitionBuilder &&
        listEquals(other.animations, animations) &&
        other.opacity == opacity &&
        listEquals(other.keyframes, keyframes) &&
        other.mask == mask &&
        other.blendMode == blendMode &&
        mapIsEqual(other.meta, meta);
  }

  @override
  int get hashCode {
    return id.hashCode ^
        offset.hashCode ^
        rotation.hashCode ^
        scale.hashCode ^
        flipX.hashCode ^
        flipY.hashCode ^
        interaction.hashCode ^
        boxConstraints.hashCode ^
        meta.hashCode ^
        groupId.hashCode ^
        startTime.hashCode ^
        endTime.hashCode ^
        enterDuration.hashCode ^
        exitDuration.hashCode ^
        enterCurve.hashCode ^
        exitCurve.hashCode ^
        transitionBuilder.hashCode ^
        Object.hashAll(animations) ^
        opacity.hashCode ^
        Object.hashAll(keyframes) ^
        mask.hashCode ^
        blendMode.hashCode;
  }

  /// Creates a copy of this [Layer] with the given fields replaced with
  /// new values.
  Layer copyWith({
    String? id,
    String? groupId,
    Offset? offset,
    double? rotation,
    double? scale,
    bool? flipX,
    bool? flipY,
    LayerInteraction? interaction,
    Map<String, dynamic>? meta,
    BoxConstraints? boxConstraints,
    Duration? startTime,
    Duration? endTime,
    Duration? enterDuration,
    Duration? exitDuration,
    Curve? enterCurve,
    Curve? exitCurve,
    LayerTimelineTransitionBuilder? transitionBuilder,
    List<LayerAnimation>? animations,
    double? opacity,
    List<LayerKeyframe>? keyframes,
    LayerMask? mask,
    BlendMode? blendMode,
  }) {
    return Layer(
      id: id ?? this.id,
      groupId: groupId ?? this.groupId,
      offset: offset ?? this.offset,
      rotation: rotation ?? this.rotation,
      scale: scale ?? this.scale,
      flipX: flipX ?? this.flipX,
      flipY: flipY ?? this.flipY,
      interaction: interaction ?? this.interaction,
      meta: meta ?? this.meta,
      boxConstraints: boxConstraints ?? this.boxConstraints,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      enterDuration: enterDuration ?? this.enterDuration,
      exitDuration: exitDuration ?? this.exitDuration,
      enterCurve: enterCurve ?? this.enterCurve,
      exitCurve: exitCurve ?? this.exitCurve,
      transitionBuilder: transitionBuilder ?? this.transitionBuilder,
      animations: animations ?? this.animations,
      opacity: opacity ?? this.opacity,
      keyframes: keyframes ?? this.keyframes,
      mask: mask ?? this.mask,
      blendMode: blendMode ?? this.blendMode,
    );
  }

  /// Fills the given [DiagnosticPropertiesBuilder] with properties of this
  /// layer for debugging and development tools.
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
      ..add(StringProperty('id', id))
      ..add(StringProperty('groupId', groupId))
      ..add(DoubleProperty('rotation', rotation))
      ..add(DoubleProperty('scale', scale))
      ..add(DiagnosticsProperty<bool>('flipX', flipX))
      ..add(DiagnosticsProperty<bool>('flipY', flipY))
      ..add(DiagnosticsProperty<Offset>('offset', offset))
      ..add(DiagnosticsProperty<Map<String, dynamic>>('meta', meta))
      ..add(
        DiagnosticsProperty<BoxConstraints>('boxConstraints', boxConstraints),
      )
      ..add(DiagnosticsProperty<LayerInteraction>('interaction', interaction))
      ..add(FlagProperty('isEmojiLayer', value: isEmojiLayer, ifTrue: 'true'))
      ..add(FlagProperty('isPaintLayer', value: isPaintLayer, ifTrue: 'true'))
      ..add(FlagProperty('isWidgetLayer', value: isWidgetLayer, ifTrue: 'true'))
      ..add(FlagProperty('isTextLayer', value: isTextLayer, ifTrue: 'true'))
      ..add(DiagnosticsProperty<Duration>('startTime', startTime))
      ..add(DiagnosticsProperty<Duration>('endTime', endTime))
      ..add(DiagnosticsProperty<Duration>('enterDuration', enterDuration))
      ..add(DiagnosticsProperty<Duration>('exitDuration', exitDuration))
      ..add(DiagnosticsProperty<Curve>('enterCurve', enterCurve))
      ..add(DiagnosticsProperty<Curve>('exitCurve', exitCurve))
      ..add(
        ObjectFlagProperty<LayerTimelineTransitionBuilder>.has(
          'transitionBuilder',
          transitionBuilder,
        ),
      )
      ..add(IterableProperty<LayerAnimation>('animations', animations))
      ..add(DoubleProperty('opacity', opacity))
      ..add(IterableProperty<LayerKeyframe>('keyframes', keyframes))
      ..add(DiagnosticsProperty<LayerMask>('mask', mask))
      ..add(
        EnumProperty<BlendMode>(
          'blendMode',
          blendMode,
          defaultValue: BlendMode.srcOver,
        ),
      );
  }
}
