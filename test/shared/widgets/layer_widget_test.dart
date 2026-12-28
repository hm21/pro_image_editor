// Flutter imports:
// Package imports:
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
// Project imports:
import 'package:pro_image_editor/core/models/custom_widgets/utils/custom_widgets_typedef.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:pro_image_editor/shared/widgets/layer/layer_widget.dart';

void main() {
  testWidgets('LayerWidget test', (WidgetTester tester) async {
    // Create a mock layer for testing.
    final layer = TextLayer(
      text: 'Test Text',
      color: Colors.white,
      background: Colors.blue,
      offset: const Offset(10, 10),
      align: TextAlign.center,
      flipX: false,
      flipY: false,
      rotation: 0.0,
      scale: 1.0,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              LayerWidget(
                editorBodySize: const Size(250, 250),
                layer: layer,
                configs: const ProImageEditorConfigs(),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(LayerWidget), findsOneWidget);

    await tester.tapAt(const Offset(11, 11));
  });

  testWidgets('wraps a layer with the layerBuilder around its center', (
    tester,
  ) async {
    final layer = TextLayer(text: 'Test Text', offset: const Offset(10, 20));
    Layer? wrapped;

    Future<Rect> pumpLayer(LayerWrapperBuilder? layerBuilder) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                LayerWidget(
                  editorBodySize: const Size(250, 250),
                  layer: layer,
                  configs: ProImageEditorConfigs(
                    layerInteraction: LayerInteractionConfigs(
                      widgets: LayerInteractionWidgets(
                        layerBuilder: layerBuilder,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      return tester.getRect(find.byKey(layer.keyInternalSize));
    }

    final plain = await pumpLayer(null);
    final halved = await pumpLayer((_, layer, child) {
      wrapped = layer;
      return Transform.scale(
        scale: 0.5,
        alignment: Alignment.topLeft,
        child: child,
      );
    });

    expect(wrapped, same(layer));
    expect(halved.center, offsetMoreOrLessEquals(plain.center));
    expect(halved.width, moreOrLessEquals(plain.width / 2));
    // The layer itself is as large as before.
    expect(layer.renderSize!.width, moreOrLessEquals(plain.width));
  });
}
