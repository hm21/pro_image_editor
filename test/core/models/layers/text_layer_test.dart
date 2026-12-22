import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/core/models/layers/enums/layer_background_mode.dart';
import 'package:pro_image_editor/core/models/layers/layer.dart';
import 'package:pro_image_editor/shared/extensions/color_extension.dart';
import 'package:pro_image_editor/shared/services/import_export/utils/key_minifier.dart';

void main() {
  group('TextLayer', () {
    test('should create a TextLayer with default values', () {
      final textLayer = TextLayer(text: 'Sample Text');

      expect(textLayer.text, 'Sample Text');
      expect(textLayer.color, const Color(0xFF000000));
      expect(textLayer.background, const Color(0xFFFFFFFF));
      expect(textLayer.align, TextAlign.left);
      expect(textLayer.fontScale, 1.0);
      expect(textLayer.maxTextWidth, isNull);
      expect(textLayer.textStyle, isNull);
      expect(textLayer.colorMode, LayerBackgroundMode.backgroundAndColor);
      expect(textLayer.customSecondaryColor, false);
      expect(textLayer.align, TextAlign.left);
      expect(textLayer.hit, false);
    });

    test('should create a TextLayer from a map', () {
      final layer = TextLayer(text: 'Base Layer');
      final map = {
        'text': 'Mapped Text',
        'color': 0xFF0000FF,
        'background': 0xFFFF0000,
        'align': 'center',
        'fontScale': 1.5,
        'colorMode': 'background',
        'customSecondaryColor': true,
      };

      final textLayer = TextLayer.fromMap(layer, map);

      expect(textLayer.text, 'Mapped Text');
      expect(textLayer.color, const Color(0xFF0000FF));
      expect(textLayer.background, const Color(0xFFFF0000));
      expect(textLayer.align, TextAlign.center);
      expect(textLayer.fontScale, 1.5);
      expect(textLayer.colorMode, LayerBackgroundMode.background);
      expect(textLayer.customSecondaryColor, true);
    });

    test('should convert TextLayer to map', () {
      const color = Color(0xFF123456);
      const background = Color(0xFF654321);
      final textLayer = TextLayer(
        text: 'Sample Text',
        offset: const Offset(5, 10),
        scale: 0.6,
        rotation: 0.5,
        flipX: true,
        flipY: false,
        color: color,
        background: background,
        align: TextAlign.right,
        fontScale: 2.0,
        customSecondaryColor: true,
        textStyle: const TextStyle(
          fontFamily: 'Roboto',
          fontWeight: FontWeight.bold,
        ),
      );

      final map = textLayer.toMap();

      expect(map['text'], 'Sample Text');
      expect(map['color'], color.toHex());
      expect(map['background'], background.toHex());
      expect(map['align'], 'right');
      expect(map['fontScale'], 2.0);
      expect(map['customSecondaryColor'], true);
      expect(map['fontFamily'], 'Roboto');
      expect(map['fontWeight'], FontWeight.bold.value);
      expect(map['scale'], 0.6);
      expect(map['x'], 5);
      expect(map['y'], 10);
      expect(map['rotation'], 0.5);
      expect(map['flipX'], isTrue);
      expect(map['flipY'], isFalse);
    });

    group('outline', () {
      test('has no outline by default', () {
        final textLayer = TextLayer(text: 'Sample Text');

        expect(textLayer.outlineWidth, 0);
        expect(textLayer.hasOutline, isFalse);
        expect(textLayer.toMap(), isNot(contains('outlineWidth')));
        expect(textLayer.toMap(), isNot(contains('outlineColor')));
      });

      test('has no outline when its color is fully transparent', () {
        final textLayer = TextLayer(
          text: 'Sample Text',
          outlineWidth: 2,
          outlineColor: const Color(0x00FF0000),
        );

        expect(textLayer.hasOutline, isFalse);
      });

      test('survives a map round trip', () {
        const outlineColor = Color(0xFFFF0000);
        final textLayer = TextLayer(
          text: 'Sample Text',
          outlineWidth: 2.5,
          outlineColor: outlineColor,
        );

        final restored = TextLayer.fromMap(
          TextLayer(text: 'Base Layer'),
          textLayer.toMap(),
        );

        expect(restored.outlineWidth, 2.5);
        expect(restored.outlineColor, outlineColor);
        expect(restored.hasOutline, isTrue);
      });

      test('is kept by copyWith unless replaced', () {
        final textLayer = TextLayer(
          text: 'Sample Text',
          outlineWidth: 2,
          outlineColor: const Color(0xFFFF0000),
        );

        expect(textLayer.copyWith(text: 'Other').outlineWidth, 2);
        expect(textLayer.copyWith(outlineWidth: 0).hasOutline, isFalse);
      });
    });

    group('wrapAtLayerBounds', () {
      test('wraps by default without writing it', () {
        final textLayer = TextLayer(text: 'Sample Text');

        expect(textLayer.wrapAtLayerBounds, isTrue);
        expect(textLayer.toMap(), isNot(contains('wrapAtLayerBounds')));
      });

      test('survives a map round trip', () {
        final textLayer = TextLayer(
          text: 'Sample Text',
          wrapAtLayerBounds: false,
        );

        final restored = TextLayer.fromMap(
          TextLayer(text: 'Base Layer'),
          textLayer.toMap(),
        );

        expect(restored.wrapAtLayerBounds, isFalse);
        expect(textLayer.copyWith(text: 'Other').wrapAtLayerBounds, isFalse);
      });

      test('turns back on in a later history step', () {
        final reference = TextLayer(
          text: 'Sample Text',
          wrapAtLayerBounds: false,
        );
        final updated = reference.copyWith(wrapAtLayerBounds: true);

        // The import merges each history entry over the previous state.
        final restored = TextLayer.fromMap(reference, {
          ...reference.toMap(),
          ...updated.toMapFromReference(reference),
        });

        expect(restored.wrapAtLayerBounds, isTrue);
      });
    });

    group('curvature', () {
      test('is straight by default without writing it', () {
        final textLayer = TextLayer(text: 'Sample Text');

        expect(textLayer.curvature, 0);
        expect(textLayer.isCurved, isFalse);
        expect(textLayer.toMap(), isNot(contains('curvature')));
      });

      test('survives a map round trip', () {
        final restored =
            Layer.fromMap(
                  TextLayer(text: 'Sample Text', curvature: -0.35).toMap(),
                )
                as TextLayer;

        expect(restored.curvature, -0.35);
        expect(restored.isCurved, isTrue);
      });

      test('round-trips through minified keys', () {
        final minifier = EditorKeyMinifier(enableMinify: true);
        final layer = TextLayer(text: 'Sample Text', curvature: 0.8);
        final minified = {
          for (final entry in layer.toMap().entries)
            minifier.convertLayerKey(entry.key): entry.value,
        };

        expect(minified['cv'], 0.8);
        final restored =
            Layer.fromMap(minified, minifier: minifier) as TextLayer;
        expect(restored.curvature, 0.8);
      });

      test('fromMap keeps a curvature within -1 and 1', () {
        Map<String, dynamic> mapWith(Object? value) =>
            TextLayer(text: 'Sample Text').toMap()..['curvature'] = value;

        double read(Object? value) =>
            (Layer.fromMap(mapWith(value)) as TextLayer).curvature;

        expect(read(4), 1);
        expect(read(-2.5), -1);
        expect(read('0.25'), 0.25);
        expect(read('not a number'), 0);
        expect(read(null), 0);
      });

      test('toMap writes a curvature within -1 and 1', () {
        expect(
          TextLayer(text: 'Sample Text', curvature: 3).toMap(),
          containsPair('curvature', 1),
        );
        final notANumber = TextLayer(
          text: 'Sample Text',
          curvature: double.nan,
        );
        expect(notANumber.toMap(), isNot(contains('curvature')));
        expect(() => jsonEncode(notANumber.toMap()), returnsNormally);
      });

      test('is kept by copyWith unless replaced', () {
        final textLayer = TextLayer(text: 'Sample Text', curvature: 0.5);

        expect(textLayer.copyWith(text: 'Other').curvature, 0.5);
        expect(textLayer.copyWith(curvature: -1).curvature, -1);
      });

      test('a later step that straightens the text does not import it '
          'bent again', () {
        final reference = TextLayer(text: 'Sample Text', curvature: 0.6);
        final updated = reference.copyWith(curvature: 0);

        final diff = updated.toMapFromReference(reference);
        expect(diff['curvature'], 0);

        // The import merges each history entry over the previous state.
        final restored = TextLayer.fromMap(reference, {
          ...reference.toMap(),
          ...diff,
        });

        expect(restored.curvature, 0);
      });

      test('toMapFromReference omits a curvature that did not change', () {
        final reference = TextLayer(text: 'Sample Text', curvature: 0.6);

        final map = reference
            .copyWith(text: 'Other')
            .toMapFromReference(reference);

        expect(map, isNot(contains('curvature')));
      });
    });

    group('toMapFromReference', () {
      const shadow = Shadow(
        color: Color(0x80000000),
        blurRadius: 4,
        offset: Offset(1, 2),
      );

      test('omits shadows and outline that did not change', () {
        final reference = TextLayer(
          text: 'Sample Text',
          textStyle: const TextStyle(shadows: [shadow]),
          outlineWidth: 2,
        );

        final map = reference
            .copyWith(text: 'Other')
            .toMapFromReference(reference);

        expect(map, isNot(contains('shadows')));
        expect(map, isNot(contains('outlineWidth')));
        expect(map, isNot(contains('outlineColor')));
      });

      test('writes an empty list when the shadows were removed', () {
        final reference = TextLayer(
          text: 'Sample Text',
          textStyle: const TextStyle(shadows: [shadow]),
        );
        final updated = reference.copyWith(textStyle: const TextStyle());

        final map = updated.toMapFromReference(reference);

        expect(map['shadows'], isEmpty);
      });

      test('writes the outline when it changed', () {
        final reference = TextLayer(text: 'Sample Text', outlineWidth: 2);
        final updated = reference.copyWith(
          outlineWidth: 0,
          outlineColor: const Color(0xFFFFFFFF),
        );

        final map = updated.toMapFromReference(reference);

        expect(map['outlineWidth'], 0);
        expect(map['outlineColor'], const Color(0xFFFFFFFF).toHex());
      });

      test('keeps a color set before the width in a later step', () {
        final reference = TextLayer(
          text: 'Sample Text',
          outlineColor: const Color(0xFFFF0000),
        );
        final updated = reference.copyWith(outlineWidth: 2);

        // The import merges each history entry over the previous state.
        final restored = TextLayer.fromMap(reference, {
          ...reference.toMap(),
          ...updated.toMapFromReference(reference),
        });

        expect(restored.outlineWidth, 2);
        expect(restored.outlineColor, const Color(0xFFFF0000));
      });
    });

    group('gradient', () {
      const gradient = TextGradient(
        colors: [Color(0xFFFF0000), Color(0xFF00FF00), Color(0xFF0000FF)],
        stops: [0, 0.25, 1],
        angle: 1.5,
      );

      test('has none by default', () {
        final textLayer = TextLayer(text: 'Sample Text');

        expect(textLayer.gradient, isNull);
        expect(textLayer.hasGradient, isFalse);
        expect(textLayer.toMap(), isNot(contains('gradient')));
      });

      test('survives a map round trip', () {
        final restored =
            Layer.fromMap(
                  TextLayer(text: 'Sample Text', gradient: gradient).toMap(),
                )
                as TextLayer;

        expect(restored.gradient, gradient);
        expect(restored.hasGradient, isTrue);
      });

      test('round-trips through minified keys', () {
        final minifier = EditorKeyMinifier(enableMinify: true);
        final layer = TextLayer(text: 'Sample Text', gradient: gradient);
        final minified = {
          for (final entry in layer.toMap().entries)
            minifier.convertLayerKey(entry.key): entry.value,
        };

        final restored =
            Layer.fromMap(minified, minifier: minifier) as TextLayer;

        expect(restored.gradient, gradient);
      });

      test('fromMap drops a gradient that cannot be drawn', () {
        final map = TextLayer(text: 'Sample Text').toMap()
          ..['gradient'] = {
            'colors': [0xFFFF0000],
            'angle': 0,
          };

        final restored = Layer.fromMap(map) as TextLayer;

        expect(restored.gradient, isNull);
      });

      test('is kept by copyWith unless replaced', () {
        final textLayer = TextLayer(text: 'Sample Text', gradient: gradient);
        const other = TextGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFF000000)],
        );

        expect(textLayer.copyWith(text: 'Other').gradient, gradient);
        expect(textLayer.copyWith(gradient: other).gradient, other);
      });

      test('a later step that removes it does not import it again', () {
        final reference = TextLayer(text: 'Sample Text', gradient: gradient);
        final updated = reference.copyWith()..gradient = null;

        // The import merges each history entry over the previous state.
        final restored = TextLayer.fromMap(reference, {
          ...reference.toMap(),
          ...updated.toMapFromReference(reference),
        });

        expect(restored.gradient, isNull);
      });

      test('toMapFromReference omits a gradient that did not change', () {
        final reference = TextLayer(text: 'Sample Text', gradient: gradient);

        final map = reference
            .copyWith(text: 'Other')
            .toMapFromReference(reference);

        expect(map, isNot(contains('gradient')));
      });
    });

    group('effect', () {
      const effect = TextLayerEffect(
        type: TextLayerEffectType.neon,
        color: Color(0xFFFF00FF),
        intensity: 0.25,
      );

      test('has none by default', () {
        final textLayer = TextLayer(text: 'Sample Text');

        expect(textLayer.effect, isNull);
        expect(textLayer.playsEffect, isFalse);
        expect(textLayer.toMap(), isNot(contains('effect')));
      });

      test('survives a map round trip', () {
        final restored =
            Layer.fromMap(
                  TextLayer(text: 'Sample Text', effect: effect).toMap(),
                )
                as TextLayer;

        expect(restored.effect, effect);
      });

      test('round-trips through minified keys', () {
        final minifier = EditorKeyMinifier(enableMinify: true);
        final layer = TextLayer(text: 'Sample Text', effect: effect);
        final minified = {
          for (final entry in layer.toMap().entries)
            minifier.convertLayerKey(entry.key): entry.value,
        };

        final restored =
            Layer.fromMap(minified, minifier: minifier) as TextLayer;

        expect(restored.effect, effect);
      });

      test('fromMap drops an effect of a type it does not know', () {
        final map = TextLayer(text: 'Sample Text').toMap()
          ..['effect'] = {'type': 'sparkleStorm', 'intensity': 1};

        final restored = Layer.fromMap(map) as TextLayer;

        expect(restored.effect, isNull);
      });

      test('is kept by copyWith unless replaced', () {
        final textLayer = TextLayer(text: 'Sample Text', effect: effect);
        const other = TextLayerEffect(type: TextLayerEffectType.glitch);

        expect(textLayer.copyWith(text: 'Other').effect, effect);
        expect(textLayer.copyWith(effect: other).effect, other);
      });

      test('a later step that removes it does not import it again', () {
        final reference = TextLayer(text: 'Sample Text', effect: effect);
        final updated = reference.copyWith()..effect = null;

        final restored = TextLayer.fromMap(reference, {
          ...reference.toMap(),
          ...updated.toMapFromReference(reference),
        });

        expect(restored.effect, isNull);
      });

      test('toMapFromReference omits an effect that did not change', () {
        final reference = TextLayer(text: 'Sample Text', effect: effect);

        final map = reference
            .copyWith(text: 'Other')
            .toMapFromReference(reference);

        expect(map, isNot(contains('effect')));
      });

      group('playsEffect', () {
        const glitch = TextLayerEffect(type: TextLayerEffectType.glitch);

        test('is true for an animated effect', () {
          expect(
            TextLayer(text: 'Sample Text', effect: glitch).playsEffect,
            isTrue,
          );
        });

        test('is false for an effect that does not move', () {
          expect(
            TextLayer(text: 'Sample Text', effect: effect).playsEffect,
            isFalse,
          );
        });

        test('is false on text with highlights', () {
          final layer = TextLayer(
            text: 'Sample Text',
            effect: glitch,
            highlights: const [
              TextHighlight(
                start: 0,
                end: 6,
                startTime: Duration.zero,
                endTime: Duration(seconds: 1),
              ),
            ],
          );

          expect(layer.playsEffect, isFalse);
          expect(
            layer.effectFrameAt(const Duration(milliseconds: 500)),
            glitch.stillFrame,
          );
        });

        test('is false on text that reveals itself', () {
          final layer = TextLayer(
            text: 'Sample Text',
            effect: glitch,
            animations: const [
              LayerAnimation(
                type: LayerAnimationType.typewriter,
                phase: AnimationPhase.animateIn,
                duration: Duration(seconds: 1),
              ),
            ],
          );

          expect(layer.playsEffect, isFalse);
        });
      });

      test('effectFrameAt counts the loop from the start time', () {
        const glitch = TextLayerEffect(type: TextLayerEffectType.glitch);
        final layer = TextLayer(
          text: 'Sample Text',
          effect: glitch,
          startTime: const Duration(seconds: 1),
        );

        expect(layer.effectFrameAt(const Duration(seconds: 1)), 0);
        // 12 frames a second.
        expect(layer.effectFrameAt(const Duration(milliseconds: 1500)), 6);
        // The two-second loop starts over.
        expect(layer.effectFrameAt(const Duration(milliseconds: 3500)), 6);
      });
    });

    group('highlights', () {
      const hello = TextHighlight(
        start: 0,
        end: 5,
        startTime: Duration.zero,
        endTime: Duration(milliseconds: 400),
      );
      const world = TextHighlight(
        start: 6,
        end: 11,
        startTime: Duration(milliseconds: 400),
        endTime: Duration(milliseconds: 900),
      );

      TextLayer highlightedLayer({Duration? startTime}) => TextLayer(
        text: 'Hello world',
        startTime: startTime,
        highlights: [hello, world],
        highlightColor: const Color(0xFF00FF00),
      );

      test('defaults to none, in the default highlight color', () {
        final layer = TextLayer(text: 'Plain');

        expect(layer.highlights, isEmpty);
        expect(layer.highlightColor, kDefaultTextHighlightColor);
        expect(layer.highlightIndexAt(Duration.zero), isNull);
      });

      test('highlightIndexAt measures from the layer start', () {
        final layer = highlightedLayer(startTime: const Duration(seconds: 2));

        expect(layer.highlightIndexAt(const Duration(seconds: 1)), isNull);
        expect(layer.highlightIndexAt(const Duration(seconds: 2)), 0);
        expect(layer.highlightIndexAt(const Duration(milliseconds: 2500)), 1);
        expect(
          layer.highlightIndexAt(const Duration(milliseconds: 2900)),
          isNull,
        );
      });

      test('highlightIndexAt measures from zero without a layer start', () {
        final layer = highlightedLayer();

        expect(layer.highlightIndexAt(const Duration(milliseconds: 500)), 1);
      });

      test('the later of two overlapping highlights wins', () {
        final layer = TextLayer(
          text: 'Hello world',
          highlights: [
            hello.copyWith(endTime: const Duration(seconds: 1)),
            world.copyWith(startTime: const Duration(milliseconds: 200)),
          ],
        );

        expect(layer.highlightIndexAt(const Duration(milliseconds: 100)), 0);
        expect(layer.highlightIndexAt(const Duration(milliseconds: 300)), 1);
      });

      test('a changed style survives a later history step, back to none', () {
        const style = TextHighlightStyle(boxColor: Color(0xFFFFF140));
        final plain = highlightedLayer();
        final boxed = plain.copyWith(highlightStyle: style);

        TextLayer step(TextLayer before, TextLayer after) =>
            Layer.fromMap({
                  ...before.toMap(),
                  ...after.toMapFromReference(before),
                })
                as TextLayer;

        expect(boxed.highlightStyle, style);
        expect(step(plain, boxed).highlightStyle, style);
        expect(step(boxed, plain).highlightStyle, const TextHighlightStyle());
      });

      test('the style round-trips through minified keys', () {
        const style = TextHighlightStyle(
          boxColor: Color(0xFFFFF140),
          underlineColor: Color(0xFF00FF00),
          scale: 1.5,
          visibility: TextHighlightVisibility.upToHighlight,
        );
        final minifier = EditorKeyMinifier(enableMinify: true);
        final map = highlightedLayer().copyWith(highlightStyle: style).toMap();
        final minified = {
          for (final entry in map.entries)
            minifier.convertLayerKey(entry.key): entry.value,
        };

        expect(minified, isNot(contains('highlightStyle')));
        final restored =
            Layer.fromMap(minified, minifier: minifier) as TextLayer;
        expect(restored.highlightStyle, style);
      });

      test('toMap writes the highlights and their color', () {
        final map = highlightedLayer().toMap();

        expect(map['highlights'], [hello.toMap(), world.toMap()]);
        expect(map['highlightColor'], const Color(0xFF00FF00).toHex());
      });

      test('toMap leaves both out without highlights', () {
        final map = TextLayer(text: 'Plain').toMap();

        expect(map.containsKey('highlights'), false);
        expect(map.containsKey('highlightColor'), false);
      });

      test('keeps a custom color when a later step adds highlights', () {
        // The import merges each history step's diff over the first map of
        // the layer, so that map has to carry the color on its own.
        final before = TextLayer(
          text: 'Hello world',
          highlightColor: const Color(0xFF00FF00),
        );
        final after = before.copyWith(highlights: [hello, world]);

        final restored =
            Layer.fromMap({
                  ...before.toMap(),
                  ...after.toMapFromReference(before),
                })
                as TextLayer;

        expect(restored.highlights, [hello, world]);
        expect(restored.highlightColor, const Color(0xFF00FF00));
      });

      test('round-trips through Layer.fromMap', () {
        final restored = Layer.fromMap(highlightedLayer().toMap()) as TextLayer;

        expect(restored.highlights, [hello, world]);
        expect(restored.highlightColor, const Color(0xFF00FF00));
      });

      test('round-trips through minified keys', () {
        final minifier = EditorKeyMinifier(enableMinify: true);
        final minified = {
          for (final entry in highlightedLayer().toMap().entries)
            minifier.convertLayerKey(entry.key): entry.value,
        };

        final restored =
            Layer.fromMap(minified, minifier: minifier) as TextLayer;

        expect(restored.highlights, [hello, world]);
        expect(restored.highlightColor, const Color(0xFF00FF00));
      });

      test('fromMap drops highlights that can never show', () {
        final map = highlightedLayer().toMap()
          ..['highlights'] = [
            hello.toMap(),
            {'start': 4, 'end': 2, 'startTime': 0, 'endTime': 100},
          ];

        final restored = Layer.fromMap(map) as TextLayer;

        expect(restored.highlights, [hello]);
      });

      test('toMapFromReference writes only changed highlight fields', () {
        final reference = highlightedLayer();

        expect(
          reference.copyWith().toMapFromReference(reference),
          isNot(contains('highlights')),
        );

        final retimed = reference.copyWith(
          highlights: [
            hello,
            world.copyWith(endTime: const Duration(seconds: 1)),
          ],
        );
        final diff = retimed.toMapFromReference(reference);
        expect(diff['highlights'], [
          hello.toMap(),
          world.copyWith(endTime: const Duration(seconds: 1)).toMap(),
        ]);
        expect(diff.containsKey('highlightColor'), false);

        final recolored = reference.copyWith(
          highlightColor: const Color(0xFFFF0000),
        );
        expect(
          recolored.toMapFromReference(reference)['highlightColor'],
          const Color(0xFFFF0000).toHex(),
        );
      });

      test('copyWith keeps the highlights unless replaced', () {
        final layer = highlightedLayer();

        expect(layer.copyWith(text: 'Hello world!').highlights, [hello, world]);
        expect(layer.copyWith(highlights: const []).highlights, isEmpty);
      });
    });

    group('revealedLengthAt', () {
      Duration ms(int value) => Duration(milliseconds: value);

      TextLayer revealing(
        String text,
        LayerAnimationType type,
        AnimationPhase phase, {
        int durationMs = 1000,
      }) => TextLayer(
        text: text,
        startTime: ms(1000),
        endTime: ms(5000),
        animations: [
          LayerAnimation(type: type, phase: phase, duration: ms(durationMs)),
        ],
      );

      test('types letters in one at a time, skipping spaces', () {
        // Four letters over 1 s: each gets a quarter.
        final layer = revealing(
          'ab cd',
          LayerAnimationType.typewriter,
          AnimationPhase.animateIn,
        );

        // The first letter shows as soon as the animation starts.
        expect(layer.revealedLengthAt(ms(1000)), 0);
        expect(layer.revealedLengthAt(ms(1001)), 1);
        expect(layer.revealedLengthAt(ms(1250)), 1);
        expect(layer.revealedLengthAt(ms(1251)), 2);
        // The space takes no step: the third step ends after "c".
        expect(layer.revealedLengthAt(ms(1501)), 4);
        expect(layer.revealedLengthAt(ms(1751)), isNull);
        expect(layer.revealedLengthAt(ms(3000)), isNull);
      });

      test('counts a letter made of several code units as one step', () {
        final layer = revealing(
          '👍🏽a',
          LayerAnimationType.typewriter,
          AnimationPhase.animateIn,
        );

        expect(layer.revealStepEnds(LayerAnimationType.typewriter), [4, 5]);
        expect(layer.revealedLengthAt(ms(1001)), 4);
      });

      test('works the steps out again when the text changes', () {
        final layer = revealing(
          'ab',
          LayerAnimationType.typewriter,
          AnimationPhase.animateIn,
        );
        expect(layer.revealStepEnds(LayerAnimationType.typewriter), [1, 2]);

        layer.text = 'ab c';
        expect(layer.revealStepEnds(LayerAnimationType.typewriter), [1, 2, 4]);
        expect(layer.revealStepEnds(LayerAnimationType.wordByWord), [2, 4]);
      });

      test('reveals word by word', () {
        final layer = revealing(
          'Hello big\nworld',
          LayerAnimationType.wordByWord,
          AnimationPhase.animateIn,
          durationMs: 900,
        );

        expect(layer.revealedLengthAt(ms(1000)), 0);
        expect(layer.revealedLengthAt(ms(1001)), 5);
        expect(layer.revealedLengthAt(ms(1301)), 9);
        expect(layer.revealedLengthAt(ms(1601)), isNull);
      });

      test('takes the text away from the end when leaving', () {
        final layer = revealing(
          'abcd',
          LayerAnimationType.typewriter,
          AnimationPhase.animateOut,
        );

        expect(layer.revealedLengthAt(ms(4000)), isNull);
        expect(layer.revealedLengthAt(ms(4300)), 3);
        // The first letter stays until the animation ends.
        expect(layer.revealedLengthAt(ms(4999)), 1);
        expect(layer.revealedLengthAt(ms(5000)), 0);
      });

      test('types out and takes away again in a loop', () {
        final layer = revealing(
          'abcd',
          LayerAnimationType.typewriter,
          AnimationPhase.loop,
        );

        expect(layer.revealedLengthAt(ms(1000)), isNull);
        expect(layer.revealedLengthAt(ms(1500)), 0);
        expect(layer.revealedLengthAt(ms(2000)), isNull);
        expect(layer.revealedLengthAt(ms(2500)), 0);
      });

      test('shows the least of two reveals playing at once', () {
        final layer = TextLayer(
          text: 'ab cd',
          startTime: Duration.zero,
          endTime: ms(1000),
          animations: [
            LayerAnimation(
              type: LayerAnimationType.wordByWord,
              phase: AnimationPhase.animateIn,
              duration: ms(1000),
            ),
            LayerAnimation(
              type: LayerAnimationType.typewriter,
              phase: AnimationPhase.animateOut,
              duration: ms(1000),
            ),
          ],
        );

        // Words: 1 of 2 ("ab"); letters: 2 of 4 ("ab").
        expect(layer.revealedLengthAt(ms(400)), 2);
        // Words: both ("ab cd"); letters: 1 of 4 ("a").
        expect(layer.revealedLengthAt(ms(800)), 1);
      });

      test('ignores other animations and empty text', () {
        final moving = TextLayer(
          text: 'abc',
          animations: [
            LayerAnimation(
              type: LayerAnimationType.wiggle,
              phase: AnimationPhase.loop,
              duration: ms(500),
            ),
          ],
        );
        final blank = revealing(
          '  ',
          LayerAnimationType.typewriter,
          AnimationPhase.animateIn,
        );

        expect(moving.revealedLengthAt(ms(250)), isNull);
        expect(blank.revealedLengthAt(ms(1500)), isNull);
      });
    });
  });
}
