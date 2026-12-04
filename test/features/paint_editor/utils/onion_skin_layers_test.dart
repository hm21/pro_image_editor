import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/features/paint_editor/utils/onion_skin_layers.dart';
import 'package:pro_image_editor/pro_image_editor.dart';

void main() {
  PaintLayer drawing(
    String id, {
    int? startMs,
    int? endMs,
    PaintMode mode = PaintMode.freeStyle,
  }) {
    return PaintLayer(
      id: id,
      item: PaintedModel(
        mode: mode,
        offsets: const [Offset.zero, Offset(10, 10)],
        erasedOffsets: [],
        color: Colors.red,
        strokeWidth: 4,
        opacity: 1,
      ),
      rawSize: const Size(10, 10),
      opacity: 1,
      startTime: startMs == null ? null : Duration(milliseconds: startMs),
      endTime: endMs == null ? null : Duration(milliseconds: endMs),
    );
  }

  List<String> idsAt(
    List<Layer> layers,
    int positionMs,
    OnionSkinConfigs configs,
  ) => [
    for (final layer in onionSkinLayers(
      layers,
      Duration(milliseconds: positionMs),
      configs,
    ))
      layer.id,
  ];

  const enabled = OnionSkinConfigs(enabled: true);

  /// Three frames drawn back to back, 100 ms each.
  final frames = [
    drawing('a', startMs: 0, endMs: 100),
    drawing('b', startMs: 100, endMs: 200),
    drawing('c', startMs: 200, endMs: 300),
  ];

  group('onionSkinLayers', () {
    test('shows nothing while disabled', () {
      expect(idsAt(frames, 200, const OnionSkinConfigs()), isEmpty);
    });

    test('shows the frame that ends at the position', () {
      expect(idsAt(frames, 200, enabled), ['b']);
    });

    test('shows the previous frame from anywhere inside the current one', () {
      expect(idsAt(frames, 250, enabled), ['b']);
    });

    test('shows the frame that ended last after the drawings end', () {
      expect(idsAt(frames, 400, enabled), ['c']);
    });

    test('shows as many previous frames as asked, in z-order', () {
      expect(idsAt(frames, 300, enabled.copyWith(previousFrames: 2)), [
        'b',
        'c',
      ]);
    });

    test('shows the next frames when asked', () {
      expect(
        idsAt(frames, 150, enabled.copyWith(previousFrames: 0, nextFrames: 1)),
        ['c'],
      );
    });

    test('counts drawings that end together as one frame', () {
      final layers = [...frames, drawing('b2', startMs: 150, endMs: 200)];

      expect(idsAt(layers, 200, enabled), ['b', 'b2']);
    });

    test('skips frames farther away than maxDistance', () {
      final configs = enabled.copyWith(
        maxDistance: const Duration(milliseconds: 50),
      );

      expect(idsAt(frames, 220, configs), ['b']);
      expect(idsAt(frames, 260, configs), isEmpty);
    });

    test('measures maxDistance from the distanceOrigin', () {
      final configs = enabled.copyWith(
        maxDistance: const Duration(milliseconds: 50),
        distanceOrigin: const Duration(milliseconds: 200),
      );

      expect(idsAt(frames, 290, configs), ['b']);
    });

    test('never shows a drawing without a time range', () {
      final layers = [drawing('always'), ...frames];

      expect(idsAt(layers, 200, enabled), ['b']);
    });

    test('never shows a censor area', () {
      final layers = [
        ...frames,
        drawing('blur', startMs: 100, endMs: 200, mode: PaintMode.blur),
      ];

      expect(idsAt(layers, 200, enabled), ['b']);
    });
  });
}
