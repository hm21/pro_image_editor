import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/features/text_editor/utils/rounded_background_painter.dart';
import 'package:pro_image_editor/features/text_editor/widgets/rounded_background_text/rounded_background_text_field.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:pro_image_editor/shared/widgets/layer/layer_widget.dart';

void main() {
  const pink = Color(0xFFFF00FF);
  const neon = TextLayerEffect(type: TextLayerEffectType.neon, color: pink);
  const glitch = TextLayerEffect(type: TextLayerEffectType.glitch);
  const shine = TextLayerEffect(type: TextLayerEffectType.shine);
  const bounce = TextLayerEffect.custom('test-bounce', color: pink);

  setUp(() => TextLayerEffect.registerCustom(const _BounceLook()));
  tearDown(() => TextLayerEffect.unregisterCustom('test-bounce'));

  /// A frame of the glitch without a burst, and one with.
  const calmFrame = 0;
  const burstFrame = 3;

  /// How far into the layer [frame] of [effect] shows.
  Duration timeOf(TextLayerEffect effect, int frame) =>
      effect.frameDuration * frame + const Duration(milliseconds: 1);

  TextLayer buildLayer({
    TextLayerEffect? effect,
    List<TextHighlight> highlights = const [],
  }) => TextLayer(
    text: 'Glitch',
    color: const Color(0xFFFFFFFF),
    background: const Color(0x00000000),
    colorMode: LayerBackgroundMode.onlyColor,
    effect: effect,
    highlights: highlights,
    startTime: Duration.zero,
    endTime: const Duration(seconds: 4),
  );

  group('Text layer effect', () {
    late ValueNotifier<Duration> playTime;

    setUp(() => playTime = ValueNotifier(Duration.zero));
    tearDown(() => playTime.dispose());

    Future<void> pumpLayer(
      WidgetTester tester,
      TextLayer layer, {
      ValueNotifier<Duration>? playTimeNotifier,
    }) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                LayerWidget(
                  editorBodySize: const Size(400, 400),
                  layer: layer,
                  configs: const ProImageEditorConfigs(),
                  playTimeNotifier: playTimeNotifier,
                ),
              ],
            ),
          ),
        ),
      );
    }

    RoundedBackgroundTextPainter painter(WidgetTester tester) {
      final customPaint = tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint &&
              widget.painter is RoundedBackgroundTextPainter,
        ),
      );
      return customPaint.painter! as RoundedBackgroundTextPainter;
    }

    RoundedBackgroundText text(WidgetTester tester) => tester
        .widget<RoundedBackgroundText>(find.byType(RoundedBackgroundText));

    group('preview', () {
      testWidgets('casts the halo of a neon effect around the glyphs', (
        tester,
      ) async {
        await pumpLayer(tester, buildLayer(effect: neon));

        final shadows = text(tester).text.style?.shadows ?? const <Shadow>[];
        expect(shadows, isNotEmpty);
        expect(shadows.every((shadow) => shadow.color == pink), isTrue);
      });

      testWidgets('grows the layer by the room the effect takes', (
        tester,
      ) async {
        await pumpLayer(tester, buildLayer());
        final plain = tester.getSize(find.byType(RoundedBackgroundText));

        await pumpLayer(tester, buildLayer(effect: neon));
        final glowing = tester.getSize(find.byType(RoundedBackgroundText));

        expect(glowing.width, greaterThan(plain.width));
        expect(glowing.height, greaterThan(plain.height));
      });

      testWidgets('slides bands of a glitch only while it bursts', (
        tester,
      ) async {
        await pumpLayer(
          tester,
          buildLayer(effect: glitch),
          playTimeNotifier: playTime,
        );

        playTime.value = timeOf(glitch, calmFrame);
        await tester.pump();
        final calmSize = tester.getSize(find.byType(RoundedBackgroundText));
        expect(painter(tester).slices, isEmpty);

        playTime.value = timeOf(glitch, burstFrame);
        await tester.pump();
        expect(painter(tester).slices, isNotEmpty);
        // Every frame takes the same room, so the layer does not jump.
        expect(tester.getSize(find.byType(RoundedBackgroundText)), calmSize);
      });

      testWidgets('cuts the bands of a glitch only where they meet', (
        tester,
      ) async {
        await pumpLayer(
          tester,
          buildLayer(effect: glitch),
          playTimeNotifier: playTime,
        );
        playTime.value = timeOf(glitch, burstFrame);
        await tester.pump();

        final bands = painter(tester);
        final size = tester.getSize(find.byType(RoundedBackgroundText));
        final canvas = TestRecordingCanvas();
        bands.paint(canvas, size);
        final clips = [
          for (final call in canvas.invocations)
            if (call.invocation.memberName == #clipRect)
              call.invocation.positionalArguments.first as Rect,
        ];

        expect(clips, hasLength(bands.slices.length));
        // What paints past the bounds, such as the lines a box shows past
        // itself, stays in the outer bands.
        expect(clips.first.top, lessThan(-size.height));
        expect(clips.last.bottom, greaterThan(size.height * 2));
        for (var i = 0; i < clips.length; i++) {
          expect(clips[i].left, lessThan(-size.width));
          expect(clips[i].right, greaterThan(size.width * 2));
          if (i > 0) {
            expect(clips[i].top, bands.slices[i].top * size.height);
          }
        }
      });

      testWidgets('leaves room for its own shadows the bands slide along', (
        tester,
      ) async {
        await pumpLayer(
          tester,
          TextLayer(
            text: 'Glitch',
            textStyle: const TextStyle(
              shadows: [Shadow(offset: Offset(30, 0))],
            ),
            effect: glitch,
          ),
        );

        final rendered = text(tester);
        final fontSize = rendered.text.style!.fontSize!;
        // The text's own shadow comes before the ones the effect adds.
        final ownShadow = rendered.text.style!.shadows!.first;
        var shift = 0.0;
        for (var frame = 0; frame < glitch.frameCount; frame++) {
          for (final slice in glitch.slicesAt(fontSize, frame)) {
            if (slice.dx.abs() > shift) shift = slice.dx.abs();
          }
        }
        expect(
          rendered.effectReach.dx,
          greaterThanOrEqualTo(ownShadow.offset.dx + shift),
        );
      });

      testWidgets('sweeps the band of a shine and lets it rest', (
        tester,
      ) async {
        await pumpLayer(
          tester,
          buildLayer(effect: shine),
          playTimeNotifier: playTime,
        );

        playTime.value = timeOf(shine, shine.stillFrame);
        await tester.pump();
        expect(text(tester).gradient, isNotNull);

        playTime.value = timeOf(shine, 50);
        await tester.pump();
        expect(text(tester).gradient, isNull);
      });

      testWidgets('lets an app\'s look draw the text its own way', (
        tester,
      ) async {
        await pumpLayer(
          tester,
          buildLayer(effect: bounce),
          playTimeNotifier: playTime,
        );
        playTime.value = timeOf(bounce, 7);
        await tester.pump();

        final drawn = painter(tester);
        final size = tester.getSize(find.byType(RoundedBackgroundText));
        final canvas = TestRecordingCanvas();
        drawn.paint(canvas, size);
        final shifts = [
          for (final call in canvas.invocations)
            if (call.invocation.memberName == #translate)
              call.invocation.positionalArguments[1] as double,
        ];

        expect(drawn.effectPaint!.frame, 7);
        // The look's own shift comes before the text's.
        expect(shifts.first, 7);
        expect(
          canvas.invocations.where(
            (call) => call.invocation.memberName == #drawParagraph,
          ),
          isNotEmpty,
        );
      });

      testWidgets('cuts the text of a look that is only glass from it', (
        tester,
      ) async {
        TextLayerEffect.registerCustom(const _OnlyGlassLook());
        addTearDown(() => TextLayerEffect.unregisterCustom('test-only-glass'));
        await pumpLayer(
          tester,
          buildLayer(effect: const TextLayerEffect.custom('test-only-glass')),
        );

        expect(
          tester
              .widget<RoundedBackgroundText>(find.byType(RoundedBackgroundText))
              .effectPaint
              ?.glass,
          isNotNull,
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('leaves the canvas as it was after the text is drawn', (
        tester,
      ) async {
        const twice = TextLayerEffect.custom('test-twice');
        TextLayerEffect.registerCustom(const _TwiceLook());
        addTearDown(() => TextLayerEffect.unregisterCustom('test-twice'));
        await pumpLayer(tester, buildLayer(effect: twice));

        final drawn = painter(tester);
        // The text sits away from the corner, so drawing it moves a canvas.
        expect(drawn.hitBoxCorrectionOffset, isNot(Offset.zero));
        final recorder = ui.PictureRecorder();
        _TwiceLook.states.clear();
        drawn.paint(
          Canvas(recorder),
          tester.getSize(find.byType(RoundedBackgroundText)),
        );
        recorder.endRecording().dispose();

        // Before the text, after drawing it once and after drawing it again.
        expect(_TwiceLook.states, hasLength(3));
        expect(_TwiceLook.states[1], _TwiceLook.states[0]);
        expect(_TwiceLook.states[2], _TwiceLook.states[0]);
      });

      testWidgets('takes the outline and the room of an app\'s look', (
        tester,
      ) async {
        await pumpLayer(tester, buildLayer());
        final plain = tester.getSize(find.byType(RoundedBackgroundText));

        await pumpLayer(tester, buildLayer(effect: bounce));
        final rendered = text(tester);

        expect(rendered.outlineColor, pink);
        expect(rendered.outlineWidth, greaterThan(0));
        expect(rendered.effectReach, isNot(Offset.zero));
        expect(
          tester.getSize(find.byType(RoundedBackgroundText)).height,
          greaterThan(plain.height + rendered.effectReach.dy),
        );
      });

      testWidgets('shows the still frame without a playback position', (
        tester,
      ) async {
        await pumpLayer(tester, buildLayer(effect: glitch));

        expect(
          painter(tester).slices,
          glitch.slicesAt(text(tester).text.style!.fontSize!, burstFrame),
        );
      });

      testWidgets('holds the still frame on text with highlights', (
        tester,
      ) async {
        await pumpLayer(
          tester,
          buildLayer(
            effect: glitch,
            highlights: const [
              TextHighlight(
                start: 0,
                end: 3,
                startTime: Duration.zero,
                endTime: Duration(seconds: 4),
              ),
            ],
          ),
          playTimeNotifier: playTime,
        );

        playTime.value = timeOf(glitch, calmFrame);
        await tester.pump();

        expect(painter(tester).slices, isNotEmpty);
      });
    });

    group('captureAllLayers', () {
      Future<ui.Image> decode(Uint8List bytes) async =>
          (await (await ui.instantiateImageCodec(bytes)).getNextFrame()).image;

      Future<ExportedLayer> capture(
        WidgetTester tester,
        TextLayer layer,
      ) async {
        await pumpLayer(tester, layer, playTimeNotifier: playTime);
        late ExportedLayer exported;
        await tester.runAsync(() async {
          exported = (await Layer.captureAllLayers(
            layers: [layer],
            pixelRatio: 1,
            applyTransforms: false,
          )).single;
        });
        return exported;
      }

      testWidgets('captures every frame of a playing effect at one size', (
        tester,
      ) async {
        // The screen shows a calm frame; the capture must not depend on it.
        playTime.value = timeOf(glitch, calmFrame);
        final exported = await capture(tester, buildLayer(effect: glitch));

        expect(exported.effectFrames, hasLength(glitch.frameCount));
        expect(exported.effectFrameDuration, glitch.frameDuration);
        expect(exported.frames, hasLength(1));
        await tester.runAsync(() async {
          final base = await decode(exported.bytes);
          for (final frame in exported.effectFrames) {
            final image = await decode(frame);
            expect(image.width, base.width);
            expect(image.height, base.height);
            image.dispose();
          }
          base.dispose();
        });
        expect(
          listEquals(
            exported.effectFrames[calmFrame],
            exported.effectFrames[burstFrame],
          ),
          isFalse,
        );
        // The base image is the still frame.
        expect(exported.bytes, exported.effectFrames[glitch.stillFrame]);
      });

      testWidgets('captures every frame of an app\'s look at one size', (
        tester,
      ) async {
        final exported = await capture(tester, buildLayer(effect: bounce));

        expect(exported.effectFrames, hasLength(bounce.frameCount));
        expect(exported.effectFrameDuration, bounce.frameDuration);
        await tester.runAsync(() async {
          final base = await decode(exported.bytes);
          for (final frame in exported.effectFrames) {
            final image = await decode(frame);
            expect(image.width, base.width);
            expect(image.height, base.height);
            image.dispose();
          }
          base.dispose();
        });
        expect(
          listEquals(exported.effectFrames[0], exported.effectFrames[5]),
          isFalse,
        );
      });

      testWidgets('captures no frames for an effect that does not move', (
        tester,
      ) async {
        final exported = await capture(tester, buildLayer(effect: neon));

        expect(exported.effectFrames, isEmpty);
        expect(exported.effectFrameDuration, Duration.zero);
      });

      testWidgets('captures no frames for an effect held on its still frame', (
        tester,
      ) async {
        final exported = await capture(
          tester,
          buildLayer(
            effect: glitch,
            highlights: const [
              TextHighlight(
                start: 0,
                end: 3,
                startTime: Duration.zero,
                endTime: Duration(seconds: 1),
              ),
            ],
          ),
        );

        expect(exported.effectFrames, isEmpty);
      });
    });
  });

  group('TextEditor effect', () {
    final key = GlobalKey<TextEditorState>();
    TextLayer? result;

    Future<TextEditorState> open(WidgetTester tester, TextLayer? layer) async {
      result = null;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await Navigator.of(context).push<TextLayer>(
                  MaterialPageRoute(
                    builder: (_) => TextEditor(
                      key: key,
                      theme: ThemeData.dark(),
                      layer: layer,
                      configs: const ProImageEditorConfigs(
                        textEditor: TextEditorConfigs(
                          style: TextEditorStyle(inputShadows: null),
                        ),
                      ),
                    ),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return key.currentState!;
    }

    Future<TextLayer?> finish(
      WidgetTester tester,
      TextEditorState editor,
    ) async {
      editor.done();
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('gives the edited text the effect it was set to', (
      tester,
    ) async {
      final editor = await open(tester, TextLayer(text: 'Hello'));
      editor.setEffect(neon);

      expect((await finish(tester, editor))!.effect, neon);
    });

    testWidgets('keeps the effect of the layer it edits', (tester) async {
      final editor = await open(tester, TextLayer(text: 'Hello', effect: neon));

      expect(editor.effect, neon);
      expect((await finish(tester, editor))!.effect, neon);
    });

    testWidgets('removes the effect when it is set to none', (tester) async {
      final editor = await open(tester, TextLayer(text: 'Hello', effect: neon));
      editor.setEffect(null);

      expect((await finish(tester, editor))!.effect, isNull);
    });

    testWidgets('draws the effect on the text being typed', (tester) async {
      final editor = await open(tester, TextLayer(text: 'Hello'));
      editor.setEffect(neon);
      await tester.pump();

      final field = tester.widget<RoundedBackgroundTextField>(
        find.byType(RoundedBackgroundTextField),
      );
      expect(field.style.shadows, isNotEmpty);
      expect(field.style.shadows!.every((s) => s.color == pink), isTrue);
    });

    testWidgets('lets an app\'s look draw the text being typed', (
      tester,
    ) async {
      final editor = await open(tester, TextLayer(text: 'Hello'));
      editor.setEffect(bounce);
      await tester.pump();

      final field = tester.widget<RoundedBackgroundTextField>(
        find.byType(RoundedBackgroundTextField),
      );
      expect(field.effectPaint?.effect, bounce);
      expect(field.outlineColor, pink);
      // The look draws the glyphs beneath, so the field leaves its own clear.
      final editable = tester.widget<TextField>(find.byType(TextField));
      expect(editable.style!.color, Colors.transparent);
      final beneath = tester.widget<RoundedBackgroundText>(
        find.descendant(
          of: find.byType(RoundedBackgroundTextField),
          matching: find.byType(RoundedBackgroundText),
        ),
      );
      expect(beneath.effectPaint?.effect, bounce);
      expect(beneath.text.style!.color, isNot(Colors.transparent));

      editor.setEffect(null);
      await tester.pumpAndSettle();
    });

    testWidgets('plays an animated effect while the text is typed', (
      tester,
    ) async {
      final editor = await open(tester, TextLayer(text: 'Hello'));
      editor.setEffect(shine);
      await tester.pump();

      RoundedBackgroundTextField field() =>
          tester.widget<RoundedBackgroundTextField>(
            find.byType(RoundedBackgroundTextField),
          );
      // The band rests at the start of the loop and has crossed half the
      // text a third of a second in.
      expect(field().gradient, isNull);
      await tester.pump(const Duration(milliseconds: 400));
      expect(field().gradient, isNotNull);

      editor.setEffect(null);
      await tester.pumpAndSettle();
    });
  });
}

/// Glass, and nothing the look draws itself.
class _OnlyGlassLook extends CustomTextLayerEffect {
  const _OnlyGlassLook();

  @override
  String get id => 'test-only-glass';

  @override
  TextLayerGlass? glassFor(TextLayerEffect effect, double fontSize) =>
      TextLayerGlass(refraction: fontSize / 5, bevel: fontSize / 24);
}

/// A look that drops the text down by its frame, with an outline and room
/// of its own.
class _BounceLook extends CustomTextLayerEffect {
  const _BounceLook();

  @override
  String get id => 'test-bounce';

  @override
  int get frameRate => 10;

  @override
  int get frameCount => 10;

  @override
  ({double width, Color color}) outlineFor(
    TextLayerEffect effect,
    double fontSize, {
    required double width,
    required Color color,
  }) => (width: fontSize * 0.05, color: effect.color);

  @override
  Offset reachFor(
    TextLayerEffect effect,
    double fontSize, {
    List<Shadow> shadows = const [],
  }) => Offset(0, frameCount.toDouble());

  @override
  bool get paintsText => true;

  @override
  void paint(
    TextLayerEffect effect,
    Canvas canvas,
    Size size, {
    required double fontSize,
    required int frame,
    required void Function(Canvas canvas) paintText,
  }) {
    canvas
      ..save()
      ..translate(0, frame.toDouble());
    paintText(canvas);
    canvas.restore();
  }
}

/// A look that draws the text twice, noting the transform and the save
/// count of the canvas before it and after each time.
class _TwiceLook extends CustomTextLayerEffect {
  const _TwiceLook();

  /// The state of the canvas each time it is noted, as its save count
  /// followed by its transform. Static, since the look is const.
  static final List<List<double>> states = [];

  @override
  String get id => 'test-twice';

  @override
  bool get paintsText => true;

  @override
  void paint(
    TextLayerEffect effect,
    Canvas canvas,
    Size size, {
    required double fontSize,
    required int frame,
    required void Function(Canvas canvas) paintText,
  }) {
    void note() => states.add([
      canvas.getSaveCount().toDouble(),
      ...canvas.getTransform(),
    ]);
    note();
    paintText(canvas);
    note();
    paintText(canvas);
    note();
  }
}
