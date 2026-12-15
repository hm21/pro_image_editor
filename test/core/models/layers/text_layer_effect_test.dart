import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/core/models/layers/layer.dart';

void main() {
  group(TextLayerEffect, () {
    const glitch = TextLayerEffect(type: TextLayerEffectType.glitch);
    const shine = TextLayerEffect(type: TextLayerEffectType.shine);

    group('fromMap', () {
      test('reads what toMap writes', () {
        const effect = TextLayerEffect(
          type: TextLayerEffectType.block,
          color: Color(0xFF123456),
          intensity: 0.75,
        );

        expect(TextLayerEffect.fromMap(effect.toMap()), effect);
      });

      test('returns null for a type it does not know', () {
        expect(TextLayerEffect.fromMap({'type': 'sparkleStorm'}), isNull);
        expect(TextLayerEffect.fromMap({}), isNull);
      });

      test('keeps the intensity between 0 and 1', () {
        expect(
          TextLayerEffect.fromMap({'type': 'glow', 'intensity': 4})!.intensity,
          1,
        );
        expect(
          TextLayerEffect.fromMap({'type': 'glow', 'intensity': -1})!.intensity,
          0,
        );
      });
    });

    group('frameAt', () {
      test('stays on the first frame for an effect that does not move', () {
        const glow = TextLayerEffect(type: TextLayerEffectType.glow);

        expect(glow.isAnimated, isFalse);
        expect(glow.frameAt(const Duration(seconds: 1)), 0);
      });

      test('steps through the loop at the frame rate and starts over', () {
        expect(glitch.frameAt(Duration.zero), 0);
        expect(glitch.frameAt(const Duration(milliseconds: 84)), 1);
        expect(glitch.frameAt(const Duration(milliseconds: 1999)), 23);
        expect(glitch.frameAt(const Duration(seconds: 2)), 0);
        expect(shine.frameAt(const Duration(milliseconds: 1000)), 30);
      });

      test('shows the first frame before the layer starts', () {
        expect(glitch.frameAt(const Duration(seconds: -1)), 0);
      });
    });

    group('shadowsAt', () {
      test('grows with the font size', () {
        const glow = TextLayerEffect(type: TextLayerEffectType.glow);

        final small = glow.shadowsAt(20).map((s) => s.blurRadius);
        final large = glow.shadowsAt(40).map((s) => s.blurRadius);

        expect(large, [for (final r in small) closeTo(r * 2, 1e-9)]);
      });

      test('widens the glow with the intensity and keeps its bright core', () {
        double widest(double intensity) => TextLayerEffect(
          type: TextLayerEffectType.glow,
          intensity: intensity,
        ).shadowsAt(40).map((s) => s.blurRadius).reduce(math.max);
        double tightest(double intensity) => TextLayerEffect(
          type: TextLayerEffectType.glow,
          intensity: intensity,
        ).shadowsAt(40).map((s) => s.blurRadius).reduce(math.min);

        expect(widest(1), greaterThan(widest(0)));
        // A single wide shadow faded out over video (#11945).
        expect(tightest(1), lessThanOrEqualTo(40 * 0.12));
      });

      test('grows with the intensity', () {
        const weak = TextLayerEffect(
          type: TextLayerEffectType.rgbSplit,
          intensity: 0,
        );
        const strong = TextLayerEffect(
          type: TextLayerEffectType.rgbSplit,
          intensity: 1,
        );

        expect(
          strong.shadowsAt(40).first.offset.dx.abs(),
          greaterThan(weak.shadowsAt(40).first.offset.dx.abs()),
        );
        expect(weak.shadowsAt(40).first.offset.dx, isNot(0));
      });

      test('stacks the block from its far end to the glyphs', () {
        const block = TextLayerEffect(type: TextLayerEffectType.block);

        final shadows = block.shadowsAt(40);
        final distances = [for (final s in shadows) s.offset.distance];

        expect(shadows.length, greaterThanOrEqualTo(2));
        expect(distances, [...distances]..sort((a, b) => b.compareTo(a)));
        expect(shadows.every((s) => s.blurRadius == 0), isTrue);
      });

      test('splits the glitch more in a burst than between bursts', () {
        final calm = glitch.shadowsAt(40, frame: 0);
        final burst = glitch.shadowsAt(40, frame: 3);

        expect(
          burst.first.offset.dx.abs(),
          greaterThan(calm.first.offset.dx.abs()),
        );
      });
    });

    group('slicesAt', () {
      test('leaves the text whole between bursts', () {
        expect(glitch.slicesAt(40, 0), isEmpty);
      });

      test('cuts a burst into bands that cover the text without gaps', () {
        for (var frame = 0; frame < glitch.frameCount; frame++) {
          final slices = glitch.slicesAt(40, frame);
          if (slices.isEmpty) continue;
          expect(slices.first.top, 0);
          expect(slices.last.bottom, 1);
          for (var i = 1; i < slices.length; i++) {
            expect(slices[i].top, slices[i - 1].bottom);
          }
        }
        expect(glitch.slicesAt(40, 3), isNotEmpty);
      });

      test('is empty for every effect but the glitch', () {
        expect(shine.slicesAt(40, 3), isEmpty);
      });

      test('repeats with the loop', () {
        for (var frame = 0; frame < glitch.frameCount; frame++) {
          final next = frame + glitch.frameCount;
          expect(glitch.slicesAt(40, next), glitch.slicesAt(40, frame));
          expect(
            glitch.shadowsAt(40, frame: next),
            glitch.shadowsAt(40, frame: frame),
          );
        }
      });
    });

    group('reachFor', () {
      test('covers the glitch at every frame', () {
        for (final intensity in [0.0, 0.5, 1.0]) {
          final effect = glitch.copyWith(intensity: intensity);
          final reach = effect.reachFor(40);
          for (var frame = 0; frame < effect.frameCount; frame++) {
            final shift = effect
                .slicesAt(40, frame)
                .fold(
                  0.0,
                  (max, slice) => slice.dx.abs() > max ? slice.dx.abs() : max,
                );
            for (final shadow in effect.shadowsAt(40, frame: frame)) {
              expect(
                shadow.offset.dx.abs() + shift,
                lessThanOrEqualTo(reach.dx),
                reason: 'frame $frame at intensity $intensity',
              );
              expect(shadow.offset.dy, 0);
            }
          }
        }
      });

      test('covers the text\'s own shadows the bands slide along', () {
        const hard = Shadow(offset: Offset(12, 4));
        const soft = Shadow(offset: Offset(-2, 0), blurRadius: 6);
        final blur = Shadow.convertRadiusToSigma(soft.blurRadius) * 3;
        final reach = glitch.reachFor(40, shadows: const [hard, soft]);
        for (var frame = 0; frame < glitch.frameCount; frame++) {
          for (final slice in glitch.slicesAt(40, frame)) {
            expect(12 + slice.dx.abs(), lessThanOrEqualTo(reach.dx));
            expect(2 + blur + slice.dx.abs(), lessThanOrEqualTo(reach.dx));
          }
        }
        expect(
          reach.dx,
          greaterThan(glitch.reachFor(40).dx),
          reason: 'the hard shadow reaches past the color split',
        );
      });

      test('is zero for an effect drawn by its shadows alone', () {
        expect(
          const TextLayerEffect(type: TextLayerEffectType.neon).reachFor(40),
          Offset.zero,
        );
      });
    });

    group('gradientAt', () {
      const white = Color(0xFFFFFFFF);
      const red = Color(0xFFFF0000);
      const blue = Color(0xFF0000FF);

      test('leaves the fill alone for every effect but the shine', () {
        const gradient = TextGradient(colors: [red, blue]);

        expect(
          glitch.gradientAt(3, textColor: red, gradient: gradient),
          gradient,
        );
        expect(glitch.gradientAt(3, textColor: red), isNull);
      });

      test('leaves the fill alone while the band rests', () {
        expect(shine.gradientAt(40, textColor: red), isNull);
      });

      test('lays its band across the text color', () {
        final gradient = shine.gradientAt(shine.stillFrame, textColor: red)!;

        expect(gradient.isValid, isTrue);
        expect(gradient.colors, contains(white));
        expect(gradient.colors.first, red);
        expect(gradient.colors.last, red);
        expect(gradient.angle, TextLayerEffect.shineAngle);
      });

      test('lays its band into a gradient along its direction', () {
        const base = TextGradient(colors: [red, blue], angle: 1);

        final gradient = shine.gradientAt(
          shine.stillFrame,
          textColor: white,
          gradient: base,
        )!;

        expect(gradient.angle, 1);
        expect(gradient.colors.first, red);
        expect(gradient.colors.last, blue);
        expect(gradient.colors, contains(white));
      });

      test('keeps its stops between 0 and 1 in ascending order', () {
        for (var frame = 0; frame < shine.frameCount; frame++) {
          final stops = shine.gradientAt(frame, textColor: red)?.stops;
          if (stops == null) continue;
          expect(stops.first, 0);
          expect(stops.last, 1);
          for (var i = 1; i < stops.length; i++) {
            expect(stops[i], greaterThan(stops[i - 1]));
          }
        }
      });
    });

    group('custom', () {
      const look = _RippleLook();
      const ripple = TextLayerEffect.custom(
        'test-ripple',
        color: Color(0xFF00FF00),
        intensity: 0.25,
      );

      setUp(() => TextLayerEffect.registerCustom(look));
      tearDown(() => TextLayerEffect.unregisterCustom(look.id));

      test('reads what toMap writes', () {
        final read = TextLayerEffect.fromMap(ripple.toMap());

        expect(read, ripple);
        expect(read!.type, TextLayerEffectType.custom);
        expect(read.customId, 'test-ripple');
      });

      test('returns null for a custom effect without an id', () {
        expect(TextLayerEffect.fromMap({'type': 'custom'}), isNull);
        expect(TextLayerEffect.fromMap({'type': 'custom', 'id': ''}), isNull);
      });

      test('keeps a look that is not registered and draws nothing', () {
        const gradient = TextGradient(
          colors: [Color(0xFFFF0000), Color(0xFF0000FF)],
        );
        final lost = TextLayerEffect.fromMap(
          const TextLayerEffect.custom('not-registered').toMap(),
        )!;

        expect(lost.customId, 'not-registered');
        expect(lost.custom, isNull);
        expect(lost.isAnimated, isFalse);
        expect(lost.shadowsAt(40), isEmpty);
        expect(
          lost.gradientAt(
            0,
            textColor: const Color(0xFFFFFFFF),
            gradient: gradient,
          ),
          gradient,
        );
        expect(lost.reachFor(40), Offset.zero);
        expect(lost.paintsText, isFalse);
        final outline = lost.outlineFor(
          40,
          width: 2,
          color: const Color(0xFF000000),
        );
        expect(outline.width, 2);
        expect(outline.color, const Color(0xFF000000));
      });

      test('plays the loop of the registered look', () {
        expect(ripple.custom, same(look));
        expect(ripple.isAnimated, isTrue);
        expect(ripple.frameRate, 10);
        expect(ripple.frameCount, 20);
        expect(ripple.frameDuration, const Duration(milliseconds: 100));
        // Kept inside the loop.
        expect(ripple.stillFrame, 5);
        expect(ripple.frameAt(const Duration(milliseconds: 2150)), 1);
      });

      test('draws the shadows, fill, outline and reach of the look', () {
        const white = Color(0xFFFFFFFF);

        expect(ripple.shadowsAt(40, frame: 23), [
          const Shadow(color: Color(0xFF00FF00), offset: Offset(0, 3)),
        ]);
        expect(ripple.gradientAt(3, textColor: white)!.colors, [
          white,
          const Color(0xFF00FF00),
        ]);
        final outline = ripple.outlineFor(40, width: 2, color: white);
        expect(outline.width, 6);
        expect(outline.color, const Color(0xFF00FF00));
        expect(ripple.reachFor(40), const Offset(0, 40));
        expect(ripple.slicesAt(40, 3), isEmpty);
      });

      test('lets the look draw the text its own way', () {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        final painted = <int>[];

        ripple.paint(
          canvas,
          const Size(100, 40),
          fontSize: 40,
          frame: 22,
          paintText: (canvas) => painted.add(canvas.getSaveCount()),
        );
        recorder.endRecording().dispose();

        // Drawn once, inside the look's own save, at the frame in the loop.
        expect(painted, [2]);
        expect(look.lastFrame, 2);
      });

      test('draws a built-in effect once as it is', () {
        var painted = 0;

        glitch.paint(
          Canvas(ui.PictureRecorder()),
          const Size(100, 40),
          fontSize: 40,
          frame: 3,
          paintText: (_) => painted++,
        );

        expect(painted, 1);
        expect(glitch.paintsText, isFalse);
      });

      test('keeps its id through copyWith', () {
        final copy = ripple.copyWith(intensity: 0.9);

        expect(copy.customId, 'test-ripple');
        expect(copy.intensity, 0.9);
        expect(copy, isNot(ripple));
      });

      test('cannot turn a built-in effect into a look through copyWith', () {
        expect(
          () => glitch.copyWith(type: TextLayerEffectType.custom),
          throwsAssertionError,
        );
        expect(
          ripple.copyWith(type: TextLayerEffectType.glitch).customId,
          null,
        );
      });

      test('needs an id that is not empty', () {
        const nameless = _LoopLook('');

        expect(() => TextLayerEffect.custom(nameless.id), throwsAssertionError);
        expect(
          () => TextLayerEffect.registerCustom(nameless),
          throwsAssertionError,
        );
      });

      test('stays still unless it has a frame rate and frames to play', () {
        const looks = [
          _LoopLook('test-rate-only', frameRate: 10, stillFrame: 3),
          _LoopLook('test-frames-only', frameCount: 20, stillFrame: 5),
          _LoopLook('test-negative', frameRate: -10, frameCount: -20),
        ];
        for (final look in looks) {
          TextLayerEffect.registerCustom(look);
          addTearDown(() => TextLayerEffect.unregisterCustom(look.id));
          final effect = TextLayerEffect.custom(look.id);

          expect(effect.isAnimated, isFalse, reason: look.id);
          expect(effect.frameRate, 0, reason: look.id);
          expect(effect.frameCount, 1, reason: look.id);
          expect(effect.frameDuration, Duration.zero, reason: look.id);
          expect(effect.stillFrame, 0, reason: look.id);
          expect(effect.frameAt(const Duration(seconds: 1)), 0);
          // Drawn at frame 0, whatever frame it is asked for.
          expect(
            effect.shadowsAt(40, frame: 7).single.offset,
            Offset.zero,
            reason: look.id,
          );
        }
      });

      test('lists the registered looks as they were when read', () {
        const other = _LoopLook('test-other');
        TextLayerEffect.registerCustom(other);
        addTearDown(() => TextLayerEffect.unregisterCustom(other.id));

        final listed = TextLayerEffect.customEffects;
        expect(listed, containsAll([look, other]));
        for (final registered in listed) {
          TextLayerEffect.unregisterCustom(registered.id);
        }

        expect(listed, containsAll([look, other]));
        expect(TextLayerEffect.customEffects, isEmpty);
        expect(TextLayerEffect.customEffect(look.id), isNull);
      });
    });
  });
}

/// A look that shifts the text down by its frame, with a shadow, a fill and
/// an outline of its own.
class _RippleLook extends CustomTextLayerEffect {
  const _RippleLook();

  /// The frame [paint] was last called with. Static, since the look is
  /// const.
  static int? _lastFrame;

  /// See [_lastFrame].
  int? get lastFrame => _lastFrame;

  @override
  String get id => 'test-ripple';

  @override
  int get frameRate => 10;

  @override
  int get frameCount => 20;

  @override
  int get stillFrame => 25;

  @override
  List<Shadow> shadowsAt(TextLayerEffect effect, double fontSize, int frame) =>
      [Shadow(color: effect.color, offset: Offset(0, frame.toDouble()))];

  @override
  TextGradient? gradientAt(
    TextLayerEffect effect,
    int frame, {
    required Color textColor,
    TextGradient? gradient,
  }) => TextGradient(colors: [textColor, effect.color]);

  @override
  ({double width, Color color}) outlineFor(
    TextLayerEffect effect,
    double fontSize, {
    required double width,
    required Color color,
  }) => (width: width + fontSize * 0.1, color: effect.color);

  @override
  Offset reachFor(
    TextLayerEffect effect,
    double fontSize, {
    List<Shadow> shadows = const [],
  }) => Offset(0, fontSize);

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
    _lastFrame = frame;
    canvas
      ..save()
      ..translate(0, frame.toDouble());
    paintText(canvas);
    canvas.restore();
  }
}

/// A look with the loop it is given, whose shadow sits as far to the right
/// as the frame it is drawn at.
class _LoopLook extends CustomTextLayerEffect {
  const _LoopLook(
    this.id, {
    this.frameRate = 0,
    this.frameCount = 1,
    this.stillFrame = 0,
  });

  @override
  final String id;

  @override
  final int frameRate;

  @override
  final int frameCount;

  @override
  final int stillFrame;

  @override
  List<Shadow> shadowsAt(TextLayerEffect effect, double fontSize, int frame) =>
      [Shadow(offset: Offset(frame.toDouble(), 0))];
}
