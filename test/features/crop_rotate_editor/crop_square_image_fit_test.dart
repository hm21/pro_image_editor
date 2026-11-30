// ignore_for_file: invalid_use_of_protected_member

// Fail fast: a hang in the editor would otherwise sit out the 10 min default.
@Timeout(Duration(seconds: 120))
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:pro_image_editor/shared/widgets/screen_resize_detector.dart';

// The crop frame must stay inside the editor while the crop is resized and
// reopened, also when the image is wider in pixels than the editor is in
// logical pixels.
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

  Future<Uint8List> makePng(Size size) async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(
      recorder,
    ).drawRect(Offset.zero & size, ui.Paint()..color = const Color(0xFF3366AA));
    final image = await recorder.endRecording().toImage(
      size.width.toInt(),
      size.height.toInt(),
    );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }

  /// Lets real-time animations, such as the crop release, finish.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 16; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  RenderBox cropPainter(CropRotateEditorState crop) {
    return crop.cropPainterKey.currentContext!.findRenderObject()! as RenderBox;
  }

  /// The crop frame as painted, in global coordinates.
  Rect frameOnScreen(CropRotateEditorState crop) {
    final painter = cropPainter(crop);
    return Rect.fromPoints(
      painter.localToGlobal(crop.cropRect.topLeft),
      painter.localToGlobal(crop.cropRect.bottomRight),
    );
  }

  /// The visible editor body between the app bar and the bottom bar.
  Rect editorBody(WidgetTester tester) {
    final body = tester.renderObject<RenderBox>(
      find
          .descendant(
            of: find.byType(CropRotateEditor),
            matching: find.byType(ScreenResizeDetector),
          )
          .first,
    );
    return body.localToGlobal(Offset.zero) & body.size;
  }

  void expectFrameVisible(
    WidgetTester tester,
    CropRotateEditorState crop,
    String when,
  ) {
    final frame = frameOnScreen(crop);
    final body = editorBody(tester).inflate(1);
    expect(
      body.contains(frame.topLeft) && body.contains(frame.bottomRight),
      isTrue,
      reason: '$when: crop frame $frame is not inside the editor $body',
    );
  }

  /// Drags the crop frame at [at] by [by], as a mouse picking up a handle.
  Future<void> drag(WidgetTester tester, Offset at, Offset by) async {
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: at - const Offset(1, 0));
    await tester.pump();
    await gesture.moveTo(at);
    await tester.pump();
    await gesture.down(at);
    await tester.pump(const Duration(milliseconds: 16));
    for (var i = 0; i < 8; i++) {
      await gesture.moveBy(by / 8);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await gesture.removePointer();
    await settle(tester);
  }

  Future<void> done(WidgetTester tester, CropRotateEditorState crop) async {
    // done() screenshots the layers, which needs real async work; awaiting it
    // inside the fake-async zone never completes. Pump until it finishes.
    var finished = false;
    unawaited(crop.done().whenComplete(() => finished = true));
    for (var i = 0; i < 40 && !finished; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(finished, isTrue, reason: 'crop done() did not complete');
    await settle(tester);
  }

  const narrow = Size(950, 620);
  const wide = Size(1900, 1240);
  const square = Size(1024, 1024);
  const portrait = Size(896, 1344);

  // The narrow editor is narrower in logical pixels than the square image is
  // in pixels.
  const cases = <(String, Size, Size, double)>[
    ('square image, 1:1 crop, narrow editor', square, narrow, 1),
    ('square image, 4:3 crop, narrow editor', square, narrow, 4 / 3),
    ('portrait image, 1:1 crop, narrow editor', portrait, narrow, 1),
    ('square image, 1:1 crop, wide editor', square, wide, 1),
  ];

  for (final (name, imageSize, surface, ratio) in cases) {
    testWidgets('$name keeps the crop frame inside the editor', (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = surface;
      addTearDown(tester.view.reset);
      final bytes = (await tester.runAsync(() => makePng(imageSize)))!;
      final key = GlobalKey<ProImageEditorState>();
      await tester.pumpWidget(
        MaterialApp(
          home: ProImageEditor.memory(
            bytes,
            key: key,
            configs: configs,
            callbacks: ProImageEditorCallbacks(
              onImageEditingComplete: (_) async {},
            ),
          ),
        ),
      );
      await settle(tester);
      final editor = key.currentState!..openCropRotateEditor();
      await settle(tester);
      var crop = editor.cropRotateEditor.currentState!
        ..updateAspectRatio(ratio);
      await settle(tester);
      expectFrameVisible(tester, crop, 'opened');

      for (var round = 0; round < 4; round++) {
        // Like the user: pick up the left edge and drag it sideways, in on
        // even rounds and back out on odd ones, then trim the right edge.
        final frame = frameOnScreen(crop);
        await drag(
          tester,
          Offset(frame.left + 3, frame.center.dy),
          Offset(round.isEven ? 120 : -80, 0),
        );
        expectFrameVisible(tester, crop, 'round $round, left edge released');

        final trimmed = frameOnScreen(crop);
        await drag(
          tester,
          Offset(trimmed.right - 3, trimmed.center.dy),
          const Offset(-60, 0),
        );
        expectFrameVisible(tester, crop, 'round $round, right edge released');

        await done(tester, crop);
        editor.openCropRotateEditor();
        await settle(tester);
        crop = editor.cropRotateEditor.currentState!;
        expectFrameVisible(tester, crop, 'round $round, reopened');

        // Pan the image inside the crop frame.
        final reopened = frameOnScreen(crop);
        await drag(tester, reopened.center, const Offset(-40, 25));
        expectFrameVisible(tester, crop, 'round $round, pan released');
      }

      await tester.pumpWidget(const SizedBox());
      await settle(tester);
    });
  }
}
