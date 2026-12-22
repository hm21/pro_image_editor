import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pro_image_editor/core/models/layers/layer.dart';

void main() {
  group('TextHighlightStyle', () {
    const style = TextHighlightStyle(
      boxColor: Color(0xFFFFF140),
      underlineColor: Color(0x80FF7FAF),
      scale: 1.3,
      visibility: TextHighlightVisibility.upToHighlight,
    );

    test('round-trips through toMap', () {
      expect(TextHighlightStyle.fromMap(style.toMap()), style);
    });

    test('writes nothing for the defaults', () {
      expect(const TextHighlightStyle().toMap(), isEmpty);
      expect(TextHighlightStyle.fromMap(const {}), const TextHighlightStyle());
    });

    test('falls back to the defaults for malformed values', () {
      for (final scale in [0, -1, double.nan, double.infinity, 'big']) {
        expect(
          TextHighlightStyle.fromMap({'scale': scale, 'visibility': 'later'}),
          const TextHighlightStyle(),
          reason: 'scale $scale',
        );
      }
    });
  });
}
