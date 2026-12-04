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
    // A post-frame callback does not ask for a frame. A tap on an interceptor
    // that changes nothing on screen otherwise left it blocked, and the next
    // press on a layer was dropped.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _isBlocked = false;
      })
      ..ensureVisualUpdate();
  }

  /// The pointer-down event [isPressClaimed] last hit tested, before any
  /// transform, so the widgets it reaches share one hit test.
  PointerEvent? _lastPress;

  /// The pointers whose press is claimed and not yet released.
  final Set<int> _claimedPointers = {};

  /// Whether the press [event] belongs to lands on a `GestureInterceptor`
  /// that intercepts pointer-down events.
  ///
  /// [isBlocked] only turns `true` once the interceptor itself has received
  /// the event, which is after every widget painted above it has. This looks
  /// at what is under the pointer instead, so it gives the same answer to all
  /// of them, in whatever order the event reaches them.
  ///
  /// A pointer-down event is hit tested once and the answer is kept for the
  /// events of that pointer until it is released, also while other pointers
  /// are pressed.
  bool isPressClaimed(PointerEvent event) {
    final pointer = event.pointer;
    if (event is! PointerDownEvent) return _claimedPointers.contains(pointer);

    final press = event.original ?? event;
    if (identical(press, _lastPress)) return _claimedPointers.contains(pointer);
    _lastPress = press;

    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, event.position, event.viewId);
    final claimed = result.path.any((entry) {
      final target = entry.target;
      return target is RenderMetaData &&
          target.metaData is GestureInterceptorMark &&
          (target.metaData as GestureInterceptorMark).interceptPointerDown;
    });

    final router = WidgetsBinding.instance.pointerRouter;
    if (claimed) {
      // The route gets the events of the pointer after every widget it was
      // hit on, so the claim holds until all of them have seen the release.
      if (_claimedPointers.add(pointer)) {
        router.addRoute(pointer, _releaseClaim);
      }
    } else if (_claimedPointers.remove(pointer)) {
      router.removeRoute(pointer, _releaseClaim);
    }
    return claimed;
  }

  void _releaseClaim(PointerEvent event) {
    if (event is! PointerUpEvent && event is! PointerCancelEvent) return;
    _claimedPointers.remove(event.pointer);
    WidgetsBinding.instance.pointerRouter.removeRoute(
      event.pointer,
      _releaseClaim,
    );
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
