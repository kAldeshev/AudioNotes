import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import 'motion.dart';

/// Swipe left to delete, with the feel of a physical card: it follows the
/// finger 1:1, resists when pulled the wrong way, can be caught mid-flight,
/// and on release keeps the finger's velocity. Whether a release deletes is
/// decided from where the flick would come to rest, not where it let go.
class SwipeToDelete extends StatefulWidget {
  final Widget child;
  final bool enabled;

  /// Asked once the card has slid away; returning false brings it back.
  final Future<bool> Function() confirm;
  final VoidCallback onDeleted;

  /// Corner radius of the red area behind the card.
  final double radius;

  const SwipeToDelete({
    super.key,
    required this.child,
    required this.confirm,
    required this.onDeleted,
    this.enabled = true,
    this.radius = 18,
  });

  @override
  State<SwipeToDelete> createState() => _SwipeToDeleteState();
}

class _SwipeToDeleteState extends State<SwipeToDelete>
    with SingleTickerProviderStateMixin {
  late final AnimationController _x = AnimationController.unbounded(
    vsync: this,
  );

  /// Where the finger has dragged the card, before resistance.
  double _raw = 0;
  double _width = 1;
  bool _busy = false;

  // A pull past this fraction of the width (after projection) deletes.
  static const double _commit = 0.45;

  void _animateTo(double target, double velocity, SpringDescription spring) {
    if (AppMotion.reduced(context)) {
      _x.value = target;
      return;
    }
    _x.animateWith(SpringSimulation(spring, _x.value, target, velocity));
  }

  void _onStart(DragStartDetails _) {
    if (_busy) return;
    // Catch the card wherever it is on screen.
    _x.stop();
    _raw = _x.value;
  }

  void _onUpdate(DragUpdateDetails d) {
    if (_busy) return;
    _raw += d.primaryDelta ?? 0;
    // Free to the left, resisting to the right where there is nothing.
    _x.value = _raw <= 0 ? _raw : AppMotion.rubberBand(_raw, _width);
  }

  Future<void> _onEnd(DragEndDetails d) async {
    if (_busy) return;
    final velocity = d.primaryVelocity ?? 0;
    final rest = _x.value + AppMotion.project(velocity);
    if (rest < -_width * _commit && velocity <= 200) {
      await _delete(velocity);
    } else {
      // A flick that is undone gets a little bounce; a slow drag does not.
      _animateTo(
        0,
        velocity,
        velocity.abs() > 300 ? AppMotion.momentum : AppMotion.standard,
      );
    }
  }

  Future<void> _delete(double velocity) async {
    _busy = true;
    _animateTo(
        -_width, velocity.clamp(-double.infinity, 0), AppMotion.standard);
    final ok = await widget.confirm();
    if (!mounted) return;
    if (ok) {
      widget.onDeleted();
      // If the task is still here a moment later, deleting failed.
      await Future<void>.delayed(const Duration(milliseconds: 800));
      if (!mounted) return;
    }
    _busy = false;
    _raw = 0;
    _animateTo(0, 0, AppMotion.standard);
  }

  @override
  void didUpdateWidget(SwipeToDelete old) {
    super.didUpdateWidget(old);
    if (!widget.enabled && old.enabled && !_busy) {
      _animateTo(0, 0, AppMotion.standard);
    }
  }

  @override
  void dispose() {
    _x.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        _width = constraints.maxWidth.isFinite ? constraints.maxWidth : 400;
        return GestureDetector(
          onHorizontalDragStart: widget.enabled ? _onStart : null,
          onHorizontalDragUpdate: widget.enabled ? _onUpdate : null,
          onHorizontalDragEnd: widget.enabled ? _onEnd : null,
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _x,
                  builder: (context, _) {
                    final pulled = (-_x.value).clamp(0.0, _width);
                    if (pulled <= 0) return const SizedBox.shrink();
                    // The icon grows toward the finger and turns solid
                    // once a release would delete.
                    final reveal = (pulled / 72).clamp(0.0, 1.0);
                    final armed = pulled > _width * _commit;
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        color: armed ? scheme.error : scheme.errorContainer,
                        borderRadius: BorderRadius.circular(widget.radius),
                      ),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 24),
                          child: Opacity(
                            opacity: reveal,
                            child: Transform.scale(
                              scale: 0.6 + 0.4 * reveal,
                              child: Icon(
                                Icons.delete_outline_rounded,
                                color: armed ? scheme.onError : scheme.error,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              AnimatedBuilder(
                animation: _x,
                builder: (context, child) => Transform.translate(
                  offset: Offset(_x.value, 0),
                  child: child,
                ),
                child: widget.child,
              ),
            ],
          ),
        );
      },
    );
  }
}
