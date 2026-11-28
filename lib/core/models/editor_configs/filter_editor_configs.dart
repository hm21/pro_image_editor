import '/features/filter_editor/types/filter_state.dart';
import '/features/filter_editor/utils/filter_generator/filter_model.dart';
import '../custom_widgets/filter_editor_widgets.dart';
import '../icons/filter_editor_icons.dart';
import '../styles/filter_editor_style.dart';
import 'utils/base_sub_editor_configs.dart';
import 'utils/editor_safe_area.dart';

export '../custom_widgets/filter_editor_widgets.dart';
export '../icons/filter_editor_icons.dart';
export '../styles/filter_editor_style.dart';

/// Configuration options for a filter editor.
///
/// `FilterEditorConfigs` allows you to define settings for a filter editor,
/// including whether the editor is enabled and a list of filter generators.
///
/// Example usage:
/// ```dart
/// FilterEditorConfigs(
///   enabled: true,
///   filterList: [
///     ColorFilterGenerator.contrast(1.5),
///     ColorFilterGenerator.brightness(0.7),
///   ],
/// );
/// ```
class FilterEditorConfigs implements BaseSubEditorConfigs {
  /// Creates an instance of FilterEditorConfigs with optional settings.
  ///
  /// By default, the editor is enabled, and the filter list contains all
  /// filters.
  const FilterEditorConfigs({
    this.enableGesturePop = true,
    this.showLayers = true,
    this.enableMultiSelection = true,
    this.filterList,
    this.safeArea = const EditorSafeArea(),
    this.fadeInUpDuration = const Duration(milliseconds: 220),
    this.fadeInUpStaggerDelayDuration = const Duration(milliseconds: 25),
    this.style = const FilterEditorStyle(),
    this.icons = const FilterEditorIcons(),
    this.widgets = const FilterEditorWidgets(),
    this.previewFilterStates,
  });

  /// {@macro enableGesturePop}
  @override
  final bool enableGesturePop;

  /// Show also layers in the editor.
  final bool showLayers;

  /// When enabled, each time the editor is opened, a new filter will be
  /// overlaid on top of the existing one. When disabled, selecting a filter
  /// will replace the current one instead of stacking them.
  final bool enableMultiSelection;

  /// A list of color filter generators to apply to an image.
  final List<FilterModel>? filterList;

  /// The duration for the fade-in-up animation.
  ///
  /// The [fadeInUpDuration] field defines how long the fade-in-up animation
  /// should take.
  final Duration fadeInUpDuration;

  /// The delay between staggered fade-in-up animations.
  ///
  /// The [fadeInUpStaggerDelayDuration] field specifies the delay between
  /// multiple fade-in-up animations when they are staggered. This creates a
  /// sequential animation effect where elements fade in one after the other,
  /// with a delay defined by this duration.
  final Duration fadeInUpStaggerDelayDuration;

  /// Defines the safe area configuration for the editor.
  final EditorSafeArea safeArea;

  /// Style configuration for the filter editor.
  final FilterEditorStyle style;

  /// Icons used in the filter editor.
  final FilterEditorIcons icons;

  /// Widgets associated with the filter editor.
  final FilterEditorWidgets widgets;

  /// Places the filter the editor would commit among the filters the preview
  /// shows.
  ///
  /// Called with the selected filter at its opacity, as `done()` returns it,
  /// whenever the selection or the opacity changes. Return every filter the
  /// preview should apply, in order and with their timeline windows: a video
  /// preview applies each one at the play time, as the main editor does, and
  /// an image preview applies them all.
  ///
  /// Use it when the filter is committed among other filters, for example in
  /// place of a filter that was reopened, so the preview shows the picture
  /// the commit produces. When `null`, the preview applies the selected filter
  /// alone, after the applied filters when [enableMultiSelection] is on.
  final List<FilterState> Function(FilterState selected)? previewFilterStates;

  /// Creates a copy of this `FilterEditorConfigs` object with the given fields
  /// replaced with new values.
  ///
  /// The [copyWith] method allows you to create a new instance of
  /// [FilterEditorConfigs] with some properties updated while keeping the
  /// others unchanged.
  FilterEditorConfigs copyWith({
    bool? enableGesturePop,
    bool? showLayers,
    bool? enableMultiSelection,
    List<FilterModel>? filterList,
    Duration? fadeInUpDuration,
    Duration? fadeInUpStaggerDelayDuration,
    EditorSafeArea? safeArea,
    FilterEditorStyle? style,
    FilterEditorIcons? icons,
    FilterEditorWidgets? widgets,
    List<FilterState> Function(FilterState selected)? previewFilterStates,
  }) {
    return FilterEditorConfigs(
      enableGesturePop: enableGesturePop ?? this.enableGesturePop,
      showLayers: showLayers ?? this.showLayers,
      enableMultiSelection: enableMultiSelection ?? this.enableMultiSelection,
      filterList: filterList ?? this.filterList,
      fadeInUpDuration: fadeInUpDuration ?? this.fadeInUpDuration,
      fadeInUpStaggerDelayDuration:
          fadeInUpStaggerDelayDuration ?? this.fadeInUpStaggerDelayDuration,
      safeArea: safeArea ?? this.safeArea,
      style: style ?? this.style,
      icons: icons ?? this.icons,
      widgets: widgets ?? this.widgets,
      previewFilterStates: previewFilterStates ?? this.previewFilterStates,
    );
  }
}
