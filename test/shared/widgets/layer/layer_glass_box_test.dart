import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pro_image_editor/core/models/layers/layer.dart';
import 'package:pro_image_editor/features/text_editor/widgets/rounded_background_text/rounded_background_text.dart';
import 'package:pro_image_editor/shared/services/shader_manager.dart';
import 'package:pro_image_editor/shared/widgets/extended/repaint/extended_render_repaint_boundary.dart';
import 'package:pro_image_editor/shared/widgets/extended/repaint/extended_repaint_boundary.dart';
import 'package:pro_image_editor/shared/widgets/layer/widgets/layer_glass_box.dart';
import 'package:pro_image_editor/shared/widgets/layer/widgets/layer_mask_box.dart';

/// Letters cut from glass and nothing else, so only the bend shows.
class _Glass extends CustomTextLayerEffect {
  const _Glass();

  static const glass = TextLayerGlass(
    refraction: -9,
    bevel: 4,
    blur: 1,
    dispersion: 0.3,
  );

  @override
  String get id => 'test-glass';

  @override
  TextLayerGlass? glassFor(TextLayerEffect effect, double fontSize) => glass;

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
  }) {}
}

/// A picture without a straight or a flat part, so any bend shows.
class _Pattern extends CustomPainter {
  const _Pattern();

  @override
  void paint(Canvas canvas, Size size) {
    for (var y = 0.0; y < size.height; y++) {
      for (var x = 0.0; x < size.width; x++) {
        final v = 128 + 50 * math.sin(x / 7) + 50 * math.cos(y / 6);
        canvas.drawRect(
          Rect.fromLTWH(x, y, 1, 1),
          Paint()
            ..isAntiAlias = false
            ..color = Color.fromARGB(255, v.round(), v.round(), v.round()),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Pattern oldDelegate) => false;
}

/// The left [share] of a box.
class _LeftShare extends CustomClipper<Rect> {
  const _LeftShare(this.share);

  final double share;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * share, size.height);

  @override
  bool shouldReclip(_LeftShare oldClipper) => oldClipper.share != share;
}

class _Pixels {
  _Pixels(this.width, this.height, this.data);

  static Future<_Pixels> of(ui.Image image) async {
    final data = (await image.toByteData())!;
    return _Pixels(image.width, image.height, data);
  }

  final int width;
  final int height;
  final ByteData data;

  double _raw(int x, int y, int channel) => data
      .getUint8(
        (y.clamp(0, height - 1) * width + x.clamp(0, width - 1)) * 4 + channel,
      )
      .toDouble();

  /// The channels at [p], between the middles of the pixels around it.
  double at(Offset p, int channel) {
    final x = p.dx - 0.5;
    final y = p.dy - 0.5;
    final x0 = x.floor();
    final y0 = y.floor();
    final fx = x - x0;
    final fy = y - y0;
    return (_raw(x0, y0, channel) * (1 - fx) + _raw(x0 + 1, y0, channel) * fx) *
            (1 - fy) +
        (_raw(x0, y0 + 1, channel) * (1 - fx) +
                _raw(x0 + 1, y0 + 1, channel) * fx) *
            fy;
  }
}

void main() {
  const canvas = Size(240, 160);

  // The tests of a package find its shader under another path than an app.
  setUpAll(() async {
    ShaderManager.instance.programs[ShaderMode.glass] =
        await ui.FragmentProgram.fromAsset('lib/shared/shaders/glass.frag');
  });
  tearDownAll(() => ShaderManager.instance.programs.remove(ShaderMode.glass));

  setUp(() => TextLayerEffect.registerCustom(const _Glass()));
  tearDown(() => TextLayerEffect.unregisterCustom('test-glass'));

  RoundedBackgroundText text({bool isGlass = true}) => RoundedBackgroundText(
    'HO',
    maxTextWidth: double.infinity,
    backgroundColor: const Color(0x00000000),
    enableHitBoxCorrection: true,
    reserveEffectSpace: true,
    style: const TextStyle(fontSize: 70, color: Color(0xFFFFFFFF)),
    effectPaint: TextLayerEffectPaint(
      effect: isGlass
          ? const TextLayerEffect.custom('test-glass')
          : const TextLayerEffect.custom('test-missing'),
      fontSize: 70,
      frame: 0,
    ),
  );

  final boundary = GlobalKey();

  Future<void> pump(
    WidgetTester tester,
    Widget? above, {
    Widget Function(Widget child)? around,
  }) async {
    tester.view
      ..physicalSize = canvas
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox.fromSize(
            size: canvas,
            child: ExtendedRepaintBoundary(
              key: boundary,
              child: (around ?? (child) => child)(
                Stack(
                  children: [
                    const Positioned.fill(
                      child: RepaintBoundary(
                        child: CustomPaint(painter: _Pattern()),
                      ),
                    ),
                    if (above != null) Center(child: above),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<_Pixels> capture(WidgetTester tester, {double pixelRatio = 1}) async {
    final box =
        boundary.currentContext!.findRenderObject()!
            as ExtendedRenderRepaintBoundary;
    return (await tester.runAsync(() async {
      final image = await box.toImage(pixelRatio: pixelRatio);
      final pixels = await _Pixels.of(image);
      image.dispose();
      return pixels;
    }))!;
  }

  /// How far [shown] is from the formula worked out on [source] for the glass
  /// of the text on screen, and how far [source] itself is, on average over
  /// the edges of the letters.
  Future<({double formula, double untouched, int count})> compare(
    WidgetTester tester, {
    required _Pixels source,
    required _Pixels shown,
    double opacity = 1,
    double pixelRatio = 1,
  }) async {
    final paint = tester.renderObject<RenderCustomPaint>(
      find.descendant(
        of: find.byType(RoundedBackgroundText),
        matching: find.byType(CustomPaint),
      ),
    );
    final toCanvas = Matrix4.diagonal3Values(pixelRatio, pixelRatio, 1)
      ..multiply(
        paint.getTransformTo(boundary.currentContext!.findRenderObject()!),
      );
    final toText = Matrix4.inverted(toCanvas);
    final scale =
        MatrixUtils.transformPoint(toCanvas, const Offset(1, 0)) -
        MatrixUtils.transformPoint(toCanvas, Offset.zero);
    final glass = _Glass.glass.scaled(scale.distance);

    const density = 4.0;
    final map = (await tester.runAsync(() async {
      final image = await text().toImage(
        tester.element(find.byType(RoundedBackgroundText)),
        size: paint.size,
        pixelRatio: density,
        glass: _Glass.glass,
      );
      return _Pixels.of(image);
    }))!;
    double mapAt(Offset p, int channel) {
      final local = MatrixUtils.transformPoint(toText, p);
      if (!(Offset.zero & paint.size).contains(local)) return 0;
      return map.at(local * density, channel) / 255;
    }

    var count = 0;
    var formula = 0.0;
    var untouched = 0.0;
    final reach = math.max(1.0, glass.bevel * 0.35);
    for (var y = 0.5; y < source.height; y++) {
      for (var x = 0.5; x < source.width; x++) {
        final p = Offset(x, y);
        final cover = mapAt(p, 0);
        if (cover < 0.99) continue;
        double slope(Offset by) =>
            (mapAt(p + by, 1) - mapAt(p - by, 1)) / (2 * reach);
        final bend =
            Offset(slope(Offset(reach, 0)), slope(Offset(0, reach))) *
            glass.bevel *
            2.5066 *
            glass.refraction;
        // The flat middle shows the picture as it is.
        if (bend.distance < 3) continue;
        for (final (channel, share) in [
          (0, 1 - glass.dispersion),
          (1, 1.0),
          (2, 1 + glass.dispersion),
        ]) {
          var expected = 0.2 * source.at(p + bend * share, channel);
          for (var i = 0; i < 8; i++) {
            final around = Offset.fromDirection(i * math.pi / 4) * glass.blur;
            expected += 0.1 * source.at(p + around + bend * share, channel);
          }
          final before = source.at(p, channel);
          expected = before + (expected - before) * opacity;
          final value = shown.at(p, channel);
          count++;
          formula += (value - expected).abs();
          untouched += (value - before).abs();
        }
      }
    }
    return (
      formula: formula / count,
      untouched: untouched / count,
      count: count,
    );
  }

  Future<void> expectGlass(
    WidgetTester tester,
    Widget glass, {
    double opacity = 1,
    double pixelRatio = 1,
    double tolerance = 3,
  }) async {
    await pump(tester, null);
    final source = await capture(tester, pixelRatio: pixelRatio);
    await pump(tester, glass);
    final shown = await capture(tester, pixelRatio: pixelRatio);
    final result = await compare(
      tester,
      source: source,
      shown: shown,
      opacity: opacity,
      pixelRatio: pixelRatio,
    );
    expect(result.count, greaterThan(300));
    expect(result.untouched, greaterThan(9));
    expect(result.formula, lessThan(tolerance));
  }

  group(LayerGlassBox, () {
    group('finds the glass on the screen', () {
      ({LayerGlassPlacement placement, Rect clip})? located;
      void Function()? onFrame;

      /// The screen counts as the target only while a frame is drawn for it.
      Future<void> locate(WidgetTester tester) async {
        final box = tester.renderObject<RenderLayerGlassBox>(
          find.byType(LayerGlassBox),
        );
        onFrame = () => located = box.locateGlass();
        tester.binding.addPersistentFrameCallback((_) => onFrame?.call());
        addTearDown(() => onFrame = null);
        tester.binding.scheduleFrame();
        await tester.pump();
      }

      /// The pixel of the screen at the corner of the map.
      Offset cornerOnScreen(LayerGlassPlacement placement) {
        final [a, b, c, d, e, f] = placement.toMap;
        final det = a * e - b * d;
        return Offset((-c * e + b * f) / det, (-a * f + c * d) / det);
      }

      testWidgets('in its pixels, past what moves and fades it', (
        tester,
      ) async {
        await pump(
          tester,
          LayerGlassBox(
            enabled: true,
            child: Opacity(
              opacity: 0.5,
              child: Transform.scale(scale: 1.5, child: text()),
            ),
          ),
        );
        tester.view.devicePixelRatio = 2;
        await locate(tester);

        final placement = located!.placement;
        expect(placement.opacity, 0.5);
        expect(placement.targetSize, canvas);
        // Twice the pixels, one and a half times the size.
        expect(placement.glass, _Glass.glass.scaled(3));
        final painted = tester.renderObject<RenderBox>(
          find.descendant(
            of: find.byType(RoundedBackgroundText),
            matching: find.byType(CustomPaint),
          ),
        );
        final corner = cornerOnScreen(placement);
        final textCorner = painted.localToGlobal(Offset.zero) * 2;
        // The map holds the text with some room for its rounded edges.
        expect((corner - textCorner).distance, lessThan(100));
        expect(
          located!.clip
              .inflate(1)
              .contains(
                tester
                    .renderObject<RenderBox>(find.byType(LayerGlassBox))
                    .globalToLocal(
                      painted.localToGlobal(painted.size.center(Offset.zero)),
                    ),
              ),
          isTrue,
        );
      });

      testWidgets('and follows it', (tester) async {
        Widget moved(double x) => LayerGlassBox(
          enabled: true,
          child: Transform.translate(offset: Offset(x, 0), child: text()),
        );
        await pump(tester, moved(0));
        await locate(tester);
        final before = cornerOnScreen(located!.placement);
        await pump(tester, moved(30));

        final after = cornerOnScreen(located!.placement);
        expect(after.dx - before.dx, closeTo(30, 0.01));
        expect(after.dy - before.dy, closeTo(0, 0.01));
      });

      testWidgets('with the picture around it that its edges show', (
        tester,
      ) async {
        await pump(tester, LayerGlassBox(enabled: true, child: text()));
        await locate(tester);

        final painted = tester.renderObject<RenderBox>(
          find.descendant(
            of: find.byType(RoundedBackgroundText),
            matching: find.byType(CustomPaint),
          ),
        );
        const glass = _Glass.glass;
        final reach =
            glass.refraction.abs() * (1 + glass.dispersion) + glass.blur;
        final shape = Offset.zero & painted.size;
        expect(located!.clip.width, greaterThan(shape.width + reach * 2));
        expect(located!.clip.height, greaterThan(shape.height + reach * 2));
      });

      testWidgets('as far as nothing clips it', (tester) async {
        Widget clipped(double share) => LayerGlassBox(
          enabled: true,
          child: ClipRect(clipper: _LeftShare(share), child: text()),
        );
        await pump(tester, clipped(0.5));
        await locate(tester);
        final width = tester.getSize(find.byType(RoundedBackgroundText)).width;
        expect(located!.clip.right, closeTo(width / 2, 1));

        // One that reveals nothing yet, such as a wipe that starts.
        located = null;
        await pump(tester, clipped(0));
        expect(located, isNull);
      });

      testWidgets(
        'but none in a text that is not glass, hidden or turned off',
        (tester) async {
          for (final widget in [
            LayerGlassBox(enabled: true, child: text(isGlass: false)),
            LayerGlassBox(
              enabled: true,
              child: Opacity(opacity: 0, child: text()),
            ),
            const LayerGlassBox(enabled: true),
          ]) {
            await pump(tester, widget);
            await locate(tester);
            expect(located, isNull);
            await tester.pumpWidget(const SizedBox());
          }
        },
      );
    });

    testWidgets('paints the text alone while it is off', (tester) async {
      await pump(tester, LayerGlassBox(enabled: false, child: text()));
      final box = tester.renderObject<RenderLayerGlassBox>(
        find.byType(LayerGlassBox),
      );
      expect(box.alwaysNeedsCompositing, isFalse);

      await pump(tester, LayerGlassBox(enabled: true, child: text()));
      expect(box.alwaysNeedsCompositing, isTrue);
      expect(tester.takeException(), isNull);
    });

    group('bends the picture', () {
      testWidgets('through a text', (tester) async {
        await expectGlass(tester, LayerGlassBox(enabled: true, child: text()));
      });

      testWidgets('through a turned, grown and faded text', (tester) async {
        await expectGlass(
          tester,
          LayerGlassBox(
            enabled: true,
            child: Opacity(
              opacity: 0.6,
              child: Transform.rotate(
                angle: 0.4,
                child: Transform.scale(scale: 1.2, child: text()),
              ),
            ),
          ),
          opacity: 0.6,
        );
      });

      testWidgets('through a mirrored text', (tester) async {
        await expectGlass(
          tester,
          LayerGlassBox(
            enabled: true,
            child: Transform.flip(flipX: true, child: text()),
          ),
        );
      });

      testWidgets('through a text between two pixels', (tester) async {
        await expectGlass(
          tester,
          Transform.translate(
            offset: const Offset(0.4, 0.3),
            child: LayerGlassBox(enabled: true, child: text()),
          ),
          // The map lies between the pixels as well, which softens it.
          tolerance: 4,
        );
      });

      testWidgets('in an image larger than the screen', (tester) async {
        await expectGlass(
          tester,
          LayerGlassBox(enabled: true, child: text()),
          pixelRatio: 2,
        );
      });

      testWidgets('in a layer as large as the screen', (tester) async {
        // Faded as little as takes a layer.
        Widget faded(Widget child) => Opacity(opacity: 0.996, child: child);
        await pump(tester, null, around: faded);
        final source = await capture(tester);
        await pump(
          tester,
          LayerGlassBox(enabled: true, child: text()),
          around: faded,
        );
        final result = await compare(
          tester,
          source: source,
          shown: await capture(tester),
        );

        expect(result.count, greaterThan(300));
        expect(result.untouched, greaterThan(9));
        expect(result.formula, lessThan(3));
      });

      testWidgets('but not in a layer smaller than the screen', (tester) async {
        // The filter reads that layer, and where it lies is unknown to it.
        Widget dialog(Widget child) => Padding(
          padding: const EdgeInsets.fromLTRB(37, 13, 11, 29),
          child: ClipRect(child: Opacity(opacity: 0.996, child: child)),
        );
        await pump(tester, null, around: dialog);
        final source = await capture(tester);
        await pump(
          tester,
          LayerGlassBox(enabled: true, child: text()),
          around: dialog,
        );
        final shown = await capture(tester);

        var most = 0;
        for (var i = 0; i < source.data.lengthInBytes; i++) {
          most = math.max(
            most,
            (source.data.getUint8(i) - shown.data.getUint8(i)).abs(),
          );
        }
        expect(most, lessThan(3));
      });

      testWidgets('only inside a mask', (tester) async {
        Widget masked(LayerMask? mask) => LayerGlassBox(
          enabled: true,
          child: LayerMaskBox(mask: mask, child: text()),
        );
        await pump(tester, null);
        final source = await capture(tester);
        await pump(
          tester,
          masked(
            const LayerMask(
              shape: LayerMaskShape.rectangle,
              center: Offset(0.25, 0.5),
              size: Size(0.5, 1),
            ),
          ),
        );
        final shown = await capture(tester);

        double change(Rect area) {
          var most = 0.0;
          for (var y = area.top + 0.5; y < area.bottom; y++) {
            for (var x = area.left + 0.5; x < area.right; x++) {
              final p = Offset(x, y);
              most = math.max(most, (shown.at(p, 1) - source.at(p, 1)).abs());
            }
          }
          return most;
        }

        expect(change(const Rect.fromLTRB(0, 0, 118, 160)), greaterThan(20));
        expect(change(const Rect.fromLTRB(122, 0, 240, 160)), lessThan(1));
      });
    }, skip: !ui.ImageFilter.isShaderFilterSupported);
  });
}
