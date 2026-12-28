import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/core/models/custom_widgets/utils/custom_widgets_typedef.dart';
import 'package:pro_image_editor/pro_image_editor.dart';

import '../../mock/mock_image.dart';

void main() {
  group('LayerInteractionWidgets.layerBuilder', () {
    /// Shows an editor whose layer paints with [painter].
    Future<WidgetLayer> pumpEditor(
      WidgetTester tester, {
      required LayerWrapperBuilder? layerBuilder,
      CustomPainter? painter,
    }) async {
      final key = GlobalKey<ProImageEditorState>();
      await tester.pumpWidget(
        MaterialApp(
          home: ProImageEditor.memory(
            mockMemoryImage,
            key: key,
            configs: ProImageEditorConfigs(
              progressIndicatorConfigs: const ProgressIndicatorConfigs(
                widgets: ProgressIndicatorWidgets(
                  circularProgressIndicator: SizedBox.shrink(),
                ),
              ),
              imageGeneration: const ImageGenerationConfigs(
                enableIsolateGeneration: false,
                enableBackgroundGeneration: false,
              ),
              layerInteraction: LayerInteractionConfigs(
                widgets: LayerInteractionWidgets(layerBuilder: layerBuilder),
              ),
            ),
            callbacks: ProImageEditorCallbacks(
              onImageEditingComplete: (Uint8List bytes) async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final layer = WidgetLayer(
        widget: CustomPaint(painter: painter, size: const Size.square(80)),
      );
      key.currentState!.addLayer(
        layer,
        autoCorrectZoomOffset: false,
        autoCorrectZoomScale: false,
      );
      await tester.pumpAndSettle();
      return layer;
    }

    testWidgets('leaves the picture of a layer as it is', (tester) async {
      final painter = _CountingPainter();
      Future<Size> captured(WidgetLayer layer) async {
        final bytes = (await tester.runAsync(
          () => layer.captureAsPng(pixelRatio: 1),
        ))!;
        final image = (await tester.runAsync(
          () => decodeImageFromList(bytes),
        ))!;
        final size = Size(image.width.toDouble(), image.height.toDouble());
        image.dispose();
        return size;
      }

      final plain = await captured(
        await pumpEditor(tester, layerBuilder: null, painter: painter),
      );
      await tester.pumpWidget(const SizedBox());

      final wrapped = await pumpEditor(
        tester,
        layerBuilder: (_, _, child) => Transform.scale(
          scale: 0.5,
          alignment: Alignment.topLeft,
          child: child,
        ),
        painter: painter,
      );
      expect(await captured(wrapped), plain);
    });

    testWidgets('scales a layer without painting it again', (tester) async {
      final scale = ValueNotifier(1.0);
      addTearDown(scale.dispose);
      final painter = _CountingPainter();
      final layer = await pumpEditor(
        tester,
        layerBuilder: (_, _, child) => ValueListenableBuilder<double>(
          valueListenable: scale,
          child: child,
          builder: (_, value, child) => Transform.scale(
            scale: value,
            alignment: Alignment.topLeft,
            child: child,
          ),
        ),
        painter: painter,
      );
      double width() => tester.getRect(find.byKey(layer.keyInternalSize)).width;
      final fullWidth = width();
      final paints = painter.paints;
      expect(paints, isPositive);

      scale.value = 0.5;
      await tester.pump();

      expect(width(), moreOrLessEquals(fullWidth / 2));
      expect(painter.paints, paints);
    });

    test('is replaced by copyWith and kept by one that leaves it out', () {
      Widget first(BuildContext _, Layer _, Widget child) => child;
      Widget second(BuildContext _, Layer _, Widget child) => child;
      final widgets = LayerInteractionWidgets(layerBuilder: first);

      expect(widgets.copyWith().layerBuilder, same(first));
      expect(widgets.copyWith(layerBuilder: second).layerBuilder, same(second));
    });
  });
}

class _CountingPainter extends CustomPainter {
  int paints = 0;

  @override
  void paint(Canvas canvas, Size size) {
    paints++;
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.green);
  }

  @override
  bool shouldRepaint(_CountingPainter oldDelegate) => false;
}
