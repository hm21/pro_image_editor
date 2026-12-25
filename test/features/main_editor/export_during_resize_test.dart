// Fail fast: a hang in the editor would otherwise sit out the 10 min default.
@Timeout(Duration(seconds: 45))
library;

// Dart imports:
import 'dart:async';
import 'dart:ui' as ui;

// Flutter imports:
import 'package:flutter/services.dart';
// Package imports:
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
// Project imports:
import 'package:pro_image_editor/pro_image_editor.dart';

// A resize rescales the layers at once, but the image is only decoded for the
// new size 50 ms after the last size change. An export in between has to pair
// the layers with the image size they are laid out against.
void main() {
  const configs = ProImageEditorConfigs(
    i18n: I18n(importStateHistoryMsg: ''),
    progressIndicatorConfigs: ProgressIndicatorConfigs(
      widgets: ProgressIndicatorWidgets(
        circularProgressIndicator: SizedBox.shrink(),
      ),
    ),
    imageGeneration: ImageGenerationConfigs(
      enableIsolateGeneration: false,
      enableBackgroundGeneration: false,
    ),
  );

  const rawSize = Size(600, 1200);
  const fullScreen = Size(400, 860);
  const keyboardOpen = Size(400, 500);
  const keyboardClosing = Size(400, 700);

  const layerOffset = Offset(40, -30);

  Future<Uint8List> makePng() async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      Offset.zero & rawSize,
      ui.Paint()..color = const Color(0xFF3366AA),
    );
    final image = await recorder.endRecording().toImage(
      rawSize.width.toInt(),
      rawSize.height.toInt(),
    );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }

  void setSurface(WidgetTester tester, Size size) {
    addTearDown(tester.view.reset);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
  }

  /// Lays the editor out in [size] without letting the resize end.
  Future<void> resizeTo(WidgetTester tester, Size size) async {
    setSurface(tester, size);
    await tester.pump();
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<ProImageEditorState> pumpEditor(
    WidgetTester tester,
    Widget Function(
      Key key,
      ProImageEditorConfigs configs,
      ProImageEditorCallbacks callbacks,
    )
    build, {
    Map<String, dynamic>? history,
    LayerInteractionConfigs layerInteraction = const LayerInteractionConfigs(),
    bool waitUntilReady = true,
  }) async {
    final key = GlobalKey<ProImageEditorState>();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        home: build(
          key,
          configs.copyWith(
            layerInteraction: layerInteraction,
            stateHistory: StateHistoryConfigs(
              initStateHistory: history == null
                  ? null
                  : ImportStateHistory.fromMap(history),
            ),
          ),
          ProImageEditorCallbacks(onImageEditingComplete: (_) async {}),
        ),
      ),
    );
    if (waitUntilReady) await settle(tester);
    return key.currentState!;
  }

  Future<ProImageEditorState> pumpImageEditor(
    WidgetTester tester, {
    Map<String, dynamic>? history,
    LayerInteractionConfigs layerInteraction = const LayerInteractionConfigs(),
  }) async {
    final bytes = (await tester.runAsync(makePng))!;
    return pumpEditor(
      tester,
      (key, configs, callbacks) => ProImageEditor.memory(
        bytes,
        key: key,
        configs: configs,
        callbacks: callbacks,
      ),
      history: history,
      layerInteraction: layerInteraction,
    );
  }

  Future<void> addText(WidgetTester tester, ProImageEditorState editor) async {
    editor.addLayer(
      TextLayer(text: 'caption', offset: layerOffset),
      autoCorrectZoomOffset: false,
      autoCorrectZoomScale: false,
    );
    await settle(tester);
  }

  Future<Map<String, dynamic>> export(
    WidgetTester tester,
    ProImageEditorState editor,
  ) async {
    return (await tester.runAsync(
      () async => (await editor.exportStateHistory()).toMap(),
    ))!;
  }

  Future<(ProImageEditorState, ProVideoController)> pumpVideoEditor(
    WidgetTester tester, {
    bool waitUntilReady = true,
  }) async {
    final controller = ProVideoController(
      videoPlayer: const SizedBox.expand(),
      videoDuration: const Duration(seconds: 15),
      initialResolution: rawSize,
      fileSize: 1,
    );
    final editor = await pumpEditor(
      tester,
      (key, configs, callbacks) => ProImageEditor.video(
        controller,
        key: key,
        configs: configs,
        callbacks: callbacks,
      ),
      waitUntilReady: waitUntilReady,
    );
    return (editor, controller);
  }

  Future<ProImageEditorState> pumpBlankEditor(WidgetTester tester) {
    return pumpEditor(
      tester,
      (key, configs, callbacks) => ProImageEditor.blank(
        rawSize,
        key: key,
        configs: configs,
        callbacks: callbacks,
      ),
    );
  }

  /// Crops [editor] to a square and zooms in.
  Future<void> crop(WidgetTester tester, ProImageEditorState editor) async {
    editor.openCropRotateEditor();
    await settle(tester);
    final cropEditor = editor.cropRotateEditor.currentState!
      ..updateAspectRatio(1);
    await settle(tester);
    cropEditor.setScale(1.6);
    await settle(tester);
    // done() screenshots the layers, which needs real async work.
    var finished = false;
    unawaited(cropEditor.done().whenComplete(() => finished = true));
    for (var i = 0; i < 40 && !finished; i++) {
      await settle(tester);
    }
    expect(finished, isTrue, reason: 'crop done() did not complete');
    await settle(tester);
  }

  /// Exports in the middle of a resize to [size] and once it ended there.
  Future<(Map<String, dynamic>, Map<String, dynamic>)> exportAround(
    WidgetTester tester,
    ProImageEditorState editor,
    Size size,
  ) async {
    await resizeTo(tester, size);
    final during = await export(tester, editor);
    await settle(tester);
    return (during, await export(tester, editor));
  }

  void expectSize(Size actual, Size expected) {
    expect(actual.width, moreOrLessEquals(expected.width, epsilon: 0.01));
    expect(actual.height, moreOrLessEquals(expected.height, epsilon: 0.01));
  }

  void expectPlacement(Layer layer, double scale, Offset offset) {
    expect(layer.scale, moreOrLessEquals(scale, epsilon: 0.001));
    expect(layer.offset.dx, moreOrLessEquals(offset.dx, epsilon: 0.05));
    expect(layer.offset.dy, moreOrLessEquals(offset.dy, epsilon: 0.05));
  }

  group('exportStateHistory during a resize', () {
    for (final (name, start, end) in const [
      ('shrinks', fullScreen, keyboardOpen),
      ('grows back', keyboardOpen, keyboardClosing),
    ]) {
      testWidgets('keeps a layer in place when the canvas $name', (
        tester,
      ) async {
        setSurface(tester, fullScreen);
        final editor = await pumpImageEditor(tester);
        await addText(tester, editor);
        await resizeTo(tester, start);
        await settle(tester);

        await resizeTo(tester, end);
        expect(editor.activeLayers.single.scale, isNot(1));
        final history = await export(tester, editor);

        setSurface(tester, fullScreen);
        final reopened = await pumpImageEditor(tester, history: history);
        expectPlacement(reopened.activeLayers.single, 1, layerOffset);
      });
    }

    testWidgets('exports a cropped image like after the resize', (
      tester,
    ) async {
      setSurface(tester, fullScreen);
      final editor = await pumpImageEditor(tester);
      await addText(tester, editor);
      await crop(tester, editor);

      final (during, after) = await exportAround(tester, editor, keyboardOpen);
      expect(during, after);

      setSurface(tester, fullScreen);
      final placed = (await pumpImageEditor(
        tester,
        history: after,
      )).stateManager.stateHistory;
      final reopened = (await pumpImageEditor(
        tester,
        history: during,
      )).stateManager.stateHistory;
      // The layer before the crop and the one after it.
      expect(reopened, hasLength(3));
      expectPlacement(reopened[1].layers.single, 1, layerOffset);
      expectPlacement(
        reopened[2].layers.single,
        placed[2].layers.single.scale,
        placed[2].layers.single.offset,
      );
    });

    testWidgets('exports a video like after the resize', (tester) async {
      setSurface(tester, fullScreen);
      final (editor, _) = await pumpVideoEditor(tester);
      await addText(tester, editor);

      for (final size in const [keyboardOpen, keyboardClosing]) {
        final (during, after) = await exportAround(tester, editor, size);
        expect(during, after);
      }
      expect(editor.activeLayers.single.scale, isNot(1));
    });

    testWidgets('keeps the resolution of a video that is not ready', (
      tester,
    ) async {
      setSurface(tester, fullScreen);
      final (editor, _) = await pumpVideoEditor(tester, waitUntilReady: false);

      for (final size in const [fullScreen, keyboardOpen]) {
        await resizeTo(tester, size);
        final exporter = await editor.exportStateHistory();
        final history = ImportStateHistory.fromMap(await exporter.toMap());
        expectSize(history.lastRenderedImgSize, rawSize);
      }
      await settle(tester);
    });

    testWidgets('keeps the resolution of a video that was resized before it '
        'was ready', (tester) async {
      setSurface(tester, fullScreen);
      final (editor, _) = await pumpVideoEditor(tester, waitUntilReady: false);
      // The resize ends in fake time, the video only gets ready in real time.
      await tester.pump(const Duration(milliseconds: 100));
      await settle(tester);

      final history = ImportStateHistory.fromMap(await export(tester, editor));
      expectSize(history.lastRenderedImgSize, rawSize);
    });

    testWidgets('fits a video to its new resolution', (tester) async {
      setSurface(tester, fullScreen);
      final (editor, controller) = await pumpVideoEditor(tester);
      await addText(tester, editor);
      controller.initialResolution = const Size(600, 600);
      await settle(tester);

      await resizeTo(tester, keyboardOpen);
      final history = ImportStateHistory.fromMap(await export(tester, editor));
      final body = editor.sizesManager.bodySize;
      expectSize(history.imgSize, const Size(600, 600));
      expectSize(history.lastRenderedImgSize, Size.square(body.shortestSide));
    });

    testWidgets('keeps the size of a blank canvas', (tester) async {
      setSurface(tester, fullScreen);
      final editor = await pumpBlankEditor(tester);
      await addText(tester, editor);

      final (during, after) = await exportAround(tester, editor, keyboardOpen);
      expect(during, after);
      final history = ImportStateHistory.fromMap(during);
      expectSize(history.lastRenderedImgSize, rawSize);
    });

    testWidgets('follows a resize while the image is decoded', (tester) async {
      setSurface(tester, fullScreen);
      final editor = await pumpImageEditor(tester);
      await addText(tester, editor);

      var decoded = false;
      unawaited(editor.decodeImage().whenComplete(() => decoded = true));
      // Starts the decode for the full screen.
      await tester.pump();
      await resizeTo(tester, keyboardOpen);
      while (!decoded) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }

      final during = await export(tester, editor);
      await settle(tester);
      expect(during, await export(tester, editor));
    });

    testWidgets('follows a resize between the export and toMap', (
      tester,
    ) async {
      setSurface(tester, fullScreen);
      final editor = await pumpImageEditor(tester);
      await addText(tester, editor);
      final exporter = await editor.exportStateHistory();

      await resizeTo(tester, keyboardOpen);
      final history = await exporter.toMap();
      await settle(tester);
      expect(history, await export(tester, editor));
    });
  });

  testWidgets('exportStateHistory keeps the image size when a toolbar hides', (
    tester,
  ) async {
    setSurface(tester, fullScreen);
    final editor = await pumpImageEditor(
      tester,
      layerInteraction: const LayerInteractionConfigs(
        hideToolbarOnInteraction: true,
        selectable: LayerInteractionSelectable.enabled,
      ),
    );
    final body = editor.sizesManager.bodySize;
    final before = ImportStateHistory.fromMap(await export(tester, editor));

    // Selects the layer, which hides the toolbars. The body grows, but the
    // layer is not rescaled.
    await addText(tester, editor);
    expect(editor.sizesManager.bodySize.height, greaterThan(body.height));
    expect(editor.activeLayers.single.scale, 1);
    final after = ImportStateHistory.fromMap(await export(tester, editor));
    expectSize(after.lastRenderedImgSize, before.lastRenderedImgSize);
  });
}
