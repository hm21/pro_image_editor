import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/core/models/layers/layer_interaction.dart';
import 'package:pro_image_editor/features/main_editor/services/layer_interaction_manager.dart';
import 'package:pro_image_editor/pro_image_editor.dart';

import '../../mock/mock_image.dart';

/// Over the remove area a layer follows the finger alone: it is about to go,
/// not to be lined up.
void main() {
  group('A layer dragged over the remove area', () {
    for (final axis in Axis.values) {
      for (final (smartAlignment, isAppOwned) in [
        (false, false),
        (true, false),
        (false, true),
        (true, true),
      ]) {
        testWidgets('snaps to no helper line there, nor on its way out '
            '(${axis.name}, smart alignment: $smartAlignment, drawn by the '
            'app: $isAppOwned)', (tester) async {
          final along = axis == Axis.horizontal
              ? const Offset(1, 0)
              : const Offset(0, 1);
          final across = Offset(along.dy, along.dx);
          final editor = await _Editor.pump(
            tester,
            smartAlignment: smartAlignment,
            isAppOwned: isAppOwned,
          );
          await editor.addOther(along * 40 - across * 60);
          final layer = await editor.addLayer(along * -160 + across * 20);
          final gesture = await editor.startDrag(layer, slop: along * -20);
          final start = editor.offsetOf(layer);

          var moved = Offset.zero;
          var wasOver = false;
          while (moved.distance < 320) {
            await editor.move(gesture, along * 2);
            moved += along * 2;
            wasOver |= editor.isOverArea;
            expect(
              editor.offsetOf(layer),
              offsetMoreOrLessEquals(start + moved),
            );
          }

          expect(wasOver, isTrue);
          expect(editor.isOverArea, isFalse);
          expect(editor.lineHits, isZero);
          await gesture.up();
          await tester.pumpAndSettle();
        });
      }
    }

    for (final (name, smartAlignment, lineKey, startX) in [
      ('a line of the canvas', false, 'Screen-Vertical-Guide-Line', -40.0),
      ('the line of another layer', true, 'Vertical-Guide-Line', 25.0),
    ]) {
      testWidgets('lets go of $name it was held at', (tester) async {
        final editor = await _Editor.pump(
          tester,
          smartAlignment: smartAlignment,
          area: Alignment.bottomCenter,
        );
        await editor.addOther(const Offset(40, 0));
        final layer = await editor.addLayer(Offset(startX, -120));
        final gesture = await editor.startDrag(
          layer,
          slop: const Offset(-20, 0),
        );
        bool isHeld() => smartAlignment
            ? editor.manager.isVerticalGuideVisible
            : editor.manager.showVerticalHelperLine;
        double lineWidth() {
          final line = find.byKey(ValueKey(lineKey));
          return line.evaluate().isEmpty ? 0 : tester.getSize(line).width;
        }

        for (var i = 0; i < 60 && !isHeld(); i++) {
          await editor.move(gesture, const Offset(1, 0));
        }
        await tester.pump(const Duration(seconds: 1));
        expect(isHeld(), isTrue);
        expect(lineWidth(), isPositive);

        for (var i = 0; i < 100 && !editor.isOverArea; i++) {
          await editor.move(gesture, const Offset(0, 4));
        }
        await tester.pump(const Duration(seconds: 1));

        expect(editor.isOverArea, isTrue);
        expect(isHeld(), isFalse);
        expect(lineWidth(), isZero);
        await gesture.up();
        await tester.pumpAndSettle();
      });
    }

    testWidgets('lets go of the rotation line it was held at', (tester) async {
      final editor = await _Editor.pump(tester, area: Alignment.bottomCenter);
      final layer = await editor.addLayer(const Offset(-60, -100));
      final (first, second) = await editor.turn(
        layer,
        isDone: () => editor.manager.showRotationHelperLine,
      );
      double lineWidth() => tester
          .getSize(find.byKey(const ValueKey('Rotation-Guide-Line')))
          .width;
      await tester.pump(const Duration(seconds: 1));
      expect(editor.manager.showRotationHelperLine, isTrue);
      expect(lineWidth(), isPositive);

      await second.up();
      await tester.pump(const Duration(seconds: 1));
      for (var i = 0; i < 100 && !editor.isOverArea; i++) {
        await editor.move(first, const Offset(1, 4));
      }
      await tester.pump(const Duration(seconds: 1));

      expect(editor.isOverArea, isTrue);
      expect(editor.manager.showRotationHelperLine, isFalse);
      expect(lineWidth(), isZero);
      await first.up();
      await tester.pumpAndSettle();
    });

    testWidgets('lets go of the rotation line as two fingers move there', (
      tester,
    ) async {
      final editor = await _Editor.pump(tester, area: Alignment.bottomCenter);
      final layer = await editor.addLayer(const Offset(-60, -100));
      final (first, second) = await editor.turn(
        layer,
        isDone: () => editor.manager.showRotationHelperLine,
      );
      expect(editor.manager.showRotationHelperLine, isTrue);

      for (var i = 0; i < 100 && !editor.isOverArea; i++) {
        await editor.pinchBy(first, second, const Offset(2, 5));
      }
      for (var i = 0; i < 5; i++) {
        await editor.pinchBy(first, second, const Offset(0, 5));
      }

      expect(editor.isOverArea, isTrue);
      expect(editor.manager.showRotationHelperLine, isFalse);
      await first.up();
      await second.up();
      await tester.pumpAndSettle();
    });

    testWidgets('does not snap to an angle there', (tester) async {
      final editor = await _Editor.pump(tester);
      final layer = await editor.addLayer(Offset.zero);

      final angles = <double>[];
      final (first, second) = await editor.turn(
        layer,
        isDone: () {
          angles.add(editor.rotationOf(layer));
          return angles.last > pi / 4 + 0.2;
        },
      );

      expect(editor.isOverArea, isTrue);
      expect(editor.rotationHits, isZero);
      expect(editor.manager.showRotationHelperLine, isFalse);
      // It turned on with the fingers at every step past 45 degrees.
      expect(angles.last, greaterThan(pi / 4 + 0.2));
      expect(
        angles.skipWhile((angle) => angle == 0).toSet(),
        hasLength(angles.where((angle) => angle != 0).length),
      );
      await first.up();
      await second.up();
      await tester.pumpAndSettle();
    });

    testWidgets('follows the finger as far as its bounds', (tester) async {
      final editor = await _Editor.pump(tester);
      final layer = await editor.addLayer(
        const Offset(-120, 0),
        interaction: LayerInteraction(
          bounds: (size) =>
              Rect.fromLTRB(0, 0, size.width / 2 + 60, size.height),
        ),
      );
      final width = tester.getRect(find.byKey(layer.keyInternalSize)).width;
      final gesture = await editor.startDrag(layer, slop: const Offset(-20, 0));
      final start = editor.offsetOf(layer);

      for (var moved = 4.0; moved < 180; moved += 4) {
        await editor.move(gesture, const Offset(4, 0));
        expect(
          editor.offsetOf(layer).dx,
          moreOrLessEquals(min(start.dx + moved, 60 - width / 2)),
        );
      }

      expect(editor.isOverArea, isTrue);
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });
}

/// An editor with a square remove area, drawn by the app or by the editor.
class _Editor {
  _Editor._(this._tester, {required this.isAppOwned});

  static Future<_Editor> pump(
    WidgetTester tester, {
    bool smartAlignment = false,
    bool isAppOwned = true,
    Alignment area = Alignment.center,
  }) async {
    final editor = _Editor._(tester, isAppOwned: isAppOwned);
    await tester.pumpWidget(
      MaterialApp(
        // Off the corner of the screen, so a position on the screen is not
        // one in the editor.
        home: Padding(
          padding: const EdgeInsets.only(left: 60, top: 40),
          child: ProImageEditor.memory(
            mockMemoryImage,
            key: editor._key,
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
                    ? (position) => !editor._isInArea(position)
                    : null,
              ),
              mainEditor: MainEditorConfigs(
                widgets: MainEditorWidgets(
                  removeLayerArea: (removeAreaKey, _, _, _) => Align(
                    alignment: area,
                    child: SizedBox.square(
                      key: editor._areaKey,
                      dimension: 160,
                      child: SizedBox.expand(
                        key: isAppOwned ? null : removeAreaKey,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            callbacks: ProImageEditorCallbacks(
              onImageEditingComplete: (Uint8List bytes) async {},
              mainEditorCallbacks: MainEditorCallbacks(
                helperLines: HelperLinesCallbacks(
                  onLineHit: () => editor.lineHits++,
                  onHitRotateLine: () => editor.rotationHits++,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return editor;
  }

  final WidgetTester _tester;
  final bool isAppOwned;
  final _key = GlobalKey<ProImageEditorState>();
  final _areaKey = GlobalKey();
  Offset _finger = Offset.zero;

  int lineHits = 0;
  int rotationHits = 0;

  LayerInteractionManager get manager =>
      _key.currentState!.layerInteractionManager;

  /// Whether the finger is over the remove area.
  bool get isOverArea => _isInArea(_finger);

  bool _isInArea(Offset position) =>
      _tester.getRect(find.byKey(_areaKey)).contains(position);

  Layer _live(Layer layer) => _key.currentState!.activeLayers.singleWhere(
    (candidate) => candidate.id == layer.id,
  );

  Offset offsetOf(Layer layer) => _live(layer).offset;
  double rotationOf(Layer layer) => _live(layer).rotation;

  /// Adds a layer that the dragged one could line up with.
  Future<void> addOther(Offset offset) =>
      _add(EmojiLayer(emoji: '😀', offset: offset));

  /// Adds the layer to drag and selects it.
  Future<Layer> addLayer(Offset offset, {LayerInteraction? interaction}) async {
    final layer = EmojiLayer(
      emoji: '😀',
      offset: offset,
      scale: 4,
      interaction: interaction,
    );
    await _add(layer);
    manager
      ..clearSelectedLayers()
      ..addSelectedLayer(layer.id);
    await _tester.pump();
    return layer;
  }

  Future<void> _add(Layer layer) async {
    _key.currentState!.addLayer(
      layer,
      autoCorrectZoomOffset: false,
      autoCorrectZoomScale: false,
    );
    await _tester.pumpAndSettle();
  }

  Offset _centerOf(Layer layer) =>
      _tester.getCenter(find.byKey(layer.keyInternalSize));

  /// Puts a finger on [layer] and moves it by [slop], so the drag has begun.
  Future<TestGesture> startDrag(Layer layer, {required Offset slop}) async {
    _finger = _centerOf(layer);
    final gesture = await _tester.startGesture(_finger);
    await move(gesture, slop);
    return gesture;
  }

  /// Moves the finger by [delta] and draws a frame.
  Future<void> move(TestGesture gesture, Offset delta) async {
    _finger += delta;
    await gesture.moveBy(delta);
    await _tester.pump();
  }

  /// Moves two fingers by [delta] and draws a frame.
  Future<void> pinchBy(
    TestGesture first,
    TestGesture second,
    Offset delta,
  ) async {
    _finger += delta;
    await first.moveBy(delta);
    await second.moveBy(delta);
    await _tester.pump(const Duration(milliseconds: 16));
  }

  /// Turns [layer] with two fingers that stay on it until [isDone].
  Future<(TestGesture, TestGesture)> turn(
    Layer layer, {
    required bool Function() isDone,
  }) async {
    final center = _centerOf(layer);
    var arm = const Offset(30, 0);
    final first = await _tester.startGesture(center - arm);
    final second = await _tester.startGesture(center + arm);
    await _tester.pump();
    for (var i = 1; i <= 128 && !isDone(); i++) {
      arm = Offset.fromDirection(i * pi / 128, 30);
      await first.moveTo(center - arm);
      await second.moveTo(center + arm);
      await _tester.pump(const Duration(milliseconds: 16));
    }
    _finger = center - arm;
    return (first, second);
  }
}
