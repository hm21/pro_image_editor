import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '/core/models/editor_configs/pro_image_editor_configs.dart';
import '/core/models/layers/layer.dart';
import '/core/models/transform_helper.dart';
import '/shared/widgets/layer/layer_stack.dart';
import '../../main_editor/services/layer_copy_manager.dart';
import '../utils/onion_skin_layers.dart';

/// Draws the drawings next to the video position faintly, as the onion skin
/// of [onionSkin] picks them from [layers].
///
/// It follows the position through [playTimeNotifier] and rebuilds only
/// when the picked drawings change, so playback does not rebuild it on
/// every tick.
class PaintEditorOnionSkin extends StatefulWidget {
  /// Creates a [PaintEditorOnionSkin].
  const PaintEditorOnionSkin({
    super.key,
    required this.configs,
    required this.onionSkin,
    required this.layers,
    required this.playTimeNotifier,
    required this.transformHelper,
    required this.overlayColor,
  });

  /// The configuration of the editor.
  final ProImageEditorConfigs configs;

  /// Which drawings show and how.
  final OnionSkinConfigs onionSkin;

  /// The layers of the paint editor, in z-order.
  final List<Layer> layers;

  /// The video position.
  final ValueNotifier<Duration> playTimeNotifier;

  /// Places the drawings as the paint editor's own layers are placed.
  final TransformHelper transformHelper;

  /// The color outside the image area.
  final Color overlayColor;

  @override
  State<PaintEditorOnionSkin> createState() => _PaintEditorOnionSkinState();
}

class _PaintEditorOnionSkinState extends State<PaintEditorOnionSkin> {
  /// The drawings the onion skin shows, as the paint editor holds them.
  List<PaintLayer> _sources = const [];

  /// Copies of [_sources] to draw. A layer carries the global keys of the
  /// widgets that draw it, so the paint editor's own instance cannot be drawn
  /// a second time.
  List<Layer> _frames = const [];

  @override
  void initState() {
    super.initState();
    _update(_pick());
    widget.playTimeNotifier.addListener(_onPlayTimeChanged);
  }

  @override
  void didUpdateWidget(covariant PaintEditorOnionSkin oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playTimeNotifier != widget.playTimeNotifier) {
      oldWidget.playTimeNotifier.removeListener(_onPlayTimeChanged);
      widget.playTimeNotifier.addListener(_onPlayTimeChanged);
    }
    _update(_pick());
  }

  @override
  void dispose() {
    widget.playTimeNotifier.removeListener(_onPlayTimeChanged);
    super.dispose();
  }

  List<PaintLayer> _pick() => onionSkinLayers(
    widget.layers,
    widget.playTimeNotifier.value,
    widget.onionSkin,
  );

  /// Shows [sources]; returns whether they differ from the shown ones.
  bool _update(List<PaintLayer> sources) {
    if (listEquals(sources, _sources)) return false;
    final copyManager = LayerCopyManager();
    _sources = sources;
    _frames = [
      for (final layer in sources)
        copyManager.duplicateLayer(
          layer,
          offset: Offset.zero,
          enableCopyId: true,
        ),
    ];
    return true;
  }

  void _onPlayTimeChanged() {
    if (_update(_pick())) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (_frames.isEmpty) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: Opacity(
        opacity: widget.onionSkin.opacity,
        // Without a play time the stack shows the drawings although the
        // position lies outside their time range, at their rest placement.
        child: LayerStack(
          configs: widget.configs,
          layers: _frames,
          transformHelper: widget.transformHelper,
          overlayColor: widget.overlayColor,
          clipBehavior: Clip.none,
        ),
      ),
    );
  }
}
