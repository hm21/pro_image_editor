import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/emoji_picker.dart';
import 'package:pro_image_editor/pro_image_editor.dart'
    show EmojiEditorStyle, I18nEmojiEditor;

void main() {
  group('emoji_picker library', () {
    testWidgets('shows the emoji editor\'s picker view outside the editor and '
        'reports a picked emoji', (tester) async {
      Emoji? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 400,
              child: EmojiPicker(
                onEmojiSelected: (_, emoji) => picked = emoji,
                // Recent emoji and the platform check read through channels
                // a widget test does not answer.
                config: const Config(
                  emojiSet: getDefaultEmojiLocale,
                  checkPlatformCompatibility: false,
                  categoryViewConfig: CategoryViewConfig(
                    recentTabBehavior: RecentTabBehavior.NONE,
                  ),
                ),
                customWidget: (config, state, showSearchBar) {
                  return ProEmojiPickerView(
                    config: config,
                    state: state,
                    showSearchBar: showSearchBar,
                    scrollController: null,
                    i18nEmojiEditor: const I18nEmojiEditor(),
                    emojiEditorStyle: const EmojiEditorStyle(),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The view provides the category state its tabs follow.
      expect(find.byType(EmojiStateManager), findsOneWidget);

      final first = getDefaultEmojiLocale(const Locale('en')).first.emoji.first;
      await tester.tap(find.text(first.emoji).first);
      await tester.pump();

      expect(picked?.emoji, first.emoji);
    });
  });
}
