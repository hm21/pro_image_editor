import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/core/models/transform_helper.dart';
import 'package:pro_image_editor/features/crop_rotate_editor/widgets/crop_layer_painter.dart';
import 'package:pro_image_editor/features/paint_editor/models/eraser_model.dart';
import 'package:pro_image_editor/features/paint_editor/widgets/paint_editor_onion_skin.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:pro_image_editor/shared/widgets/layer/layer_stack.dart';

void main() {
  const frame = Duration(milliseconds: 100);

  PaintLayer drawing({List<ErasedOffset> erased = const []}) {
    return PaintLayer(
      id: 'frame-0',
      item: PaintedModel(
        mode: PaintMode.freeStyle,
        offsets: const [Offset.zero, Offset(10, 10)],
        erasedOffsets: [...erased],
        color: Colors.red,
        strokeWidth: 4,
        opacity: 1,
      ),
      rawSize: const Size(10, 10),
      opacity: 1,
      startTime: Duration.zero,
      endTime: frame,
    );
  }

  Future<void> pumpOnionSkin(
    WidgetTester tester,
    List<Layer> layers,
    ValueNotifier<Duration> playTime,
  ) {
    return tester.pumpWidget(
      MaterialApp(
        home: PaintEditorOnionSkin(
          configs: const ProImageEditorConfigs(),
          onionSkin: const OnionSkinConfigs(enabled: true),
          layers: layers,
          playTimeNotifier: playTime,
          transformHelper: const TransformHelper(
            mainBodySize: Size(400, 400),
            mainImageSize: Size(400, 400),
            editorBodySize: Size(400, 400),
          ),
          overlayColor: Colors.black,
        ),
      ),
    );
  }

  List<Layer> shownLayers(WidgetTester tester) =>
      tester.widget<LayerStack>(find.byType(LayerStack)).layers;

  testWidgets('shows a drawing again when its strokes change under its id', (
    tester,
  ) async {
    final playTime = ValueNotifier(frame);
    addTearDown(playTime.dispose);
    await pumpOnionSkin(tester, [drawing()], playTime);
    expect(shownLayers(tester), hasLength(1));

    // Undoing an erase brings back an earlier state of the same layer.
    const spot = ErasedOffset(offset: Offset(5, 5), radius: 3);
    await pumpOnionSkin(tester, [
      drawing(erased: [spot]),
    ], playTime);

    final shown = shownLayers(tester).single as PaintLayer;
    expect(shown.item.erasedOffsets, hasLength(1));
  });

  testWidgets('leaves the area outside the image to the layer stack above', (
    tester,
  ) async {
    final playTime = ValueNotifier(frame);
    addTearDown(playTime.dispose);
    await pumpOnionSkin(tester, [drawing()], playTime);

    final cropPainters = tester
        .widgetList<CustomPaint>(
          find.descendant(
            of: find.byType(PaintEditorOnionSkin),
            matching: find.byType(CustomPaint),
          ),
        )
        .where((paint) => paint.foregroundPainter is CropLayerPainter);
    expect(cropPainters, isEmpty);
  });
}
