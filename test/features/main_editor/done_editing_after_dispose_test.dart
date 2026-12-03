import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/pro_image_editor.dart';

import '../../mock/mock_image.dart';

void main() {
  const configs = ProImageEditorConfigs(
    progressIndicatorConfigs: ProgressIndicatorConfigs(
      widgets: ProgressIndicatorWidgets(
        circularProgressIndicator: SizedBox.shrink(),
      ),
    ),
    mainEditor: MainEditorConfigs(captureImageOnDone: false),
    imageGeneration: ImageGenerationConfigs(
      enableIsolateGeneration: false,
      enableBackgroundGeneration: false,
    ),
  );

  testWidgets('doneEditing does nothing when the editor is disposed before '
      'its queued frame', (tester) async {
    final key = GlobalKey<ProImageEditorState>();
    var completed = false;
    var closed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: ProImageEditor.memory(
          mockMemoryImage,
          key: key,
          configs: configs,
          callbacks: ProImageEditorCallbacks(
            onCompleteWithParameters: (_) async => completed = true,
            onCloseEditor: (_) => closed = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final state = key.currentState!
      ..addLayer(
        EmojiLayer(emoji: '🍎'),
        blockSelectLayer: true,
        autoCorrectZoomOffset: false,
        autoCorrectZoomScale: false,
      );
    await tester.pumpAndSettle();

    state.doneEditing();
    // The editor leaves the tree in the frame whose post-frame callbacks
    // run the queued completion.
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(LoadingDialog.instance.hasActiveOverlay, isFalse);
    expect(completed, isFalse);
    expect(closed, isFalse);
  });
}
