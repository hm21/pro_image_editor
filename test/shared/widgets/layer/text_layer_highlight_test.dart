import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/features/text_editor/utils/rounded_background_painter.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:pro_image_editor/shared/widgets/layer/layer_widget.dart';

void main() {
  group('Text layer highlights', () {
    const highlightColor = Color(0xFFFFD60A);

    late ValueNotifier<Duration> playTime;

    setUp(() => playTime = ValueNotifier(Duration.zero));
    tearDown(() => playTime.dispose());

    TextLayer buildLayer() => TextLayer(
      text: 'Hello world',
      color: const Color(0xFFFFFFFF),
      background: const Color(0xFF0000FF),
      startTime: const Duration(seconds: 1),
      endTime: const Duration(seconds: 3),
      highlights: const [
        TextHighlight(
          start: 0,
          end: 5,
          startTime: Duration.zero,
          endTime: Duration(milliseconds: 500),
        ),
        TextHighlight(
          start: 6,
          end: 11,
          startTime: Duration(milliseconds: 500),
          endTime: Duration(seconds: 1),
        ),
      ],
      highlightColor: highlightColor,
    );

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

    /// The text painted in [highlightColor], or `null` when no part is.
    String? highlightedText(WidgetTester tester) {
      final customPaint = tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint &&
              widget.painter is RoundedBackgroundTextPainter,
        ),
      );
      final painter = customPaint.painter! as RoundedBackgroundTextPainter;
      String? highlighted;
      painter.painter.text!.visitChildren((span) {
        if (span is TextSpan && span.style?.color == highlightColor) {
          highlighted = span.text;
          return false;
        }
        return true;
      });
      return highlighted;
    }

    group('preview', () {
      testWidgets('highlights the word the playback position is on', (
        tester,
      ) async {
        await pumpLayer(tester, buildLayer(), playTimeNotifier: playTime);

        playTime.value = const Duration(milliseconds: 1200);
        await tester.pump();
        expect(highlightedText(tester), 'Hello');

        playTime.value = const Duration(milliseconds: 1700);
        await tester.pump();
        expect(highlightedText(tester), 'world');

        playTime.value = const Duration(milliseconds: 2500);
        await tester.pump();
        expect(highlightedText(tester), isNull);
      });

      testWidgets('highlights nothing without a playback position', (
        tester,
      ) async {
        await pumpLayer(tester, buildLayer());

        expect(highlightedText(tester), isNull);
      });
    });

    group('captureAllLayers', () {
      /// The image size and the mean x of the pixels in [highlightColor], or
      /// `null` for the mean when there are none.
      Future<({Size size, double? highlightCenterX})> inspect(
        Uint8List bytes,
      ) async {
        final codec = await ui.instantiateImageCodec(bytes);
        final image = (await codec.getNextFrame()).image;
        final data = (await image.toByteData())!;
        var count = 0;
        var sumX = 0;
        for (var i = 0; i < data.lengthInBytes; i += 4) {
          if (data.getUint8(i) == 0xFF &&
              data.getUint8(i + 1) == 0xD6 &&
              data.getUint8(i + 2) == 0x0A) {
            count++;
            sumX += (i ~/ 4) % image.width;
          }
        }
        final size = Size(image.width.toDouble(), image.height.toDouble());
        image.dispose();
        codec.dispose();
        return (size: size, highlightCenterX: count == 0 ? null : sumX / count);
      }

      testWidgets(
        'captures the base without a highlight and each word lit on its own',
        (tester) async {
          final layer = buildLayer();
          await pumpLayer(tester, layer, playTimeNotifier: playTime);
          // The screen shows "Hello" lit; the base capture must not.
          playTime.value = const Duration(milliseconds: 1200);
          await tester.pump();

          await tester.runAsync(() async {
            final exported = await Layer.captureAllLayers(
              layers: [layer],
              pixelRatio: 1,
              applyTransforms: false,
            );

            expect(exported, hasLength(1));
            final result = exported.single;
            expect(result.highlightBytes.keys, [0, 1]);

            final base = await inspect(result.bytes);
            final hello = await inspect(result.highlightBytes[0]!);
            final world = await inspect(result.highlightBytes[1]!);

            expect(base.highlightCenterX, isNull);
            expect(hello.size, base.size);
            expect(world.size, base.size);
            expect(hello.highlightCenterX, lessThan(base.size.width / 2));
            expect(world.highlightCenterX, greaterThan(base.size.width / 2));
          });
        },
      );

      testWidgets('renders the base exactly as the screen paints it', (
        tester,
      ) async {
        // Captured from the on-screen boundary, since it has no highlights.
        final plain = buildLayer()..highlights = [];
        // Captured through the model renderer.
        final highlighted = buildLayer();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  for (final layer in [plain, highlighted])
                    LayerWidget(
                      editorBodySize: const Size(400, 400),
                      layer: layer,
                      configs: const ProImageEditorConfigs(),
                    ),
                ],
              ),
            ),
          ),
        );

        await tester.runAsync(() async {
          final exported = await Layer.captureAllLayers(
            layers: [plain, highlighted],
            pixelRatio: 2,
            applyTransforms: false,
          );

          Future<Uint8List> pixels(Uint8List png) async {
            final codec = await ui.instantiateImageCodec(png);
            final image = (await codec.getNextFrame()).image;
            final data = await image.toByteData();
            image.dispose();
            codec.dispose();
            return data!.buffer.asUint8List();
          }

          expect(exported[1].highlightBytes, isNotEmpty);
          expect(
            await pixels(exported[1].bytes),
            await pixels(exported[0].bytes),
          );
        });
      });

      testWidgets('renders a wrapped base exactly as the screen paints it', (
        tester,
      ) async {
        // Fits on one line when centered, but sits near the right edge, so it
        // has to wrap to stay inside.
        TextLayer buildWrappedLayer() =>
            buildLayer()..offset = const Offset(120, 0);
        final plain = buildWrappedLayer()..highlights = [];
        final highlighted = buildWrappedLayer();
        final configs = ProImageEditorConfigs(
          textEditor: TextEditorConfigs(
            layerBounds: (editorBodySize) => Offset.zero & editorBodySize,
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  for (final layer in [plain, highlighted])
                    LayerWidget(
                      editorBodySize: const Size(400, 400),
                      layer: layer,
                      configs: configs,
                    ),
                ],
              ),
            ),
          ),
        );
        // 80 px from the right edge leaves room for 160 px.
        expect(
          tester.getSize(find.byType(RoundedBackgroundText).first).width,
          lessThanOrEqualTo(160),
        );

        await tester.runAsync(() async {
          final exported = await Layer.captureAllLayers(
            layers: [plain, highlighted],
            pixelRatio: 1,
            applyTransforms: false,
          );

          Future<Uint8List> pixels(Uint8List png) async {
            final codec = await ui.instantiateImageCodec(png);
            final image = (await codec.getNextFrame()).image;
            final data = await image.toByteData();
            image.dispose();
            codec.dispose();
            return data!.buffer.asUint8List();
          }

          expect(exported[1].highlightBytes, isNotEmpty);
          expect(
            await pixels(exported[1].bytes),
            await pixels(exported[0].bytes),
          );
        });
      });

      group('with a highlight style', () {
        const markColor = Color(0xFFFF00FF);

        /// Where the pixels of [png] that [matches] accepts lie, or `null`
        /// when it accepts none, and the size of the image.
        Future<({Size size, Rect? bounds})> find(
          Uint8List png,
          bool Function(int r, int g, int b, int a) matches,
        ) async {
          final codec = await ui.instantiateImageCodec(png);
          final image = (await codec.getNextFrame()).image;
          final data = (await image.toByteData())!;
          Rect? bounds;
          for (var i = 0; i < data.lengthInBytes; i += 4) {
            if (!matches(
              data.getUint8(i),
              data.getUint8(i + 1),
              data.getUint8(i + 2),
              data.getUint8(i + 3),
            )) {
              continue;
            }
            final pixel = Rect.fromLTWH(
              ((i ~/ 4) % image.width).toDouble(),
              ((i ~/ 4) ~/ image.width).toDouble(),
              1,
              1,
            );
            bounds = bounds?.expandToInclude(pixel) ?? pixel;
          }
          final size = Size(image.width.toDouble(), image.height.toDouble());
          image.dispose();
          codec.dispose();
          return (size: size, bounds: bounds);
        }

        bool isMark(int r, int g, int b, int a) =>
            r == 0xFF && g == 0 && b == 0xFF && a == 0xFF;
        bool isLit(int r, int g, int b, int a) =>
            r == 0xFF && g == 0xD6 && b == 0x0A && a == 0xFF;
        bool isPlain(int r, int g, int b, int a) =>
            r == 0xFF && g == 0xFF && b == 0xFF && a == 0xFF;
        bool isDrawn(int r, int g, int b, int a) => a > 0;

        Future<ExportedLayer> capture(
          WidgetTester tester,
          TextHighlightStyle style, {
          Color background = const Color(0x00000000),
          String text = 'Hello world',
          List<Shadow>? shadows,
        }) async {
          final layer = buildLayer()
            ..text = text
            ..textStyle = TextStyle(shadows: shadows)
            ..background = background
            ..highlightStyle = style;
          await pumpLayer(tester, layer);
          final exported = await tester.runAsync(
            () => Layer.captureAllLayers(
              layers: [layer],
              pixelRatio: 1,
              applyTransforms: false,
            ),
          );
          return exported!.single;
        }

        testWidgets('draws a box behind the lit word only', (tester) async {
          final result = await capture(
            tester,
            const TextHighlightStyle(boxColor: markColor),
          );
          await tester.runAsync(() async {
            final base = await find(result.bytes, isMark);
            expect(base.bounds, isNull);
            for (final bytes in result.highlightBytes.values) {
              final box = await find(bytes, isMark);
              final word = await find(bytes, isLit);
              expect(box.size, base.size);
              expect(box.bounds!.left, lessThan(word.bounds!.left));
              expect(box.bounds!.right, greaterThan(word.bounds!.right));
              // The other word stays outside.
              expect(box.bounds!.width, lessThan(base.size.width * 0.6));
            }
          });
        });

        testWidgets('keeps the box clear of the text shadows', (tester) async {
          // Lit in the color of the box, so the box is one even area.
          final result = await capture(
            tester,
            const TextHighlightStyle(boxColor: Color(0xFFFFD60A)),
            shadows: const [Shadow(blurRadius: 6)],
          );
          await tester.runAsync(() async {
            for (final bytes in result.highlightBytes.values) {
              final box = await find(bytes, isLit);
              final codec = await ui.instantiateImageCodec(bytes);
              final image = (await codec.getNextFrame()).image;
              final data = (await image.toByteData())!;
              // Inside of the rounded corners.
              final inner = box.bounds!.deflate(6);
              for (var y = inner.top.toInt(); y < inner.bottom; y++) {
                for (var x = inner.left.toInt(); x < inner.right; x++) {
                  final offset = (y * image.width + x) * 4;
                  expect(
                    data.getUint32(offset),
                    0xFFD60AFF,
                    reason: 'at $x, $y',
                  );
                }
              }
              image.dispose();
              codec.dispose();
            }
          });
        });

        testWidgets('draws a line under the lit word', (tester) async {
          final result = await capture(
            tester,
            const TextHighlightStyle(underlineColor: markColor),
            // The test font fills this letter down to the baseline only, so it
            // does not cover the line.
            text: 'ÉÉÉÉÉ ÉÉÉÉÉ',
          );
          await tester.runAsync(() async {
            expect((await find(result.bytes, isMark)).bounds, isNull);
            for (final bytes in result.highlightBytes.values) {
              final line = await find(bytes, isMark);
              final word = await find(bytes, isLit);
              expect(line.bounds!.left, closeTo(word.bounds!.left, 1.5));
              expect(line.bounds!.right, closeTo(word.bounds!.right, 1.5));
              expect(
                line.bounds!.center.dy,
                greaterThan(word.bounds!.center.dy),
              );
              expect(line.bounds!.height, lessThan(word.bounds!.height / 3));
            }
          });
        });

        testWidgets('enlarges the lit word and moves the other one away', (
          tester,
        ) async {
          final plain = await capture(tester, const TextHighlightStyle());
          final result = await capture(
            tester,
            const TextHighlightStyle(scale: 1.5),
          );
          await tester.runAsync(() async {
            final base = await find(result.bytes, isDrawn);
            for (final index in [0, 1]) {
              final small = await find(plain.highlightBytes[index]!, isLit);
              final bytes = result.highlightBytes[index]!;
              final lit = await find(bytes, isLit);
              final other = await find(bytes, isPlain);
              final drawn = await find(bytes, isDrawn);

              expect(lit.size, base.size);
              expect(lit.bounds!.width, closeTo(small.bounds!.width * 1.5, 2));
              expect(lit.bounds!.overlaps(other.bounds!), isFalse);
              // Nothing is cut off at the edges of the capture.
              expect(drawn.bounds!.left, greaterThan(0));
              expect(drawn.bounds!.top, greaterThan(0));
              expect(drawn.bounds!.right, lessThan(drawn.size.width));
              expect(drawn.bounds!.bottom, lessThan(drawn.size.height));
            }
          });
        });

        testWidgets('shows the text up to the lit word', (tester) async {
          final result = await capture(
            tester,
            const TextHighlightStyle(
              visibility: TextHighlightVisibility.upToHighlight,
            ),
          );
          await tester.runAsync(() async {
            final base = await find(result.bytes, isDrawn);
            final first = await find(result.highlightBytes[0]!, isDrawn);
            final second = await find(result.highlightBytes[1]!, isDrawn);

            expect(first.size, base.size);
            expect(first.bounds!.left, base.bounds!.left);
            expect(first.bounds!.right, lessThan(base.size.width / 2));
            expect(second.bounds, base.bounds);
          });
        });

        testWidgets('shows the lit word alone in the center', (tester) async {
          final result = await capture(
            tester,
            const TextHighlightStyle(
              scale: 1.5,
              visibility: TextHighlightVisibility.onlyHighlight,
            ),
            background: const Color(0xFF0000FF),
          );
          await tester.runAsync(() async {
            final base = await find(result.bytes, isDrawn);
            for (final bytes in result.highlightBytes.values) {
              final word = await find(bytes, isLit);
              final drawn = await find(bytes, isDrawn);

              expect(word.size, base.size);
              expect((await find(bytes, isPlain)).bounds, isNull);
              expect(word.bounds!.center.dx, closeTo(base.size.width / 2, 1.5));
              // The background moves along with it.
              expect(
                drawn.bounds!.center.dx,
                closeTo(base.size.width / 2, 1.5),
              );
              expect(drawn.bounds!.width, lessThan(base.bounds!.width));
            }
          });
        });

        testWidgets('never enlarges a word past the layer bounds', (
          tester,
        ) async {
          final layer = buildLayer()
            ..text = 'Wonderful'
            ..background = const Color(0x00000000)
            ..highlights = const [
              TextHighlight(
                start: 0,
                end: 9,
                startTime: Duration.zero,
                endTime: Duration(seconds: 1),
              ),
            ]
            ..highlightStyle = const TextHighlightStyle(scale: 3);
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Stack(
                  children: [
                    LayerWidget(
                      editorBodySize: const Size(400, 400),
                      layer: layer,
                      configs: ProImageEditorConfigs(
                        textEditor: TextEditorConfigs(
                          layerBounds: (size) => Offset.zero & size,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.runAsync(() async {
            final exported = await Layer.captureAllLayers(
              layers: [layer],
              pixelRatio: 1,
              applyTransforms: false,
            );
            final word = await find(exported.single.highlightBytes[0]!, isLit);
            expect(word.bounds!.width, greaterThan(300));
            expect(word.bounds!.width, lessThanOrEqualTo(400));
          });
        });
      });

      testWidgets('captures no highlight images for plain text', (
        tester,
      ) async {
        final layer = TextLayer(text: 'Hello world');
        await pumpLayer(tester, layer, playTimeNotifier: playTime);

        await tester.runAsync(() async {
          final exported = await Layer.captureAllLayers(
            layers: [layer],
            pixelRatio: 1,
            applyTransforms: false,
          );

          expect(exported.single.bytes, isNotEmpty);
          expect(exported.single.highlightBytes, isEmpty);
        });
      });
    });
  });
}
