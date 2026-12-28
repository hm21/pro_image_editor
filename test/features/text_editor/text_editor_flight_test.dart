import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/features/text_editor/widgets/rounded_background_text/rounded_background_text_field.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:pro_image_editor/shared/widgets/layer/widgets/layer_widget_text_item.dart';

import '../../mock/mock_image.dart';

/// Where a text shows on the screen: its top edge from left to right, and its
/// center.
typedef _Pose = ({Offset edge, Offset center});

void main() {
  const fieldBackground = Color(0xFF123456);

  ProImageEditorConfigs configsWith({
    EdgeInsets fieldPadding = EdgeInsets.zero,
    EdgeInsets overlayPadding = const EdgeInsets.all(24),
  }) => ProImageEditorConfigs(
    progressIndicatorConfigs: const ProgressIndicatorConfigs(
      widgets: ProgressIndicatorWidgets(
        circularProgressIndicator: SizedBox.shrink(),
      ),
    ),
    layerInteraction: LayerInteractionConfigs(
      selectable: LayerInteractionSelectable.enabled,
      style: LayerInteractionStyle(overlayPadding: overlayPadding),
    ),
    textEditor: TextEditorConfigs(
      style: TextEditorStyle(
        inputTextFieldPadding: fieldPadding,
        inputTextFieldBackground: fieldBackground,
      ),
    ),
    imageGeneration: const ImageGenerationConfigs(
      enableIsolateGeneration: false,
      enableBackgroundGeneration: false,
    ),
  );

  final field = find.byType(RoundedBackgroundTextField);
  final layerText = find.byType(LayerWidgetTextItem);

  TextEditorState textEditor(WidgetTester tester) =>
      tester.state<TextEditorState>(find.byType(TextEditor));

  /// Pumps an editor with [layer] in it.
  ///
  /// With an [editorSize], it is a page of its own that is scaled from that
  /// size to its place, and the app opens the text editor over it, which keeps
  /// the layer selected and shows the field enlarged. With a [pageSize], the
  /// app scales the page of the text editor as well.
  Future<ProImageEditorState> pumpEditor(
    WidgetTester tester,
    TextLayer layer, {
    ProImageEditorConfigs? configs,
    Size? editorSize,
    Size? pageSize,
  }) async {
    final key = GlobalKey<ProImageEditorState>();
    final app = GlobalKey<NavigatorState>();
    final editorConfigs = configs ?? configsWith();

    final editor = ProImageEditor.memory(
      mockMemoryImage,
      key: key,
      configs: editorConfigs,
      callbacks: ProImageEditorCallbacks(
        onImageEditingComplete: (Uint8List bytes) async {},
        mainEditorCallbacks: MainEditorCallbacks(
          onEditTextLayer: editorSize == null
              ? null
              : (layer) => app.currentState!.push<TextLayer>(
                  PageRouteBuilder(
                    opaque: false,
                    pageBuilder: (_, _, _) {
                      final page = TextEditor(
                        layer: layer,
                        heroTag: layer.id,
                        configs: editorConfigs,
                        theme: ThemeData(),
                        scaleFactor: 1.25,
                      );
                      return pageSize == null
                          ? page
                          : FittedBox(
                              child: SizedBox.fromSize(
                                size: pageSize,
                                child: page,
                              ),
                            );
                    },
                  ),
                ),
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: app,
        home: editorSize == null
            ? editor
            : FittedBox(
                child: SizedBox.fromSize(
                  size: editorSize,
                  child: Navigator(
                    onGenerateRoute: (_) =>
                        MaterialPageRoute<void>(builder: (_) => editor),
                  ),
                ),
              ),
      ),
    );
    await tester.pumpAndSettle();
    final state = key.currentState!
      ..addLayer(
        layer,
        autoCorrectZoomOffset: false,
        autoCorrectZoomScale: false,
      );
    await tester.pumpAndSettle();
    return state;
  }

  _Pose poseOf(WidgetTester tester, Finder text) {
    final box = tester.renderObject<RenderBox>(text);
    final topLeft = box.localToGlobal(Offset.zero);
    return (
      edge: box.localToGlobal(Offset(box.size.width, 0)) - topLeft,
      center: box.localToGlobal(box.size.center(Offset.zero)),
    );
  }

  void expectSamePose(_Pose actual, _Pose expected) {
    expect(
      actual.edge,
      offsetMoreOrLessEquals(
        expected.edge,
        epsilon: expected.edge.distance * 0.04,
      ),
    );
    expect(actual.center, offsetMoreOrLessEquals(expected.center, epsilon: 5));
  }

  bool isFlying(Finder text) =>
      find.ancestor(of: text, matching: find.byType(Hero)).evaluate().isEmpty;

  /// Starts the flight and stops at its first frame.
  Future<void> takeOff(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
    expect(isFlying(layerText), isTrue);
  }

  /// Goes on to the last frame of the flight and returns what [read] sees.
  Future<T> beforeLanding<T>(WidgetTester tester, T Function() read) async {
    var last = read();
    while (layerText.evaluate().isNotEmpty && isFlying(layerText)) {
      last = read();
      await tester.pump(const Duration(milliseconds: 4));
    }
    // A video editor never settles.
    await tester.pump(const Duration(seconds: 1));
    return last;
  }

  group('TextEditor flight', () {
    /// Follows [layer], which shows at the angle [turn], to the field and back.
    void testFlight(
      String name, {
      required TextLayer layer,
      required double turn,
      EdgeInsets fieldPadding = EdgeInsets.zero,
      Size? editorSize,
      Size? pageSize,
    }) {
      testWidgets('carries $name from its layer to the field and back', (
        tester,
      ) async {
        final editor = await pumpEditor(
          tester,
          layer,
          configs: configsWith(fieldPadding: fieldPadding),
          editorSize: editorSize,
          pageSize: pageSize,
        );
        final onImage = poseOf(tester, layerText);
        expect(onImage.edge.direction, closeTo(turn, 0.01));

        editor.editTextLayer(editor.activeLayers.single as TextLayer);
        await takeOff(tester);
        expectSamePose(poseOf(tester, layerText), onImage);

        // It turns on the way instead of jumping upright.
        await tester.pump(const Duration(milliseconds: 40));
        final onTheWay = poseOf(tester, layerText).edge.direction.abs();
        expect(
          onTheWay,
          // A mirrored one is seen at an angle on the way.
          layer.flipX ? isNot(closeTo(turn.abs(), 0.01)) : lessThan(turn.abs()),
        );
        expect(onTheWay, greaterThan(0));

        final arriving = await beforeLanding(
          tester,
          () => poseOf(tester, layerText),
        );
        final inField = poseOf(tester, field);
        expect(inField.edge.direction, closeTo(0, 0.001));
        expectSamePose(arriving, inField);

        textEditor(tester).done();
        await takeOff(tester);
        expectSamePose(poseOf(tester, layerText), inField);

        final landing = await beforeLanding(
          tester,
          () => poseOf(tester, layerText),
        );
        expectSamePose(landing, onImage);
        expectSamePose(poseOf(tester, layerText), onImage);
      });
    }

    TextLayer helloWith({
      double rotation = 0.6,
      double scale = 1.5,
      bool flipX = false,
      bool flipY = false,
    }) => TextLayer(
      text: 'Hello',
      rotation: rotation,
      scale: scale,
      flipX: flipX,
      flipY: flipY,
      offset: const Offset(-30, 45),
    );
    const small = Size(400, 300);
    const large = Size(1600, 1200);

    testFlight('a rotated text', layer: helloWith(), turn: 0.6);
    testFlight(
      // The short way around, not almost a whole turn.
      'a text turned most of the way',
      layer: helloWith(rotation: 2 * pi - 0.6),
      turn: -0.6,
    );
    testFlight(
      'a mirrored text',
      layer: helloWith(flipX: true),
      turn: pi - 0.6,
    );
    testFlight(
      'an upside-down text',
      layer: helloWith(flipY: true),
      turn: -0.6,
    );
    testFlight(
      'a selected text in an enlarged editor',
      layer: helloWith(),
      turn: 0.6,
      editorSize: small,
    );
    testFlight(
      'a selected text in a shrunken editor',
      layer: helloWith(scale: 3),
      turn: 0.6,
      editorSize: large,
    );
    testFlight(
      'a text to a page that is shown smaller',
      layer: helloWith(),
      turn: 0.6,
      editorSize: small,
      pageSize: large,
    );
    testFlight(
      'a text to a field with space above it',
      layer: helloWith(),
      turn: 0.6,
      editorSize: small,
      fieldPadding: const EdgeInsets.only(top: 96, left: 40),
    );

    testWidgets('starts and lands where a layer with uneven space around it '
        'shows its text', (tester) async {
      final editor = await pumpEditor(
        tester,
        TextLayer(text: 'Hello', scale: 1.5),
        configs: configsWith(
          overlayPadding: const EdgeInsets.fromLTRB(10, 60, 10, 10),
        ),
        editorSize: small,
      );

      editor.editTextLayer(editor.activeLayers.single as TextLayer);
      await takeOff(tester);
      await tester.pumpAndSettle();
      textEditor(tester).close();
      await takeOff(tester);

      final landing = await beforeLanding(
        tester,
        () => poseOf(tester, layerText),
      );
      expectSamePose(landing, poseOf(tester, layerText));
    });

    /// Pumps a video editor with a text that its keyframes turn and show
    /// [keyframeScale] times as large as it is laid out.
    Future<ProImageEditorState> pumpKeyframedText(
      WidgetTester tester, {
      required double keyframeScale,
    }) async {
      const videoKey = ValueKey('video');
      final key = GlobalKey<ProImageEditorState>();
      final controller = ProVideoController(
        videoPlayer: const SizedBox.expand(key: videoKey),
        videoDuration: const Duration(seconds: 10),
        initialResolution: const Size(108, 192),
        fileSize: 1,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ProImageEditor.video(
            controller,
            key: key,
            configs: configsWith(),
            callbacks: const ProImageEditorCallbacks(),
          ),
        ),
      );
      // The video canvas waits for a real image encode and decode, which fake
      // async never completes.
      await tester.runAsync(() async {
        for (
          var i = 0;
          i < 100 && find.byKey(videoKey).evaluate().isEmpty;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
      });
      final editor = key.currentState!
        ..addLayer(
          TextLayer(
            text: 'Hello',
            rotation: 0.2,
            scale: 2,
            startTime: Duration.zero,
            endTime: const Duration(seconds: 10),
            keyframes: [
              LayerKeyframe(
                time: Duration.zero,
                offset: Offset.zero,
                rotation: 1.2,
                scale: 2 * keyframeScale,
              ),
            ],
          ),
          autoCorrectZoomOffset: false,
          autoCorrectZoomScale: false,
        );
      controller.setPlayTime(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));
      expect(poseOf(tester, layerText).edge.direction, closeTo(1.2, 0.01));
      return editor;
    }

    for (final keyframeScale in [0.4, 1.2]) {
      testWidgets('carries a text its keyframes turn and show at '
          '$keyframeScale of its size', (tester) async {
        final editor = await pumpKeyframedText(
          tester,
          keyframeScale: keyframeScale,
        );
        final onImage = poseOf(tester, layerText);

        editor.editTextLayer(editor.activeLayers.single as TextLayer);
        await takeOff(tester);
        expectSamePose(poseOf(tester, layerText), onImage);
        final arriving = await beforeLanding(
          tester,
          () => poseOf(tester, layerText),
        );
        expectSamePose(arriving, poseOf(tester, field));

        textEditor(tester).done();
        await takeOff(tester);
        final landing = await beforeLanding(
          tester,
          () => poseOf(tester, layerText),
        );
        expectSamePose(landing, onImage);
      });
    }

    testWidgets('carries a turned text back when it is closed on the way', (
      tester,
    ) async {
      final editor = await pumpKeyframedText(tester, keyframeScale: 1.2);
      final onImage = poseOf(tester, layerText);

      editor.editTextLayer(editor.activeLayers.single as TextLayer);
      await takeOff(tester);
      await tester.pump(const Duration(milliseconds: 60));
      textEditor(tester).close();
      await takeOff(tester);

      final landing = await beforeLanding(
        tester,
        () => poseOf(tester, layerText),
      );
      expectSamePose(landing, onImage);
    });

    testWidgets('shows the text on the way as its layer does', (tester) async {
      const mask = LayerMask(shape: LayerMaskShape.ellipse);
      final editor = await pumpEditor(
        tester,
        TextLayer(
          text: 'A text that takes more than one line',
          opacity: 0.4,
          mask: mask,
          boxConstraints: const BoxConstraints(maxWidth: 220),
        ),
      );
      final onImage = poseOf(tester, layerText);

      double opacityOf(Finder text) => tester
          .widgetList<Opacity>(
            find.ancestor(of: text, matching: find.byType(Opacity)),
          )
          .fold(1, (opacity, widget) => opacity * widget.opacity);
      ({double opacity, LayerMask? mask, _Pose pose}) look() => (
        opacity: opacityOf(layerText),
        mask: tester
            .widget<LayerMaskBox>(
              find.ancestor(of: layerText, matching: find.byType(LayerMaskBox)),
            )
            .mask,
        pose: poseOf(tester, layerText),
      );

      editor.editTextLayer(editor.activeLayers.single as TextLayer);
      await takeOff(tester);
      expect(look().opacity, closeTo(0.4, 0.05));
      expect(look().mask, mask);
      expectSamePose(look().pose, onImage);
      final arriving = await beforeLanding(tester, look);
      expect(arriving.opacity, closeTo(1, 0.05));

      textEditor(tester).done();
      await takeOff(tester);
      expect(look().opacity, closeTo(1, 0.05));
      final landing = await beforeLanding(tester, look);
      expect(landing.opacity, closeTo(0.4, 0.05));
      expect(landing.mask, mask);
      expectSamePose(landing.pose, onImage);
    });

    testWidgets('keeps the field out of sight, but not what is around it', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final editor = await pumpEditor(tester, TextLayer(text: 'Hello'));
      bool isHidden(Finder finder) => tester
          .widgetList<Opacity>(
            find.ancestor(of: finder, matching: find.byType(Opacity)),
          )
          .any((widget) => widget.opacity == 0);
      final background = find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration! as BoxDecoration).color == fieldBackground,
      );

      editor.editTextLayer(editor.activeLayers.single as TextLayer);
      await takeOff(tester);
      expect(isHidden(field), isTrue);
      expect(isHidden(background), isFalse);
      // A screen reader finds the field that has the focus.
      await tester.pump(const Duration(milliseconds: 50));
      expect(isFlying(layerText), isTrue);
      expect(
        tester.getSemantics(find.byType(EditableText)),
        isSemantics(isTextField: true, value: 'Hello'),
      );

      await tester.pumpAndSettle();
      expect(isHidden(field), isFalse);
      semantics.dispose();
    });

    testWidgets('flies between the field and a hero of the app', (
      tester,
    ) async {
      final app = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: app,
          home: Center(
            child: Hero(
              tag: 'greeting',
              // A second one in the flight would break the key.
              child: Text('Hello', key: GlobalKey()),
            ),
          ),
        ),
      );
      unawaited(
        app.currentState!.push(
          PageRouteBuilder<TextLayer>(
            opaque: false,
            pageBuilder: (_, _, _) => TextEditor(
              layer: TextLayer(text: 'Hello', scale: 2),
              heroTag: 'greeting',
              configs: configsWith(),
              theme: ThemeData(),
            ),
          ),
        ),
      );
      await takeOff(tester);
      expect(tester.takeException(), isNull);
      final arriving = await beforeLanding(
        tester,
        () => poseOf(tester, layerText),
      );
      expectSamePose(arriving, poseOf(tester, field));

      textEditor(tester).close();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final flying = tester.widget<RichText>(
        find.descendant(
          of: find.text('Hello'),
          matching: find.byType(RichText),
        ),
      );
      // Not the yellow lines of a text without a theme.
      expect(flying.text.style?.decoration, isNot(TextDecoration.underline));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('opens the keyboard while the text is still on its way', (
      tester,
    ) async {
      final editor = await pumpEditor(tester, TextLayer(text: 'Hello'));

      editor.editTextLayer(editor.activeLayers.single as TextLayer);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final state = textEditor(tester);
      expect(state.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);

      // The text landing does not close it, and typing goes on.
      tester.testTextInput.enterText('Hello there');
      await tester.pumpAndSettle();
      expect(state.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(find.text('Hello there'), findsOneWidget);

      // It closes as soon as the text leaves the field.
      state.done();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.pumpAndSettle();
      expect((editor.activeLayers.single as TextLayer).text, 'Hello there');
    });

    testWidgets('gives the keyboard back after a sheet on the way', (
      tester,
    ) async {
      final editor = await pumpEditor(tester, TextLayer(text: 'Hello'));

      editor.editTextLayer(editor.activeLayers.single as TextLayer);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final state = textEditor(tester);
      unawaited(
        showModalBottomSheet<void>(
          context: state.context,
          builder: (_) => const SizedBox(height: 80),
        ),
      );
      await tester.pumpAndSettle();
      expect(state.focusNode.hasFocus, isFalse);

      Navigator.of(state.context).pop();
      await tester.pumpAndSettle();
      expect(state.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    });
  });
}
