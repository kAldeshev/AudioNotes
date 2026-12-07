import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// Motion of the app, after Apple's fluid-interface guidelines: springs
/// described by a damping ratio and a response time instead of fixed
/// durations and easing curves.
abstract final class AppMotion {
  /// Default for anything that settles: critically damped, no overshoot.
  static final SpringDescription standard = spring(response: 0.35);

  /// After a gesture that carried momentum: a little overshoot.
  static final SpringDescription momentum = spring(
    damping: 0.8,
    response: 0.35,
  );

  /// Quick feedback such as a press.
  static final SpringDescription snappy = spring(response: 0.2);

  /// A spring from Apple's two design parameters. [damping] is the damping
  /// ratio (1 = no overshoot) and [response] the time, in seconds, the value
  /// takes to reach its target.
  static SpringDescription spring({
    double damping = 1,
    required double response,
  }) {
    final stiffness = math.pow(2 * math.pi / response, 2).toDouble();
    return SpringDescription.withDampingRatio(
      mass: 1,
      stiffness: stiffness,
      ratio: damping,
    );
  }

  /// Where a flick at [velocity] (px/s) would come to rest, measured from
  /// the release point; Apple's projection with a deceleration rate.
  static double project(double velocity, {double decelerationRate = 0.99}) =>
      velocity / 1000 * decelerationRate / (1 - decelerationRate);

  /// Resistance past a boundary: the further past it, the less the content
  /// follows the finger.
  static double rubberBand(double overshoot, double dimension) {
    const c = 0.55;
    return overshoot * dimension * c / (dimension + c * overshoot.abs());
  }

  /// Whether the user asked the system to reduce motion.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// For implicit animations and routes that take a curve: the curve of a
  /// critically damped spring, and how long it takes to settle.
  static const Curve curve = SpringCurve();
  static const Duration duration = Duration(milliseconds: 420);

  /// Bottom sheets rise and fall along the same path on the same spring.
  static const AnimationStyle sheet = AnimationStyle(
    curve: curve,
    duration: duration,
    reverseCurve: curve,
    reverseDuration: Duration(milliseconds: 300),
  );
}

/// The settling curve of a critically damped spring, normalised so that it
/// reaches 1 at t = 1.
class SpringCurve extends Curve {
  const SpringCurve();

  // ωt at which (1 + ωt)·e^(−ωt) falls below 0.1 %.
  static const double _end = 9.23;

  @override
  double transformInternal(double t) {
    final x = _end * t;
    return 1 - (1 + x) * math.exp(-x);
  }
}

/// Shrinks its child slightly the moment a finger touches it and springs
/// back on release, so feedback starts on touch-down rather than on lift.
/// It only watches the pointer; taps are still handled by the child.
class Pressable extends StatefulWidget {
  final Widget child;
  final double pressedScale;
  final bool enabled;

  const Pressable({
    super.key,
    required this.child,
    this.pressedScale = 0.97,
    this.enabled = true,
  });

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scale =
      AnimationController.unbounded(vsync: this, value: 1);
  Offset? _down;

  void _to(double target) {
    if (AppMotion.reduced(context)) {
      _scale.value = 1;
      return;
    }
    // Starts from the on-screen value and keeps its velocity, so a quick
    // tap that is released mid-way reverses smoothly.
    _scale.animateWith(SpringSimulation(
      AppMotion.snappy,
      _scale.value,
      target,
      _scale.velocity,
    ));
  }

  void _release() {
    if (_down == null) return;
    _down = null;
    _to(1);
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Listener(
      onPointerDown: (e) {
        _down = e.position;
        _to(widget.pressedScale);
      },
      // A finger that starts to scroll or swipe is no longer pressing.
      onPointerMove: (e) {
        final down = _down;
        if (down != null && (e.position - down).distance > 10) _release();
      },
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: ScaleTransition(scale: _scale, child: widget.child),
    );
  }
}

/// Fades content out where it meets floating chrome, instead of a hard
/// divider: a short fade at the top and a longer one at the bottom, under
/// the floating buttons.
class ScrollEdgeFade extends StatelessWidget {
  final Widget child;
  final double top;
  final double bottom;

  const ScrollEdgeFade({
    super.key,
    required this.child,
    this.top = 12,
    this.bottom = 96,
  });

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) {
        final h = rect.height <= 0 ? 1.0 : rect.height;
        final t = (top / h).clamp(0.0, 0.5);
        final b = (bottom / h).clamp(0.0, 0.5);
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [
            Color(0x00000000),
            Color(0xFF000000),
            Color(0xFF000000),
            Color(0x33000000),
          ],
          stops: [0, t, 1 - b, 1],
        ).createShader(rect);
      },
      child: child,
    );
  }
}
