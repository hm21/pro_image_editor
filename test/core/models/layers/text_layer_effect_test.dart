import 'dart:math' as math;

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
  });
}
