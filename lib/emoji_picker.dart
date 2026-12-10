/// The emoji picker the emoji editor is built from, for an app that shows it
/// outside the editor, for example in place of the keyboard under a message
/// field.
///
/// `pro_image_editor.dart` exports only the emoji types its configs use;
/// import this library beside it for the picker itself, its configs, the
/// default emoji set, and the editor's continuous picker view.
library;

export '/features/emoji_editor/services/emoji_state_manager.dart';
export '/features/emoji_editor/widgets/emoji_picker_view.dart';
export '/plugins/emoji_picker_flutter/emoji_picker_flutter.dart';
export '/plugins/emoji_picker_flutter/locales/default_emoji_set_locale.dart';
