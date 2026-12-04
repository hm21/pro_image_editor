// Package imports:
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
// Project imports:
import 'package:pro_image_editor/pro_image_editor.dart';

import '../../mock/mock_image.dart';

/// A `GestureInterceptor` keeps a press from the layer it is in. A layer
/// painted above it, which lets the press through an area that is not hit,
/// still received the press first and got selected.
void main() {
  ProImageEditorConfigs configs({required bool interceptorsClaimPress}) {
    return ProImageEditorConfigs(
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
        selectable: LayerInteractionSelectable.enabled,
        interceptorsClaimPress: interceptorsClaimPress,
      ),
    );
  }

  /// Pumps an editor with a control and, above it, a cover whose left part
  /// is empty and lies over the control. Returns the editor, the ids of the
  /// layers that received a pointer down and a pointer up, and how often the
  /// control was tapped.
  Future<(ProImageEditorState, List<String>, List<String>, ValueNotifier<int>)>
  pumpEditor(
    WidgetTester tester, {
    required bool interceptorsClaimPress,
  }) async {
    final key = GlobalKey<ProImageEditorState>();
    final pressed = <String>[];
    final released = <String>[];
    final taps = ValueNotifier<int>(0);
    await tester.pumpWidget(
      MaterialApp(
        home: ProImageEditor.memory(
          mockMemoryImage,
          key: key,
          configs: configs(interceptorsClaimPress: interceptorsClaimPress),
          callbacks: ProImageEditorCallbacks(
            onImageEditingComplete: (bytes) async {},
            mainEditorCallbacks: MainEditorCallbacks(
              onLayerTapDown: (layer) => pressed.add(layer.id),
              onLayerTapUp: (layer) => released.add(layer.id),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final state = key.currentState!
      ..addLayer(
        WidgetLayer(
          id: 'control',
          widget: GestureInterceptor(
            child: GestureDetector(
              onTap: () => taps.value++,
              child: const ColoredBox(
                key: ValueKey('control'),
                color: Color(0xFF000000),
                child: SizedBox(width: 40, height: 40),
              ),
            ),
          ),
        ),
        autoCorrectZoomOffset: false,
        autoCorrectZoomScale: false,
      )
      ..addLayer(
        WidgetLayer(
          id: 'cover',
          widget: const Padding(
            padding: EdgeInsets.only(left: 120),
            child: ColoredBox(
              key: ValueKey('cover'),
              color: Color(0xFF000000),
              child: SizedBox(width: 40, height: 40),
            ),
          ),
        ),
        autoCorrectZoomOffset: false,
        autoCorrectZoomScale: false,
      );
    await tester.pumpAndSettle();
    state.layerInteractionManager.clearSelectedLayers();
    await tester.pumpAndSettle();
    pressed.clear();
    released.clear();
    return (state, pressed, released, taps);
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(ValueKey(key)).first, warnIfMissed: false);
    await tester.pumpAndSettle();
  }

  testWidgets('by default the layer over an interceptor is still pressed', (
    tester,
  ) async {
    final (state, pressed, _, taps) = await pumpEditor(
      tester,
      interceptorsClaimPress: false,
    );

    await tap(tester, 'control');

    expect(taps.value, 1);
    expect(pressed, ['cover']);
    expect(state.layerInteractionManager.selectedLayerIds, {'cover'});
  });

  testWidgets('interceptorsClaimPress keeps the press from every layer', (
    tester,
  ) async {
    final (state, pressed, _, taps) = await pumpEditor(
      tester,
      interceptorsClaimPress: true,
    );

    await tap(tester, 'control');

    expect(taps.value, 1);
    expect(pressed, isEmpty);
    expect(state.layerInteractionManager.selectedLayerIds, isEmpty);
  });

  testWidgets('interceptorsClaimPress leaves a press beside it alone', (
    tester,
  ) async {
    final (state, pressed, _, taps) = await pumpEditor(
      tester,
      interceptorsClaimPress: true,
    );

    await tap(tester, 'cover');

    expect(taps.value, 0);
    expect(pressed, ['cover']);
    expect(state.layerInteractionManager.selectedLayerIds, {'cover'});
  });

  testWidgets('a layer can be pressed right after a tap on the control', (
    tester,
  ) async {
    final (state, pressed, _, taps) = await pumpEditor(
      tester,
      interceptorsClaimPress: true,
    );

    // The control changes nothing on screen, so no frame would end the block
    // its interceptor set unless the interceptor asks for one.
    await tap(tester, 'control');
    await tap(tester, 'cover');

    expect(taps.value, 1);
    expect(pressed, ['cover']);
    expect(state.layerInteractionManager.selectedLayerIds, {'cover'});
  });

  testWidgets(
    'interceptorsClaimPress keeps a claimed press while another is down',
    (tester) async {
      final (_, pressed, released, _) = await pumpEditor(
        tester,
        interceptorsClaimPress: true,
      );

      final onControl = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('control')).first),
      );
      // The interceptor blocks every pointer event until the next frame.
      await tester.pump();
      final onCover = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('cover')).first),
      );
      await onControl.up();
      await tester.pump();

      expect(pressed, ['cover']);
      expect(released, isEmpty);

      await onCover.up();
      await tester.pumpAndSettle();

      expect(released, ['cover']);
    },
  );
}
