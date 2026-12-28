import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/core/models/custom_widgets/utils/custom_widgets_typedef.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:pro_image_editor/shared/services/content_recorder/widgets/content_recorder.dart';
import 'package:pro_image_editor/shared/widgets/layer/interaction_helper/layer_interaction_helper_widget.dart';
import 'package:pro_image_editor/shared/widgets/layer/layer_widget.dart';

import '../../mock/mock_image.dart';

void main() {
  group('LayerInteractionWidgets.layerBuilder', () {
    const color = Color(0xFF12AB34);

    Future<(ProImageEditorState, WidgetLayer)> pumpEditor(
      WidgetTester tester,
      LayerWrapperBuilder? layerBuilder,
    ) async {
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
        widget: const SizedBox.square(
          dimension: 80,
          child: ColoredBox(color: color),
        ),
      );
      key.currentState!.addLayer(
        layer,
        autoCorrectZoomOffset: false,
        autoCorrectZoomScale: false,
      );
      await tester.pumpAndSettle();
      return (key.currentState!, layer);
    }

    /// How many pixels of the layer a picture of the whole canvas shows.
    Future<int> capturedPixels(
      WidgetTester tester,
      ProImageEditorState state,
    ) async {
      final recorder = ContentRecorder.maybeControllerOf(
        tester.element(find.byType(LayerWidget)),
      )!;
      final body = state.sizesManager.bodySize;
      return (await tester.runAsync(() async {
        final capture = recorder.getRawRenderedImage(
          imageInfos: ImageInfos(
            rawSize: body,
            renderedSize: body,
            originalRenderedSize: body,
            cropRectSize: body,
            pixelRatio: 1,
            isRotated: false,
          ),
        );
        await tester.pump();
        final image = (await capture)!;
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        final pixels = data!.buffer.asUint8List();
        var count = 0;
        for (var i = 0; i < pixels.length; i += 4) {
          if (pixels[i] == 0x12 &&
              pixels[i + 1] == 0xAB &&
              pixels[i + 2] == 0x34) {
            count++;
          }
        }
        return count;
      }))!;
    }

    testWidgets('is left out of a picture of the canvas', (tester) async {
      final (plainState, _) = await pumpEditor(tester, null);
      final plain = await capturedPixels(tester, plainState);
      expect(plain, isPositive);
      await tester.pumpWidget(const SizedBox());

      final (state, layer) = await pumpEditor(
        tester,
        (_, _, child) => Transform.scale(
          scale: 0.5,
          alignment: Alignment.topLeft,
          child: child,
        ),
      );
      double shownWidth() =>
          tester.getRect(find.byKey(layer.keyInternalSize)).width;
      final shown = shownWidth();

      expect(await capturedPixels(tester, state), plain);

      // The canvas itself shows the wrapper again.
      await tester.pumpAndSettle();
      expect(shownWidth(), shown);
    });

    testWidgets('keeps the state of a layer as its wrapper comes and goes', (
      tester,
    ) async {
      var isWrapped = false;
      final (_, layer) = await pumpEditor(
        tester,
        (_, _, child) => isWrapped
            ? Transform.scale(
                scale: 0.5,
                alignment: Alignment.topLeft,
                child: child,
              )
            : child,
      );
      final content = find.byType(LayerInteractionHelperWidget);
      final before = tester.state(content);
      final width = tester.getRect(find.byKey(layer.keyInternalSize)).width;

      isWrapped = true;
      (tester.element(find.byType(LayerWidget)) as StatefulElement)
          .markNeedsBuild();
      await tester.pump();

      expect(
        tester.getRect(find.byKey(layer.keyInternalSize)).width,
        moreOrLessEquals(width / 2),
      );
      expect(tester.state(content), same(before));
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
