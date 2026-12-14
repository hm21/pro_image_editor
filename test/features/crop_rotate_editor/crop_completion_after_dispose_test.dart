@Timeout(Duration(seconds: 30))
library;

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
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
  int backgroundCaptures = 0;
  int capturesAfterDispose = 0;
  bool disposed = false;

  @override
  Future<Uint8List?> capture({
    required ImageInfos imageInfos,
    List<ThreadCaptureState>? screenshots,
    Size? targetSize,
    Widget? widget,
    OutputFormat? outputFormat,
  }) async {
    backgroundCaptures++;
    if (disposed) capturesAfterDispose++;
    return null;
  }

  @override
  Future<void> destroy() async {
    disposed = true;
    await super.destroy();
  }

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
  final imageInfosFinished = Completer<void>.sync();
  bool observeImageInfos = false;
  bool captureScreenshots = false;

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
  void takeScreenshot() {
    if (captureScreenshots) super.takeScreenshot();
  }

  @override
  Future<void> setImageInfos({
    TransformConfigs? activeHistory,
    bool? forceUpdate,
  }) async {
    try {
      await super.setImageInfos(
        activeHistory: activeHistory,
        forceUpdate: forceUpdate,
      );
    } finally {
      if (observeImageInfos && !imageInfosFinished.isCompleted) {
        imageInfosFinished.complete();
      }
    }
  }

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
      CropRotateEditorDone? onHostDone,
      VoidCallback? onUpdate,
      VoidCallback? onScale,
      ValueNotifier<bool>? visible,
      bool convertToUint8List = true,
      bool provideImageInfos = false,
      List<List<double>> filters = const [],
      List<TuneAdjustmentMatrix> tuneAdjustments = const [],
      List<Layer> layers = const [],
    }) async {
      final key = GlobalKey<_StrictCropState>();
      var ready = false;
      final editorWidget = _CropEditor(
        key: key,
        editorImage: image,
        initConfigs: CropRotateEditorInitConfigs(
          theme: ThemeData.dark(),
          appliedBlurFactor: 2,
          appliedFilters: filters,
          appliedTuneAdjustments: tuneAdjustments,
          layers: layers,
          convertToUint8List: convertToUint8List,
          mainImageSize: convertToUint8List ? null : const Size(16, 16),
          mainBodySize: convertToUint8List ? null : const Size(800, 600),
          onDone: onHostDone,
          enablePopWhenDone: false,
          configs: ProImageEditorConfigs(
            imageGeneration: const ImageGenerationConfigs(
              enableBackgroundGeneration: false,
              enableIsolateGeneration: false,
            ),
            cropRotateEditor: CropRotateEditorConfigs(
              enableProvideImageInfos: provideImageInfos,
              showLayers: false,
              animationDuration: Duration.zero,
              fadeInOutsideCropAreaAnimationDuration: Duration.zero,
            ),
          ),
          callbacks: ProImageEditorCallbacks(
            onCompleteWithParameters: onComplete,
            onImageEditingComplete: onImageComplete,
            onCloseEditor: (_) => onClose?.call(),
            cropRotateEditorCallbacks: CropRotateEditorCallbacks(
              onUpdateUI: () {
                ready = true;
                onUpdate?.call();
              },
              onDone: onDone,
              onScale: onScale,
              onTransformUpdateEnd: onTransform,
            ),
          ),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          // A host page keeps the navigator overlay alive after removal.
          home: visible == null
              ? editorWidget
              : ValueListenableBuilder<bool>(
                  valueListenable: visible,
                  builder: (_, show, child) =>
                      show ? child! : const SizedBox.shrink(),
                  child: editorWidget,
                ),
        ),
      );
      if (convertToUint8List) {
        for (
          var i = 0;
          i < 50 && (!ready || key.currentState?.imageInfos == null);
          i++
        ) {
          await tester.runAsync(pumpEventQueue);
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(ready, isTrue);
        expect(key.currentState!.imageInfos, isNotNull);
        await tester.pump(const Duration(milliseconds: 100));
      }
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
        final filter = List<double>.generate(
          20,
          (index) => index % 6 == 0 ? 1 : 0,
        )..[4] = 10;
        final tune = List<double>.generate(
          20,
          (index) => index % 6 == 0 ? 1 : 0,
        )..[9] = 7;
        final filters = [filter];
        final layers = <Layer>[EmojiLayer(emoji: '🟢')];
        final editor = await pumpEditor(
          tester,
          image,
          filters: filters,
          tuneAdjustments: [
            TuneAdjustmentMatrix(id: 'brightness', value: 0.2, matrix: tune),
          ],
          layers: layers,
        );
        final read = Completer<Uint8List>.sync();
        image.heldRead = read;
        late Future<CompleteParameters> parameters;
        late Future<void> completed;
        await tester.runAsync(() async {
          parameters = editor.getCompleteParameters(imageBytes: png);
          // Observe errors before releasing the held read.
          completed = expectLater(parameters, completes);
          await image.readStarted.future;
        });
        await tester.pumpWidget(const SizedBox.shrink());
        expect(editor.mounted, isFalse);
        await tester.runAsync(() async {
          read.complete(png);
          await completed;
          final result = await parameters;
          expect(result.blur, 2);
          expect(result.matrixFilterList, filters);
          expect(result.matrixTuneAdjustmentsList, [tune]);
          expect(result.layers, same(layers));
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

    for (final removeDuringRead in [false, true]) {
      testWidgets(
        removeDuringRead
            ? 'transform-only Done stops after removal during the image read'
            : 'transform-only Done delivers callbacks while mounted',
        (tester) async {
          final image = _HeldImage(png);
          var hostCalls = 0;
          var doneNotifications = 0;
          var updates = 0;
          final editor = await pumpEditor(
            tester,
            image,
            convertToUint8List: false,
            provideImageInfos: true,
            onHostDone: (_, _, _) async => hostCalls++,
            onDone: () => doneNotifications++,
            onUpdate: () => updates++,
          );
          editor.imageInfos = null;
          final read = Completer<Uint8List>.sync();
          image.heldRead = read;
          late Future<void> done;
          await tester.runAsync(() async {
            done = editor.done();
            await image.readStarted.future;
          });
          expect(hostCalls, 0);
          updates = 0;
          if (removeDuringRead) {
            await tester.pumpWidget(const SizedBox.shrink());
            expect(editor.mounted, isFalse);
          }
          await tester.runAsync(() async {
            read.complete(png);
            await done;
          });
          await tester.pumpWidget(const SizedBox.shrink());
          expect((
            hostCalls,
            doneNotifications,
            updates,
          ), removeDuringRead ? (0, 0, 0) : (1, 1, 1));
        },
      );
    }

    for (final removeDuringCallback in [false, true]) {
      testWidgets(
        removeDuringCallback
            ? 'transform-only Done stops after removal during its host callback'
            : 'transform-only Done finishes an awaited host callback',
        (tester) async {
          final image = _HeldImage(png);
          final callbackStarted = Completer<void>.sync();
          final releaseCallback = Completer<void>.sync();
          var doneNotifications = 0;
          var updates = 0;
          final editor = await pumpEditor(
            tester,
            image,
            convertToUint8List: false,
            onHostDone: (_, _, _) {
              callbackStarted.complete();
              return releaseCallback.future;
            },
            onDone: () => doneNotifications++,
            onUpdate: () => updates++,
          );
          late Future<void> done;
          await tester.runAsync(() async {
            done = editor.done();
            await callbackStarted.future;
          });
          updates = 0;
          if (removeDuringCallback) {
            await tester.pumpWidget(const SizedBox.shrink());
            expect(editor.mounted, isFalse);
          }
          await tester.runAsync(() async {
            releaseCallback.complete();
            await done;
          });
          await tester.pumpWidget(const SizedBox.shrink());
          expect((
            doneNotifications,
            updates,
          ), removeDuringCallback ? (0, 0) : (1, 1));
        },
      );
    }

    for (final removal in ['none', 'image read', 'queued frame']) {
      testWidgets('background screenshot with removal at $removal', (
        tester,
      ) async {
        final image = _HeldImage(png);
        final editor = await pumpEditor(tester, image);
        final originalRecorder = editor.screenshotCtrl;
        final recorder = _SyntheticRecorder(png);
        editor
          ..screenshotCtrl = recorder
          ..captureScreenshots = true
          ..observeImageInfos = true;
        final read = Completer<Uint8List>.sync();
        if (removal == 'image read') image.heldRead = read;
        await tester.runAsync(() async {
          editor.takeScreenshot();
          if (removal == 'image read') {
            await image.readStarted.future;
          } else {
            await editor.imageInfosFinished.future;
            await pumpEventQueue();
          }
        });
        if (removal != 'none') {
          await tester.pumpWidget(const SizedBox.shrink());
          expect(editor.mounted, isFalse);
        }
        if (removal == 'image read') {
          await tester.runAsync(() async {
            read.complete(png);
            await editor.imageInfosFinished.future;
            await pumpEventQueue();
          });
        }
        tester.binding.scheduleFrame();
        await tester.pump();
        await tester.pumpWidget(const SizedBox.shrink());
        await originalRecorder.destroy();
        expect(recorder.backgroundCaptures, removal == 'none' ? 1 : 0);
        expect(recorder.capturesAfterDispose, 0);
      });
    }

    testWidgets('Done hides its loading dialog when the editor is removed '
        'during image completion', (tester) async {
      final image = _HeldImage(png);
      final visible = ValueNotifier(true);
      addTearDown(visible.dispose);
      final callbackStarted = Completer<void>.sync();
      final releaseCallback = Completer<void>.sync();
      var completions = 0;
      var closes = 0;
      final editor = await pumpEditor(
        tester,
        image,
        visible: visible,
        onImageComplete: (_) {
          callbackStarted.complete();
          return releaseCallback.future;
        },
        onComplete: (_) async => completions++,
        onClose: () => closes++,
      );
      final originalRecorder = editor.screenshotCtrl;
      editor.screenshotCtrl = _SyntheticRecorder(png);
      late Future<void> done;
      await tester.runAsync(() async {
        done = editor.done();
        await callbackStarted.future;
      });
      await tester.pump();
      expect(LoadingDialog.instance.hasActiveOverlay, isTrue);
      visible.value = false;
      await tester.pump();
      expect(editor.mounted, isFalse);
      await tester.runAsync(() async {
        releaseCallback.complete();
        await done;
        await originalRecorder.destroy();
      });
      expect(LoadingDialog.instance.hasActiveOverlay, isFalse);
      await tester.pumpAndSettle();
      expect((completions, closes), (0, 0));
    });

    testWidgets('addHistory is ignored after removal', (tester) async {
      var updates = 0;
      final editor = await pumpEditor(
        tester,
        _HeldImage(png),
        onTransform: (_) => updates++,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      expect(editor.mounted, isFalse);
      editor.addHistory();
      expect(editor.history, hasLength(1));
      expect(updates, 0);
    });

    for (final removeBeforeDebounce in [false, true]) {
      testWidgets(
        removeBeforeDebounce
            ? 'mouse-wheel zoom adds no history after removal'
            : 'mouse-wheel zoom adds history while mounted',
        (tester) async {
          var scales = 0;
          final editor = await pumpEditor(
            tester,
            _HeldImage(png),
            onScale: () => scales++,
          );
          await tester.sendEventToBinding(
            PointerScrollEvent(
              position: tester.getCenter(find.byType(_CropEditor)),
              scrollDelta: const Offset(0, -50),
            ),
          );
          if (removeBeforeDebounce) {
            await tester.pumpWidget(const SizedBox.shrink());
            expect(editor.mounted, isFalse);
          }
          await tester.pump(const Duration(milliseconds: 400));
          expect((
            editor.history.length,
            scales,
          ), removeBeforeDebounce ? (1, 0) : (2, 1));
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  });
}
