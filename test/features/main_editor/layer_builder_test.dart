import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show OffsetLayer;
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

    Future<int> countPixels(ui.Image image) async {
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
        return countPixels(image);
      }))!;
    }

    /// How many logical pixels of the layer the screen shows.
    Future<int> shownPixels(WidgetTester tester) async {
      final view = tester.binding.renderViews.single;
      // The root layer holds the frame as it goes to the screen.
      // ignore: invalid_use_of_protected_member
      final layer = view.debugLayer! as OffsetLayer;
      final pixels = (await tester.runAsync(
        () async => countPixels(await layer.toImage(view.paintBounds)),
      ))!;
      final ratio = tester.view.devicePixelRatio;
      return pixels ~/ (ratio * ratio);
    }

    for (final (name, wrapper) in <(String, LayerWrapperBuilder)>[
      (
        'that shrinks the layer',
        (_, _, child) => Transform.scale(
          scale: 0.5,
          alignment: Alignment.topLeft,
          child: child,
        ),
      ),
      (
        'with a repaint boundary',
        (_, _, child) => Transform.scale(
          scale: 0.5,
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            child: Padding(padding: .zero, child: child),
          ),
        ),
      ),
      (
        'that hides the layer',
        (_, _, child) => Opacity(opacity: 0, child: child),
      ),
    ]) {
      testWidgets('is left out of a picture of the canvas, $name', (
        tester,
      ) async {
        final (plainState, _) = await pumpEditor(tester, null);
        final plain = await capturedPixels(tester, plainState);
        expect(plain, isPositive);
        await tester.pumpWidget(const SizedBox());

        final (state, _) = await pumpEditor(tester, wrapper);
        final content = tester.state(find.byType(LayerInteractionHelperWidget));
        final shown = await shownPixels(tester);
        expect(shown, lessThan(plain));

        expect(await capturedPixels(tester, state), plain);

        // The canvas itself shows the wrapper again, around the same layer.
        await tester.pumpAndSettle();
        expect(await shownPixels(tester), shown);
        expect(
          tester.state(find.byType(LayerInteractionHelperWidget)),
          same(content),
        );
      });
    }

    test('is replaced by copyWith and kept by one that leaves it out', () {
      Widget first(BuildContext _, Layer _, Widget child) => child;
      Widget second(BuildContext _, Layer _, Widget child) => child;
      final widgets = LayerInteractionWidgets(layerBuilder: first);

      expect(widgets.copyWith().layerBuilder, same(first));
      expect(widgets.copyWith(layerBuilder: second).layerBuilder, same(second));
    });
  });
}
