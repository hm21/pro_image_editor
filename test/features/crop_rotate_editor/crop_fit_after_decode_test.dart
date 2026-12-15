// ignore_for_file: invalid_use_of_protected_member

// Fail fast: a hang in the editor would otherwise sit out the 10 min default.
@Timeout(Duration(seconds: 30))
library;

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/pro_image_editor.dart';

// Factory constructors need an adapter to install the instrumented state.
// ignore: avoid_implementing_value_types
class _CropEditor extends StatefulWidget implements CropRotateEditor {
  const _CropEditor({
    required this.editorImage,
    required this.initConfigs,
    super.key,
  });

  @override
  final EditorImage editorImage;

  @override
  final CropRotateEditorInitConfigs initConfigs;

  @override
  ProVideoController? get videoController => null;

  @override
  State<CropRotateEditor> createState() => _SlowImageInfosCropState();
}

/// Holds back the image infos that `initState` decodes with
/// `convertToUint8List`, as a slow decode does, so only the editor's own
/// decode after the first resize sizes the image.
class _SlowImageInfosCropState extends CropRotateEditorState {
  final _heldImageInfos = Completer<void>();

  @override
  Future<void> setImageInfos({
    TransformConfigs? activeHistory,
    bool? forceUpdate,
  }) async {
    await _heldImageInfos.future;
    return super.setImageInfos(
      activeHistory: activeHistory,
      forceUpdate: forceUpdate,
    );
  }

  @override
  void takeScreenshot() {} // Background rasterization is not under test.
}

void main() {
  group('CropRotateEditor fit after the image decode', () {
    late Uint8List png;

    setUpAll(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawColor(const Color(0xFF336699), ui.BlendMode.src);
      final picture = recorder.endRecording();
      final image = await picture.toImage(64, 48);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      png = bytes!.buffer.asUint8List();
      image.dispose();
      picture.dispose();
    });

    testWidgets('fits the crop to the decoded image when no frame ran since '
        'the decode', (tester) async {
      final key = GlobalKey<_SlowImageInfosCropState>();
      var ready = false;
      await tester.pumpWidget(
        MaterialApp(
          home: _CropEditor(
            key: key,
            editorImage: EditorImage(byteArray: png),
            initConfigs: CropRotateEditorInitConfigs(
              theme: ThemeData.dark(),
              convertToUint8List: true,
              enableFakeHero: false,
              configs: const ProImageEditorConfigs(
                imageGeneration: ImageGenerationConfigs(
                  enableBackgroundGeneration: false,
                  enableIsolateGeneration: false,
                ),
                cropRotateEditor: CropRotateEditorConfigs(
                  animationDuration: Duration.zero,
                  fadeInOutsideCropAreaAnimationDuration: Duration.zero,
                ),
              ),
              callbacks: ProImageEditorCallbacks(
                cropRotateEditorCallbacks: CropRotateEditorCallbacks(
                  onUpdateUI: () => ready = true,
                ),
              ),
            ),
          ),
        ),
      );

      // Each pump runs the timers that are due before it draws its frame, so
      // a timer that follows the decode runs before the image box is laid
      // out at the decoded size.
      for (var i = 0; i < 50 && !ready; i++) {
        await tester.runAsync(pumpEventQueue);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(ready, isTrue);
      await tester.pumpAndSettle();

      final editor = key.currentState!;
      expect(tester.takeException(), isNull);
      expect(editor.scaleAnimation.value.isFinite, isTrue);
      expect(
        editor.cropRect.size,
        within<Size>(
          distance: 0.01,
          from: tester.getSize(find.byType(FilteredWidget)),
        ),
      );
    });
  });
}
