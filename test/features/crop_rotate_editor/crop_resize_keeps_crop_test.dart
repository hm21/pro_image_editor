// ignore_for_file: invalid_use_of_protected_member

// Fail fast: a hang in the editor would otherwise sit out the 10 min default.
@Timeout(Duration(seconds: 60))
library;

import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/features/crop_rotate_editor/utils/crop_aspect_ratios.dart';
import 'package:pro_image_editor/pro_image_editor.dart';

// Resizing the window while the crop editor is open must not change which
// part of the image is inside the crop. Positions are measured on what is
// painted, in raw image pixels.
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

  const surface = Size(1280, 700);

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

  void setSurface(WidgetTester tester, Size size) {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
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

  Future<ProImageEditorState> pumpEditor(
    WidgetTester tester,
    Uint8List bytes,
  ) async {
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
    return key.currentState!;
  }

  RenderBox cropPainter(CropRotateEditorState crop) {
    return crop.cropPainterKey.currentContext!.findRenderObject()! as RenderBox;
  }

  /// The part of the image inside the crop, in raw image pixels.
  Rect cropOnImage(WidgetTester tester, CropRotateEditorState crop, Size raw) {
    final painter = cropPainter(crop);
    final image = tester.renderObject<RenderBox>(
      find
          .descendant(
            of: find.byType(CropRotateEditor),
            matching: find.byWidgetPredicate(
              (w) => w.runtimeType.toString() == 'FilteredWidget',
            ),
          )
          .first,
    );
    Offset toRaw(Offset point) {
      final local = image.globalToLocal(painter.localToGlobal(point));
      return Offset(
        local.dx / image.size.width * raw.width,
        local.dy / image.size.height * raw.height,
      );
    }

    return Rect.fromPoints(
      toRaw(crop.cropRect.topLeft),
      toRaw(crop.cropRect.bottomRight),
    );
  }

  /// Drags the bottom-right crop handle by [by] and lets the crop settle.
  Future<void> shrinkCrop(
    WidgetTester tester,
    CropRotateEditorState crop,
    Offset by,
  ) async {
    final handle =
        cropPainter(crop).localToGlobal(crop.cropRect.bottomRight) -
        const Offset(3, 3);
    // The handle is picked up from a hover event on desktop.
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: handle - const Offset(1, 1));
    await tester.pump();
    await gesture.moveTo(handle);
    await tester.pump();
    await gesture.down(handle);
    await tester.pump(const Duration(milliseconds: 16));
    for (var i = 0; i < 6; i++) {
      await gesture.moveBy(by / 6);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await gesture.removePointer();
    await settle(tester);
  }

  void expectSameRect(Rect actual, Rect expected, String when) {
    // One raw pixel of tolerance on each edge.
    for (final (name, a, e) in [
      ('left', actual.left, expected.left),
      ('top', actual.top, expected.top),
      ('right', actual.right, expected.right),
      ('bottom', actual.bottom, expected.bottom),
    ]) {
      expect(
        (a - e).abs(),
        lessThan(1.5),
        reason: '$name $when: expected $expected, got $actual',
      );
    }
  }

  const images = <String, Size>{
    'landscape': Size(900, 600),
    'portrait': Size(600, 900),
  };

  const ratios = <String, double>{'1:1': 1, 'free': CropAspectRatios.custom};

  const resizes = <String, Size>{
    'shorter': Size(1280, 560),
    'narrower': Size(900, 700),
  };

  for (final MapEntry(key: imageName, value: raw) in images.entries) {
    for (final MapEntry(key: ratioName, value: ratio) in ratios.entries) {
      for (final MapEntry(key: resizeName, value: resized) in resizes.entries) {
        testWidgets('$imageName image, $ratioName crop, window gets '
            '$resizeName and back', (tester) async {
          addTearDown(tester.view.reset);
          setSurface(tester, surface);
          final bytes = (await tester.runAsync(() => makePng(raw)))!;
          final editor = await pumpEditor(tester, bytes);

          editor.openCropRotateEditor();
          await settle(tester);
          final crop = editor.cropRotateEditor.currentState!
            ..updateAspectRatio(ratio);
          await settle(tester);
          await shrinkCrop(tester, crop, const Offset(-150, -120));

          final before = cropOnImage(tester, crop, raw);
          expect(
            before.width,
            lessThan(raw.width - 50),
            reason: 'the drag must have shrunk the crop',
          );

          setSurface(tester, resized);
          await settle(tester);
          expectSameRect(
            cropOnImage(tester, crop, raw),
            before,
            'after the window got $resizeName',
          );

          setSurface(tester, surface);
          await settle(tester);
          expectSameRect(
            cropOnImage(tester, crop, raw),
            before,
            'after the window got its size back',
          );

          await tester.pumpWidget(const SizedBox());
          await settle(tester);
        });
      }
    }
  }
}
