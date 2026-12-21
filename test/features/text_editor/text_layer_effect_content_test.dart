import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/features/text_editor/utils/rounded_background_painter.dart';
import 'package:pro_image_editor/pro_image_editor.dart';

void main() {
  const white = Color(0xFFFFFFFF);
  const red = Color(0xFFFF0000);
  const fontSize = 40.0;
  const canvasSize = Size(320, 160);
  const look = TextLayerEffect.custom('test-parts', intensity: 1);

  late _PartsLook parts;

  setUp(() {
    parts = _PartsLook();
    TextLayerEffect.registerCustom(parts);
  });
  tearDown(() => TextLayerEffect.unregisterCustom('test-parts'));

  RoundedBackgroundText buildText(
    String text, {
    TextStyle style = const TextStyle(fontSize: fontSize, color: white),
    TextLayerEffect? effect = look,
    Color? backgroundColor,
    double outlineWidth = 0,
    double curvature = 0,
    int? visibleLength,
    TextGradient? gradient,
    int frame = 0,
  }) => RoundedBackgroundText(
    text,
    style: style,
    maxTextWidth: double.infinity,
    enableHitBoxCorrection: true,
    reserveEffectSpace: true,
    backgroundColor: backgroundColor,
    outlineWidth: outlineWidth,
    outlineColor: red,
    curvature: curvature,
    visibleLength: visibleLength,
    gradient: gradient,
    effectPaint: effect == null
        ? null
        : TextLayerEffectPaint(
            effect: effect,
            fontSize: fontSize,
            frame: frame,
          ),
  );

  /// The pixels of [text], as RGBA.
  Future<Uint8List> pixels(
    WidgetTester tester,
    RoundedBackgroundText text, {
    int? maxLines,
  }) async {
    late BuildContext context;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: DefaultTextStyle(
          style: const TextStyle(),
          maxLines: maxLines,
          child: Builder(
            builder: (builderContext) {
              context = builderContext;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    final bytes = await tester.runAsync(() async {
      final image = await text.toImage(
        context,
        size: canvasSize,
        pixelRatio: 1,
      );
      final data = await image.toByteData();
      image.dispose();
      return data!.buffer.asUint8List();
    });
    return bytes!;
  }

  /// The columns of [bytes] that show anything, from the first to the last.
  ({int left, int right})? drawnColumns(Uint8List bytes) {
    final width = canvasSize.width.toInt();
    int? left;
    int? right;
    for (var i = 3; i < bytes.length; i += 4) {
      if (bytes[i] < 40) continue;
      final x = (i ~/ 4) % width;
      if (left == null || x < left) left = x;
      if (right == null || x > right) right = x;
    }
    return left == null ? null : (left: left, right: right!);
  }

  /// How many pixels of [bytes] are exactly [color].
  int pixelsIn(Uint8List bytes, Color color) {
    final argb = color.toARGB32();
    var count = 0;
    for (var i = 0; i < bytes.length; i += 4) {
      if (bytes[i] == (argb >> 16 & 0xFF) &&
          bytes[i + 1] == (argb >> 8 & 0xFF) &&
          bytes[i + 2] == (argb & 0xFF) &&
          bytes[i + 3] == 0xFF) {
        count++;
      }
    }
    return count;
  }

  int drawnPixels(Uint8List bytes) {
    var count = 0;
    for (var i = 3; i < bytes.length; i += 4) {
      if (bytes[i] >= 40) count++;
    }
    return count;
  }

  group(TextLayerEffectContent, () {
    group('paint', () {
      testWidgets('draws the text as it shows without a look', (tester) async {
        const style = TextStyle(
          fontSize: fontSize,
          color: white,
          shadows: [Shadow(color: red, offset: Offset(6, 6))],
        );
        final plain = await pixels(
          tester,
          buildText(
            'Hi you',
            style: style,
            effect: null,
            outlineWidth: 2,
            backgroundColor: const Color(0xFF0000FF),
          ),
        );
        final parted = await pixels(
          tester,
          buildText(
            'Hi you',
            style: style,
            outlineWidth: 2,
            backgroundColor: const Color(0xFF0000FF),
          ),
        );

        expect(drawnPixels(plain), greaterThan(0));
        expect(listEquals(parted, plain), isTrue);
      });
    });

    group('parts', () {
      testWidgets('keep the shadows of the text out of its shape', (
        tester,
      ) async {
        const style = TextStyle(
          fontSize: fontSize,
          color: white,
          shadows: [Shadow(color: red, offset: Offset(0, 50))],
        );
        parts.draw = (canvas, content) => content.paintGlyphs(canvas);
        final shape = await pixels(tester, buildText('Hi', style: style));
        parts.draw = (canvas, content) => content.paintShadows(canvas);
        final shadow = await pixels(tester, buildText('Hi', style: style));

        bool showsRed(Uint8List bytes) {
          for (var i = 0; i < bytes.length; i += 4) {
            if (bytes[i + 3] > 40 && bytes[i + 1] < 40) return true;
          }
          return false;
        }

        expect(drawnPixels(shape), greaterThan(0));
        expect(showsRed(shape), isFalse);
        expect(showsRed(shadow), isTrue);
      });
    });

    group('lines', () {
      testWidgets('box every line of the text', (tester) async {
        await pixels(tester, buildText('Hello\nyou'));

        final lines = parts.content!.lines;
        expect(lines, hasLength(2));
        expect(lines.first.width, greaterThan(lines.last.width));
        expect(lines.last.top, greaterThanOrEqualTo(lines.first.bottom - 1));
      });

      testWidgets('reach as far as the text shows while it types itself out', (
        tester,
      ) async {
        await pixels(tester, buildText('Hello\nyou'));
        final whole = parts.content!.lines.first;
        await pixels(tester, buildText('Hello\nyou', visibleLength: 2));

        final shown = parts.content!.lines;
        expect(shown, hasLength(1));
        expect(shown.single.left, whole.left);
        expect(shown.single.width, lessThan(whole.width));
      });
    });

    group('letters', () {
      testWidgets('leave out the spaces and keep joined scripts whole', (
        tester,
      ) async {
        await pixels(tester, buildText('Hi you'));
        expect(parts.content!.letters.map((letter) => letter.text), [
          'H',
          'i',
          'y',
          'o',
          'u',
        ]);

        await pixels(tester, buildText('مرحبا'));
        expect(parts.content!.letters.map((letter) => letter.text), ['مرحبا']);
      });

      testWidgets('keep their index while the text types itself out', (
        tester,
      ) async {
        await pixels(tester, buildText('Hello'));
        final whole = parts.content!.letters;
        await pixels(tester, buildText('Hello', visibleLength: 2));

        expect(whole, hasLength(5));
        expect(parts.content!.letters, whole);
      });
    });

    group('paintLetters', () {
      testWidgets('draws every letter where the text has it', (tester) async {
        for (final curvature in [0.0, 0.6]) {
          parts.draw = null;
          final whole = await pixels(
            tester,
            buildText('Hello', curvature: curvature, outlineWidth: 2),
          );
          parts.draw = (canvas, content) => content.paintLetters(canvas);
          final letters = await pixels(
            tester,
            buildText('Hello', curvature: curvature, outlineWidth: 2),
          );

          expect(drawnPixels(whole), greaterThan(0));
          expect(drawnColumns(letters), drawnColumns(whole));
          expect(
            drawnPixels(letters),
            closeTo(drawnPixels(whole), drawnPixels(whole) * 0.02),
          );
        }
      });

      testWidgets('draws only the letters that show', (tester) async {
        parts.draw = (canvas, content) => content.paintLetters(canvas);
        final two = await pixels(tester, buildText('HHHHH', visibleLength: 2));
        final five = await pixels(tester, buildText('HHHHH'));

        expect(drawnPixels(two), greaterThan(0));
        expect(drawnPixels(two), closeTo(drawnPixels(five) * 2 / 5, 100));
      });

      testWidgets('draws only the letters it is asked for', (tester) async {
        parts.draw = (canvas, content) =>
            content.paintLetters(canvas, where: (letter) => letter.index == 1);
        final bytes = await pixels(tester, buildText('HHH'));

        final columns = drawnColumns(bytes)!;
        final second = parts.content!.letters[1].rect;
        // Glyphs snap to a fraction of a pixel.
        expect(columns.left, greaterThanOrEqualTo(second.left.floor() - 1));
        expect(columns.right, lessThanOrEqualTo(second.right.ceil() + 1));
      });

      testWidgets('moves a letter with its shadow', (tester) async {
        const style = TextStyle(
          fontSize: fontSize,
          color: white,
          shadows: [Shadow(color: red, offset: Offset(6, 6))],
        );
        parts.draw = (canvas, content) => content.paintLetters(canvas);
        final still = await pixels(tester, buildText('H', style: style));
        parts.draw = (canvas, content) => content.paintLetters(
          canvas,
          place: (canvas, letter) => canvas.translate(60, 0),
        );
        final moved = await pixels(tester, buildText('H', style: style));

        final from = drawnColumns(still)!;
        final to = drawnColumns(moved)!;
        // Glyphs snap to a fraction of a pixel.
        expect(to.left - from.left, closeTo(60, 1));
        expect(to.right - from.right, closeTo(60, 1));
        expect(drawnPixels(moved), closeTo(drawnPixels(still), 100));
        // The part of the shadow the letter leaves uncovered.
        final shadow = pixelsIn(still, red);
        expect(shadow, greaterThan(300));
        expect(pixelsIn(moved, red), greaterThan(shadow * 0.75));
      });

      testWidgets('shows another letter centered where one stands', (
        tester,
      ) async {
        parts.draw = (canvas, content) =>
            content.paintLetters(canvas, replace: (letter) => 'i');
        // A word of a script that joins its letters is one wide letter.
        final bytes = await pixels(tester, buildText('مرحبا'));

        final columns = drawnColumns(bytes)!;
        final letter = parts.content!.letters.single.rect;
        expect(columns.right - columns.left, lessThan(letter.width));
        expect(
          (columns.left + columns.right) / 2,
          closeTo(letter.center.dx, 2),
        );
      });

      testWidgets('fills the letters in a color and leaves their outline', (
        tester,
      ) async {
        const green = Color(0xFF00FF00);
        const dark = TextStyle(fontSize: fontSize, color: Color(0xFF000000));
        parts.draw = (canvas, content) =>
            content.paintLetters(canvas, fillColor: green);

        // One line that can be taken apart, and one that cannot.
        for (final maxLines in [null, 1]) {
          final bytes = await pixels(
            tester,
            buildText('HHH', style: dark, outlineWidth: 3),
            maxLines: maxLines,
          );

          expect(pixelsIn(bytes, green), greaterThan(300));
          expect(pixelsIn(bytes, red), greaterThan(300));
          expect(pixelsIn(bytes, const Color(0xFF000000)), 0);
        }
      });

      testWidgets('fills a letter that stands in for an emoji', (tester) async {
        const green = Color(0xFF00FF00);
        parts.draw = (canvas, content) => content.paintLetters(
          canvas,
          replace: (letter) => 'H',
          fillColor: green,
        );
        final bytes = await pixels(tester, buildText('\u{1F600}'));

        expect(pixelsIn(bytes, green), greaterThan(300));
        expect(pixelsIn(bytes, white), 0);
      });

      testWidgets('draws what spaces carry on', (tester) async {
        for (final style in [
          const TextStyle(
            fontSize: fontSize,
            color: white,
            decoration: TextDecoration.underline,
            decorationThickness: 3,
          ),
          TextStyle(
            fontSize: fontSize,
            color: white,
            background: Paint()..color = red,
          ),
        ]) {
          parts.draw = null;
          final whole = await pixels(tester, buildText('H  H', style: style));
          parts.draw = (canvas, content) => content.paintLetters(canvas);
          final letters = await pixels(tester, buildText('H  H', style: style));

          /// The rows that show anything in the middle of the gap.
          int rowsInGap(Uint8List bytes) {
            final gap = parts.content!.lines.single.center.dx.round();
            final width = canvasSize.width.toInt();
            var rows = 0;
            for (var y = 0; y < canvasSize.height; y++) {
              if (bytes[(y * width + gap) * 4 + 3] >= 40) rows++;
            }
            return rows;
          }

          expect(rowsInGap(whole), greaterThan(0));
          expect(rowsInGap(letters), closeTo(rowsInGap(whole), 1));
        }
      });

      testWidgets('copies the letters once for every frame of a look', (
        tester,
      ) async {
        parts.draw = (canvas, content) => content.paintLetters(canvas);

        /// The copies the text on screen draws, one per pass.
        Future<List<Object>> copies(RoundedBackgroundText text) async {
          await tester.pumpWidget(
            Directionality(textDirection: TextDirection.ltr, child: text),
          );
          final paint = tester.widget<CustomPaint>(
            find.descendant(
              of: find.byType(RoundedBackgroundText),
              matching: find.byType(CustomPaint),
            ),
          );
          return (paint.painter! as RoundedBackgroundTextPainter)
              .copiedLetters!
              .values
              .toList();
        }

        RoundedBackgroundText at(
          int frame, {
          String text = 'Hello',
          Color color = white,
          double shadow = 1,
          double outlineWidth = 2,
          int? visibleLength,
          TextGradient? gradient,
        }) => buildText(
          text,
          frame: frame,
          style: TextStyle(
            fontSize: fontSize,
            color: color,
            shadows: [Shadow(offset: Offset(shadow, shadow))],
          ),
          outlineWidth: outlineWidth,
          visibleLength: visibleLength,
          gradient: gradient,
        );

        final first = await copies(at(0));
        // The fill, the outline, and the two that cast the shadow.
        expect(first, hasLength(4));
        // Shadows may move without the letters.
        final second = await copies(at(1, shadow: 3));
        for (final (index, copy) in second.indexed) {
          expect(copy, same(first[index]));
        }

        for (final changed in [
          at(2, text: 'Hallo'),
          at(2, color: red),
          at(2, outlineWidth: 4),
          at(2, visibleLength: 2),
          at(2, gradient: const TextGradient(colors: [white, red])),
        ]) {
          expect((await copies(changed)).first, isNot(same(first.first)));
          expect((await copies(at(3))).first, isNot(same(first.first)));
        }
      });

      testWidgets('draws a text it cannot take apart whole', (tester) async {
        parts.draw = (canvas, content) => content.paintLetters(canvas);
        final bytes = await pixels(tester, buildText('Hello'), maxLines: 1);

        expect(parts.content!.letters, isEmpty);
        expect(drawnPixels(bytes), greaterThan(0));
      });
    });

    group('bend', () {
      testWidgets('bends a path as the text is bent', (tester) async {
        await pixels(tester, buildText('Hello you'));
        final straight = parts.content!;
        final line = Path()..addRect(straight.lines.single);
        expect(straight.bend(line).getBounds(), straight.lines.single);

        await pixels(tester, buildText('Hello you', curvature: 0.5));
        final bent = parts.content!;
        final lineBounds = bent.lines.single;
        final path = bent.bend(Path()..addRect(lineBounds));
        expect(path.getBounds().height, greaterThan(lineBounds.height));
        expect(path.getBounds().overlaps(bent.bounds), isTrue);
      });
    });
  });
}

/// Draws the text with [draw], or as it is without one.
class _PartsLook extends CustomTextLayerEffect {
  void Function(Canvas canvas, TextLayerEffectContent content)? draw;

  /// What the last call got.
  TextLayerEffectContent? content;

  @override
  String get id => 'test-parts';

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
  }) {
    this.content = _Snapshot(content);
    (draw ?? (canvas, content) => content.paint(canvas))(canvas, content);
  }
}

/// What a content says about its text, kept after the text is disposed.
class _Snapshot extends TextLayerEffectContent {
  _Snapshot(this._content)
    : bounds = _content.bounds,
      lines = _content.lines,
      letters = _content.letters;

  final TextLayerEffectContent _content;

  @override
  final Rect bounds;

  @override
  final List<Rect> lines;

  @override
  final List<TextLayerEffectLetter> letters;

  @override
  Path bend(Path path) => _content.bend(path);

  @override
  void paintBackground(Canvas canvas) => _content.paintBackground(canvas);

  @override
  void paintShadows(Canvas canvas) => _content.paintShadows(canvas);

  @override
  void paintGlyphs(Canvas canvas) => _content.paintGlyphs(canvas);

  @override
  void paintFill(Canvas canvas) => _content.paintFill(canvas);

  @override
  void paintLetters(
    Canvas canvas, {
    bool Function(TextLayerEffectLetter letter)? where,
    void Function(Canvas canvas, TextLayerEffectLetter letter)? place,
    String? Function(TextLayerEffectLetter letter)? replace,
    Color? fillColor,
  }) => _content.paintLetters(
    canvas,
    where: where,
    place: place,
    replace: replace,
    fillColor: fillColor,
  );
}
