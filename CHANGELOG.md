# Changelog

## 14.39.0
- **FEAT**(layers): `LayerInteractionWidgets.layerBuilder` wraps every layer on the canvas, for example to shrink the one held over a remove area into it. It only changes how a layer looks on the canvas: its data, its history and the pictures captured of it and of the canvas stay as they are.
- **FEAT**(helper-lines): `HelperLineConfigs.canSnapAt` tells where a layer that is dragged or pinched may snap to helper lines, for example not over a remove area that the app draws itself.
- **FIX**(helper-lines): A layer dragged over the remove area no longer snaps to helper lines there, lets go of the one it was held at, the rotation line included, and does not jump to one when it is dragged out again.

## 14.38.2
- **FIX**(text-editor): A text layer that is edited flies between its place and the text field at the size and the angle it shows at both ends, also when its keyframes turn it. Before, a rotated or flipped text jumped upright, and a selected one, or one in an editor that is zoomed in or scaled to its place, jumped in size. The padding, the background and the border around the field now stay in place while the text flies.
- **FIX**(text-editor): The keyboard opens as soon as a text layer is edited, not only after the text has landed in the field.

## 14.38.1
- **FIX**(import-export): A history exported while the editor is being resized, for example while the keyboard closes, now matches one exported after the resize. Before, its layers came back too large or too small.

## 14.38.0
- **FEAT**(layers): `LayerMaskShape.custom` masks a layer with a shape of its own: the closed outline through `LayerMask.points`, its corners rounded by `cornerRadius` from straight edges to one smooth curve. Softness, inversion and keyframes work as for the other shapes. A `switch` over `LayerMaskShape` has to handle the new value, and a picker built from `LayerMaskShape.values` has to give it points or leave it out: without at least three points it shows nothing.

## 14.37.0
- **FEAT**(layers): `TextLayer.highlightStyle` makes the active entry of `TextLayer.highlights` stand out beyond its color: with a rounded box behind it, a line under it or a larger size, or by showing only the text up to it or the highlight alone. The layer keeps its size as the highlights change, and `Layer.captureAllLayers` captures them the way the editor shows them.
- **FIX**(text-editor): The background of centered and right-aligned text that is typed out line by line stays behind each line.

## 14.36.0
- **FEAT**(text-editor): A `CustomTextLayerEffect` that sets `paintsContent` draws a text from its parts: `paintContent` gets a `TextLayerEffectContent` with the background, the shadows, the shape and the fill of the letters, the lines, and every letter to move, leave out, replace or recolor on its own, bent text included.
- **FEAT**(text-editor): A `CustomTextLayerEffect` that returns a `TextLayerGlass` from `glassFor` cuts its letters from glass: the picture beneath them, a playing video included, bends at their edges, blurs and splits its colors. `Layer.captureAllLayers` captures the shape of that glass into `ExportedLayer.glass`, which `LayerGlass` of `pro_video_editor` 2.63.0 renders into a video. Where the renderer does not support shader filters, the picture shows as it is.
- **FEAT**(text-editor): Export `RoundedBackgroundText`, the widget that draws a text layer.
- **FIX**(layers): `Layer.captureAllLayers`, `Layer.captureAsPng` and `LayerRasterizer` no longer darken half-transparent colors when they are called without a recorder.
- **FIX**(image-generation): `ImageGenerationConfigs.captureImageByteFormat` defaults to `ImageByteFormat.rawStraightRgba`, as documented since 11.22.0, so half-transparent parts of a generated image no longer come out darker.
- **FIX**(text-editor): In large and in bent text, brackets in a right-to-left part of a left-to-right text face the right way, and in bent text spaces keep their underline and the background of their style.

## 14.35.1
- **FIX**(import-export): A text alignment changed after the layer was added is kept when all history steps are exported.
- **FIX**(import-export): Text, paint and widget layers keep their `enterCurve` and `exitCurve`.
- **FIX**(import-export): A layer with `boxConstraints` that have no maximum width or height no longer makes `toJson` throw.
- **FIX**(import-export): Exporting all history steps no longer throws when a later step removes a layer's `boxConstraints`, `enterCurve` or `exitCurve`.

## 14.35.0
- **FEAT**(text-editor): Apps can add their own text effects without a new package version: register a `CustomTextLayerEffect` with `TextLayerEffect.registerCustom` and use it through `TextLayerEffect.custom`. A look can cast shadows, change the fill and the outline, reserve room and draw the text itself, also while it is typed and in the frames `Layer.captureAllLayers` captures.

## 14.34.1
- **FIX**(crop-rotate-editor): A slow image decode no longer leaves an empty crop and an infinite zoom.

## 14.34.0
- **FEAT**(text-editor): Add `TextLayer.effect` (`TextLayerEffect`) and `TextEditorState.setEffect` for neon, glow, 3D block, RGB split and animated glitch or shine text; `Layer.captureAllLayers` captures the loop of an animated effect into `ExportedLayer.effectFrames`.

## 14.33.1
- **FIX**(crop-rotate-editor): Completion callbacks, history updates and queued screenshots stop once the editor leaves the tree, and its loading dialog always closes.

## 14.33.0
- **FEAT**(emoji-editor): Add the `package:pro_image_editor/emoji_picker.dart` library, which exports the emoji picker with its configs and default emoji set, `ProEmojiPickerView` and `EmojiStateManager`, for an app that shows the emoji editor's picker outside the editor. `pro_image_editor.dart` still exports only the emoji types its configs use.

## 14.32.0
- **FEAT**(paint-editor): Add `PaintEditorConfigs.onionSkin` (`OnionSkinConfigs`) and `PaintEditorState.setOnionSkin` to show the drawings that end just before, or start just after, the video position faintly beneath the canvas, for drawing an animation frame by frame. `maxDistance` limits how far from the video position, or from `distanceOrigin`, they may be. They cannot be erased and are not returned.
- **FEAT**(paint-editor): Add `PaintEditorState.setDrawingTimeRange`: the strokes drawn next show only over that time range of the video. With `mergeNewLayersOnDone`, the strokes of each time range come back as one layer.
- **FEAT**(main-editor): Add `PaintLayerMergeManager.mergeTimeRanges`, which merges the drawings that show over the same time range.
- **FIX**(main-editor): A tap on a `GestureInterceptor` that changes nothing on screen no longer drops the next press on a layer.

## 14.31.0
- **FEAT**(main-editor): Add `LayerInteractionConfigs.interceptorsClaimPress`, so a press on a `GestureInterceptor` no longer selects a layer that overlaps it.

## 14.30.3
- **FIX**(main-editor): `doneEditing` no longer reads a disposed context when the editor leaves the tree before its queued completion frame.

## 14.30.2
- **FIX**(crop-rotate-editor): The crop frame stays inside the editor when the image is wider in pixels than the editor.

## 14.30.1
- **FIX**(crop-rotate-editor): The crop keeps its image region when the editor is resized.

## 14.30.0
- **FEAT**(filter-editor): Add `ColorFilterStep` and `FilterModel.fromSteps`, so a filter keeps the addon calls it is built from; `FilterModel.copyWith(steps: ...)` rebuilds it from changed values.
- **FEAT**(filter-editor): Every `PresetFilters` preset is built from steps; its matrices are unchanged.
- **FEAT**(filter-editor): Add `FilterEditorState.filterMatrix`, the picked filter at its opacity, to commit it in a history step of your own.
- **FIX**(filter-editor): A custom `FilterEditorWidgets.filterButton` receives the filter with its steps.
- **FIX**(filter-editor): A second filter no longer applies the filters below it twice.
- **FIX**(filter-editor): With `enableMultiSelection: false`, the picked filter replaces the active filters instead of stacking on them.

## 14.29.1
- **FIX**(main-editor): A crop or blur stays applied and exported when `stateHistoryLimit` trims the history step that set it.
- **FIX**(main-editor): Undo shows the right background image after `stateHistoryLimit` trims the history.

## 14.29.0
- **FEAT**(paint-editor): Add `PaintEditorConfigs.mergeNewLayersOnDone` to return the strokes of one session as a single `PaintLayer`; a censor area stays its own layer.
- **FEAT**(main-editor): Add `ProImageEditorState.splitSelectedLayers` / `canSplitSelectedLayers` and `PaintLayerSplitManager` to split a multi-stroke paint layer into one layer per stroke.
- **FEAT**(main-editor): Add `PaintLayerMergeManager.mergeRuns` and export `PaintLayerMergeManager` and `PaintLayerSplitManager`.

## 14.28.0
- **FEAT**(text-editor): Add `TextLayer.uppercase` to draw a text in capital letters while `TextLayer.text` keeps the letters as typed, with `TextEditorState.setUppercase` and `InlineTextEditSession.setUppercase`.
- **FIX**(text-editor): The letter and word spacing of a text layer's style grow with the layer's scale and font scale, like its shadows and outline.
- **FIX**(text-editor): The text editor's input shows the letter spacing and the decoration (underline, line-through) of the layer's style, as the finished layer draws them.
- **FIX**(text-editor): Exporting a history step whose text style lost its font weight or font style no longer throws.
- **FIX**(text-editor): `composingTextDecoration` decorates only the composing region instead of the whole input.

## 14.27.0
- **FEAT**(text-editor): Add `TextLayer.curvature` to bend text into an arc, set via `TextEditorState.setCurvature` / `InlineTextEditSession.setCurvature`.
- **FIX**(text-editor): Large text no longer repeats a line after a Unicode line or paragraph separator.

## 14.26.1
- **FIX**(paint-editor): The pixelate shaders no longer return early from `main()`, which Flutter warns can break shader compilation on Windows.

## 14.26.0
- **FEAT**(layers): Add `LayerAnimationType.drawOn` to draw a paint layer's strokes in the order they were drawn, or take them away in reverse; a `switch` over `LayerAnimationType` must handle the new value.
- **FEAT**(video): A paint layer that draws itself exports one image per frame in `ExportedLayer.drawOnBytes`, at `ImageGenerationConfigs.drawOnFrameRate`.

## 14.25.2
- **FIX**(audio-editor): The default audio track tile no longer reports a ListTile background error in debug mode, and its tap and selected colors paint above the dimmed track list.

## 14.25.1
- **FIX**(video): Layers, filters and tune adjustments are hidden at their exact `endTime` (`[startTime, endTime)`), matching the video export.

## 14.25.0
- **FIX**(sub-editors): In a video, the paint, filter, tune, blur and crop editors show layers at the playback position (time range, keyframes, animations) instead of all at once.
- **FIX**(paint-editor): In a video, the eraser skips layers hidden at the playback position and hits keyframed layers where they are shown.
- **FEAT**(layers): Add `Layer.isWithinTimeRange`.

## 14.24.0
- **FEAT**(paint-editor): Add `PaintEditorConfigs.freeStyleCustomModes` so a custom paint mode records the whole stroke, like `PaintMode.freeStyle`, and its custom path builder can draw a brush.
- **FEAT**(paint-editor): Export `PathBuilderFreestyle` and add `PathBuilderBase.drawInLayer`, so a custom brush that overrides `draw` with several draw calls keeps the opacity and the eraser working.

## 14.23.1
- **FIX**(main-editor): `textLayerWrapsAtBounds` returns `false` instead of throwing while the editor is out of the tree.

## 14.23.0
- **FEAT**(layers): Add `LayerInteraction.bounds`, `minScale` and `maxScale` to keep one layer inside an area and within a scale range.
- **FIX**(import-export): A history step that changes one interaction setting of a layer no longer resets its other settings on import.

## 14.22.0
- **FEAT**(layers): Add `LayerAnimationType.spin` and `LayerAnimationType.flip` (around a `FlipAxis`) to turn a layer by `LayerAnimation.turns`; a `switch` over `LayerAnimationType` must handle the new values.

## 14.21.1
- **FIX**(text-editor): Text scaled up very large no longer corrupts Impeller's glyph atlas, which garbled text across the whole app until a restart.

## 14.21.0
- **FEAT**(layers): Add `LayerMask.keyframes` to animate a shape mask over time (`LayerMask.at`, `Layer.maskAt`); `Layer.captureAsPng` leaves a keyframed mask to the renderer.
- **FEAT**(main-editor): `setLayerTimeline` takes a `mask` to rebase its keyframes with a trimmed start.
- **FEAT**(layers): Add `ExportedLayer.boxSize`, the unturned box a renderer places a mask in.

## 14.20.0
- **FEAT**(text-editor): Add `TextLayerBoxOverflow.visible` and `TextEditorConfigs.boxOverflow` to draw lines that do not fit past a text box; a `switch` over `TextLayerBoxOverflow` must handle the new value.
- **FEAT**(main-editor): Add `InlineTextEditSession.setFontScale` to resize the text while typing on the canvas.
- **FIX**(main-editor): Clearing the text of a text box keeps the empty box.
- **FIX**(main-editor): Text no longer moves when an edit on the canvas starts, and a box turned on while typing shows its handles.
- **FIX**(layers): Text layers no longer shift slightly on hover or when they are first selected.

## 14.19.0
- **FEAT**(layers): Add `TextLayer.gradient` to fill the letters of a text with a linear `TextGradient`.
- **FEAT**(text-editor): Add `TextLayer.wrapAtLayerBounds` to let a text run past `TextEditorConfigs.layerBounds`; `ProImageEditorState.textLayerWrapsAtBounds` tells whether the bounds wrap a layer.
- **FIX**(text-editor): Text without a background no longer wraps short of `TextEditorConfigs.layerBounds`; only what a layer draws has to fit.

## 14.18.0
- **FEAT**(layers): Add a star, a triangle, a diamond, a hexagon and a speech bubble to `LayerMaskShape`. A `switch` over `LayerMaskShape` has to handle the new values.

## 14.17.0
- **FEAT**(main-editor): Add `TextEditorConfigs.enableInlineEditing` to type into a text layer on the canvas instead of opening the full-screen text editor; `InlineTextEditChrome` keeps a custom format bar from ending the edit.

## 14.16.0
- **FEAT**(layers): Add `Layer.blendMode` to blend a layer with the image and the layers beneath it, such as `multiply` or `screen`; `LayerBlendModeBox` blends any widget the same way, a video `Texture` included.

## 14.15.0
- **FEAT**(layers): Add `TextLayer.box` to lay a text out in a fixed box that clips or shrinks text that does not fit; `LayerInteractionConfigs.enableTextBoxResize` shows handles that resize the box without scaling the text, and `TextEditorState.setBoxEnabled` puts the edited text into a box.

## 14.14.3
- **PERF**(import-export): History steps that leave a paint layer's strokes unchanged share its points instead of each importing a copy, so opening a long history over a large drawing no longer takes hundreds of MB and several seconds. `PaintedModel.copy` now shares `offsets` with the original.

## 14.14.2
- **PERF**(paint-editor): Blur and pixelate areas share their backdrop passes instead of each rendering its own, so many areas no longer run out of GPU memory.

## 14.14.1
- **FIX**(import-export): State history exports write unchanged paint strokes once instead of in every history step.
- **FIX**(import-export): History steps after the first apply `maxDecimalPlaces` and `enableMinify`, and a merged paint layer that lost strokes no longer gets them back on import.

## 14.14.0
- **FEAT**(layers): Add `Layer.mask` to show a layer only inside an ellipse, a rounded rectangle or a heart, or faded out across a soft linear edge; `LayerMaskBox` applies it to any widget and `LayerMask.toImage` renders it as an alpha matte.

## 14.13.1
- **FIX**(main-editor): The editor can be closed with `maybePop` right after editing is done; the fading loading dialog no longer blocks it.

## 14.13.0
- **FEAT**(text-editor): Add `TextEditorConfigs.enableSubmitShortcut` to save the text with Ctrl+Enter or Cmd+Enter.

## 14.12.0
- **FEAT**(layers): `ImageGenerationConfigs.layerCapturePixelRatio` lets the host capture individual layers at a lower pixel ratio.

## 14.11.1
- **FIX**(import-export): Widget layer `exportConfigs` changed after the layer was added survive a history export and import instead of reverting to their first value.

## 14.11.0
- **FEAT**(main-editor): `moveLayerListPosition` takes `skipUpdateHistory` to reorder layers within the current history step and redraws them in their new order.
- **FIX**(main-editor): `moveLayerListPosition` ignores a `newIndex` past the last layer instead of throwing a `RangeError`.

## 14.10.2
- **FIX**(main-editor): `onOpenSubEditor`, `onStartCloseSubEditor` and `onEndCloseSubEditor` report the tune editor as `SubEditor.tune` instead of `SubEditor.unknown`.

## 14.10.1
- **FIX**(paint-editor): The partial eraser erases under the pointer when the layer stack is scaled, and at its own size on scaled or merged layers.

## 14.10.0
- **FEAT**(layers): Add `Layer.keyframes` to move, scale, turn and fade a layer over time in the video editor, matching `pro_video_editor` 2.29.0; transform gestures edit the keyframe at the playhead.
- **FEAT**(layers): Add `LayerKeyframe.effects` to play loop animations between two keyframes (`Layer.keyframeEffects`).
- **FEAT**(layers): Add `Layer.opacity` for every layer type; `captureAsPng` bakes it in and captures keyframed layers at their largest size.
- **FEAT**(main-editor): `setLayerTimeline` takes `keyframes`, `replaceLayer` takes `skipUpdateHistory`; add `LayerTimelineConfigs.keyframeTolerance`.
- **FIX**(layers): Grouping or ungrouping layers keeps their time range, animations, highlights and widget width.

## 14.9.0
- **FEAT**(layers): Add `LayerAnimationType.typewriter` and `wordByWord` to reveal a text layer letter by letter or word by word, exported as one image per step in `ExportedLayer.revealBytes`.
- **FEAT**(layers): Add `LayerAnimationType.wiggle`, `bounce` and `AnimationPhase.loop`, matching `pro_video_editor` 2.27.0.
- **FEAT**(text-editor): Add `RoundedBackgroundText.visibleLength` to draw only the start of a text while laying out all of it.
- **FIX**(layers): Ease the video timeline preview with the same curves as the `pro_video_editor` export.

## 14.8.0
- **FEAT**(paint-editor): Add `CensorConfigs.pixelateInLayerSpace` to measure pixelate blocks in the censor area's own pixels, so they scale with the layer like the blur does.
- **FEAT**(paint-editor): Add `PaintedModel.censorStrength` and `PaintEditor.setCensorStrength` to give each censor area its own blur sigma or pixel block size.
- **FIX**(layers): Capturing layers on done no longer fails in debug builds when a layer's video time range starts or ends while the editor is hidden.

## 14.7.0
- **FEAT**(text-editor): Add `TextEditorConfigs.layerBounds` to wrap text layers at the canvas edges instead of letting them run past them when scaled up or moved.
- **FEAT**(text-editor): Add `RoundedBackgroundText.maxWidth` and `softMaxWidth` to limit the width of the whole widget.

## 14.6.2
- **FIX**(layers): A layer outside its video time range no longer catches touches, so the visible layer underneath it can be selected and moved again.
- **FIX**(layers): A layer coming back into its video time range no longer takes touches meant for the layer drawn on top of it.

## 14.6.1
- **FIX**(main-editor): Applying a crop keeps layers on the same image point instead of shifting them on portrait screens.
- **FIX**(crop-rotate-editor): On a cropped image, layers are previewed and fly back on close at the image points the main editor shows them on.
- **FIX**(import-export): Reopening a cropped history on another screen size keeps layers on their image points; exports now record `editorBodySize`.

## 14.6.0
- **FEAT**(layers): Add `TextLayer.highlights` / `highlightColor` to light up words of a text layer while the video plays through them; `ExportedLayer.highlightBytes` and `ExportedLayer.frames` carry them into the export (#876).
- **FIX**(text-editor): Editing a text layer keeps its time range and animations.

## 14.5.0
- **FEAT**(text-editor): Add `TextLayer.outlineWidth` / `outlineColor` and `TextEditorState.setOutline` to outline text; its shadows are cast by the outlined glyphs.
- **FIX**(layers): Text shadows grow with the layer's `scale` and `fontScale` like the text, instead of keeping their unscaled offset and blur.
- **FIX**(layers): A text layer reserves room for its shadows and outline, so a layer capture no longer cuts them off.
- **FIX**(import-export): Shadows removed from a text layer in a later history step no longer come back after an import.
- **FIX**(text-editor): With `TextEditorStyle.inputShadows: null`, the input previews the shadows at the size the layer draws them.
- **FIX**(text-editor): The input's rounded background lines up with the typed text when the text style sets a `height`.

## 14.4.1
- **FIX**(crop-rotate-editor): Closing the editor while a resize is settling no longer throws `Bad state: Cannot add new events after calling close` (#858).
- **FIX**(editors): The blur, filter, paint, text and tune editors ignore `setState` calls that arrive after dispose.
- **FIX**(crop-rotate-editor, tune-editor): The undo and redo buttons use `appBarColor` instead of a hardcoded white (#856).

## 14.4.0
- **PERF**(filter-editor): Skip the `ColorFilterLayer` when no filter or tune adjustment is active, and stop rebuilding the filter on every video frame (#872).
- **FIX**(filter-editor): The filter preview updates when its `filterStates` or play-time notifier is replaced.

## 14.3.1
- **FIX**(main-editor): Panning, zooming or drag-selecting with a layer selected no longer discards the last background screenshot, or throws when there is none (#870).
- **FIX**(import-export): Exporting a `WidgetLayer` without `exportConfigs` no longer throws when background or isolate generation is off, and rasterizes it once as PNG instead of once per history step (#870).
- **FIX**(import-export): Importing a widget layer that has no widget record no longer throws.
- **FIX**(image-generation): A capture that requests a format keeps it when encoding runs on the main thread.

## 14.3.0
- **FIX**(tune-editor): Re-applying the tune editor replaces its slider entries instead of stacking a second set on top of the first, which darkened the image with every apply; timed and custom entries are kept (#864).
- **FIX**(tune-editor): A custom `TuneEditorWidgets.slider` now receives the value it reported through `onChanged` instead of the value from the last drag end.
- **FEAT**(tune-editor): Add `TuneEditorStyle.bottomBarActiveItemDecoration` to decorate the selected bottom bar item.
- **DOCS**: Document the `localizationsDelegates` an app that still uses the SDK `MaterialApp` needs so the editor's `material_ui` widgets find their localizations.

## 14.2.0
- **PERF**(layers): Add the opt-in `MainEditorConfigs.enablePaintLayerRasterCache`, which draws static paint layers from a cached raster instead of re-stroking them on every frame.
- **FIX**(paint-editor): A full-stroke erase no longer leaves an empty undo step behind, and a partial erase that turns into a pinch is closed properly.

## 14.1.1
- **FIX**(layers): A slide animation's `slideFrom` point now follows the layer when the canvas is resized or a state history recorded at another size is imported. Only `Layer.offset` was rescaled before, so the preview travelled a different distance than the one the point was placed for.

## 14.1.0
- **FEAT**(layers): Add `LayerAnimation.slideFrom` to start a slide from a point of your own instead of a canvas edge. It uses the same coordinates as `Layer.offset`, may sit outside the canvas, and overrides `slideDirection`.
- **FIX**(layers): The timeline preview recomputes a layer's slide when the layer moves or the canvas resizes, instead of keeping the displacement it measured for the old geometry.

## 14.0.0
- **BREAKING**(ui): Migrate from `package:flutter/material.dart` and `package:flutter/cupertino.dart` to the standalone [`material_ui`](https://pub.dev/packages/material_ui) and [`cupertino_ui`](https://pub.dev/packages/cupertino_ui) packages, which Flutter is decoupling from the SDK. Apps must migrate their own imports as well (`dart fix --apply --code=migrate_design_widgets`), because types such as `ThemeData` are no longer interchangeable with the SDK ones.

## 13.6.0
- **PERF**(paint-editor): Hit-testing paint layers no longer walks the whole stroke path. Measured on macOS with 20 freestyle layers: 7.3ms -> 0.24ms per pointer hit test.
- **PERF**(paint-editor): Paint layers apply their opacity in the stroke paint instead of an `Opacity` widget, which removes one offscreen buffer per layer.

## 13.5.0
- **FEAT**(helper-lines): Add `HelperLineConfigs.enableSmartAlignment` (opt-in) so same-type layers snap matching edges, mixed types snap center to center, and only nearby or shared axes act as guides. Tune the reach via `smartAlignmentNeighborLimit` and `smartAlignmentSharedAxisMin`.
- **FEAT**(helper-lines): Add `HelperLineConfigs.enablePaintLayerSnapping` to exclude paint layers from snapping.

## 13.4.0
- **FEAT**(paint-editor): Navigate while a drawing tool is active via `PaintEditorConfigs.enableZoomWhileDrawing` (opt-in). Pinch, trackpad and mouse wheel zoom; secondary/middle mouse buttons pan.
- **FEAT**(helper-lines): Add `HelperLineConfigs.enableEdgeSnapping` to let text and paint layers snap from their center only instead of from every edge.

## 13.3.1
- **FIX**(crop-rotate): Crop handles no longer jump onto the finger when a drag starts; the gesture slop and the distance to the grabbed handle are compensated.
- **FIX**(crop-rotate): Corner drags with a fixed aspect ratio now follow the finger diagonally instead of tracking horizontal movement only, and stay inside the image.
- **FIX**(crop-rotate): Pinch-to-zoom no longer jumps at gesture start and is no longer interrupted when the second finger touches down.
- **FIX**(crop-rotate): The overlay outside the crop area fades smoothly again when an interaction is interrupted.
- **FIX**(crop-rotate): Fix the auto zoom-out hit area being misplaced on Android and with custom app bars.
- **FIX**(crop-rotate): Resizing a tilted image no longer makes it jump around; the tilt bounds now follow the crop animation instead of overriding its zoom, and the auto zoom-out stops at the zoom the tilt requires.

## 13.3.0
- **FEAT**(layers): Rasterize layers outside a live editor session with `LayerRasterizer` and `LayerRasterizerHost`.

## 13.2.3
- **FIX**(main-editor): A layer sharing its position with others (a stack of overlapping layers) can now be dragged away instead of being trapped by their coincident alignment guides. Snapping re-arms once the layer moves clear.

## 13.2.2
- **FIX**(main-editor): Ignore the spurious scale-end Flutter fires when a finger is added or removed mid-gesture (e.g. a third finger during a two-finger layer rotation). It previously ran the full interaction teardown, corrupting the history stack and crashing on iOS with a `_dependents.isEmpty` assertion (#850).

## 13.2.1
- **FIX**(text-editor): Stop the rounded background text from growing and reflowing the moment editing completes (#849). The editing preview now reserves the same hit-box padding as the finished layer and wraps the background at the same column as the editable text, so the background no longer shifts or changes line count when editing ends.

## 13.2.0
- **FEAT**(paint): Combine several selected paint layers into one via `mergeSelectedLayers()` / `canMergeSelectedLayers`. `PaintLayer` now holds multiple `items`, baking each source transform into a shared frame so the drawing looks identical after merging.
- **FEAT**(filter): Flatten the active filter stack into a single `FilterState` via `mergeFilters()` / `canMergeFilters` (appearance-identical; skipped for video-timeline filters).

## 13.1.0
- **CHORE**(android): Migrate the Android module to Flutter's built-in Kotlin (drop the manual Kotlin Gradle Plugin apply) so the plugin no longer triggers the KGP deprecation warning and stays AGP 9+ compatible. Now requires Flutter 3.44+.

## 13.0.0
- **FEAT**(tune): Replace the `luminance` control (which only desaturated) with a real `tint` green–magenta adjustment, the natural complement to `temperature`.
- **FIX**(filter): Fix `colorOverlay` tinting towards the complementary color instead of the overlay color (inverted sign), and rebuild `fade` as a proper fade (lower contrast + lifted black point) instead of a desaturation.
- **BREAKING**(tune): Remove the `sharpness` control (a per-pixel color matrix cannot sharpen) and rename `luminance` → `tint` across `ColorFilterAddons`, `TuneEditorIcons` and `I18nTuneEditor`; saved histories using the old tune ids are no longer recognized.

## 12.11.1
- **FIX**(layers): Anchor the video-timeline `scale` layer animation on the layer's visual center. Combining `scale` with a `slide` (e.g. slide-in from the top) previously drifted the layer in diagonally instead of straight, because scaling used the layout-box center while the layer content is painted off-center.

## 12.11.0
- **FEAT**(crop-rotate): Add perspective tilt/skew (#525). New `CropRotateTool.tilt` with rotate/horizontal/vertical rulers (`TiltConfigs`); the crop stays inside the tilted image via auto-zoom, and tilt is hidden in the video editor by default.

## 12.10.0
- **FEAT**(helper-lines): Add app-defined custom snapping guide lines (#834). `HelperLineConfigs.customGuides` accepts a list of `HelperGuideLine`s (vertical or horizontal, positioned with absolute editor-body pixels or a normalized `0.0`-`1.0` fraction) that participate in layer snapping and are drawn - using the new `HelperLineStyle.customGuideColor` - while a layer snaps to them. Useful for safe areas, thirds, columns or any layout-specific alignment points. See the new `Custom-Guide-Lines` example.
- **FEAT**(helper-lines): Text and paint layers now snap by their edges - left/center/right and top/center/bottom - in addition to their center (#833). When aligning to the editor center lines, another layer or a custom guide, whichever edge sits closest to the guide snaps to it, making it easy to align text/paint blocks by their visible edge. Other layer types continue to snap by their configured anchor.

## 12.9.0
- **FEAT**(editors): Support keyboard handling in the sub-editors, not just the main editor (#837). The `onKeyboardEvent` callback is now available on every standalone editor's callbacks (crop-rotate, paint, filter, tune, blur) via `StandaloneEditorCallbacks`; returning `true` consumes the event and skips the built-in shortcut. The crop-rotate and paint editors additionally gain an `enableKeyboardShortcuts` option (default `true`) to disable their built-in shortcuts (e.g. `R`/`F` in the crop-rotate editor). Previously these callbacks and the option only affected the main editor, so the crop-rotate `R`/`F` shortcuts could not be intercepted or disabled.

## 12.8.2
- **FIX**(crop-rotate): Honor `initAspectRatio` for the oval cropper in the main editor's initial state. Opening the editor directly in `CropMode.oval` with a fixed `initAspectRatio` (e.g. `1.0`) previously rendered and exported an ellipse stretched to the full image bounds for non-square images, because the initial (un-transformed) state never consulted `initAspectRatio` and fell back to the full image aspect ratio. The initial oval mask now uses a centered crop of the requested ratio in the overlay, the capture overlay and the export clip (so `1.0` produces a circle), while a free (`-1`) or original (`0.0`) ratio keeps the previous full-image behavior.

## 12.8.1
- **FIX**(crop-rotate): Cover the image edge with the crop overlay when the image is panned. The darkened overlay is painted on top of the image and its outer rectangle matched the rendered image bounds exactly, so when an image edge floated inside the viewport (e.g. the image pushed to the bottom) anti-aliasing along that shared edge left a ~1px partially-transparent seam that revealed a thin line of the image. The overlay rectangle is now slightly overscanned beyond the image bounds so the seam falls on the surrounding background where it is invisible.

## 12.8.0
- **FIX**(layers): Make the video-timeline `slide` layer animation edge-aware. Previously the layer was only translated by its own width/height (a single layer size), so a layer that did not sit against the canvas edge stayed partially visible while sliding in/out. The slide now uses the layer's center and the canvas size to push the layer's nearest edge exactly onto (or off) the canvas border, so off-center layers leave the visible area completely. The preview math mirrors the matching native renderer change in `pro_video_editor` (`ApplyAnimation.kt` / `ApplyAnimation.swift`). **Use this together with the corresponding `pro_video_editor` release** so the in-editor preview keeps matching the exported video. Prerelease.

## 12.7.0
- **FEAT**(layers): Add first-class per-layer enter/leave animations for the video timeline. A new `LayerAnimation` model (`type` fade/slide/scale, `phase` animateIn/animateOut/animateInOut, `duration`, `curve`, optional `slideDirection` and `scaleFrom`) can be attached to any layer via the new `Layer.animations` list (or set on an existing layer through `ProImageEditor.setLayerTimeline(animations: …)`), mirroring the `pro_video_editor` model so the in-editor preview matches the exported result. The video-layer-timeline preview is now phase-aware: it composes fade (opacity), slide (per-direction translation) and scale effects across a layer's enter and exit windows, so the enter and leave phases can use distinct animation types. The legacy `enterDuration` / `exitDuration` / `enterCurve` / `exitCurve` fade fields are kept as a back-compat convenience and can be read as a unified animation list via `Layer.effectiveAnimations`. `animations` is serialized in `toMap` / `fromMap` and carried through `copyWith`, equality and layer cloning. Non-breaking, additive change.

## 12.6.0
- **FEAT**(import-export): Add optional `widgetLoader` (and `widgetRecords`) parameters to `CompleteParameters.fromMap` and `CompleteParameters.fromJson` so widget/sticker layers exported with an `exportConfigs.id` can be reconstructed. This is a non-breaking, additive change; existing callers are unaffected.

## 12.5.3
- **CHORE**(main-editor): Refactor the layer-scale regression test for readability.

## 12.5.2
- **FIX**(main-editor): Prevent layer scale from compounding (layers shrinking) when a single paint session adds multiple layers. Shared layer instances reused across history entries are now rescaled at most once per resize/import recalculation.

## 12.5.1
- **FEAT**(main-editor): Add `interactiveViewerClipBehavior` option to `MainEditorConfigs` (default `Clip.hardEdge`) to control clipping of the editor's interactive content area.

## 12.5.0
- **FEAT**(crop-rotate): Add `enableKeepAspectRatioOnRotate` option to keep the selected aspect ratio orientation when rotating (e.g. `9:16` stays `9:16` instead of becoming `16:9`), zooming the image in so it still fully covers the crop area.

## 12.4.8
- **CHORE**: Update CI to Flutter 3.44 and fix deprecated API usages.

## 12.4.7
- **FIX**(example): Update Supabase initialization to use publishable key and upgrade `supabase_flutter` dependency to 2.14.1.

## 12.4.6
- **FEAT**(ios/macos): Add Swift Package Manager (SPM) support.

## 12.4.5
- **FIX**(layers): Improve text quality by applying `FilterQuality.high` when rendering layer images with transforms.

## 12.4.4
- **FIX**(layers): Improve exported layer resolution for scaled layers to avoid blurry output.

## 12.4.3
- **FIX**(state-manager): Update activeFilters and activeTuneAdjustments to directly use historyPointer.

## 12.4.2
- **FEAT**(state-manager): Add `replaceHistory()` to replace an existing history entry in the stack (current pointer by default, or a custom index).

## 12.4.1
- **FEAT**(main-editor): Add `captureImageOnDone` to `MainEditorConfigs` (default `true`) to make final `captureEditorImage()` on done optional.
- **FIX**(main-editor): Prevent `_isProcessingFinalImage` from getting stuck by guarding done-flow cleanup with `try/finally`.

## 12.4.0
- **FEAT**(audio-editor): Add `volume`, `loop`, `audioStartTime`, `audioEndTime`, and `endTime` fields to `AudioTrack`.
- **FEAT**(complete-parameters): Add `audioTracks` field (`List<AudioTrack>`) to `CompleteParameters` for multiple audio track support.
- **DEPRECATED**(complete-parameters): `customAudioTrack` — use `audioTracks` instead.
- **DEPRECATED**(audio-editor): `enableLoop` parameter in `AudioTrack.copyWith` — use `loop` instead.

## 12.3.6
- **FEAT**(complete-parameters): Export `meta` field in `CompleteParameters` so user-defined metadata is available in the `onCompleteWithParameters` callback.

## 12.3.5
- **FEAT**(processor): Add `initializationDelay` to `ProcessorConfigs` to optionally defer isolate/thread startup and avoid jank during page transition animations.

## 12.3.4
- **FIX**(main-editor): Preserve active `filters`, `tuneAdjustments`, and `meta` in `addHistory()` when values are not explicitly provided.
- **FIX**(main-editor): Store copied `filters`/`tuneAdjustments`/`meta` in history entries to prevent shared-reference mutations across undo/redo states.

## 12.3.3
- **FEAT**(filter-editor): Add unique `id` to `FilterState`, export/import it, and generate backward-compatible IDs when missing in older history payloads.

## 12.3.2
- **FEAT**(filter-editor): Add `name` field to `FilterState` to carry the filter name through the editor, history, and import/export.
- **FEAT**(state-manager): Expose `activeMeta` as a public field, updated on every undo/redo alongside `activeLayers`.

## 12.3.1
- **FEAT**(state-history): Add `meta` field (`Map<String, dynamic>`) to `EditorStateHistory` for user-defined data that is preserved across undo/redo and import/export.
- **FEAT**(layers): Add `basePixelRatio` parameter to `captureAsPng`, `captureAllLayers`, and `captureAllLayersWithMeta` for image-relative layer export resolution.
- **FIX**(timeline): Keep hidden layers painted in the render tree so `captureAsPng` works for timeline-dismissed layers.
- **FIX**(layers): Use `imageInfos.pixelRatio` instead of device pixel ratio for layer capture in `doneEditing`, ensuring correct export resolution relative to the source image.

## 12.3.0
- **FEAT**(timeline): Add `meta` field to `FilterState` and `TuneAdjustmentMatrix` for storing arbitrary metadata on filters and tune adjustments.
- **FEAT**(timeline): Add `copyWith()` to `FilterState` and `TuneAdjustmentMatrix`.
- **FEAT**(main-editor): Add `setFilterTimeline()` and `setTuneTimeline()` methods for updating timeline properties of filters and tune adjustments.
- **FEAT**(main-editor): Support `skipUpdateHistory` in `setFilterTimeline()` and `setTuneTimeline()` for live trimming without history overhead.
- **PERF**(main-editor): `setLayerTimeline` with `skipUpdateHistory` now copies only the affected layer instead of the entire layer list.
- **PERF**(main-editor): Skip `setLayerTimeline` entirely when no values would change.
- **REFACTOR**(state-manager): Simplify `activeFilters` and `activeTuneAdjustments` to public fields.

## 12.2.2
- **FEAT**(main-editor): Expose `editTextLayer`, `editPaintLayer`, `applyTextLayerChanges`, `removeFilter`, and `clearFilters` as public methods.
- **DOCS**(main-editor): Add doc comments to `editTextLayer`, `editPaintLayer`, `applyTextLayerChanges`, `removeFilter`, and `clearFilters`.

## 12.2.1
- **FIX**(timeline): Recalculate layer visibility when `startTime`, `endTime`, `enterDuration`, or `exitDuration` change while the video is paused.

## 12.2.0
- **FEAT**(timeline): Add video timeline visibility to layers, filters, and tune adjustments with configurable `startTime`, `endTime`, enter/exit durations and curves.
- **FEAT**(complete-parameters): Add `filterStates`, `tuneAdjustments`, and `capturedLayers` to `CompleteParameters`. Add `captureLayersOnDone` config to `MainEditorConfigs`.

## 12.1.0
- **FEAT**(layers): Add layer export API to capture individual layers as PNG images. Use `Layer.captureAsPng()` for single layers or `Layer.captureAllLayers()` for batch export with shared isolate reuse. The main editor exposes `captureAllLayers()` and `captureAllLayersWithMeta()` convenience methods.
- **FEAT**(layers): Add `ExportedLayer` model containing the source layer, encoded image bytes, and logical size metadata.

## 12.0.13
- **FEAT**(text-editor): Add `composingTextDecoration` to `TextEditorConfigs` to control the text decoration of the IME composing region. Defaults to `TextDecoration.none` to remove the underline shown when `enableSuggestions` is active.

## 12.0.12
- **FEAT**(text-editor): Add `spellCheckConfiguration` to `TextEditorConfigs` for enabling spell checking in the text input field.

## 12.0.11
- **FEAT**(text-editor): Add `inputLetterSpacing` and `inputShadows` to `TextEditorStyle` for customizing letter spacing and text shadows.
- **FEAT**(callbacks): Add `onLayerInteractionEnd` callback to `MainEditorCallbacks`, triggered when layer interaction ends.
- **FEAT**(helper-lines): Allow helper lines to be overridden via custom configurations.
- **FIX**(sub-editors): Remove hidden `BottomAppBar` `SafeArea` gap in sub-editors.

## 12.0.10
- **FIX**(iOS, macOS): Restore CocoaPods compatibility for the native Darwin plugin alongside Swift Package Manager support.

## 12.0.9
- **FIX**(text-editor): Disable system text scale factor in `RoundedBackgroundTextField` to ensure consistent text sizing regardless of user accessibility settings.

## 12.0.8
- **PERF**(paint-editor): Optimize freestyle path building by reducing redundant `moveTo` calls, eliminating intermediate list allocations, and using `distanceSquared` instead of `distance`.
- **PERF**(paint-editor): Skip `Opacity` widget wrapping when layer opacity is 1.0.
- **PERF**(paint-editor): Replace O(N×M) layer filtering in `done()` with Map-based O(1) lookup.
- **PERF**(main-editor): Replace O(N²) layer copy loop when closing paint editor with single deep-copy and incremental shallow snapshots.
- **PERF**(main-editor): Batch history entries without redundant `updateActiveItems()` calls via new `skipUpdateActiveItems` parameter on `addHistory()`.

## 12.0.7
- **FEAT**(text-editor): Add `leadingDistribution` property to `TextEditorStyle` for configuring how extra line height is distributed. Use `TextLeadingDistribution.even` to vertically center text within rounded background rects at non-default line heights. Defaults to `proportional` for backward compatibility.

## 12.0.6
- **FEAT**(platform): Add shared Darwin (iOS/macOS) native plugin implementation using Swift Package Manager.

## 12.0.5
- **FEAT**(editor-audio): Add `safeFilePath` method to `EditorAudio` that returns a file path for the audio source. For file sources, it returns the path directly. For memory, asset, and network sources, it writes the data to a temporary file. File extension is automatically extracted from asset paths and network URLs.

## 12.0.4
- **FIX**(wasm): Resolve WASM incompatibility caused by unconditional `dart:isolate` import. The `IsolateManager` is now loaded via a conditional import, so web/WASM builds use a stub that falls back to single-threaded processing.

## 12.0.3
- **FEAT**(crop-rotate-editor): Add `exportOvalMask` to `CropRotateEditorConfigs` (default `true`). When set to `false`, the exported image uses a plain rectangular crop even if `CropMode.oval` is active, while the oval UI remains visible inside the crop editor.
- **FEAT**(crop-rotate-editor): Add `helperLineWidth` to `CropRotateEditorStyle`, allowing the grid line thickness to be customized or hidden entirely by setting it to `0`.

## 12.0.2
- **FIX**(main-editor): Resolve crash when `setState` is called after widget disposal, preventing "Cannot add new events after calling close" error.

## 12.0.1
- **FIX**(layers): Resolve issue where layer interaction button tooltips would absorb pointer events in Flutter 3.41+, preventing scale and rotate gestures from working.
- **CHORE**: Update minimum Flutter version to 3.41.0 and Dart SDK to 3.11.0.

## 12.0.0
- **FEAT**(audio-editor): Added a new Audio Editor to the Video Editor, allowing users to add background music. Users can set the audio start time and adjust the balance between the original and overlay tracks.
- **FEAT**(clips-editor): Introduced a new Clips Editor that lets users combine multiple video clips into a single merged video.

## 11.23.0
- **FEAT**(paint-editor): Add `customPathBuilders` to `PaintEditorConfigs`, allowing users to register custom `PathBuilderBase` implementations for any paint mode.
- **FEAT**(paint-editor): Add `custom1`, `custom2`, `custom3` paint modes that require custom path builders to be registered. These can be fully customized with custom icons and i18n labels.
- **FIX**(paint-editor): Arrow head size now scales proportionally with stroke width for consistent appearance.

## 11.22.2
- **FEAT**(helper-lines): Helper line stroke width is now configurable via the configs.
- **FIX**(paint-editor): Fix drawing latency with the Apple Pencil.

## 11.22.1
- **FIX**(layers): Resolve issue of layers always being clipped and unable to extend beyond the image editor.

## 11.22.0
- **FEAT**(image-generation): Add `captureImageByteFormat` config to `ImageGenerationConfigs` to control the byte format used when capturing images. Defaults to `ImageByteFormat.rawStraightRgba` which prevents black border artifacts around transparent edges when exporting to PNG.
- **FEAT**(main-editor): Add `enableKeyboardShortcuts` config to `MainEditorConfigs` to optionally disable library-side keyboard shortcuts, allowing apps to implement their own key bindings without conflicts.

## 11.21.3
- **FEAT**(video-editor): Add `videoSetupLoadingIndicator` widget to `VideoEditorWidgets` to allow customizing the loading indicator shown while the video player is initializing.

## 11.21.2
- **FEAT**(video-editor): Add `showControls` config to `VideoEditorConfigs` to allow hiding the video editor controls UI.

## 11.21.1
- **FEAT**(text-editor): Add `resizeToAvoidBottomInset` config to control whether the editor resizes when the keyboard appears.
- **FIX**(paint-editor): Resolve issue where erasing would randomly remove other layers.

## 11.21.0
- **FIX**(keyboard-shortcuts): Block Ctrl-based shortcuts when Alt is pressed to prevent conflicts with keyboard layouts (e.g., Polish) where Ctrl+Alt+Z is used for typing characters. More details in PR [#757](https://github.com/hm21/pro_image_editor/pull/757).

## 11.20.1
- **FIX**: Resolve issue where DeferPointer shows an error when the hero animations is running for the text layers from the custom screens.

## 11.20.0
- **FEAT**(main-editor): Add the flag `enableSubEditorPage` which allows sub-editors to be opened with the same constraints as the editor itself. More details in PR [#752](https://github.com/hm21/pro_image_editor/pull/752).

## 11.19.1
- **FEAT**(main-editor): Add `onEditTextLayer` callback to `MainEditorCallbacks`, allowing users to open a custom text editor when a text layer is tapped.
- **FEAT**(main-editor): Add `onCreateTextLayer` callback to `MainEditorCallbacks`, allowing users to open a custom text editor when creating a new text layer.
- **FEAT**(text-editor): Add `bodyItemsOverlay` to `TextEditorWidgets` for placing custom widgets above all other content in the text editor body.
- **FEAT**(text-editor): Add `textFieldPadding` to `TextEditorStyle` for applying padding outside the scroll area of the text field.

## 11.19.0
- **FEAT**(CompleteParameters): Add serialization methods (`toMap`, `fromMap`, `toJson`, `fromJson`).

## 11.18.3
- **FEAT**(paint-editor): Add freestyle arrow modes (`freeStyleArrowStart`, `freeStyleArrowEnd`, `freeStyleArrowStartEnd`) to draw freehand paths with arrowheads at the start, end, or both ends.

## 11.18.2
- **FEAT**(EditorSafeArea): Add convenience constructors `none`, `symmetric`, and `fromLTRB` for easier safe area configuration.
- **FIX**(HelperLines): Resolves the issue of horizontal lines not showing up when the editor overflows the screen.

## 11.18.1
- **FIX**(filter-editor): Ensure that the applied filters can also be removed.

## 11.18.0
- **FEAT**(filter-editor): Restore previously applied filter when `enableMultiSelection` is disabled, allowing users to toggle between filters instant of stacking filters.

## 11.17.0
- **FEAT**(paint-editor): Add hexagon shape tool. More details in PR [#738](https://github.com/hm21/pro_image_editor/pull/738).

## 11.16.0
- **FIX**(text-editor): Persist text shadow properties when exporting and importing state history. More details in PR [#733](https://github.com/hm21/pro_image_editor/pull/733).

## 11.15.6
- **FEAT**(text-editor): Add an optional background and borders to the text editor input field. More details in PR [#735](https://github.com/hm21/pro_image_editor/pull/735).

## 11.15.5
- **FEAT**(network-image): Added optional `networkHeaders` to the `EditorImage`. More details in PR [#729](https://github.com/hm21/pro_image_editor/pull/729).

## 11.15.4
- **FIX**(widget-layer): Resolve the issue of the optional `width` being applied incorrectly.

## 11.15.3
- **FEAT**(widget-layer): Add optional `width` property.

## 11.15.2
- **FEAT**(crop-rotate-editor): Add new callback `onTransformUpdateEnd` that returns all transformation changes whenever a value in the crop-rotate editor is modified.

## 11.15.1
- **FEAT**(text-editor): Add config `enableAutoWrapOnLayer` to the `TextEditorConfigs` which allows for deciding whether the layer applies the editor's auto wrapping or not. More details in PR [#720](https://github.com/hm21/pro_image_editor/pull/720).

## 11.15.0
- **FEAT**(crop-editor): Add `setScale` method to cropRotateEditor for programmatically setting the scale factor.

## 11.14.2
- **FIX**(main-editor): Resolve issue where `onLayerTapUp` is never called.
- **FIX**(main-editor): Prevent the 'getSelectedLayer' function from throwing an exception when a layer is not found.

## 11.14.1
- **FIX**(main-editor): Prevent dual editor opening (paint and text) when a text layer that is inside a paint layer is tapped with Apple pencil.

## 11.14.0
- **FEAT**(crop-editor): Add `cropOverlayOpacity` and `cropOverlayInteractionOpacity` to control the opacity outside the crop area when editing an image.

## 11.13.0
- **FEAT**(text-editor): Add `enableImageBoundaryTextWrap` property to `TextEditorConfigs` to automatically wrap text at the actual image boundaries instead of screen boundaries. More details in PR [#704](https://github.com/hm21/pro_image_editor/pull/704).
- **FIX**(main-editor): Resolve apple pencil tap detection for text layer editing. More details in PR [#705](https://github.com/hm21/pro_image_editor/pull/705).

## 11.12.2
- **FEAT**(main-editor): Make scaling actions done through desktop interactions (mouse scroll or keyboard) consistent between layer types and proportional to the current size of the layer.

## 11.12.1
- **FIX**(RTL): Resolve incorrect layer selection box location. Resolves issue [#698](https://github.com/hm21/pro_image_editor/issues/698). 

## 11.12.0
- **FEAT**(text-editor): Added `enableTapOutsideToSave` configuration to `TextEditorConfigs` to control whether tapping outside the text field saves the text annotation. 
- **FIX**(paint-editor): Resolve draw delay in the freestyle mode. Resolves issue [#696](https://github.com/hm21/pro_image_editor/issues/696).

## 11.11.0
- **FEAT**(dashDotLine): Added new paint-mode "dashDotLine".

## 11.10.1
- **FIX**(callbacks): Resolve issue where the callback `onDone` in mainEditorCallbacks is not triggered. Resolves issue [#681](https://github.com/hm21/pro_image_editor/issues/681).

## 11.10.0
- **FEAT**: Add support for blank editors via `ProImageEditor.blank` constructor, allowing creation of editors without an initial image.

## 11.9.1
- **FIX**(text-editor): Resolve the issue of the theme changing during the hero flight. Resolves issue [#677](https://github.com/hm21/pro_image_editor/issues/677).

## 11.9.0
- **FEAT**(main-editor): Introduced `tools` in `MainEditorConfigs` to configure available sub-editors and their order, replacing old `enableModeX` flags with a cleaner list-based API.  
- **FEAT**(paint-editor): Introduced `tools` in `PaintEditorConfigs` to define available paint modes and their order, deprecating individual `enableModeX` flags.  
- **FEAT**(crop-rotate-editor): Introduced `tools` in `CropRotateEditorConfigs` with a new `CropRotateTool` enum for rotate, flip, aspect ratio, and reset actions, deprecating the old `showXButton` flags.  

## 11.8.0
- **FEAT**(callbacks): Add `onEditLayer` to `PaintEditorCallbacks`, allowing custom paint-layer editing logic (e.g., via a side menu). This was requested in [#673](https://github.com/hm21/pro_image_editor/issues/673).
- **FEAT**(layers): Add `copyWith` method to all layer classes for easier cloning and modification.

## 11.7.0
- **FEAT**(sub-editors): Add `enableGesturePop` config to all sub-editors to control whether user back navigation (hardware back button, predictive back swipe) is allowed.

## 11.6.0
- **FEAT**(eraser): Extend the eraser in the paint editor so that its size and mode can be changed dynamically.

## 11.5.8
- **FIX**(eraser): Resolve the issue of delayed erasing. Resolves issue [#662](https://github.com/hm21/pro_image_editor/issues/662).

## 11.5.7
- **DOCS**(readme): Remove outdated information about HTML renderer support in Flutter.

## 11.5.6
- **FIX**(image-generation): Resolve issue where updating the background image could throw an error when exporting the image. Resolves issue [#652](https://github.com/hm21/pro_image_editor/issues/652).

## 11.5.5
- **FIX**(video-trim-bar): Resolve issue where `maxDuration` displayed an incorrect time span when its value exceeded the video duration. Resolves issue [#648](https://github.com/hm21/pro_image_editor/issues/648).

## 11.5.4
- **FIX**(iOS): Fixes scroll glitch in the bottom bar. Resolves issue [#640](https://github.com/hm21/pro_image_editor/issues/640).

## 11.5.3
- **FIX**(video-editor): Fixed issue where state history import didn't work in the video editor. Resolves video-editor discussion [#50](https://github.com/hm21/pro_video_editor/discussions/50).

## 11.5.2
- **FEAT**(style): Add missing `editSheetColor` to paint-editor styles.

## 11.5.1
- **FIX**(recorder): Fix slow image generation after transforming layers when layer-selection is disabled.
- **FIX**(emoji-picker): Fix null error in the console from the emoji picker. Resolves issue [#642](https://github.com/hm21/pro_image_editor/issues/642).
- **FEAT**(debug): Add extensive `debugFillProperties` for better debugging.

## 11.5.0
- **FEAT**(eraser): The eraser in the PaintEditor now removes only partial areas of the painting by default, instead of the entire object. This behavior can be adjusted in the PaintEditorConfigs using `eraserMode` and `eraserSize`.

## 11.4.1
- **REFACTOR**(flutter): Fix deprecated APIs after upgrading to flutter `3.35.0`.

## 11.4.0
- **REFACTOR**(flutter): Adapt the code to make it compatible with Flutter `3.35.0`.

## 11.3.0
- **FEAT**(text-editor): Replace `EditableText` with `TextField` to enhance text selection and overall input handling.

## 11.2.3
- **FIX**(multiselect): Resolve issue where layers could still be selected even when `enableSelection` for the layer was set to `false`. This resolves issue [#628](https://github.com/hm21/pro_image_editor/issues/628).

## 11.2.2
- **FIX**(main-editor): Resolve issue where the `replaceLayer` function broke the logic that ensured layers resized correctly when the screen size changed. This resolves issue [#624](https://github.com/hm21/pro_image_editor/issues/624) and issue [#626](https://github.com/hm21/pro_image_editor/issues/626).

## 11.2.1
- **FIX**(state-history): Resolve issue where updating the background-image overwrote previous states.

## 11.2.0
- **FEAT**(state-history): Added support for undo and redo when the background image is changed in the state history.

## 11.1.3
- **FIX**(text-editor): Fixed an issue where long text didn’t wrap correctly.
- **FIX**(video-editor): Fixed display issues with the trim bar, especially for maximum and minimum durations.

## 11.1.2
- **REFACTOR**(text-layer): Remove `colorPickerPosition` from `TextLayer` and related widgets.
- **FIX**(import/export): Resolve issue of import/export crashing when the minifier is enabled. This resolves issue [#613](https://github.com/hm21/pro_image_editor/issues/613).
- **FIX**(text-layer): Fixed lag in hero animation.
- **FIX**(text-layer): Fixed issue where edited text layers didn't update the state history.

## 11.1.1
- **FIX**(web-build): Fix web-build failure caused by int64 values. This resolves issue [#612](https://github.com/hm21/pro_image_editor/issues/612).

## 11.1.0
- **FEAT**(import-export): Improved minifier with configurable decimal rounding and boolean value minification.

## 11.0.1
- **FIX**(video-editor): Resolve incorrect behavior of `maxTrimDuration`.

## 11.0.0
- **FEAT**(multi-select): Layers can now be selected simultaneously using Ctrl, Shift, or long-press gestures.
- **FEAT**(grouping): Layers can be grouped for unified selection and movement.
- **FEAT**(main-editor): Added `selectAllLayers` and `unselectAllLayers` methods for bulk selection control.
- **FEAT**(main-editor): Introduced `enableMultiSelectMode` to allow instant multi-selection without modifier keys.
- **FEAT**(drag-selection): Added support for selecting multiple layers by dragging a rectangle around them.
- **FEAT**(mouse-actions): Added support for different mouse button actions such as pan, multi-select, and drag-select.
- **FEAT**(layer-configs): Added `enableKeyboardMultiSelection` and `enableLongPressMultiSelection` to `LayerInteractionConfigs` for dynamically enabling or disabling multi-selection via keyboard or long press.
- **FEAT**(remove-area): Applied `AnimatedSwitcher` to the remove area for smooth fade-in/out transitions.
- **FEAT**(crop-rotate-editor): Add `enableFlipAnimation` to `CropRotateEditorConfigs`, which enables flip animation by default.

<br/>

- **PERF**(GPU): Improved GPU performance by optimizing transformation and color filter matrices, especially beneficial when multiple filters or tune adjustments are applied.
- **PERF**(CPU): Replace the `rounded_background_text` package-code with a custom solution that significantly improves the CPU usage required for drawing calculations.
- **PERF**(RAM): Use cached sizes in the filter editor to display filter previews which reduce RAM usage. 

<br/>

- **FIX**(rounded_background_text): Resolved issue where two text lines with nearly identical widths would not render with correct rounding; now ensures both lines are treated as equally long.
- **FIX**(crop-rotate-editor): Resolve broken undo/redo functionality in the `CropRotateEditor`.

<br/>

#### Breaking Changes
- Removed `layerIndex` from `onTapEditSticker` in `StickerEditorCallbacks`.
- Removed `selectedLayerIndex` from `MainEditor`.
- Remove `ColorFilterAddons.opacity`.
- The way the editor handles multiple filters and tune adjustments has changed, so combinations might now appear slightly differently.
- Removed `enableFreeStyleHighPerformanceScaling`, `enableFreeStyleHighPerformanceMoving` and `enableFreeStyleHighPerformanceHero` from `PaintEditorConfigs`.

## 10.5.4
- **FEAT**(text-layers): Delete the edited 'TextLayers' if the new text is empty.

## 10.5.3
- **FIX**(helper-lines): Resolve lint issues after upgrading to `flutter_lints: ^6.0.0`.

## 10.5.2
- **FIX**(helper-lines): Resolve issue where helper lines are visible when hovering over the layer remove zone. This resolves issue [#561](https://github.com/hm21/pro_image_editor/issues/561).

## 10.5.1
- **FIX**(import-export): Resolve issue where importing from text layers throws an error and fails.

## 10.5.0
- **FEAT**(text-editor): Add `enableAutoOverflow` property to `TextEditorConfigs` to automatically wrap text when it exceeds the editor's visible area.

## 10.4.1
- **FIX**(paint-editor): Resolve issue where custom widgets weren't working in the new paint-layer editor.

## 10.4.0
- **FEAT**(paint-layer): PaintLayers can now be edited in the main-editor. This adds various new configurations to `I18nPaintEditor`, `PaintEditorConfigs`, `PaintEditorStyle`, and `PaintEditorWidgets`.
- **FIX**(paint-editor): Resolve issue where setting a color programmatically didn't update the color bar. This resolves issue [#552](https://github.com/hm21/pro_image_editor/issues/552).

## 10.3.2
- **FIX**(helper-lines): Resolve issue where layers wouldn't release when positioned very close (1–3 pixels) on the same axis.
- **FIX**(screen-resize): Resolve issue where layers resize incorrectly after image transformation. This resolves issue [#547](https://github.com/hm21/pro_image_editor/issues/547).

## 10.3.1
- **FIX**(crop-rotate-editor): Resolve rotation reset issue after changing aspect ratio.

## 10.3.0
- **FIX**(screen-resize): Resolve issue causing layers with custom `FractionalTranslation` to be misplaced.
- **FIX**(paint-editor): Resolve issue where layers didn't resize with the screen.
- **FIX**(paint-mode): Resolve issue where creating polygons didn't recognize tap events.
- **FEAT**(paint-editor): Eraser can now also remove existing paintings from other histories.

## 10.2.8
- **FIX**(helper-lines): Resolve issue where layers wouldn't release when sharing the same axis.
- **FIX**(helper-lines): Resolve issue where helperLine configs had no effect.

## 10.2.7
- **DOCS**(example): Add AI example demonstrating how the image editor can be controlled directly through AI text commands.
- **DOCS**(example): Add AI example showing how to add AI-generated images as stickers.
- **DOCS**(example): Add AI example illustrating how to replace the background with a newly generated image.
- **DOCS**(readme): Update the readme with previews of the new AI-generated content.

## 10.2.6
- **FIX**(paint-editor): Resolved an issue where the `opacityBottomSheetBackground` was not applying any effect. This resolves issue [#540](https://github.com/hm21/pro_image_editor/issues/540).

## 10.2.5
- **FEAT**(callbacks): Add `onStateHistoryChange` callback to `MainEditorCallbacks`.
- **FEAT**(callbacks): Add `onImageDecoded` callback to `MainEditorCallbacks`.
- **FEAT**(main-editor): Add `autoCorrectZoomOffset` and `AutoCorrectZoomScale` parameters to the `addLayer` method, allowing layers to be added inside the viewport even when the user is zoomed into a specific area of the editor.
- **FEAT**(main-editor): Add `closeSubEditor` method to close all subeditors.

## 10.2.4
- **FEAT**(layer-interaction): Add `releaseThreshold` to control snapping behavior for helper lines.
- **FEAT**(helper-lines): add `isDisabledAtZoom` property to control visibility based on zoom level.

## 10.2.3
- **FIX**(widget-layer): Resolved an issue where the edit button on editable `WidgetLayer` was visible even when interaction was disabled. This resolves issue [#532](https://github.com/hm21/pro_image_editor/issues/532).
- **FEAT**(callback): Add `onHoverRemoveAreaChange` to detect hover on remove area. This was requested in [#531](https://github.com/hm21/pro_image_editor/issues/531).

## 10.2.2
- **FIX**(export): Resolved an issue where exporting multiple layers could overwrite existing ones. This resolves issue [#527](https://github.com/hm21/pro_image_editor/issues/527).

## 10.2.1
- **FIX**(layer): Resolved an issue where importing a layer didn’t restore the `boxConstraints`.

## 10.2.0
- **FEAT**(layer): Show alignment guides when layers share the same x or y position.

## 10.1.2
- **FIX**(compat): Increased minimum Flutter SDK version to 3.32.0 to ensure compatibility with updated OverlayPortal APIs.

## 10.1.1
- **FIX**(gestures): Add new widget `GestureInterceptor` to prevent unnecessary gesture bubbling up the widget tree.

## 10.1.0
- **FEAT**(callbacks): Add new `onKeyboardEvent` callback to `MainEditorCallbacks`.

## 10.0.0
- **FEAT**(layer): Move the layer selection to the overlay to prevent it from being captured. This change allows layers to remain selected even after an interaction. The behavior can be controlled using the `keepSelectionOnInteraction` variable in the `LayerInteractionConfigs`.
- **FEAT**(layer-stack): Add `moveLayerForward` and `moveLayerBackward` to move a layer one step forward or backward in the stack.
- **FEAT**(layer-stack): Add `moveLayerToFront` and `moveLayerToBack` to move a layer to the top or bottom of the stack.
- **FEAT**(layer-stack): Add `getLayerStackIndex` to retrieve a layer's index in the stack.
- **FEAT**(layer): Add `duplicateLayer` to the `LayerCopyManager`.
- **FEAT**(callback): Add `onLayerTapDown` and `onLayerTapUp` to the `MainEditorCallbacks`.
- **FEAT**(layer): Add layer type identification for emoji, text, paint, and widget layers.
- **FEAT**(cropMode): The `CropMode` can now be dynamically switched inside the `cropRotateEditor` by updating the `cropMode` value.
- **FEAT**(crop-editor): The `CropEditor` now supports every aspect ratio for the round cropper, not just aspect ratio 1.
- **FEAT**(crop-editor): Changing the aspect ratio no longer resets other applied changes like flip or rotate.
- **FEAT**(paint-editor): Add `addPainting` method that allows to programmatically create new paintings.

<br/>

- **FIX**(text-layer): Resolve textLayer opening without requiring double-tap.
- **FIX**(autoSource): Resolve issue where an error is thrown when the 'file' argument in the 'autoSource' constructor is null. This resolves issue [#509](https://github.com/hm21/pro_image_editor/issues/509).
- **FIX**(text-editor): Resolve the issue of input text auto-wrapping, which does not happen in the main editor. This resolves issue [#469](https://github.com/hm21/pro_image_editor/issues/469). 
- **FIX**(paint-editor): Resolve the issue where drawings shift when the AppBar or BottomBar is missing in the main editor. This resolves issue [#410](https://github.com/hm21/pro_image_editor/issues/410). 

<br/>

- **DOCS**(example): Introduce a new [example](https://github.com/hm21/pro_image_editor/blob/stable/example/lib/features/layer_select_design_example.dart) to showcase a more contemporary layer selection design.

<br/>

- **TEST**: Added more than 200 new unit and widget tests to improve coverage and ensure more robust error detection.

<br/>

#### Breaking Changes
- Removed all deprecated configuration settings.
- Changed the layer selection system to use an overlay-based approach. This may lead to different results in certain edge cases. If you have implemented a custom selection behavior, review it to ensure compatibility.
- Remove the configuration `enableRoundCropper` from `CropRotateEditorConfigs` and add the configuration `initialCropMode`.


## 9.13.0
- **FEAT**(Text-Editor): Add the `inputTextFieldAlign` property to the `TextEditorConfigs` to dynamically align the input field. This was requested in [#502](https://github.com/hm21/pro_image_editor/issues/502).


## 9.12.0
- **FEAT**(import): Add `enableInitialEmptyState` to `ImportEditorConfigs` so the editor can replace the existing state history without including an empty first page.

## 9.11.2
- **FIX**(bottom-sheet): Wrap bottom sheets in `SafeArea` to ensure proper display within device safe zones.

## 9.11.1
- **FIX**(video-editor): Add missing `image` parameter to `GroundedFilterBar`.

## 9.11.0
- **FEAT**(video-editor): Added new parameters to `CompleteParameters` required for extending the editor with video editing.

<br/>


- **FIX**(video-editor): Fixed issue where filter previews were displayed incorrectly.
- **FIX**(video-editor): Fixed issue where the trim bar lost its state when moving a layer.

## 9.10.1
- **FIX**(double-tap): Resolve issue where double tapping still zooms even when `enableZoom` is set to `false`. This resolves issue [#484](https://github.com/hm21/pro_image_editor/issues/484).

## 9.10.0
- **FEAT**(polygon): Added new paint-mode "polygon".

## 9.9.5
- **FIX**(widget-layer): `copyWith` now correctly includes `exportConfigs`. 

## 9.9.4
- **FIX**(Main-Editor): Corrected editor name handling in `openPage` to ensure proper behavior of `onOpenSubEditor`, `onStartCloseSubEditor` and `onEndCloseSubEditor`. This resolves issue [#474](https://github.com/hm21/pro_image_editor/issues/474).

## 9.9.3
- **FIX**(Layers): Corrected size calculation to prevent layer shifting.
- **FIX**(Main-Editor): Fixed an issue where disabled layers blocked zoom gestures.

## 9.9.2
 - **FIX**(Crop-Rotate-Editor): Ensure the editor respects the `maxOutputSize` constraint.

## 9.9.1
 - **FIX**(Crop-Rotate-Editor): Prevent crashes when clamping values with reversed lower and upper limits. This resolves issue [#462](https://github.com/hm21/pro_image_editor/issues/462).

## 9.9.0
 - **FEAT**(Sticker-Editor): Added `builder` parameter to `StickerEditorConfigs`, which will replace `buildStickers` in the future. The new `builder` supports directly returning a `WidgetLayer` instead of just a `Widget`, enabling more flexibility and control.

## 9.8.2
 - **FIX**(Paint-Eraser): Resolved an issue where the layer eraser only worked when the user tapped on a layer.

## 9.8.1
 - **FIX**(Image-Generation): Resolved an issue that the image generation was slowly.

## 9.8.0
 - **FEAT**(Layer): Introduce `BoxConstraints` to `Layer` class for enhanced constraint management and layout control.

## 9.7.3
 - **FEAT**(Main-Editor): Add EditorSafeArea to the Main editor to follow SubEditor logic.

## 9.7.2
 - **FIX**(Tune-Editor): Ensure the back button works properly. This resolves issue [#449](https://github.com/hm21/pro_image_editor/issues/449).

## 9.7.1
 - **FIX**(Import): Ensure imported numbers are type-safe even if int and double are incorrect. This resolves issue [#447](https://github.com/hm21/pro_image_editor/issues/447).

## 9.7.0
- **FEAT**(image-converter): Add singleton `ImageConverter` class for format conversion without the image editor.

## 9.6.1
- **FIX**(double-tap): Resolved an issue where double-tapping interfered with pinch-to-zoom functionality. Resolves [#439](https://github.com/hm21/pro_image_editor/issues/439).
- **FIX**(hit-detection): Prevent layer hit detection errors by clamping inner dimensions. Resolves [#440](https://github.com/hm21/pro_image_editor/issues/440).

## 9.6.0
- **FEAT**(double-tap): Support double-tap to zoom in/out when zoom is enabled. More details in Feature-Request [#429](https://github.com/hm21/pro_image_editor/pull/429).

## 9.5.2
- **FIX**(zoom): Fixed issue where config `enableMainEditorZoomFactor` had no effect when creating a new text-layer. Resolves [#426](https://github.com/hm21/pro_image_editor/issues/426).

## 9.5.1
- **FIX**(onCompleteWithParameters): Return correct parameters on completion. Resolves [#403](https://github.com/hm21/pro_image_editor/issues/403).

## 9.5.0
- **FEAT**(callback): Added `copyWith` method to all callback models. More details in Feature-Request [#424](https://github.com/hm21/pro_image_editor/pull/424).
- **FEAT**(zoom): Preserved zoom state by sharing Matrix4 between paint and main editor

## 9.4.1
- **FEAT**(callback): Added `onSelectedLayerChanged` callback to notify when the selected layer changes. More details in PR [#423](https://github.com/hm21/pro_image_editor/pull/423).

## 9.4.0
- **FEAT**(jpeg-encoder): Add `jpegBackgroundColor` option to `ImageGenerationConfigs` to allow customization of JPEG background color.

<br/>


- **FIX**(crop_editor): Add missing copyWith parameters to ensure proper cloning of configuration states.
- **FIX**(PaintEditor.drawing): Ensure `cropToImageBounds` is `false` to prevent unintended cropping behavior.

## 9.3.0
- **FEAT**: Video editing has now been fully implemented in the image editor across all platforms except the web, for which support is not planned. For more details and a list of limitations, please refer to [that discussion](https://github.com/hm21/pro_image_editor/discussions/406) thread.

## 9.2.0
- **FEAT**: Added `clearLayerSelection` method to reset selected layers.
- **FEAT**: Added `selectLayerByIndex` method to select a layer using its index.
- **FEAT**: Added `selectLayerById` method to select a layer by its unique ID.

## 9.1.0
- **FEAT**: Replaced the external packages [`emoji_picker_flutter`](https://pub.dev/packages/emoji_picker_flutter), [`universal_io`](https://pub.dev/packages/universal_io), and [`flutter_web_plugins`](https://api.flutter.dev/flutter/flutter_web_plugins) with lightweight internal implementations.
  The editor now only relies on official Dart and Flutter packages, reducing dependencies and improving maintainability.
- **FEAT**: Added a new preview-only constructor for video editing: `ProImageEditor.video`.
  This feature allows previewing video edits but does not yet support video export.
  Example usage can be found [here](https://github.com/hm21/pro_image_editor/tree/stable/example/lib/features/video_examples).

## 9.0.7
- **FIX**(import): Resolve state restoration issue causing layer shift on cropped images. Resolves [#292](https://github.com/hm21/pro_image_editor/issues/292).

## 9.0.6
- **FIX**(state-history): Resolve issue where the state history limitation does not work when `enableBackgroundGeneration` is set to `false`.

## 9.0.5
- **FIX**(Wasm): Fixes an issue where image generation fails when using WebAssembly. Resolves [#391](https://github.com/hm21/pro_image_editor/issues/391).

## 9.0.4
- **DOCS**(readme): simplify README for better readability

## 9.0.3
- **FEAT**: Add getter `editorScaleFactor` to retrieve current scale factor. See pull request [#392](https://github.com/hm21/pro_image_editor/pull/392) for more details.

## 9.0.2
- **STYLE**: Improved Dart code formatting

## 9.0.1
- **FIX**(EditorImage): Support `File` type in addition to file path

## 9.0.0
- **FEAT**(callbacks): Add new callbacks that are triggered when a layer intersects with a helper line.
- **FEAT**(TextLayer): Improve the text layer hit box for better gesture recognition.
- **FEAT**(File): The file constructor in the main editor and sub-editors now supports adding just the file path in addition to the File itself.

<br/>

- **FIX**(Layers): Fix incorrect layer selection when drawing lines overlay other layers

#### Breaking Changes
- Removed the vibration package dependency and the support for internal feedback vibration. You can read more about this change and see example code on how to implement feedback support [here](https://github.com/hm21/pro_image_editor/discussions/386).
- Replaced `mime`, `image`, `archive`, and `crypto` packages with smaller, internally versions.
- Moved configuration `locale` inside `EmojiEditorConfigs` to `I18nEmojiEditor`.
- Changed the default behavior so that emoji search text is no longer automatically translated, reducing the size of the application by about 1.5MB. The example of how to enable auto-translation or translate a specific locale can be found [here](https://github.com/hm21/pro_image_editor/blob/stable/example/lib/features/emoji_translate_example.dart).
- Removed all deprecated configuration settings.


## 8.3.6
- **FIX**(design-grounded): Fixed an issue where the scrollbar in the grounded bottombar did not restore correctly after opening a subeditor.
- **FIX**(design-whatsapp): Fixed an issue where the filter in the WhatsApp design could not be deselected.

## 8.3.5
- **FIX**(layer-stack): Resolved an issue where the outside overlay color on layers depended on the crop_rotate_editor instead of the active subeditor.

## 8.3.4
- **FIX**(grounded-design): Resolved an issue in the grounded design where switching between screens caused an error due to the ScrollController.

## 8.3.3
- **FIX**(layer-interaction): Resolved an issue where layers with blocked interaction also prevented interaction with background layers. Resolves [#374](https://github.com/hm21/pro_image_editor/issues/374)

## 8.3.2
- **FIX**(emoji-editor): Resolved an issue where categoryViewConfig caused an error. Resolves [#373](https://github.com/hm21/pro_image_editor/issues/373).

## 8.3.1
- **REFACTOR**(configs): Rename configuration properties for clarity.

## 8.3.0
- **FEAT**(paint-editor): Add a new 'pixelate' paint mode to censor specific areas. This paint mode is only supported when using the Impeller rendering engine.
- **FEAT**(CensorConfigs): Add a new configuration option, `enableRoundArea`, which allows the censored area to be rounded instead of rectangular.

## 8.2.0
- **FEAT**(paint-editor): Add a new 'blur' paint mode to censor specific areas. 

## 8.1.12
- **FEAT**(layers): Add missing `showLayers` config to enable/disable layers in paint and crop editor.

## 8.1.11
- **FIX**(export): Resolve an issue where exporting the first state history did return all state histories. Resolves [#353](https://github.com/hm21/pro_image_editor/issues/353).

## 8.1.10
- **FEAT**(callback): Introduced `onEscapeButton` callback inside `MainEditorCallbacks` to allow external handling of the Escape key logic.

## 8.1.9
- **FIX**(text-editor): Ensure text editor layer scales correctly when editing.
Added `enableMainEditorZoomFactor` to `textEditorConfigs` to apply the zoom factor in the text editor as well. Resolves [#349](https://github.com/hm21/pro_image_editor/issues/349).

## 8.1.8
- **FIX**(export): Ensure filters, tune adjustments, and blur configs are exported for `ExportHistorySpan.current` and `ExportHistorySpan.currentAndForward`.

## 8.1.7
- **FEAT**(MainEditorConfigs): Add `enableEscapeButton` to enable or disable the escape button listener.

## 8.1.6
- **FEAT**(layer): Add meta field to layermodels for custom metadata in export/import.

## 8.1.5
- **FEAT**(export): Optimize the export process by including only parameters that were modified in tune adjustments. This reduces the exported file size.

## 8.1.4
- **FIX**(generation): Use `captureOnlyBackgroundImageArea` instead of `captureOnlyDrawingBounds` for background cropping.

## 8.1.3
- **PERF**(capture-image): Improved image capture performance by minimizing its impact on the main thread.

## 8.1.2
- **FIX**(paint-editor): Ensure bottombar selection updates in UI when changed.
- **FIX**(paint-editor): Correct appBar canRedo to use the proper function instead of canUndo.
- **FIX**(layer): Resolve issue where selecting layers that overlap did not function as expected. Resolves issue [#282](https://github.com/hm21/pro_image_editor/issues/282)
- **FIX**(import): Resolve issue where transformations exported from the crop-rotate editor were not properly imported.

## 8.1.1
- **FIX**(crop_rotate_editor): Fixed an issue where the crop-rotate editor would throw multiple errors when reopened. Resolves issue [#236](https://github.com/hm21/pro_image_editor/issues/236) and [#237](https://github.com/hm21/pro_image_editor/issues/237).
- **PERF**(mediaquery): Replaces MediaQuery.of(...) with MediaQuery.sizeOf(...) to optimize performance and minimize unnecessary widget rebuilds.

## 8.1.0
- **FEAT**(layer): Added new methods `lockAllLayers` and `unlockAllLayers` to the main editor, enabling direct locking or unlocking of all layers.

## 8.0.4
- **FIX**(export/import): Resolve an issue where exported stickers within the JSON file could no longer be imported. Resolves issue [#334](https://github.com/hm21/pro_image_editor/issues/334)

## 8.0.3
- **FIX**(blur-editor): Resolve issue where the slider animation does not work in the blur editor.
- **FIX**(layer-context-menu): Resolve issue where the context menu is incorrectly positioned when the editor is embedded within the screen.
- **CHORE**(dependencies): Update package `vibration` to `3.1.1`.

## 8.0.2
- **FIX**(paint-editor): Resolve issue where the paint editor did not use `appBarColor` from the style configuration. More details in PR [#333](https://github.com/hm21/pro_image_editor/pull/333)

## 8.0.1
- **FIX**(layer-interaction): Fix issue where layers remove-area still appear when attempting to move a layer, even when `enableMove` is set to `false`. Resolves issue [#332](https://github.com/hm21/pro_image_editor/issues/332)
- **FEAT**(layer-interaction): Introduce `enableEdit` to the layer interaction options, allowing users to disable direct editing of text layers.

## 8.0.0

#### Features
- **Layer Interaction Overhaul**:
  - Replaced the old `enableInteraction` property on layers with the new `LayerInteraction` class, introducing more specific configuration options:
    - `enableMove`, `enableScale`, `enableRotate`, and `enableSelection`.
  - This provides greater flexibility and precision in configuring layer interactions.

- **Customizable Interaction Widgets**:
  - Updated `LayerInteractionWidgets` with two new options:
    - **`children`**: Allows users to define their own interactive button designs when the layer is selected.
    - **`border`**: Enables users to customize the border appearance of selected layers for a fully tailored design.

#### Breaking Changes
- Removed all deprecated values, including:
  - `TextLayerData`
  - `PaintingLayerData`
  - `EmojiLayerData`
  - `StickerLayerData`
  - `ReactiveWidgetData`
  - `ReactiveAppbarData`
  - `serializeSticker`
  - `exportStickers`

## 7.6.5
- **CHORE**(dependencies): Update `emoji_picker_flutter` to `4.3.0`, `vibration` to `3.0.0` and `http` to `1.3.0`.

## 7.6.4
- **CHORE**(vibration): Updated the `vibration` package to version `2.1.0`.
- **FIX**(vibration): Resolved lint issues introduced by the package update.

## 7.6.3
- **FIX**(grounded-design): Fixed an issue where aspect ratios were incorrectly selected regardless of the `canChangeAspectRatio` flag.

## 7.6.2
- **DOCS**(readme): update readme to reflect latest changes

## 7.6.1
- **FIX**(paint-editor): Resolved an issue where the freestyle painter didn't update the painting in real-time until the user finished painting.

## 7.6.0
- **FEAT**(state-history): Improve internal state history to consume less RAM during in-app usage, enhancing performance in memory-constrained environments.
- **FEAT**(export/import): Introduce reference-based export mechanism to reduce redundancy and significantly minimize export file size.
- **FEAT**(export/import): Add `enableMinify` option to `ExportEditorConfigs` (enabled by default), which further reduces the output file size by minifying key structures. Even with minification disabled, export sizes are notably smaller due to optimizations.
- **REFACTOR**(tests): Reorganize tests by moving module-specific tests to `features` and `shared` directories for better maintainability.
- **TEST**(export/import): Add unit tests for `key_minifier` to ensure reliability of the minification process.

See pull request [#322](https://github.com/hm21/pro_image_editor/pull/322) for more details.

## 7.5.0
- **FEAT**(export/import): Improve widget-layer import/export to enable setting up a `widgetLoader` inside the `ImportEditorConfigs` that loads widgets using custom logic without converting them to `Uint8List`. See pull request [#315](https://github.com/hm21/pro_image_editor/pull/315) for more details.

## 7.4.0
- **FEAT**(emoji): Preload emoji font on web platforms when the main editor opens. This behavior can be enabled or disabled in the emojiEditor configuration using the `enablePreloadWebFont` flag.

## 7.3.2
- **FIX**(web): Resolved performance issues after implementing changes for WASM compatibility. Replaced `dartify` with `toDart`, improving conversion performance from an average of 600ms to 20ms.

## 7.3.1
- **FIX**(crop): Corrected an issue where cropping with specific aspect ratios did not work when the editor was embedded.

## 7.3.0
- **FEAT**(dependencies): Update `emoji_picker_flutter` to `4.2.0` and `image` to `4.5.2`. Adds support for custom translations in emoji editor for emoji search.

## 7.2.0
- **FEAT**(export-history): Introduce the `serializeSticker` parameter to `ExportEditorConfigs` to enable exporting only `StickerLayerData` without converting the sticker to a `Uint8List`. This change incorporates the updates from pull request [#306](https://github.com/hm21/pro_image_editor/pull/306).

## 7.1.1
- **FIX**(android): Resolve crop-drag conflicts with navigation gestures on android. This resolves issue [#303](https://github.com/hm21/pro_image_editor/issues/303)

## 7.1.0
- **FEAT**(Wasm): Replaced the `dart:html` and `dart:js` packages with `package:web` and `dart:js_interop` to enable WebAssembly (Wasm) support. 
The current Flutter version `3.27.1` has an open issue with the `ColorFiltered` widget. As a result, the tune and filter editor will not function in Wasm. Once Flutter resolves this issue, the editor should work without requiring further updates.

## 7.0.1
- **FIX**(zoom): Corrected the layer rotation calculation when the user drags the rotation button. This resolves issue [#266](https://github.com/hm21/pro_image_editor/issues/266)

## 7.0.0
### Changed
- **File Structure Update**:
  - Moved `custom widgets`, `icons`, and `theme` files into the `configs` directory for better organization.
  - Renamed all `theme` files to `styles` to better reflect their purpose.

### Breaking Changes
- File renaming and restructuring require updates to your configuration file:
  - `custom widgets`, `icons`, and `theme` files are now located directly in the `configs` directory of the editor.
  - All theme classes are renamed to end with `Style` for consistency.

For more details on why these breaking changes were made and what improvements they bring, check out that [GitHub discussion](https://github.com/hm21/pro_image_editor/discussions/298).



## 6.2.3
- **FIX**(layer): Resolve issue that layer reposition correctly after screen rotation. This resolves issue [#283](https://github.com/hm21/pro_image_editor/issues/283)

## 6.2.2
- **Fix**(version): Set minimum Flutter version to `3.27.0`. This resolves issue [#287](https://github.com/hm21/pro_image_editor/issues/287)

## 6.2.1
- **FIX**(lint): Resolve lint issues after upgrading to Flutter `3.27.0`

## 6.2.0
- **FEAT**(Main-Editor): Added `updateBackgroundImage` method to update the editor's background image.

## 6.1.6
- **STYLE**: Format dart code 

## 6.1.5
- **FIX**(import): Fixed an issue where imported layers didn't scale correctly on different screen sizes. This resolves issue [#272](https://github.com/hm21/pro_image_editor/issues/272)

## 6.1.4
- **FIX**(zoom): Fixed an issue where the minimum zoom level setting had no effect, ensuring proper enforcement of zoom boundaries in the viewer. This resolves issue [#266](https://github.com/hm21/pro_image_editor/issues/266)

## 6.1.3
- **FIX**(keyboard): resolve issue that escape key throw an error when the context menu is open. This resolves issue [#260](https://github.com/hm21/pro_image_editor/issues/260)

## 6.1.2
- **STYLE(AppBar)**: moved close action to AppBar's leading parameter for improved layout consistency.
- **STYLE(AppBar)**: updated IconButtons to use default 8-point all-around padding, enhancing visual balance.
- **STYLE(AppBar)**: adjusted loading indicator padding to a multiple of 2 to align with design system standards.

## 6.1.1
- **FIX**(CustomWidgets): resolve issue preventing user from using custom widget `removeLayerArea`.

## 6.1.0
- **FEAT**(Layer): Introduce the `enableInteraction` configuration in the `Layer` class to toggle interaction capabilities.
- **FEAT**(CustomWidgets): Add `bodyItemsRecorded` to all editors which can direct generate the final image. This option enables the recording of custom body widgets, enhancing frame functionality.
- **DOC**(Frame): Add an example how users can add a frame.

## 6.0.2
- **FIX**(Recorder): Resolve issue where the editor would incorrectly capture drawing boundaries if the user set `captureOnlyDrawingBounds` to `true`. This resolves issue [#249](https://github.com/hm21/pro_image_editor/issues/249)

## 6.0.1
- **FIX**(Generation-Configs): Removed unnecessary assert for `captureOnlyBackgroundImageArea` and `captureOnlyDrawingBounds`, which was blocking certain combinations for generating transparent images. Details discussed [here](https://github.com/hm21/pro_image_editor/issues/210#issuecomment-2433847115).

## 6.0.0
- **FEAT**(Tune-Editor): Introduced the new "Tune" editor, enabling users to adjust image contrast, saturation, and brightness for enhanced control over image tuning.

- **CHORE**(Dependency): Update `image` dependency to version `4.3.0`.
- **CHORE**(Dependency): Update `vibration` dependency to version `2.0.1`.
- **CHORE**(Dependency): Update `mime` dependency to version `2.0.0`.

- **FIX**(Example): Resolve the issue where the `movable_background_image` example displays the helper lines in the wrong position.
- **FIX**(Example): Resolve all linting issues in the example code.

## 5.4.2
- **FIX**(Paint-Editor): Resolve issue where undo-redo action capturing the incorrect image. This resolves issue [#239](https://github.com/hm21/pro_image_editor/issues/239)

## 5.4.1
- **FEAT**(Emoji-Editor): Update the emoji-editor to version `3.1.0` with custom view order configuration support.

## 5.4.0
- **FEAT**(Filter): Filter-preview widgets are now animated with a default fadeInUp effect.
- **FEAT**(Layer-Interaction): Toolbars will no longer hide by default when interacting with a layer. To restore the previous behavior, set `hideToolbarOnInteraction` to true in the `layerInteraction` settings.
- **FEAT**(Design): Introduced a new design theme called "Grounded".

## 5.3.0
- **FEAT**(Custom-Widgets): add custom widgets to replace layer interaction buttons (edit, remove, rotateScale)

## 5.2.3
- **FIX**(Import): Ensure imported numbers are type-safe even if int and double are incorrect. This resolves issue [#221](https://github.com/hm21/pro_image_editor/issues/221)

## 5.2.2
- **FIX**(Frosted-Glass): Resolve issue that loading-dialog didn't use the text from the i18n class.

## 5.2.1
- **REFACTOR**(vars): remove deprecated variables

## 5.2.0
- **BREAKING** **FEAT**(Callback): Added the `ImageInfos` parameter to the `onDone` callback in the crop-rotate-editor.
- **FEAT**(Config): Add `copyWith` method to all config classes.
- **DOCS**(Example): Add an example how to start with the crop-rotate-editor and move than to the main-editor.
- **CHORE**(Dependency): Update `emoji_picker_flutter` dependency to version `3.0.0`.
- **CHORE**(Dependency): Update `vibration` dependency to version `2.0.0`.
- **CHORE**(Dependency): Update `mime` dependency to version `1.0.6`.

## 5.1.4
- **FIX**(Crop-Editor): Ensure the editor respect the maximum output size.


## 5.1.3
- **FIX**(Crop-Editor): Occasionally, image generation may fail due to issues related to internal Flutter widget builds. In such cases, we immediately retry the generation to ensure the final image is produced. 
Note that this issue primarily occurs in debug mode and it was very rare in release mode.


## 5.1.2
- **FIX**(Crop-Editor): Ensure custom aspect ratio is applied when no changes are made.


## 5.1.1
- **FIX**(Frosted-Glass-Design): Ensure configuration options such as `canReset` function correctly.
- **DOCS**(Contributors): Include contributor avatars in the README file.


## 5.1.0
- **FEAT**(Layer Management): Added method `replaceLayer` to enable replacing an existing layer at a specified index, enhancing layer management and history tracking capabilities.
- **FEAT**(Sticker Interaction): Added callback `onTapEditSticker` to display an edit button on stickers when tapped, allowing for customizable sticker editing interactions. This was requested in [#188](https://github.com/hm21/pro_image_editor/issues/188).


## 5.0.3
- **REFACTOR**(config): Rename 'editorIsZoomable' to 'enableZoom'
- **FIX**(config): Correct typo `initinalTransformConfigs` to 'initialTransformConfigs'
- **STYLE**(spelling): Correct spelling errors in code comments and documentation


## 5.0.2

- **STYLE**(lint): Add extensive lint tests across multiple components to enhance code quality


## 5.0.1

- **FIX**(loading-dialog): The loading dialog will now close correctly regardless of the animation builder's state, preventing potential UI freezes or blocks.


## 5.0.0

> **Breaking Changes** 
The package now supports Flutter `3.24`, which changes the `onPopInvoked` method.
Introduced a new loading dialog as a singleton class.

- **FEAT**(loading-dialog): Replaced the existing loading dialog with a new solution which use `Overlay` instead of `Navigator.push`. This provides more control over the dialog's hide process and prevents it from affecting other widgets.
- **REFACTOR**(editor): Renamed `transformConfigs` to `initTransformConfigs`.
- **FIX**(flutter-version): Updated deprecated code for Flutter 3.24 compatibility.
- **CHORE**: Removed the `awaitLoadingDialogContext` configuration as it is no longer required.

## 4.3.6

- **FEAT**(text-editor): Enable access to FocusNode and TextControl for enhanced editor control.

## 4.3.5

- **FIX**(frosted-glass): Adjust frosted glass example icon button size.
- **FEAT**(filter-button): Updated the text color of the selected filter to visually indicate which filter is currently active, enhancing user interaction and clarity.


## 4.3.4

- **FIX**(loading-dialog): close loading dialog after generation process completes.


## 4.3.3

- **FIX**(layout): Resolve right overflow issue on small size phones in the paint-editor. This was merged from the pull request [#178](https://github.com/hm21/pro_image_editor/pull/178).


## 4.3.2

- **FIX**(paint-validator): Resolve right overflow issue. This resolves the issue [#177](https://github.com/hm21/pro_image_editor/issues/177).


## 4.3.1

- **FEAT**(crop-rotate-editor): Allow users to read and update the aspect ratio using custom methods. This was requested in [#169](https://github.com/hm21/pro_image_editor/issues/169).


## 4.3.0

- **FEAT**(draw-opacity): Add an option to let the user change the opacity of the drawing. This was discussed in [#167](https://github.com/hm21/pro_image_editor/discussions/167).


## 4.2.9

- **FIX**(done-button): Disable 'Done' button until image is decoded. This resolves the issue [#166](https://github.com/hm21/pro_image_editor/issues/166).


## 4.2.8

- **FIX**(dialog-mode): Resolve issue where the subEditorPage had the wrong size in the dialog. This resolves the issue [#164](https://github.com/hm21/pro_image_editor/issues/164).


## 4.2.7

- **FIX**(text-editor): Resolve issue where cursor size change with long text. This resolves issue [#154](https://github.com/hm21/pro_image_editor/issues/154).


## 4.2.6

- **FIX**(content-recorder): Remove visible border in captured images when user added layers from outside. This resolves issue [#156](https://github.com/hm21/pro_image_editor/issues/156).


## 4.2.5

- **FIX**(zoom-paint-editor): Prevent bottombar from wrapping items to a new line. This resolves issue [#152](https://github.com/hm21/pro_image_editor/issues/152).


## 4.2.4

- **FIX**(import): Ensure to set correct emoji size after image rotation and history restore. This resolves issue [#151](https://github.com/hm21/pro_image_editor/issues/151).


## 4.2.3

- **FIX**(content-recorder): Ensure final generated image respects bounds after rotation when `captureOnlyBackgroundImageArea` is `true`. This resolves issue [#145](https://github.com/hm21/pro_image_editor/issue/145).


## 4.2.2

- **FIX**(PopScope): Check if route already popped in `onPopInvoked` and avoid showing close warning dialog if already popped.
- **FEAT**(Callbacks): Added new callback to `MainEditorCallbacks` which is triggered when `onPopInvoked`.


## 4.2.1

- **FEAT**(theme): Added option to change foreground and background color of layer interaction buttons.


## 4.2.0

- **FEAT**(ContentRecorderController): Changed the logic how the `ContentRecorderController` records invisible widgets. This makes the image editor backward compatible to older Flutter versions <= `3.19.x`.


## 4.1.1

- **FIX**(vibration): The `Vibration.hasVibrator` check will now only happen if the user has enabled hitVibration in the helper-line configs. This resolves issue [#139](https://github.com/hm21/pro_image_editor/issue/139).


## 4.1.0

- **FEAT**(zoom): Paint-Editor and Main-Editor has now option for zooming. An example of how to enable this can be found [here](https://github.com/hm21/pro_image_editor/blob/stable/example/lib/pages/zoom_move_editor_example.dart)


## 4.0.10

- **FEAT**(text-editor): Add autocorrect and enableSuggestions configs. This was requested in [#132](https://github.com/hm21/pro_image_editor/issues/132)
- **FIX**(text-editor): Remove duplicate text-shadow from invisible text-field. This resolves issue [#131](https://github.com/hm21/pro_image_editor/issue/131).


## 4.0.9

- **FIX**(emoji-picker): Ensure the emoji-picker is rendered inside the safe areas. This resolves issue [#126](https://github.com/hm21/pro_image_editor/issue/126).


## 4.0.8

- **FIX**(crop-rotate-editor): Resolve incorrect transformation issue in crop editor.
- **FIX**(export-import): Correct image transformation on history reapply. This resolves issue [#120](https://github.com/hm21/pro_image_editor/discussions/120).
- **FIX**(export-import): Resolve sticker persistence and transformation issues in history reapply. This resolves issue [#121](https://github.com/hm21/pro_image_editor/discussions/121).


## 4.0.7

- **FIX**(sticker-export): Resolve incorrect export from sticker images causing lower resolution.
- **FEAT**(custom-widget): Add custom widgets for font-size bottom sheet. This was requested in [#123](https://github.com/hm21/pro_image_editor/issues/123)


## 4.0.6

- **FEAT**(layer-scale): Add ability to set minimum and maximum scale factor for layers. This was requested in [#122](https://github.com/hm21/pro_image_editor/issues/122)


## 4.0.5

- **FIX**(text-editor): Resolve misapplication of secondary color. This resolves issue [#105](https://github.com/hm21/pro_image_editor/discussions/105).
- **FIX**(text-editor): Resolve issue where text styles (bold/italic/underline) are not saved in history. This resolves issue [#118](https://github.com/hm21/pro_image_editor/discussions/118).



## 4.0.4

- **FEAT**(text-editor): Added the ability to programmatically set the secondary color next to the primary color.


## 4.0.3

- **FEAT**(decode-image): Ability to decode the image from external, allowing to change the background image dynamically, which was requested in [#110](https://github.com/hm21/pro_image_editor/discussions/110). 
- **FIX**(layer-position): Ensure layers are rendered from center even without bottombar. This resolves issue [#113](https://github.com/hm21/pro_image_editor/issue/113). 


## 4.0.2

- **REFACTOR**(designs): Made the "Frosted-Glass" and "WhatsApp" designs more compact, making them easier to implement with less code.


## 4.0.1

- **FIX**(import-history): Resolve incorrect multiple importing from state history. This resolves issue [#106](https://github.com/hm21/pro_image_editor/discussions/106).


## 4.0.0

> Detailed information about this release and why these breaking-changes are necessary can be found [here](https://github.com/hm21/pro_image_editor/discussions/109).

- **BREAKING** **FEAT**: Remove hardcoded `WhatsApp-Design`.
- **BREAKING** **FEAT**: Rewrite the entire logic of `customWidgets`.
- **BREAKING** **FEAT**: Move `initialColor` and `initialStrokeWidth` from `paintEditorConfigs` to `imageEditorTheme-paintingEditor`.

- **FEAT**: Add new design `Frosted-Glass`.
- **FEAT**: The `WhatsApp` theme is now fully editable.
- **FEAT**: Smaller build size and minimal performance boost because the Whatsapp design is no longer hardcoded.
- **FEAT**: Make it easier to use `customWidget`.
- **FEAT**: Editor design is now more customizable.


## 3.0.15

- **FEAT**(callbacks): Add to the main-editor callbacks `onTap`, `onDoubleTap` and `onLongPress` which was requested in [#104](https://github.com/hm21/pro_image_editor/issues/104).


## 3.0.14

- **FEAT**(custom-widget): Add custom widgets to the line-width bottomsheet in the Paint Editor, which was requested in [#103](https://github.com/hm21/pro_image_editor/discussions/103).
- **FIX**(sticker-export-import) Fix the issue that the sticker size change after export/import them. This resolves issue [#83](https://github.com/hm21/pro_image_editor/discussions/83).


## 3.0.13

- **FIX**(state-history): Resolve incorrect import/export from transform-configs. This resolves issue [#102](https://github.com/hm21/pro_image_editor/discussions/102).


## 3.0.12

- **FIX**(import-history): Resolve incorrect import of fontfamily and font-scale. This issue was discussed in [#83](https://github.com/hm21/pro_image_editor/discussions/83).


## 3.0.11

- **FEAT**(remove-all-layers): Add method to remove all layers as requested in [#80](https://github.com/hm21/pro_image_editor/issues/80).


## 3.0.10

- **FEAT**(hover-remove-btn): Extend the remove area so that it always detects the layer hovering correctly, even if the user creates a custom widget with a different position for it.


## 3.0.9

- **FIX**(hover-remove-btn): Ensure remove area works correctly on iOS rotated devices. This fix [GitHub issue #75](https://github.com/hm21/pro_image_editor/issues/75).


## 3.0.8

- **FEAT**(custom-color-picker): Add currently selected color to custom color picker widget.


## 3.0.7

#### **BREAKING-CHANGES**:
- **BREAKING** **FEAT**: The property `generateOnlyDrawingBounds` has been renamed to `captureOnlyDrawingBounds`.

- **FEAT**: The editor will now capture by default only the area from the background image and cut all layers outside. To disable this behavior, you can set the flag `captureOnlyBackgroundImageArea` to `false` in the configurations, like below:
```dart
configs: ProImageEditorConfigs(
  imageGenerationConfigs: const imageGenerationConfigs(
    captureOnlyBackgroundImageArea: false,
  ),
),
```
- **FEAT**: Visually overlay the background color with opacity over layers outside the capture area.
- **FEAT**: New mode in the paint-editor to erase painted layers.



## 3.0.6

- **FIX**(layer): call setState when adding a new layer from external source
- **FIX**(web_worker): remove web_worker.dart from web build to resolve lint errors


## 3.0.5

- **FEAT**(custom-slider): add a custom widget to replace the slider in the filter and blur editor.
- **FEAT**(custom-color-picker): add a custom widget to replace the color picker in the text and paint editor.
- **FEAT**(custom-crop-aspect-ratio): add a custom widget to replace the aspect ratio picker.
- **FIX**(main-editor): correct image and layer display when bottombar or appbar is not visible.


## 3.0.4

- **FEAT**(hero): enable hero animation when opening the editor


## 3.0.3

- **FIX**(done-editing): allow users to continue editing after pressing done if the image-editor doesn't close


## 3.0.2

- **CHORE**(example): also release example in pub.dev for pub-points


## 3.0.1

- **DOCS**(preview-videos): update preview videos to version 3.0.0


## 3.0.0

> Replace the existing crop-rotate editor, which depended on the `extended_image` and `image_editor` package, with a new solution that doesn't depend on this packages.


- **BREAKING** **FEAT**: Move `onImageEditingComplete`, `onCloseEditor` and `onUpdateUI` callbacks inside `callbacks: ProImageEditorCallbacks()`.
- **BREAKING** **FEAT**: Change the `allowCompleteWithEmptyEditing` config to `allowEmptyEditCompletion`. Use it new like this `configs: ProImageEditorConfigs(imageGenerationConfigs: imageGenerationConfigs(allowEmptyEditCompletion: false))`. The default value is now also `true` and not `false` anymore.
- **BREAKING** **FEAT**: Change the layer initial offset position to the center of the screen, not the top left.
- **BREAKING** **FEAT**: Rename `ColorFilterGenerator` to `FilterModel`.
- **BREAKING** **FEAT**: Changed the logic of overlaying multiple layers, which may produce different results than before.
- **BREAKING** **FEAT**: Default `maxBlur` configuration is now 5.0 instead of 2.0.
- **BREAKING** **FEAT**: Move `editorBoxConstraintsBuilder` from `configs` to `imageEditorTheme`.

- **FEAT**: Crop-Rotate-Editor
  - Double tap to zoom in and out
  - Multiple cursor support
  - Undo/Redo function
  - Reset function
  - Flip function
  - Animated rotation
  - Keyboard shortcut support
  - More theme and configuration options
  - Hero animation for image and layers
  - Round "cropper" for profile pictures
- **FEAT**: Paint-Editor
  - Standalone drawing of signatures or paintings
- **FEAT**: Emoji-Editor
  - Infinite scrolling through all categories
  - Optional as `DraggableScrollableSheet` 
- **FEAT**: Sticker-Editor
  - Optional as `DraggableScrollableSheet` 
- **FEAT**: Standalone editors "Painting, Crop-Rotate, Filter, Blur"
- **FEAT**: Option to generate thumbnails first and the final image later for faster results with high-resolution images
- **FEAT**: Generate configs to change things like the output format 

- **FIX**: Layer rendering outside the background image now works everywhere.
- **FIX**: The editor no longer depends on packages that only work with supported "native" functionality, which ensures that the editor works on all platforms. This fixes issue #23.

- **PERF**: Changes are handled internally across all editors, so there's no conversion delay when opening or closing the Crop-Rotate Editor.
- **PERF**: Image generation is now isolated from the main thread, speeding up the process significantly. On the web, it runs inside separate web workers.
- **PERF**: Filters recalculate matrix only when they change and not after every state refresh.
- **PERF**: Faster emoji rendering when scrolling in the Emoji Editor.

<br/>


## 2.7.11

- **MERGE**: pull request [#60](https://github.com/hm21/pro_image_editor/issues/60) from diegotori/editor_bottom_sheet_constraints. 
    - BoxConstraints support when opening editors in bottom sheets.


## 2.7.10

- **FIX**: resolve loading-dialog issue with Asuka package closes [GitHub issue #48](https://github.com/hm21/pro_image_editor/issues/48).


## 2.7.9

- **CHORE**: Update the `screenshot` package so that it's compatible with Flutter 3.22.0. This fix [GitHub issue #45](https://github.com/hm21/pro_image_editor/issues/45).


## 2.7.8

- **FEAT**: Added option for layers to be selected upon creation. Details in [GitHub issue #44](https://github.com/hm21/pro_image_editor/issues/44).


## 2.7.7

- **FIX**: Deselect all layers when finished editing, resolving [GitHub issue #42](https://github.com/hm21/pro_image_editor/issues/42).


## 2.7.6

- **FEAT**: Allow users to create a custom bottomBar for the text editor. Details in [GitHub issue #40](https://github.com/hm21/pro_image_editor/issues/40)


## 2.7.5

- **FIX**: Corrected pixelRatio and layer interaction calculations in ProImageEditor for smaller screen areas, ensuring accuracy across various device sizes. See [GitHub issue #37](https://github.com/hm21/pro_image_editor/issues/37).


## 2.7.4

- **FIX**: Migrated all emoji editor theme configurations from `EmojiEditorConfigs` to `EmojiEditorTheme` inside `ImageEditorTheme`, resolving [GitHub issue #38](https://github.com/hm21/pro_image_editor/issues/38).


## 2.7.3

- **FIX**: Correct platform conditional to include web check. Details in [GitHub issue #35](https://github.com/hm21/pro_image_editor/issues/35)


## 2.7.2

- **FEAT**: Added a function in `customWidgets` within `configs` to show a custom `closeWarningDialog`.


## 2.7.1

- **FEAT**: Introduces the ability for users to specify the initial offset position for new layers.


## 2.7.0

- **FEAT**: Layers can now be selected for rotation, scaling, and deletion, enhancing user control and editing capabilities.
- **FEAT**: Improved functionality particularly on desktop devices, where users can now manipulate layers more efficiently.
- **FEAT**: Introduced keyboard shortcuts: **Ctrl+Z**: for undo and **Ctrl+Shift+Z**: for redo actions, streamlining workflow and enhancing user experience.
- **FIX**: Fixed an issue where rotated layers with unequal width and height couldn't be tapped in the corners, ensuring consistent interaction regardless of rotation.


## 2.6.8

- **FEAT**: Renamed the property `whatsAppCustomTextStyles` to `customTextStyles` in the `TextEditorConfigs`. This change allows users to set multiple fonts also in the simple editor.
- **FEAT**: Prepare some code for a new layer interaction feature that allows users to select a layer and then rotate or scale them.


## 2.6.7

- **FIX**: correct layer interaction to handle multiple layers
- **REFACTOR**: improve code readability for better maintainability


## 2.6.6

- **REFACTOR**: Update editor code examples


## 2.6.5

- **FEAT**: Make `stateHistory` and `activeLayers` public and add `moveLayerListPosition` method to improve layer management functionality.


## 2.6.4

- **FIX**(iOS)**: resolve editor error on iOS devices with cupertino design when editing completion


## 2.6.3

- **FEAT**: Add preview screen to sample application for displaying edited images
- **CHORE**: Update emoji_picker_flutter dependency to version 2.2.0


## 2.6.2

- **FEAT**: Add a custom widget option to the Whatsapp design. This allows user to create same as in whatsapp, a text field with a send button or any other widget they want.


## 2.6.1

- **DOCS**: Update README for better image viewing


## 2.6.0

- **FEAT**: Added prebuilt design option inspired by WhatsApp design. Now the image editor includes a prebuilt design that closely resembles the visual style of WhatsApp, offering users a familiar and intuitive editing experience.


## 2.5.8

- **CHORE**: Dependency updates


## 2.5.7

- **BREAKING** **FEAT**: Changed the way aspect ratios and the initial value are set.
- **BREAKING** **FEAT**: I18n for crop aspect ratios must now be set in the crop-rotate editor configs.


## 2.5.6

- **FEAT**: Allow users to set only the required crop aspect ratios. Details in [GitHub issue #20](https://github.com/hm21/pro_image_editor/issues/20)


## 2.5.5

- **FIX**: Fix flutter analyze tests and format code.


## 2.5.4

- **FEAT**: Add the `strokeWidthOnChanged` callback. Details in [GitHub pull #19](https://github.com/hm21/pro_image_editor/pull/19)


## 2.5.3

- **FEAT**: Customize dialog colors in Cupertino design. Details in [GitHub pull #18](https://github.com/hm21/pro_image_editor/pull/18)


## 2.5.2

- **FIX**: The `allowCompleteWithEmptyEditing` logic was dropped by the committing. Details in [GitHub pull #17](https://github.com/hm21/pro_image_editor/pull/17)


## 2.5.1

- **FEAT**: Set theme for alert dialog. Details in [GitHub pull #16](https://github.com/hm21/pro_image_editor/pull/16)


## 2.5.0

- **FEAT**: New editor `Blur-Editor`. Details in [GitHub pull #15](https://github.com/hm21/pro_image_editor/pull/15)


## 2.4.6

- **FEAT**: Add `Change Font Scale` feature to text editor. Details in [GitHub pull #14](https://github.com/hm21/pro_image_editor/pull/14)


## 2.4.5

- **FEAT**: Add parameter `allowCompleteWithEmptyEditing`. Details in [GitHub pull #11](https://github.com/hm21/pro_image_editor/pull/11)


## 2.4.4

- **FIX**: Hotfix for transparent images that are not displaying correctly after crop/rotate. Details in [GitHub issue #10](https://github.com/hm21/pro_image_editor/issues/10)


## 2.4.3

- **REFACTOR**: Upgrade Flutter to latest version and fix new analyze issues.


## 2.4.2

- **FEAT**: Add landscape mode for device orientation, details in [GitHub issue #7](https://github.com/hm21/pro_image_editor/issues/7)


## 2.4.1

- **FIX**: Hotfix to close the editor with custom parameters, details in [GitHub issue #6](https://github.com/hm21/pro_image_editor/issues/6)


## 2.4.0

- **BREAKING** **CHORE**: Updated `emoji_picker_flutter` dependency to version 2.0.0. This version introduces significant enhancements, including:
  - Improved configuration options for better customization.
  - Addition of a new search function for easier emoji discovery.
  - Expanded design options for enhanced visual appearance.


## 2.3.2

- **STYLE**: Enclose if statement in block in pro_image_editor_main.dart


## 2.3.1

- **FIX**: fix overflow bug in BottomAppBar, details in [GitHub issue #5](https://github.com/hm21/pro_image_editor/issues/5)


## 2.3.0

- **FEAT**: Enhance state history management


## 2.2.3

- **FEAT**: Improved the fly animation within the Hero widget to provide a smoother and more visually appealing experience.


## 2.2.2

- **FIX**: example bug for `emojiSet`, details in [GitHub issue #2](https://github.com/hm21/pro_image_editor/issues/2)


## 2.2.1

- **FIX**: close warning bug, details in [GitHub issue #1](https://github.com/hm21/pro_image_editor/issues/1)


## 2.2.0

- **FEAT**: Added functionality to extend the bottomAppBar with custom widgets, providing users with more flexibility in customizing the bottom bar.


## 2.1.1

- **STYLE**: Improved Dart code formatting


## 2.1.0

- **FEAT**: Added functionality to extend the appbar with custom widgets, providing users with more flexibility in customizing the app's header.


## 2.0.0

- **FEAT**: Introducing the "Sticker" editor for seamless loading of stickers and widgets directly into the editor.


## 1.0.3

- **DOCS**: Update README.md with improved preview image


## 1.0.2

- **FEAT**: Improved accessibility: `ProImageEditorConfigs` is now directly exported for easier integration and usage.


## 1.0.1

- **DOCS**: Updated images in README.md for enhanced clarity
- **DOCS**: Added documentation to adaptive_dialog.dart for better code understanding
- **STYLE**: Formatted Dart code across various modules for improved consistency


## 1.0.0

- **FEAT**: PaintEditor
- **FEAT**: TextEditor
- **FEAT**: CropRotateEditor
- **FEAT**: FilterEditor
- **FEAT**: EmojiEditor