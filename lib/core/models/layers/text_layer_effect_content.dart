import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// A letter of a text a look draws on its own, see
/// [TextLayerEffectContent.letters].
///
/// A letter is a grapheme cluster, or a word of a script whose letters join,
/// such as Arabic, which is only shaped right when it is drawn whole. Spaces
/// draw nothing and are no letters, unless the text has an underline or a
/// background they carry on.
@immutable
class TextLayerEffectLetter {
  /// Creates a letter.
  const TextLayerEffectLetter({
    required this.index,
    required this.text,
    required this.rect,
    required this.baseline,
  });

  /// Where the letter stands among the letters of the text, from `0`.
  final int index;

  /// What the letter shows.
  final String text;

  /// The room the letter takes: as wide as it advances and as high as its
  /// line, in the coordinates of the text.
  ///
  /// Where the text is bent, this is where the letter would stand on a
  /// straight line; [TextLayerEffectContent.paintLetters] moves it from there
  /// onto the curve. It likewise makes room for a highlight that is drawn in
  /// another size, see `TextHighlightStyle.scale`.
  final Rect rect;

  /// The y position the letter stands on.
  final double baseline;

  /// The middle of the letter's foot: the point to turn or squash it around.
  Offset get foot => Offset(rect.center.dx, baseline);

  @override
  bool operator ==(Object other) =>
      other is TextLayerEffectLetter &&
      other.index == index &&
      other.text == text &&
      other.rect == rect &&
      other.baseline == baseline;

  @override
  int get hashCode => Object.hash(index, text, rect, baseline);

  @override
  String toString() =>
      'TextLayerEffectLetter($index, "$text", rect: $rect, '
      'baseline: $baseline)';
}

/// The text a look draws, taken apart: its background, its shadows, its
/// outline and fill, and its single letters. See
/// `CustomTextLayerEffect.paintContent`.
///
/// Every method draws where the text stands, may be called any number of
/// times and on any canvas, and leaves the canvas it draws on as it found it.
/// While the text types itself out, only the part that shows is drawn.
abstract class TextLayerEffectContent {
  /// Allows subclasses to be const.
  const TextLayerEffectContent();

  /// Draws everything the text shows: [paintBackground], [paintShadows] and
  /// [paintGlyphs], in that order.
  void paint(Canvas canvas) {
    paintBackground(canvas);
    paintShadows(canvas);
    paintGlyphs(canvas);
  }

  /// Draws the background behind the text, if it has one, and the box and the
  /// line a `TextLayer.highlightStyle` gives the active highlight.
  void paintBackground(Canvas canvas);

  /// Draws the shadows of the text and of the look.
  void paintShadows(Canvas canvas);

  /// Draws the outline and the fill of the letters, without their shadows, so
  /// this is also the shape of the text for a mask.
  void paintGlyphs(Canvas canvas);

  /// Draws the fill of the letters alone.
  void paintFill(Canvas canvas);

  /// The box around the text, without what its outline and its shadows draw
  /// beyond it.
  Rect get bounds;

  /// The box around each line of the text, top to bottom, left to right as far
  /// as the text shows; a line with nothing to show is left out.
  ///
  /// Where the text is bent, these are the lines it is bent from: pass a path
  /// drawn along them through [bend].
  List<Rect> get lines;

  /// [path], drawn along the straight [lines], bent as the text is; [path]
  /// itself when the text is straight.
  Path bend(Path path);

  /// Every letter of the text in reading order, the ones that do not show yet
  /// included, so a letter keeps its index while the text types itself out.
  ///
  /// Empty for a text that cannot be taken apart, one with a line limit or a
  /// placeholder; [paintLetters] then draws it whole.
  List<TextLayerEffectLetter> get letters;

  /// Draws the shadows, the outline and the fill of the letters one by one.
  ///
  /// [where] picks the letters to draw, all of them by default. [place] moves
  /// the canvas before a letter is drawn, such as up or turned around
  /// [TextLayerEffectLetter.foot]; it is called again for each pass over the
  /// letters, so it must move a letter the same way every time. [replace]
  /// returns what to show in place of a letter, centered where it stands, or
  /// `null` to show the letter itself. [fillColor] fills the letters in place
  /// of their own color or gradient; their outline, their shadows and emoji
  /// keep theirs.
  void paintLetters(
    Canvas canvas, {
    bool Function(TextLayerEffectLetter letter)? where,
    void Function(Canvas canvas, TextLayerEffectLetter letter)? place,
    String? Function(TextLayerEffectLetter letter)? replace,
    Color? fillColor,
  });
}
