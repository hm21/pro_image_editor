import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:pro_image_editor/shared/widgets/layer/layer_widget.dart';

typedef _Match = bool Function(int r, int g, int b, int a);

/// The pixels of an exported image.
class _Pixels {
  _Pixels(this.width, this.height, this.data);

  static Future<_Pixels> decode(Uint8List png) async {
    final codec = await ui.instantiateImageCodec(png);
    final image = (await codec.getNextFrame()).image;
    final data = (await image.toByteData())!;
    final pixels = _Pixels(image.width, image.height, data);
    image.dispose();
    codec.dispose();
    return pixels;
  }

  final int width;
  final int height;
  final ByteData data;

  Size get size => Size(width.toDouble(), height.toDouble());

  bool matches(int x, int y, _Match match) {
    final i = (y * width + x) * 4;
    return match(
      data.getUint8(i),
      data.getUint8(i + 1),
      data.getUint8(i + 2),
      data.getUint8(i + 3),
    );
  }

  /// Where the pixels [match] accepts lie within [rows], all by default.
  Rect? boundsOf(_Match match, {(int, int)? rows}) {
    final (top, bottom) = rows ?? (0, height);
    Rect? bounds;
    for (var y = top; y < bottom; y++) {
      for (var x = 0; x < width; x++) {
        if (!matches(x, y, match)) continue;
        final pixel = Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1);
        bounds = bounds?.expandToInclude(pixel) ?? pixel;
      }
    }
    return bounds;
  }

  int count(_Match match) {
    var count = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (matches(x, y, match)) count++;
      }
    }
    return count;
  }
}

/// Draws the text from its parts, as it shows without a look.
class _PartsEffect extends CustomTextLayerEffect {
  const _PartsEffect();

  @override
  String get id => 'highlight-style-parts';

  @override
  bool get paintsContent => true;

  @override
  void paintContent(
    TextLayerEffect effect,
    Canvas canvas,
    Size size, {
    required double fontSize,
    required int frame,
    required TextLayerEffectContent content,
  }) => content.paint(canvas);
}

/// Draws the text letter by letter, where each one stands.
class _LettersEffect extends _PartsEffect {
  const _LettersEffect();

  @override
  String get id => 'highlight-style-letters';

  @override
  void paintContent(
    TextLayerEffect effect,
    Canvas canvas,
    Size size, {
    required double fontSize,
    required int frame,
    required TextLayerEffectContent content,
  }) => content
    ..paintBackground(canvas)
    ..paintLetters(canvas);
}

class _GlassEffect extends CustomTextLayerEffect {
  const _GlassEffect();

  @override
  String get id => 'highlight-style-glass';

  @override
  TextLayerGlass? glassFor(TextLayerEffect effect, double fontSize) =>
      const TextLayerGlass(refraction: 8, bevel: 2);
}

void main() {
  const highlightColor = Color(0xFFFFD60A);
  const markColor = Color(0xFFFF00FF);
  const background = Color(0xFF0000FF);

  bool isMark(int r, int g, int b, int a) =>
      r == 0xFF && g == 0 && b == 0xFF && a == 0xFF;
  bool isLit(int r, int g, int b, int a) =>
      r == 0xFF && g == 0xD6 && b == 0x0A && a == 0xFF;
  bool isPlain(int r, int g, int b, int a) =>
      r == 0xFF && g == 0xFF && b == 0xFF && a == 0xFF;
  bool isLetter(int r, int g, int b, int a) =>
      isLit(r, g, b, a) || isPlain(r, g, b, a);
  bool isDrawn(int r, int g, int b, int a) => a > 0;

  setUpAll(() {
    for (final effect in const [
      _PartsEffect(),
      _LettersEffect(),
      _GlassEffect(),
    ]) {
      TextLayerEffect.registerCustom(effect);
    }
  });

  /// One highlight per word of [text], a second each.
  List<TextHighlight> wordsOf(String text) => [
    for (final (index, word) in RegExp(r'\S+').allMatches(text).indexed)
      TextHighlight(
        start: word.start,
        end: word.end,
        startTime: Duration(seconds: index),
        endTime: Duration(seconds: index + 1),
      ),
  ];

  TextLayer buildLayer(
    String text,
    TextHighlightStyle style, {
    Color background = const Color(0x00000000),
    TextAlign align = TextAlign.center,
    double curvature = 0,
    List<Shadow>? shadows,
    TextLayerBox? box,
    TextLayerEffect? effect,
    List<TextHighlight>? highlights,
  }) => TextLayer(
    text: text,
    color: const Color(0xFFFFFFFF),
    background: background,
    align: align,
    curvature: curvature,
    textStyle: TextStyle(shadows: shadows),
    box: box,
    effect: effect,
    highlights: highlights ?? wordsOf(text),
    highlightColor: highlightColor,
    highlightStyle: style,
  );

  Future<ExportedLayer> export(
    WidgetTester tester,
    TextLayer layer, {
    TextEditorConfigs textEditor = const TextEditorConfigs(),
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              LayerWidget(
                key: UniqueKey(),
                editorBodySize: const Size(400, 400),
                layer: layer,
                configs: ProImageEditorConfigs(textEditor: textEditor),
              ),
            ],
          ),
        ),
      ),
    );
    final exported = await tester.runAsync(
      () => Layer.captureAllLayers(
        layers: [layer],
        pixelRatio: 1,
        applyTransforms: false,
      ),
    );
    return exported!.single;
  }

  /// The images of [exported] with each of its highlights active, in order.
  Future<List<_Pixels>> highlightsOf(
    WidgetTester tester,
    ExportedLayer exported,
  ) async {
    final images = await tester.runAsync(
      () async => [
        for (final bytes in exported.highlightBytes.values)
          await _Pixels.decode(bytes),
      ],
    );
    expect(images, hasLength((exported.layer as TextLayer).highlights.length));
    return images!;
  }

  Future<List<_Pixels>> capture(
    WidgetTester tester,
    TextLayer layer, {
    TextEditorConfigs textEditor = const TextEditorConfigs(),
  }) async =>
      highlightsOf(tester, await export(tester, layer, textEditor: textEditor));

  /// Expects that nothing [image] shows is cut off at its edges.
  void expectWhole(_Pixels image) {
    final drawn = image.boundsOf(isDrawn)!;
    expect(drawn.left, greaterThan(0));
    expect(drawn.top, greaterThan(0));
    expect(drawn.right, lessThan(image.width));
    expect(drawn.bottom, lessThan(image.height));
  }

  group('an enlarged highlight', () {
    const pop = TextHighlightStyle(scale: 1.5);

    testWidgets('widens the background with its line', (tester) async {
      final images = await capture(
        tester,
        buildLayer('Hello world', pop, background: background),
      );
      for (final image in images) {
        final letters = image.boundsOf(isLetter)!;
        final row = letters.center.dy.toInt();
        final drawn = image.boundsOf(isDrawn, rows: (row, row + 1))!;
        expect(drawn.left, lessThan(letters.left - 4));
        expect(drawn.right, greaterThan(letters.right + 4));
      }
    });

    testWidgets('keeps its box clear of its own shadow', (tester) async {
      // Lit in the color of the box, so the box is one even area. The test
      // font fills these letters down to the baseline only, so the shadow
      // would show below them.
      final images = await capture(
        tester,
        buildLayer(
          'ÉÉÉÉÉ ÉÉÉÉÉ',
          const TextHighlightStyle(scale: 1.5, boxColor: highlightColor),
          shadows: const [Shadow(blurRadius: 6)],
        ),
      );
      for (final image in images) {
        final marked = image.boundsOf(isLit)!;
        // Inside of the rounded corners.
        final box = Rect.fromLTRB(
          marked.left + 10,
          marked.top + 2,
          marked.right - 10,
          marked.bottom - 2,
        );
        for (var y = box.top.toInt(); y < box.bottom; y++) {
          for (var x = box.left.toInt(); x < box.right; x++) {
            expect(image.matches(x, y, isLit), isTrue, reason: 'at $x, $y');
          }
        }
      }
    });

    testWidgets('draws its marks below the letters of the next line', (
      tester,
    ) async {
      const text = 'aa bb\naaaaa';
      final plain = await capture(tester, buildLayer(text, pop));
      final marked = await capture(
        tester,
        buildLayer(
          text,
          const TextHighlightStyle(scale: 1.5, boxColor: markColor),
        ),
      );
      for (final index in [0, 1]) {
        expect(marked[index].count(isMark), greaterThan(0));
        expect(marked[index].count(isPlain), plain[index].count(isPlain));
      }
    });

    testWidgets('wraps the text so it stays inside of the layer bounds', (
      tester,
    ) async {
      final configs = TextEditorConfigs(
        layerBounds: (size) => Offset.zero & size,
      );
      for (final align in [TextAlign.center, TextAlign.left, TextAlign.right]) {
        for (final shown in [const Color(0x00000000), background]) {
          final layer = buildLayer(
            'aaaa bbbb cccc dddd eeee ffff',
            pop,
            align: align,
            background: shown,
          );
          final images = await capture(tester, layer, textEditor: configs);
          for (final image in images) {
            final drawn = image.boundsOf(isDrawn)!;
            // The layer keeps its center, in the middle of the bounds.
            final center = image.width / 2;
            expect(center - drawn.left, lessThanOrEqualTo(201));
            expect(drawn.right - center, lessThanOrEqualTo(201));
            expect(
              image.boundsOf(isLit)!.width,
              closeTo(images.first.boundsOf(isLit)!.width, 1.5),
            );
          }
        }
      }
    });

    testWidgets('keeps the aligned end of its line in a box', (tester) async {
      const box = TextLayerBox(size: Size(260, 80));
      for (final align in [TextAlign.left, TextAlign.right]) {
        TextLayer build(TextHighlightStyle style) =>
            buildLayer('aaa bbb', style, align: align, box: box);
        final small = await capture(tester, build(const TextHighlightStyle()));
        final large = await capture(tester, build(pop));
        for (final index in [0, 1]) {
          final before = small[index].boundsOf(isLetter)!;
          final after = large[index].boundsOf(isLetter)!;
          expect(
            large[index].boundsOf(isLit)!.width,
            greaterThan(small[index].boundsOf(isLit)!.width * 1.2),
          );
          if (align == TextAlign.left) {
            expect(after.left, closeTo(before.left, 1));
          } else {
            expect(after.right, closeTo(before.right, 1));
          }
          expectWhole(large[index]);
        }
      }
    });

    testWidgets('grows only as far as its line has room in a box', (
      tester,
    ) async {
      const box = TextLayerBox(size: Size(200, 80));
      for (final align in [TextAlign.left, TextAlign.center]) {
        final images = await capture(
          tester,
          buildLayer(
            'aaa bbb',
            const TextHighlightStyle(scale: 3),
            align: align,
            box: box,
          ),
        );
        for (final image in images) {
          expectWhole(image);
        }
      }
    });

    testWidgets('moves the letters of bent text apart along the curve', (
      tester,
    ) async {
      const text = 'aaaa bbbb cccc';
      for (final curvature in [0.5, 1.0, -0.7]) {
        final plain = await capture(
          tester,
          buildLayer(text, const TextHighlightStyle(), curvature: curvature),
        );
        final images = await capture(
          tester,
          buildLayer(
            text,
            const TextHighlightStyle(scale: 1.4, boxColor: markColor),
            curvature: curvature,
          ),
        );
        for (final index in [0, 1, 2]) {
          expectWhole(images[index]);
          // Neither the box nor the larger letters cover the others.
          final before = plain[index].count(isPlain);
          expect(images[index].count(isPlain), closeTo(before, before * 0.06));
        }
      }
    });

    testWidgets('leaves the rest of a text without spaces as it is', (
      tester,
    ) async {
      // Letters that join, which are drawn as one piece otherwise.
      const text = 'سسسسسسسس';
      const highlights = [
        TextHighlight(
          start: 0,
          end: 4,
          startTime: Duration.zero,
          endTime: Duration(seconds: 1),
        ),
        TextHighlight(
          start: 4,
          end: 8,
          startTime: Duration(seconds: 1),
          endTime: Duration(seconds: 2),
        ),
      ];
      final plain = await capture(
        tester,
        buildLayer(text, const TextHighlightStyle(), highlights: highlights),
      );
      final images = await capture(
        tester,
        buildLayer(text, pop, highlights: highlights),
      );
      for (final index in [0, 1]) {
        expect(
          images[index].boundsOf(isLit)!.width,
          closeTo(plain[index].boundsOf(isLit)!.width * 1.5, 2),
        );
        expect(
          images[index].boundsOf(isPlain)!.width,
          closeTo(plain[index].boundsOf(isPlain)!.width, 2),
        );
      }
    });

    testWidgets('looks the same drawn by an effect from its parts', (
      tester,
    ) async {
      TextLayer build([String? effect]) => buildLayer(
        'Hello world',
        const TextHighlightStyle(scale: 1.5, boxColor: markColor),
        background: background,
        shadows: effect == 'highlight-style-letters'
            ? null
            : const [Shadow(blurRadius: 4)],
        effect: effect == null ? null : TextLayerEffect.custom(effect),
      );
      final plain = await capture(tester, build());
      final parts = await capture(tester, build('highlight-style-parts'));
      final letters = await capture(tester, build('highlight-style-letters'));
      for (final index in [0, 1]) {
        expect(
          parts[index].data.buffer.asUint8List(),
          plain[index].data.buffer.asUint8List(),
        );
        expect(
          letters[index].boundsOf(isLit)!.width,
          closeTo(plain[index].boundsOf(isLit)!.width, 1),
        );
        expect(
          letters[index].boundsOf(isPlain)!.width,
          closeTo(plain[index].boundsOf(isPlain)!.width, 1),
        );
      }
    });
  });

  group('a highlight on its own', () {
    const alone = TextHighlightStyle(
      scale: 1.5,
      visibility: TextHighlightVisibility.onlyHighlight,
    );

    testWidgets('shows the whole background around it', (tester) async {
      TextLayer build(TextHighlightStyle style) =>
          buildLayer('Hello world', style, background: background);
      final plain = await capture(tester, build(const TextHighlightStyle()));
      final images = await capture(tester, build(alone));
      for (final index in [0, 1]) {
        expect(
          images[index].boundsOf(isDrawn)!.height,
          closeTo(plain[index].boundsOf(isDrawn)!.height * 1.5, 2),
        );
      }
    });

    testWidgets('stands upright in the center of bent text', (tester) async {
      final images = await capture(
        tester,
        buildLayer('aaaa bbbb cccc', alone, curvature: 0.5),
      );
      final upright = images[1].boundsOf(isLit)!;
      for (final image in images) {
        expectWhole(image);
        final word = image.boundsOf(isLit)!;
        expect(word.center.dx, closeTo(image.width / 2, 1.5));
        expect(word.center.dy, closeTo(upright.center.dy, 1.5));
        // As the one that already stands in the middle of the curve.
        expect(word.width, closeTo(upright.width, 2));
        expect(word.height, closeTo(upright.height, 2));
      }
    });
  });

  group('text up to the highlight', () {
    const upTo = TextHighlightStyle(
      visibility: TextHighlightVisibility.upToHighlight,
    );

    testWidgets('keeps the background around every line', (tester) async {
      for (final align in [TextAlign.center, TextAlign.right]) {
        // The second line shows as much as the first is wide, but starts
        // further left.
        final images = await capture(
          tester,
          buildLayer(
            'aaaaa\nbbbbb cccccc',
            upTo,
            background: background,
            align: align,
          ),
        );
        final image = images[1];
        Rect pillAround(Rect letters) {
          final row = letters.center.dy.toInt();
          return image.boundsOf(isDrawn, rows: (row, row + 1))!;
        }

        for (final isLine in [isPlain, isLit]) {
          final letters = image.boundsOf(isLine)!;
          final pill = pillAround(letters);
          expect(letters.left - pill.left, inInclusiveRange(4, 9));
          expect(pill.right - letters.right, inInclusiveRange(4, 9));
        }
        // The corner between the two lines adds nothing outside of them.
        expect(
          image.boundsOf(isDrawn)!.right,
          closeTo(pillAround(image.boundsOf(isPlain)!).right, 1),
        );
      }
    });
  });

  group('text cut from glass', () {
    Future<ExportedLayer> exportGlass(
      WidgetTester tester,
      TextHighlightStyle style,
    ) => export(
      tester,
      buildLayer(
        'Hello world',
        style,
        effect: const TextLayerEffect.custom('highlight-style-glass'),
      ),
    );

    testWidgets('has a map per highlight that changes its shape', (
      tester,
    ) async {
      for (final style in const [
        TextHighlightStyle(scale: 1.5),
        TextHighlightStyle(visibility: TextHighlightVisibility.upToHighlight),
        TextHighlightStyle(
          scale: 1.5,
          visibility: TextHighlightVisibility.onlyHighlight,
        ),
      ]) {
        final exported = await exportGlass(tester, style);
        final map = exported.glass!.map;
        expect(map.frames, hasLength(exported.frames.length));

        final images = await highlightsOf(tester, exported);
        final maps = await highlightsOf(tester, map);
        for (final index in [0, 1]) {
          final letters = images[index].boundsOf(isLetter)!;
          final glass = maps[index].boundsOf((r, g, b, a) => r > 0x7F)!;
          expect(maps[index].size, images[index].size);
          expect(glass.left, closeTo(letters.left, 1));
          expect(glass.top, closeTo(letters.top, 1));
          expect(glass.right, closeTo(letters.right, 1));
          expect(glass.bottom, closeTo(letters.bottom, 1));
        }
      }
    });

    testWidgets('shares one map between highlights that only add color', (
      tester,
    ) async {
      final exported = await exportGlass(
        tester,
        const TextHighlightStyle(boxColor: markColor),
      );
      expect(exported.highlightBytes, hasLength(2));
      expect(exported.glass!.map.highlightBytes, isEmpty);
      expect(exported.glass!.map.frames, hasLength(1));
    });
  });
}
