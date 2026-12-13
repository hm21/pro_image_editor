@Timeout(Duration(seconds: 30))
library;

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/core/models/multi_threading/thread_capture_model.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:pro_image_editor/shared/services/content_recorder/controllers/content_recorder_controller.dart';

class _SyntheticRecorder extends ContentRecorderController {
  _SyntheticRecorder(this.bytes)
    : super(
        configs: const ImageGenerationConfigs(),
        isVideoEditor: false,
        ignoreGeneration: true,
      );

  final Uint8List bytes;

  @override
  Future<Uint8List?> captureFinalScreenshot({
    required ImageInfos imageInfos,
    required ThreadCaptureState? backgroundScreenshot,
    Widget? widget,
    BuildContext? context,
    Uint8List? originalImageBytes,
    Size? targetSize,
  }) async {
    return bytes;
  }
}

class _HeldImage extends EditorImage {
  _HeldImage(Uint8List bytes) : super(byteArray: bytes);

  Completer<Uint8List>? heldRead;
  final readStarted = Completer<void>.sync();

  @override
  Future<Uint8List> safeByteArray([BuildContext? context]) {
    final held = heldRead;
    if (held == null) return super.safeByteArray(context);
    if (!readStarted.isCompleted) readStarted.complete();
    return held.future;
  }
}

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
  State<CropRotateEditor> createState() => _StrictCropState();
}

class _StrictCropState extends CropRotateEditorState {
  bool _buildingParameters = false;
  final parametersFinished = Completer<void>.sync();

  @override
  Future<CompleteParameters> getCompleteParameters({
    required Uint8List imageBytes,
  }) async {
    _buildingParameters = true;
    try {
      return await super.getCompleteParameters(imageBytes: imageBytes);
    } finally {
      _buildingParameters = false;
      if (!parametersFinished.isCompleted) parametersFinished.complete();
    }
  }

  @override
  void takeScreenshot() {}

  @override
  CropRotateEditorInitConfigs get initConfigs {
    if (!mounted && _buildingParameters) {
      throw StateError('Completion read widget settings after removal');
    }
    return super.initConfigs;
  }
}

void main() {
  group('crop complete parameters lifecycle', () {
    late Uint8List png;

    setUpAll(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(
        recorder,
      ).drawColor(const ui.Color(0xFF336699), ui.BlendMode.src);
      final picture = recorder.endRecording();
      final image = await picture.toImage(16, 16);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      png = bytes!.buffer.asUint8List();
      image.dispose();
      picture.dispose();
    });

    Future<_StrictCropState> pumpEditor(
      WidgetTester tester,
      _HeldImage image, {
      Future<void> Function(CompleteParameters)? onComplete,
      Future<void> Function(Uint8List)? onImageComplete,
      VoidCallback? onClose,
      VoidCallback? onDone,
      void Function(CompleteParameters)? onTransform,
    }) async {
      final key = GlobalKey<_StrictCropState>();
      var ready = false;
      await tester.pumpWidget(
        MaterialApp(
          home: _CropEditor(
            key: key,
            editorImage: image,
            initConfigs: CropRotateEditorInitConfigs(
              theme: ThemeData.dark(),
              appliedBlurFactor: 2,
              convertToUint8List: true,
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
                onCompleteWithParameters: onComplete,
                onImageEditingComplete: onImageComplete,
                onCloseEditor: (_) => onClose?.call(),
                cropRotateEditorCallbacks: CropRotateEditorCallbacks(
                  onUpdateUI: () => ready = true,
                  onDone: onDone,
                  onTransformUpdateEnd: onTransform,
                ),
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 50 && !ready; i++) {
        await tester.runAsync(pumpEventQueue);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(ready, isTrue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final editor = key.currentState!;
      editor.history
        ..clear()
        ..add(TransformConfigs.empty());
      editor.screenshotHistoryPosition = 0;
      return editor;
    }

    testWidgets('returns the configured blur while mounted', (tester) async {
      final image = _HeldImage(png);
      final editor = await pumpEditor(tester, image);
      final parameters = await tester.runAsync(
        () => editor.getCompleteParameters(imageBytes: png),
      );
      expect(parameters, isNotNull);
      expect(parameters!.blur, 2);
    });

    testWidgets(
      'finishes with captured settings after removal during an image read',
      (tester) async {
        final image = _HeldImage(png);
        final editor = await pumpEditor(tester, image);
        final read = Completer<Uint8List>.sync();
        image.heldRead = read;
        late Future<void> completed;
        await tester.runAsync(() async {
          final completion = editor.getCompleteParameters(imageBytes: png);
          // Observe errors before releasing the held read.
          completed = expectLater(completion, completes);
          await image.readStarted.future;
        });
        await tester.pumpWidget(const SizedBox.shrink());
        expect(editor.mounted, isFalse);
        await tester.runAsync(() async {
          read.complete(png);
          await completed;
        });
      },
    );

    for (final removeDuringRead in [false, true]) {
      testWidgets(
        removeDuringRead
            ? 'Done stops callbacks after removal'
            : 'Done delivers callbacks while mounted',
        (tester) async {
          final image = _HeldImage(png);
          var completions = 0;
          var closes = 0;
          var doneNotifications = 0;
          var imageCompletions = 0;
          final read = Completer<Uint8List>.sync();
          final editor = await pumpEditor(
            tester,
            image,
            onComplete: (_) async => completions++,
            onClose: () => closes++,
            onDone: () => doneNotifications++,
            onImageComplete: (_) async {
              imageCompletions++;
              image.heldRead = read;
            },
          );
          final originalRecorder = editor.screenshotCtrl;
          editor.screenshotCtrl = _SyntheticRecorder(png);
          late Future<void> done;
          await tester.runAsync(() async {
            done = editor.done();
            final reachedRead = await Future.any([
              image.readStarted.future.then((_) => true),
              done.then((_) => false),
            ]);
            expect(reachedRead, isTrue);
          });
          expect(imageCompletions, 1);
          if (removeDuringRead) {
            await tester.pumpWidget(const SizedBox.shrink());
            expect(editor.mounted, isFalse);
          }
          await tester.runAsync(() async {
            read.complete(png);
            await done;
          });
          await tester.pumpWidget(const SizedBox.shrink());
          await originalRecorder.destroy();
          expect((
            completions,
            closes,
            doneNotifications,
          ), removeDuringRead ? (0, 0, 0) : (1, 1, 1));
        },
      );
    }

    for (final removeDuringRead in [false, true]) {
      testWidgets(
        removeDuringRead
            ? 'transform updates stop after removal during an image read'
            : 'transform updates finish while mounted',
        (tester) async {
          final image = _HeldImage(png);
          var updates = 0;
          final editor = await pumpEditor(
            tester,
            image,
            onTransform: (_) => updates++,
          );
          expect(updates, 0);
          expect(editor.parametersFinished.isCompleted, isFalse);
          final read = Completer<Uint8List>.sync();
          image.heldRead = read;
          await tester.runAsync(() async {
            editor.addHistory();
            await image.readStarted.future;
          });
          expect(editor.canUndo, isTrue);
          if (removeDuringRead) {
            await tester.pumpWidget(const SizedBox.shrink());
            expect(editor.mounted, isFalse);
          }
          await tester.runAsync(() async {
            read.complete(png);
            await editor.parametersFinished.future;
            await pumpEventQueue();
          });
          await tester.pumpWidget(const SizedBox.shrink());
          expect(updates, removeDuringRead ? 0 : 1);
        },
      );
    }

    testWidgets('Done stops close and done notifications when removed during '
        'the completion callback', (tester) async {
      final image = _HeldImage(png);
      final callbackStarted = Completer<void>.sync();
      final releaseCallback = Completer<void>.sync();
      var closes = 0;
      var doneNotifications = 0;
      final editor = await pumpEditor(
        tester,
        image,
        onComplete: (_) {
          callbackStarted.complete();
          return releaseCallback.future;
        },
        onClose: () => closes++,
        onDone: () => doneNotifications++,
      );
      final originalRecorder = editor.screenshotCtrl;
      editor.screenshotCtrl = _SyntheticRecorder(png);
      late Future<void> done;
      await tester.runAsync(() async {
        done = editor.done();
        await callbackStarted.future;
      });
      await tester.pumpWidget(const SizedBox.shrink());
      expect(editor.mounted, isFalse);
      await tester.runAsync(() async {
        releaseCallback.complete();
        await done;
        await originalRecorder.destroy();
      });
      expect((closes, doneNotifications), (0, 0));
    });
  });
}
