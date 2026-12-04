/// How the paint editor shows the drawings next to the video position while
/// a hand-drawn animation is drawn frame by frame.
///
/// A drawing whose time range ends shortly before the position, or starts
/// shortly after it, is hidden at the position itself. The onion skin draws
/// it faintly beneath the canvas instead, so the next frame can be lined up
/// with it. The faint drawing cannot be erased or edited, and the editor does
/// not return it.
///
/// Only applies when the editor edits a video.
class OnionSkinConfigs {
  /// Creates an [OnionSkinConfigs].
  const OnionSkinConfigs({
    this.enabled = false,
    this.previousFrames = 1,
    this.nextFrames = 0,
    this.opacity = 0.3,
    this.maxDistance,
    this.distanceOrigin,
  }) : assert(previousFrames >= 0, 'previousFrames must not be negative'),
       assert(nextFrames >= 0, 'nextFrames must not be negative'),
       assert(opacity >= 0 && opacity <= 1, 'opacity must be between 0 and 1');

  /// Whether the onion skin shows.
  final bool enabled;

  /// How many frames before the video position show.
  ///
  /// The drawings that end last before the position are one frame, the
  /// drawings that end before those the next, and so on.
  final int previousFrames;

  /// How many frames after the video position show.
  ///
  /// The drawings that start first after the position are one frame, the
  /// drawings that start after those the next, and so on.
  final int nextFrames;

  /// The opacity the frames show at.
  final double opacity;

  /// How far from the video position a frame may end, or start, and still
  /// show. `null` shows it however far away it is.
  final Duration? maxDistance;

  /// Where [maxDistance] is measured from. `null` measures it from the video
  /// position.
  ///
  /// Drawing frame by frame, the start of the frame drawn on keeps the reach
  /// in place wherever within that frame the video position sits.
  final Duration? distanceOrigin;

  /// Creates a copy with the given fields replaced.
  OnionSkinConfigs copyWith({
    bool? enabled,
    int? previousFrames,
    int? nextFrames,
    double? opacity,
    Duration? maxDistance,
    Duration? distanceOrigin,
  }) {
    return OnionSkinConfigs(
      enabled: enabled ?? this.enabled,
      previousFrames: previousFrames ?? this.previousFrames,
      nextFrames: nextFrames ?? this.nextFrames,
      opacity: opacity ?? this.opacity,
      maxDistance: maxDistance ?? this.maxDistance,
      distanceOrigin: distanceOrigin ?? this.distanceOrigin,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is OnionSkinConfigs &&
        other.enabled == enabled &&
        other.previousFrames == previousFrames &&
        other.nextFrames == nextFrames &&
        other.opacity == opacity &&
        other.maxDistance == maxDistance &&
        other.distanceOrigin == distanceOrigin;
  }

  @override
  int get hashCode => Object.hash(
    enabled,
    previousFrames,
    nextFrames,
    opacity,
    maxDistance,
    distanceOrigin,
  );
}
