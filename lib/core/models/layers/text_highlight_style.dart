import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '/core/constants/int_constants.dart';
import '/shared/extensions/color_extension.dart';
import '/shared/extensions/num_extension.dart';
import '/shared/utils/parser/double_parser.dart';
import '/shared/utils/parser/int_parser.dart';

/// How much of a `TextLayer`'s text shows while one of its
/// `TextLayer.highlights` is active.
///
/// Without an active highlight the whole text shows, whichever is set.
enum TextHighlightVisibility {
  /// All of the text.
  all,

  /// The text up to the end of the active highlight, such as the words of a
  /// caption that have been spoken so far. The rest keeps its room, and a
  /// background grows with the text.
  upToHighlight,

  /// The active highlight alone, moved to the center of the text, such as a
  /// caption that shows one word at a time.
  onlyHighlight,
}

/// How the active entry of `TextLayer.highlights` stands out, on top of
/// `TextLayer.highlightColor`.
///
/// The defaults change nothing but the color.
@immutable
class TextHighlightStyle {
  /// Creates a highlight style.
  const TextHighlightStyle({
    this.boxColor,
    this.underlineColor,
    this.scale = 1,
    this.visibility = TextHighlightVisibility.all,
  }) : assert(scale > 0, 'scale must be positive');

  /// Reads a style from a map written by [toMap]. Missing or malformed values
  /// fall back to the defaults, so data from another version still loads.
  factory TextHighlightStyle.fromMap(Map<String, dynamic> map) {
    final scale = tryParseDouble(map['scale']);
    final box = map['boxColor'];
    final underline = map['underlineColor'];
    return TextHighlightStyle(
      boxColor: box == null ? null : Color(safeParseInt(box)),
      underlineColor: underline == null ? null : Color(safeParseInt(underline)),
      scale: scale == null || !scale.isFinite || scale <= 0 ? 1 : scale,
      visibility: TextHighlightVisibility.values.firstWhere(
        (value) => value.name == map['visibility'],
        orElse: () => TextHighlightVisibility.all,
      ),
    );
  }

  /// The color of a rounded box behind the highlighted text, or `null` for
  /// none.
  final Color? boxColor;

  /// The color of a line under the highlighted text, or `null` for none.
  final Color? underlineColor;

  /// How large the highlighted text is drawn compared to the rest.
  ///
  /// The text on either side of the highlight moves apart to make room for
  /// it, and the layer reserves the room its largest highlight takes, so it
  /// keeps its size and its line breaks as the highlights change. A highlight
  /// never grows wider than the text may be: lines wrap early enough to hold
  /// it within `TextEditorConfigs.layerBounds`, and in a `TextLayer.box` it
  /// grows only as far as its line has room.
  final double scale;

  /// How much of the text shows while a highlight is active.
  final TextHighlightVisibility visibility;

  /// Whether a box or a line is drawn around the highlighted text.
  bool get hasMark => boxColor != null || underlineColor != null;

  /// Whether the highlighted text is drawn in another size than the rest.
  bool get isScaled => scale != 1;

  /// Converts the style to a map, readable by [TextHighlightStyle.fromMap].
  Map<String, dynamic> toMap({int maxDecimalPlaces = kMaxSafeDecimalPlaces}) =>
      <String, dynamic>{
        'boxColor': ?boxColor?.toHex(),
        'underlineColor': ?underlineColor?.toHex(),
        if (isScaled) 'scale': scale.roundSmart(maxDecimalPlaces),
        if (visibility != TextHighlightVisibility.all)
          'visibility': visibility.name,
      };

  @override
  String toString() =>
      'TextHighlightStyle(boxColor: $boxColor, '
      'underlineColor: $underlineColor, scale: $scale, '
      'visibility: ${visibility.name})';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TextHighlightStyle &&
          other.boxColor == boxColor &&
          other.underlineColor == underlineColor &&
          other.scale == scale &&
          other.visibility == visibility;

  @override
  int get hashCode => Object.hash(boxColor, underlineColor, scale, visibility);
}
