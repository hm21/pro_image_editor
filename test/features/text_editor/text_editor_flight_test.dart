import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/features/text_editor/widgets/rounded_background_text/rounded_background_text_field.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:pro_image_editor/shared/widgets/layer/widgets/layer_widget_text_item.dart';

import '../../mock/mock_image.dart';

void main() {
  const configs = ProImageEditorConfigs(
    progressIndicatorConfigs: ProgressIndicatorConfigs(
      widgets: ProgressIndicatorWidgets(
        circularProgressIndicator: SizedBox.shrink(),
      ),
    ),
    layerInteraction: LayerInteractionConfigs(
      selectable: LayerInteractionSelectable.enabled,
    ),
    imageGeneration: ImageGenerationConfigs(
      enableIsolateGeneration: false,
      enableBackgroundGeneration: false,
    ),
  );

  /// Pumps an editor with [layer] in it.
  ///
  /// When [isEmbedded], it is a page of its own that is scaled to its place,
  /// and the app opens the text editor over it, which keeps the layer selected
  /// and shows the field enlarged.
  Future<ProImageEditorState> pumpEditor(
    WidgetTester tester,
    TextLayer layer, {
    bool isEmbedded = false,
  }) async {
    final key = GlobalKey<ProImageEditorState>();
    final app = GlobalKey<NavigatorState>();

    final editor = ProImageEditor.memory(
      mockMemoryImage,
      key: key,
      configs: configs,
      callbacks: ProImageEditorCallbacks(
        onImageEditingComplete: (Uint8List bytes) async {},
        mainEditorCallbacks: MainEditorCallbacks(
          onEditTextLayer: !isEmbedded
              ? null
              : (layer) => app.currentState!.push<TextLayer>(
                  PageRouteBuilder(
                    opaque: false,
                    pageBuilder: (_, _, _) => TextEditor(
                      layer: layer,
                      heroTag: layer.id,
                      configs: configs,
                      theme: ThemeData(),
                      scaleFactor: 1.25,
                    ),
                  ),
                ),
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: app,
        home: !isEmbedded
            ? editor
            : FittedBox(
                child: SizedBox(
                  width: 400,
                  height: 300,
                  child: Navigator(
                    onGenerateRoute: (_) =>
                        MaterialPageRoute<void>(builder: (_) => editor),
                  ),
                ),
              ),
      ),
    );
    await tester.pumpAndSettle();
    final state = key.currentState!
      ..addLayer(
        layer,
        autoCorrectZoomOffset: false,
        autoCorrectZoomScale: false,
      );
    await tester.pumpAndSettle();
    return state;
  }

  /// The top edge of the text as it shows on the screen.
  Offset topEdge(WidgetTester tester, Finder text) {
    final box = tester.renderObject<RenderBox>(text);
    return box.localToGlobal(Offset(box.size.width, 0)) -
        box.localToGlobal(Offset.zero);
  }

  Offset center(WidgetTester tester, Finder text) {
    final box = tester.renderObject<RenderBox>(text);
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  /// Lets the flight of [text] end and returns its top edge just before.
  Future<Offset> lastOfFlight(WidgetTester tester, Finder text) async {
    var edge = topEdge(tester, text);
    while (tester.hasRunningAnimations && text.evaluate().isNotEmpty) {
      final flying = find.ancestor(of: text, matching: find.byType(Hero));
      if (flying.evaluate().isNotEmpty) break;
      edge = topEdge(tester, text);
      await tester.pump(const Duration(milliseconds: 8));
    }
    await tester.pumpAndSettle();
    return edge;
  }

  group('TextEditor flight', () {
    final field = find.byType(RoundedBackgroundTextField);
    final layerText = find.byType(LayerWidgetTextItem);

    for (final (name, rotation, turn, isEmbedded) in [
      ('a rotated text', 0.6, 0.6, false),
      // The short way around, not almost a whole turn.
      ('a text turned most of the way', 2 * pi - 0.6, -0.6, false),
      ('a selected text in a scaled editor', 0.6, 0.6, true),
    ]) {
      testWidgets('carries $name from its layer to the field and back', (
        tester,
      ) async {
        final editor = await pumpEditor(
          tester,
          TextLayer(
            text: 'Hello',
            rotation: rotation,
            scale: 1.5,
            offset: const Offset(-30, 45),
          ),
          isEmbedded: isEmbedded,
        );
        final restingEdge = topEdge(tester, layerText);
        final restingCenter = center(tester, layerText);
        expect(restingEdge.direction, closeTo(turn, 0.01));

        editor.editTextLayer(editor.activeLayers.single as TextLayer);
        await tester.pump();
        await tester.pump();

        // It leaves as it lies on the image.
        expect(topEdge(tester, layerText).direction, closeTo(turn, 0.02));
        expect(
          topEdge(tester, layerText).distance,
          closeTo(restingEdge.distance, restingEdge.distance * 0.03),
        );
        expect(
          (center(tester, layerText) - restingCenter).distance,
          lessThan(4),
        );

        // It turns upright on the way.
        await tester.pump(const Duration(milliseconds: 80));
        final onTheWay = topEdge(tester, layerText).direction.abs();
        expect(onTheWay, lessThan(0.6));
        expect(onTheWay, greaterThan(0));

        // It arrives as large as it is typed.
        final arriving = await lastOfFlight(tester, layerText);
        final fieldEdge = topEdge(tester, field);
        expect(fieldEdge.direction, closeTo(0, 0.001));
        expect(
          arriving.distance,
          closeTo(fieldEdge.distance, fieldEdge.distance * 0.03),
        );

        tester.state<TextEditorState>(find.byType(TextEditor)).done();
        await tester.pump();
        await tester.pump();

        // It leaves the field upright and as large as it was typed.
        expect(topEdge(tester, layerText).direction, closeTo(0, 0.02));
        expect(
          topEdge(tester, layerText).distance,
          closeTo(fieldEdge.distance, fieldEdge.distance * 0.03),
        );

        final landing = await lastOfFlight(tester, layerText);
        expect(
          landing,
          offsetMoreOrLessEquals(
            restingEdge,
            epsilon: restingEdge.distance * 0.03,
          ),
        );
        expect(
          topEdge(tester, layerText),
          offsetMoreOrLessEquals(restingEdge, epsilon: 0.01),
        );
        expect(
          center(tester, layerText),
          offsetMoreOrLessEquals(restingCenter, epsilon: 0.01),
        );
      });
    }

    testWidgets('opens the keyboard while the text is still on its way', (
      tester,
    ) async {
      final editor = await pumpEditor(tester, TextLayer(text: 'Hello'));

      editor.editTextLayer(editor.activeLayers.single as TextLayer);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final state = tester.state<TextEditorState>(find.byType(TextEditor));
      expect(state.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);

      // The text landing does not close it, and typing goes on.
      tester.testTextInput.enterText('Hello there');
      await tester.pumpAndSettle();
      expect(state.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(find.text('Hello there'), findsOneWidget);

      // It closes as soon as the text leaves the field.
      state.done();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.pumpAndSettle();
      expect((editor.activeLayers.single as TextLayer).text, 'Hello there');
    });
  });
}
