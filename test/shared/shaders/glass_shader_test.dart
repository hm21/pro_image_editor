import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pro_image_editor/core/models/layers/text_layer_glass.dart';
import 'package:pro_image_editor/shared/widgets/layer/widgets/layer_glass_box.dart';

/// Renders the `glass` shader over an input whose pixels encode their own
/// position in every channel, so each output pixel tells which input pixel it
/// shows.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const side = 40;
  const step = 6;
  late ui.FragmentProgram program;
  late ui.Image ramp;
  late ui.Image slope;

  Future<ui.Image> image(
    List<int> Function(int x, int y) color, {
    int size = side,
  }) {
    final pixels = Uint8List(size * size * 4);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        pixels.setAll((y * size + x) * 4, [...color(x, y), 255]);
      }
    }
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      size,
      size,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }

  setUpAll(() async {
    program = await ui.FragmentProgram.fromAsset(
      'lib/shared/shaders/glass.frag',
    );
    // Every channel holds the column.
    ramp = await image((x, y) => [x * step, x * step, x * step]);
    // Glass that gets thicker to the right, a tenth of its height per pixel,
    // and covers everything.
    slope = await image((x, y) => [255, (x * 25.5).round().clamp(0, 255), 0]);
  });

  /// Renders [glass] with [map] over the area [bounds] of the ramp and
  /// returns the color of a pixel; transparent where there is no glass.
  Future<({int r, int g, int b, int a}) Function(int x, int y)> render(
    TextLayerGlass glass, {
    ui.Image? map,
    Rect bounds = const Rect.fromLTWH(0, 0, 40, 40),
    double opacity = 1,
  }) async {
    final shader = program.fragmentShader()
      ..setFloat(0, side.toDouble())
      ..setFloat(1, side.toDouble());
    LayerGlassPlacement.of(
      toTarget: Matrix4.identity(),
      bounds: bounds,
      glass: glass,
      opacity: opacity,
      targetSize: const Size(40, 40),
    )!.writeTo(shader, 2);
    shader
      ..setImageSampler(0, ramp)
      ..setImageSampler(1, map ?? slope);
    final recorder = ui.PictureRecorder();
    ui.Canvas(
      recorder,
    ).drawRect(const Rect.fromLTWH(0, 0, 40, 40), Paint()..shader = shader);
    final result = await recorder.endRecording().toImage(side, side);
    final data = (await result.toByteData())!;
    result.dispose();
    shader.dispose();
    return (x, y) {
      final i = (y * side + x) * 4;
      return (
        r: data.getUint8(i),
        g: data.getUint8(i + 1),
        b: data.getUint8(i + 2),
        a: data.getUint8(i + 3),
      );
    };
  }

  group('glass shader', () {
    // A slope of 0.1 per pixel bends by 0.1 * bevel * 2.5066 * refraction.
    const perRefraction = 0.1 * 2 * 2.5066;

    test('shows the picture from further up the slope', () async {
      final pixel = await render(
        const TextLayerGlass(refraction: 10, bevel: 2),
      );

      expect(pixel(5, 20).g, closeTo((5 + 10 * perRefraction) * step, 6));
      expect(pixel(5, 20).a, 255);
    });

    test('shows it from further down with a negative refraction', () async {
      final pixel = await render(
        const TextLayerGlass(refraction: -6, bevel: 2),
      );

      expect(pixel(6, 20).g, closeTo((6 - 6 * perRefraction) * step, 6));
    });

    test('leaves the picture as it is where the glass is flat', () async {
      final pixel = await render(
        const TextLayerGlass(refraction: 10, bevel: 2),
      );

      // The slope ends at the tenth column.
      expect(pixel(25, 20).g, closeTo(25 * step, 2));
    });

    test('bends red less and blue more than green', () async {
      final pixel = await render(
        const TextLayerGlass(refraction: 10, bevel: 2, dispersion: 0.4),
      );

      final color = pixel(5, 20);
      const apart = 10 * perRefraction * 0.4 * step;
      expect(color.g - color.r, closeTo(apart, 4));
      expect(color.b - color.g, closeTo(apart, 4));
    });

    test('is not there outside its map', () async {
      final pixel = await render(
        const TextLayerGlass(refraction: 10, bevel: 2),
        bounds: const Rect.fromLTRB(10, 10, 30, 30),
      );

      expect(pixel(5, 20).a, 0);
      expect(pixel(35, 20).a, 0);
      expect(pixel(20, 5).a, 0);
      expect(pixel(20, 20).a, 255);
    });

    test('lets the picture through as far as its opacity', () async {
      final pixel = await render(
        const TextLayerGlass(refraction: 10, bevel: 2),
        opacity: 0.5,
      );

      expect(pixel(25, 20).a, closeTo(128, 2));
    });
  });
}
