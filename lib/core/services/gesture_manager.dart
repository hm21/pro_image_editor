import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A singleton class to manage gesture propagation in the app.
///
/// Use [GestureManager.instance] to access the singleton.
class GestureManager {
  GestureManager._();

  /// The single instance of [GestureManager].
  static final GestureManager instance = GestureManager._();

  bool _isBlocked = false;

  /// Returns `true` if gesture propagation is currently blocked.
  bool get isBlocked => _isBlocked;

  /// Temporarily blocks pointer events from reaching widgets below in the
  /// image editor.
  ///
  /// Resets automatically in the next frame.
  void stopPropagation() {
    _isBlocked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isBlocked = false;
    });
  }

  int? _claimPointer;
  bool _claimed = false;

  /// Whether the press [event] belongs to lands on a `GestureInterceptor`
  /// that intercepts pointer-down events.
  ///
  /// [isBlocked] only turns `true` once the interceptor itself has received
  /// the event, which is after every widget painted above it has. This looks
  /// at what is under the pointer instead, so it gives the same answer to all
  /// of them, in whatever order the event reaches them.
  ///
  /// A pointer-down event is hit tested once and the answer is kept for the
  /// events of that pointer that follow.
  bool isPressClaimed(PointerEvent event) {
    if (event is! PointerDownEvent) {
      return event.pointer == _claimPointer && _claimed;
    }
    if (event.pointer == _claimPointer) return _claimed;

    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, event.position, event.viewId);
    _claimPointer = event.pointer;
    _claimed = result.path.any((entry) {
      final target = entry.target;
      return target is RenderMetaData &&
          target.metaData is GestureInterceptorMark &&
          (target.metaData as GestureInterceptorMark).interceptPointerDown;
    });
    return _claimed;
  }
}

/// Marks the area of a `GestureInterceptor` for hit tests, see
/// [GestureManager.isPressClaimed].
class GestureInterceptorMark {
  /// Creates a [GestureInterceptorMark].
  const GestureInterceptorMark({required this.interceptPointerDown});

  /// Whether the interceptor intercepts pointer-down events.
  final bool interceptPointerDown;
}
