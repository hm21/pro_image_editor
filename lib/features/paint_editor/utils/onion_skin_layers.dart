import '/core/models/editor_configs/paint_editor/onion_skin_configs.dart';
import '/core/models/layers/layer.dart';

/// The drawings the onion skin of [configs] shows at the video [position],
/// in the order of [layers].
///
/// A frame is the set of drawings that end, or start, at the same time. The
/// [OnionSkinConfigs.previousFrames] frames that end last at or before
/// [position] show, and the [OnionSkinConfigs.nextFrames] frames that start
/// first after it, each at most [OnionSkinConfigs.maxDistance] away from
/// [OnionSkinConfigs.distanceOrigin], or from [position] without one. Every
/// one of them is hidden at [position] itself. Censor areas never show,
/// since a faint blur or pixelation tells nothing about the frame.
List<PaintLayer> onionSkinLayers(
  Iterable<Layer> layers,
  Duration position,
  OnionSkinConfigs configs,
) {
  if (!configs.enabled) return const [];

  final drawings = [
    for (final layer in layers)
      if (layer is PaintLayer && !layer.isCensor) layer,
  ];
  final maxDistance = configs.maxDistance;
  final origin = configs.distanceOrigin ?? position;
  bool isNear(Duration distance) =>
      maxDistance == null || distance <= maxDistance;

  final previousEnds = _nearest(
    {
      for (final layer in drawings)
        if (layer.endTime case final end?
            when end <= position && isNear(origin - end))
          end,
    },
    count: configs.previousFrames,
    descending: true,
  );
  final nextStarts = _nearest(
    {
      for (final layer in drawings)
        if (layer.startTime case final start?
            when start > position && isNear(start - origin))
          start,
    },
    count: configs.nextFrames,
    descending: false,
  );
  if (previousEnds.isEmpty && nextStarts.isEmpty) return const [];

  return [
    for (final layer in drawings)
      if (!layer.isWithinTimeRange(position) &&
          (previousEnds.contains(layer.endTime) ||
              nextStarts.contains(layer.startTime)))
        layer,
  ];
}

/// The [count] times of [times] nearest to the position: the latest ones
/// when [descending], the earliest ones otherwise.
Set<Duration> _nearest(
  Set<Duration> times, {
  required int count,
  required bool descending,
}) {
  if (count == 0 || times.isEmpty) return const {};
  final sorted = times.toList()
    ..sort((a, b) => descending ? b.compareTo(a) : a.compareTo(b));
  return sorted.take(count).toSet();
}
