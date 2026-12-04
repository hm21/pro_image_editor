import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/features/paint_editor/widgets/paint_editor_onion_skin.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:pro_image_editor/shared/widgets/layer/layer_stack.dart';

/// Drawing a hand-drawn animation frame by frame: each stroke shows over
/// the time range of the frame it was drawn on, and the onion skin shows the
/// frame before the video position faintly.
void main() {
  const frameLength = Duration(milliseconds: 100);

  Future<(ProImageEditorState, ProVideoController)> pumpVideoEditor(
    WidgetTester tester, {
    OnionSkinConfigs onionSkin = const OnionSkinConfigs(enabled: true),
  }) async {
    final key = GlobalKey<ProImageEditorState>();
    const videoKey = ValueKey('video');
    final controller = ProVideoController(
      videoPlayer: const SizedBox.expand(key: videoKey),
      videoDuration: const Duration(seconds: 15),
      initialResolution: const Size(108, 192),
      fileSize: 1,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ProImageEditor.video(
          controller,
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
            paintEditor: PaintEditorConfigs(
              mergeNewLayersOnDone: true,
              onionSkin: onionSkin,
            ),
          ),
          callbacks: const ProImageEditorCallbacks(),
        ),
      ),
    );
    // The video canvas waits for a real image encode and decode, which fake
    // async never completes.
    await tester.runAsync(() async {
      for (var i = 0; i < 100 && find.byKey(videoKey).evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump();
      }
    });
    expect(find.byKey(videoKey), findsOneWidget);
    return (key.currentState!, controller);
  }

  /// Opens the paint editor; the video editor never settles.
  Future<PaintEditorState> openPaintEditor(
    WidgetTester tester,
    ProImageEditorState state,
  ) async {
    state.openPaintEditor();
    await tester.pump(const Duration(seconds: 1));
    return state.paintEditor.currentState!;
  }

  PaintedModel stroke(Offset start) {
    return PaintedModel(
      mode: PaintMode.freeStyle,
      offsets: [start, start + const Offset(20, 20)],
      erasedOffsets: [],
      color: Colors.red,
      strokeWidth: 4,
      opacity: 1,
    );
  }

  /// The ids of the drawings the onion skin shows.
  List<String> onionSkinIds(WidgetTester tester) {
    final stack = find.descendant(
      of: find.byType(PaintEditorOnionSkin),
      matching: find.byType(LayerStack),
    );
    if (stack.evaluate().isEmpty) return const [];
    return [
      for (final layer in tester.widget<LayerStack>(stack).layers) layer.id,
    ];
  }

  /// Opens the paint editor on [state] and draws [strokes] on each frame,
  /// one frame after the other, then closes it.
  Future<void> drawFrames(
    WidgetTester tester,
    ProImageEditorState state,
    ProVideoController controller,
    List<List<Offset>> strokes,
  ) async {
    final paintEditor = await openPaintEditor(tester, state);
    for (var i = 0; i < strokes.length; i++) {
      paintEditor.setDrawingTimeRange(
        startTime: frameLength * i,
        endTime: frameLength * (i + 1),
      );
      controller.setPlayTime(frameLength * i);
      for (final start in strokes[i]) {
        paintEditor.addPainting(stroke(start));
      }
    }
    paintEditor.done();
    await tester.pump(const Duration(seconds: 1));
  }

  group('PaintEditorState.setDrawingTimeRange', () {
    testWidgets('shows a stroke over the time range it was drawn with', (
      tester,
    ) async {
      final (state, _) = await pumpVideoEditor(tester);
      final paintEditor = await openPaintEditor(tester, state)
        ..setDrawingTimeRange(startTime: frameLength, endTime: frameLength * 2)
        ..addPainting(stroke(const Offset(10, 10)))
        ..setDrawingTimeRange()
        ..addPainting(stroke(const Offset(60, 10)));

      expect(
        paintEditor.activeHistory.layers.map(
          (layer) => (layer.startTime, layer.endTime),
        ),
        [(frameLength, frameLength * 2), (null, null)],
      );
    });

    testWidgets('returns the strokes of every frame as one drawing per '
        'frame', (tester) async {
      final (state, controller) = await pumpVideoEditor(tester);
      await drawFrames(tester, state, controller, [
        [const Offset(10, 10), const Offset(60, 10)],
        [const Offset(20, 40)],
      ]);

      final layers = state.activeLayers.cast<PaintLayer>();
      expect(layers.map((layer) => layer.items.length), [2, 1]);
      expect(layers.map((layer) => (layer.startTime, layer.endTime)), [
        (Duration.zero, frameLength),
        (frameLength, frameLength * 2),
      ]);
    });

    testWidgets('adds a stroke drawn after going back to its frame', (
      tester,
    ) async {
      final (state, _) = await pumpVideoEditor(tester);
      final paintEditor = await openPaintEditor(tester, state);
      for (final (frame, start) in [
        (0, const Offset(10, 10)),
        (1, const Offset(20, 40)),
        (0, const Offset(60, 10)),
      ]) {
        paintEditor
          ..setDrawingTimeRange(
            startTime: frameLength * frame,
            endTime: frameLength * (frame + 1),
          )
          ..addPainting(stroke(start));
      }
      paintEditor.done();
      await tester.pump(const Duration(seconds: 1));

      final layers = state.activeLayers.cast<PaintLayer>();
      expect(layers.map((layer) => (layer.startTime, layer.items.length)), [
        (frameLength, 1),
        (Duration.zero, 2),
      ]);
    });
  });

  group('PaintEditorState.setOnionSkin', () {
    testWidgets('shows the previous frame once the editor turns it on', (
      tester,
    ) async {
      final (state, controller) = await pumpVideoEditor(
        tester,
        onionSkin: const OnionSkinConfigs(),
      );
      final paintEditor = await openPaintEditor(tester, state)
        ..setDrawingTimeRange(startTime: Duration.zero, endTime: frameLength)
        ..addPainting(stroke(const Offset(10, 10)));
      final frame = paintEditor.activeHistory.layers.single;
      controller.setPlayTime(frameLength);
      await tester.pump();
      expect(find.byType(PaintEditorOnionSkin), findsNothing);

      paintEditor.setOnionSkin(const OnionSkinConfigs(enabled: true));
      await tester.pump();

      expect(onionSkinIds(tester), [frame.id]);
    });
  });

  group('PaintEditorConfigs.onionSkin', () {
    testWidgets('shows the frame before the position faintly', (tester) async {
      final (state, controller) = await pumpVideoEditor(tester);
      final paintEditor = await openPaintEditor(tester, state)
        ..setDrawingTimeRange(startTime: Duration.zero, endTime: frameLength)
        ..addPainting(stroke(const Offset(10, 10)));
      final frame = paintEditor.activeHistory.layers.single;
      await tester.pump();
      expect(onionSkinIds(tester), isEmpty);

      controller.setPlayTime(frameLength);
      await tester.pump();

      expect(onionSkinIds(tester), [frame.id]);
      expect(
        tester
            .widget<Opacity>(
              find.descendant(
                of: find.byType(PaintEditorOnionSkin),
                matching: find.byType(Opacity),
              ),
            )
            .opacity,
        0.3,
      );
    });

    testWidgets('opens and closes the editor while the onion skin shows', (
      tester,
    ) async {
      final (state, controller) = await pumpVideoEditor(tester);
      await drawFrames(tester, state, controller, [
        [const Offset(10, 10)],
      ]);
      controller.setPlayTime(frameLength);
      await tester.pump();

      Future<void> settleRoute() async {
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      // The copies keep the ids that tag the heroes of the drawings.
      state.openPaintEditor();
      await settleRoute();
      expect(onionSkinIds(tester), hasLength(1));
      state.paintEditor.currentState!.close();
      await settleRoute();

      expect(tester.takeException(), isNull);
    });

    testWidgets('shows nothing while disabled', (tester) async {
      final (state, controller) = await pumpVideoEditor(
        tester,
        onionSkin: const OnionSkinConfigs(),
      );
      final paintEditor = await openPaintEditor(tester, state)
        ..setDrawingTimeRange(startTime: Duration.zero, endTime: frameLength)
        ..addPainting(stroke(const Offset(10, 10)));
      controller.setPlayTime(frameLength);
      await tester.pump();

      expect(paintEditor.activeHistory.layers, hasLength(1));
      expect(find.byType(PaintEditorOnionSkin), findsNothing);
    });
  });
}
