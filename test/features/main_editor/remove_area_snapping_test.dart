import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/pro_image_editor.dart';

import '../../mock/mock_image.dart';

/// Over the remove area a layer follows the finger alone: it is about to go,
/// not to be lined up.
void main() {
  group('A layer dragged over the remove area', () {
    for (final (smartAlignment, isAppOwned) in [
      (false, false),
      (true, false),
      (false, true),
      (true, true),
    ]) {
      testWidgets('snaps to no helper line there, nor on its way out '
          '(smart alignment: $smartAlignment, drawn by the app: '
          '$isAppOwned)', (tester) async {
        final key = GlobalKey<ProImageEditorState>();
        final appAreaKey = GlobalKey();
        bool isOverAppArea(Offset position) {
          final area = tester.getRect(find.byKey(appAreaKey));
          return isAppOwned && area.contains(position);
        }

        var lineHits = 0;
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
                helperLines: HelperLineConfigs(
                  enableSmartAlignment: smartAlignment,
                  canSnapAt: isAppOwned
                      ? (position) => !isOverAppArea(position)
                      : null,
                ),
                mainEditor: MainEditorConfigs(
                  widgets: MainEditorWidgets(
                    // Lies on the vertical line in the middle of the canvas.
                    removeLayerArea: (removeAreaKey, _, _, _) => Center(
                      child: SizedBox(
                        key: isAppOwned ? appAreaKey : removeAreaKey,
                        width: 200,
                        height: 200,
                      ),
                    ),
                  ),
                ),
              ),
              callbacks: ProImageEditorCallbacks(
                onImageEditingComplete: (Uint8List bytes) async {},
                mainEditorCallbacks: MainEditorCallbacks(
                  helperLines: HelperLinesCallbacks(
                    onLineHit: () => lineHits++,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final state = key.currentState!;
        final other = EmojiLayer(emoji: '😀', offset: const Offset(40, -60));
        final layer = EmojiLayer(
          emoji: '😀',
          offset: const Offset(-160, 20),
          scale: 4,
        );
        for (final added in [other, layer]) {
          state.addLayer(
            added,
            autoCorrectZoomOffset: false,
            autoCorrectZoomScale: false,
          );
        }
        await tester.pumpAndSettle();
        state.layerInteractionManager
          ..clearSelectedLayers()
          ..addSelectedLayer(layer.id);
        await tester.pump();
        Offset offset() => state.activeLayers
            .singleWhere((candidate) => candidate.id == layer.id)
            .offset;

        const slop = Offset(-20, 0);
        final finger = tester.getCenter(find.text('😀').last) + slop;
        final gesture = await tester.startGesture(finger - slop);
        await gesture.moveBy(slop);
        await tester.pump();
        final start = offset();

        var moved = 0.0;
        var isOver = false;
        var wasOver = false;
        while (moved < 320) {
          await gesture.moveBy(const Offset(2, 0));
          await tester.pump();
          moved += 2;
          isOver = isAppOwned
              ? isOverAppArea(finger + Offset(moved, 0))
              : state.layerInteractionManager.hoverRemoveBtn;
          wasOver |= isOver;
          expect(offset().dx, moreOrLessEquals(start.dx + moved));
        }

        expect(wasOver, isTrue);
        expect(isOver, isFalse);
        expect(lineHits, isZero);
        await gesture.up();
        await tester.pumpAndSettle();
      });
    }
  });
}
