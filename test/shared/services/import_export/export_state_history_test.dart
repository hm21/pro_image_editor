import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:pro_image_editor/core/constants/int_constants.dart';
import 'package:pro_image_editor/core/models/editor_configs/pro_image_editor_configs.dart';
import 'package:pro_image_editor/core/models/history/state_history.dart';
import 'package:pro_image_editor/core/models/layers/layer.dart';
import 'package:pro_image_editor/features/filter_editor/filter_editor.dart';
import 'package:pro_image_editor/shared/services/content_recorder/controllers/content_recorder_controller.dart';
import 'package:pro_image_editor/shared/services/import_export/enums/export_import_enum.dart';
import 'package:pro_image_editor/shared/services/import_export/export_state_history.dart';
import 'package:pro_image_editor/shared/services/import_export/models/export_state_history_configs.dart';
import 'package:pro_image_editor/shared/services/import_export/utils/key_minifier.dart';
import 'package:pro_image_editor/shared/utils/decode_image.dart';

class MockContentRecorderController extends Mock
    implements ContentRecorderController {}

class MockBuildContext extends Mock implements BuildContext {}

/// Answers each capture with the next of [results], after [onCapture] ran.
class FakeContentRecorderController extends Fake
    implements ContentRecorderController {
  FakeContentRecorderController({
    required this.results,
    this.onCapture,
    this.waitFor,
  });

  final List<Uint8List?> results;
  final Future<void>? waitFor;
  final VoidCallback? onCapture;
  int captures = 0;

  @override
  Future<Uint8List?> captureWidget(
    Widget widget, {
    required ImageInfos imageInfos,
    Size? targetSize,
    OutputFormat? outputFormat,
  }) async {
    await waitFor;
    onCapture?.call();
    return results[captures++];
  }
}

class DummyLayer extends Layer {
  DummyLayer(String id) : super(id: id, scale: 1.0);

  @override
  Map<String, dynamic> toMap({
    int maxDecimalPlaces = kMaxSafeDecimalPlaces,
    bool enableMinify = false,
  }) => {'id': id, 'scale': scale};

  @override
  Map<String, dynamic> toMapFromReference(
    Layer reference, {
    int maxDecimalPlaces = kMaxSafeDecimalPlaces,
    bool enableMinify = false,
  }) => toMap();
}

void main() {
  group('ExportStateHistory', () {
    late ProImageEditorConfigs editorConfigs;
    late List<EditorStateHistory> stateHistory;
    late ImageInfos imageInfos;
    late int editorPosition;
    late MockContentRecorderController contentRecorderCtrl;
    late MockBuildContext context;

    setUp(() {
      editorConfigs = const ProImageEditorConfigs();
      stateHistory = [
        EditorStateHistory(
          blur: null,
          layers: [],
          transformConfigs: null,
          tuneAdjustments: [],
        ),
        EditorStateHistory(
          blur: 2.0,
          filters: [
            FilterState(
              name: 'filter',
              matrices: presetFiltersList.first.filters,
            ),
          ],
          layers: [DummyLayer('layer1')],
          transformConfigs: null,
        ),
      ];
      imageInfos = const ImageInfos(
        rawSize: Size(100, 200),
        originalRenderedSize: Size(50, 100),
        renderedSize: Size(100, 200),
        cropRectSize: Size(100, 200),
        pixelRatio: 1,
        isRotated: false,
      );
      editorPosition = 1;
      contentRecorderCtrl = MockContentRecorderController();
      context = MockBuildContext();
    });

    test('toJson returns valid JSON string', () async {
      final exporter = ExportStateHistory(
        editorConfigs: editorConfigs,
        stateHistory: stateHistory,
        imageInfos: imageInfos,
        editorPosition: editorPosition,
        contentRecorderCtrl: contentRecorderCtrl,
        context: context,
        configs: const ExportEditorConfigs(enableMinify: false),
      );
      final json = await exporter.toJson();
      expect(json, isA<String>());
      expect(json, contains('version'));
    });

    test('toMap returns correct structure', () async {
      final exporter = ExportStateHistory(
        editorConfigs: editorConfigs,
        stateHistory: stateHistory,
        imageInfos: imageInfos,
        editorPosition: editorPosition,
        contentRecorderCtrl: contentRecorderCtrl,
        context: context,
        configs: const ExportEditorConfigs(enableMinify: false),
      );
      final map = await exporter.toMap();
      expect(map, isA<Map<String, dynamic>>());
      expect(map.containsKey('version'), isTrue);
      expect(map.containsKey('history'), isTrue);
      expect(map['imgSize'], isA<Map<dynamic, dynamic>>());
      expect(map['lastRenderedImgSize'], isA<Map<dynamic, dynamic>>());
    });

    test('toMap respects ExportHistorySpan.current', () async {
      final exporter = ExportStateHistory(
        editorConfigs: editorConfigs,
        stateHistory: stateHistory,
        imageInfos: imageInfos,
        editorPosition: editorPosition,
        contentRecorderCtrl: contentRecorderCtrl,
        context: context,
        configs: const ExportEditorConfigs(
          historySpan: ExportHistorySpan.current,
          enableMinify: false,
        ),
      );
      final map = await exporter.toMap();
      expect(map['position'], 0);
      expect((map['history'] as List).length, 1);
    });

    test('toMap respects ExportHistorySpan.all', () async {
      final exporter = ExportStateHistory(
        editorConfigs: editorConfigs,
        stateHistory: stateHistory,
        imageInfos: imageInfos,
        editorPosition: editorPosition,
        contentRecorderCtrl: contentRecorderCtrl,
        context: context,
        configs: const ExportEditorConfigs(
          historySpan: ExportHistorySpan.all,
          enableMinify: false,
        ),
      );
      final map = await exporter.toMap();
      expect((map['history'] as List).length, stateHistory.length - 1);
    });

    test('toMap with minify enabled', () async {
      final exporter = ExportStateHistory(
        editorConfigs: editorConfigs,
        stateHistory: stateHistory,
        imageInfos: imageInfos,
        editorPosition: editorPosition,
        contentRecorderCtrl: contentRecorderCtrl,
        context: context,
        configs: const ExportEditorConfigs(enableMinify: true),
      );
      final map = await exporter.toMap();
      final minifier = EditorKeyMinifier(enableMinify: true);

      expect(map.containsKey(minifier.convertMainKey('minify')), isTrue);
      expect(map.containsKey(minifier.convertMainKey('version')), isTrue);
      expect(map.containsKey(minifier.convertMainKey('history')), isTrue);
    });

    group('with widget layers that are captured', () {
      Future<BuildContext> pumpContext(WidgetTester tester) async {
        await tester.pumpWidget(const SizedBox());
        return tester.element(find.byType(SizedBox));
      }

      ExportStateHistory exporterOf(
        BuildContext context,
        List<Layer> layers,
        ContentRecorderController recorder, {
        ({ImageInfos imageInfos, Size editorBodySize}) Function()? readLayout,
      }) {
        return ExportStateHistory(
          editorConfigs: editorConfigs,
          stateHistory: [
            EditorStateHistory(),
            EditorStateHistory(layers: layers),
          ],
          imageInfos: imageInfos,
          editorPosition: 1,
          contentRecorderCtrl: recorder,
          context: context,
          configs: const ExportEditorConfigs(enableMinify: false),
          readLayout: readLayout,
        );
      }

      testWidgets('toMap exports the layers and sizes it started with', (
        tester,
      ) async {
        final layers = [
          WidgetLayer(id: 'first', widget: const SizedBox()),
          WidgetLayer(id: 'second', widget: const SizedBox()),
          TextLayer(id: 'text', text: 'caption'),
        ];
        var size = const Size(50, 100);
        // The editor is resized while the widgets are captured.
        final recorder = FakeContentRecorderController(
          results: [Uint8List(1), Uint8List(1)],
          onCapture: () {
            size *= 2;
            for (final layer in layers) {
              layer.scale *= 2;
            }
          },
        );
        final map = await exporterOf(
          await pumpContext(tester),
          layers,
          recorder,
          readLayout: () => (
            imageInfos: imageInfos.copyWith(originalRenderedSize: size),
            editorBodySize: size,
          ),
        ).toMap();

        expect(recorder.captures, 2);
        expect(size, const Size(200, 400));
        const exported = {'width': 50.0, 'height': 100.0};
        expect(map['lastRenderedImgSize'], exported);
        expect(map['editorBodySize'], exported);
        final references = map['references'] as Map<String, dynamic>;
        expect(references, hasLength(3));
        for (final reference in references.values) {
          expect((reference as Map<String, dynamic>)['scale'], 1);
        }
      });

      testWidgets('toMap points each layer to its own record', (tester) async {
        final records = [Uint8List(1), Uint8List(2)];
        final map = await exporterOf(
          await pumpContext(tester),
          [
            WidgetLayer(id: 'a', widget: const SizedBox()),
            WidgetLayer(id: 'failed', widget: const SizedBox()),
            WidgetLayer(id: 'b', widget: const SizedBox()),
          ],
          FakeContentRecorderController(
            results: [records.first, null, records.last],
          ),
        ).toMap();

        expect(map['widgetRecords'], records);
        final references = (map['references'] as Map<String, dynamic>).values
            .cast<Map<String, dynamic>>()
            .toList();
        expect(references.map((el) => el['recordPosition']), [0, null, 1]);
        expect(references[1].containsKey('recordPosition'), isFalse);
      });

      testWidgets('toMap throws when the editor closes during a capture', (
        tester,
      ) async {
        final context = await pumpContext(tester);
        final firstCapture = Completer<void>();
        final recorder = FakeContentRecorderController(
          results: [Uint8List(1), Uint8List(1)],
          waitFor: firstCapture.future,
        );
        final expectation = expectLater(
          exporterOf(context, [
            WidgetLayer(id: 'a', widget: const SizedBox()),
            WidgetLayer(id: 'b', widget: const SizedBox()),
          ], recorder).toMap(),
          throwsStateError,
        );
        await tester.pumpWidget(const Placeholder());
        firstCapture.complete();
        await expectation;
        // Starting the second capture would wait for a frame that never comes.
        expect(recorder.captures, 1);
      });
    });
  });
}
