import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:pro_image_editor/shared/services/content_recorder/controllers/content_recorder_controller.dart';
import 'package:pro_image_editor/shared/services/import_export/export_state_history.dart';

class _MockContentRecorderController extends Mock
    implements ContentRecorderController {}

class _MockBuildContext extends Mock implements BuildContext {}

/// The layers of every history step have to come back from the exported JSON
/// the way they were.
void main() {
  for (final enableMinify in [false, true]) {
    /// Exports one history step per layer and returns the imported layers.
    Future<List<Layer>> exportAndImport(List<Layer> steps) async {
      final exporter = ExportStateHistory(
        editorConfigs: const ProImageEditorConfigs(),
        stateHistory: [
          EditorStateHistory(),
          for (final layer in steps) EditorStateHistory(layers: [layer]),
        ],
        imageInfos: const ImageInfos(
          rawSize: Size(100, 200),
          originalRenderedSize: Size(100, 200),
          renderedSize: Size(100, 200),
          cropRectSize: Size(100, 200),
          pixelRatio: 1,
          isRotated: false,
        ),
        editorPosition: steps.length,
        contentRecorderCtrl: _MockContentRecorderController(),
        context: _MockBuildContext(),
        configs: ExportEditorConfigs(enableMinify: enableMinify),
      );
      final imported = ImportStateHistory.fromJson(await exporter.toJson());
      return [for (final step in imported.stateHistory) step.layers.single];
    }

    group('export and import (minified: $enableMinify)', () {
      test('keeps an alignment that a later step changed', () async {
        final layer = TextLayer(id: 'text', text: 'One\nTwo three');

        final imported = await exportAndImport([
          layer,
          layer.copyWith(align: TextAlign.center),
          layer.copyWith(align: TextAlign.right),
        ]);

        expect(imported.map((layer) => (layer as TextLayer).align), [
          TextAlign.left,
          TextAlign.center,
          TextAlign.right,
        ]);
      });

      for (final layer in [
        TextLayer(text: 'Hi'),
        EmojiLayer(emoji: '🙂'),
        PaintLayer(
          item: PaintedModel(
            mode: PaintMode.line,
            offsets: const [Offset.zero, Offset(10, 10)],
            erasedOffsets: [],
            color: const Color(0xFF00897B),
            strokeWidth: 6,
            opacity: 1,
          ),
          rawSize: const Size(20, 20),
          opacity: 1,
        ),
        WidgetLayer(
          widget: const SizedBox(),
          exportConfigs: const WidgetLayerExportConfigs(
            assetPath: 'sticker.png',
          ),
        ),
      ]) {
        test('keeps the fade curves of a ${layer.runtimeType}', () async {
          layer
            ..enterDuration = const Duration(milliseconds: 500)
            ..exitDuration = const Duration(milliseconds: 300)
            ..enterCurve = Curves.bounceOut
            ..exitCurve = Curves.easeInCubic;

          final imported = (await exportAndImport([layer])).single;

          expect(imported.enterDuration, layer.enterDuration);
          expect(imported.exitDuration, layer.exitDuration);
          expect(imported.enterCurve, layer.enterCurve);
          expect(imported.exitCurve, layer.exitCurve);
        });
      }

      test('keeps box constraints without a maximum', () async {
        const constraints = [
          BoxConstraints(maxWidth: 300),
          BoxConstraints(minWidth: 50, maxHeight: 80),
          BoxConstraints(minWidth: 50, maxWidth: 300, maxHeight: 80),
        ];

        final imported = await exportAndImport([
          for (final item in constraints)
            EmojiLayer(id: 'emoji', emoji: '🙂', boxConstraints: item),
        ]);

        expect(imported.map((layer) => layer.boxConstraints), constraints);
      });

      test(
        'drops fade curves and box constraints that a later step removed',
        () async {
          final imported = await exportAndImport([
            EmojiLayer(
              id: 'emoji',
              emoji: '🙂',
              enterCurve: Curves.bounceOut,
              exitCurve: Curves.easeInCubic,
              boxConstraints: const BoxConstraints(maxWidth: 300),
            ),
            EmojiLayer(id: 'emoji', emoji: '🙂'),
          ]);

          expect(imported.last.enterCurve, isNull);
          expect(imported.last.exitCurve, isNull);
          expect(imported.last.boxConstraints, isNull);
        },
      );
    });
  }
}
