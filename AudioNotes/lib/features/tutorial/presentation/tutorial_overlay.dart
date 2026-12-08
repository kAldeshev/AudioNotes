import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/l10n/l10n.dart';

/// One stop of a guided tour: what to highlight and what to say about it.
class TutorialStep {
  const TutorialStep({
    required this.target,
    required this.title,
    required this.text,
    this.gesture,
  });

  final GlobalKey target;
  final String title;
  final String text;

  /// How to use the highlighted control, e.g. "Tap" or "Press and hold".
  /// Defaults to "Tap".
  final String? gesture;
}

/// Shows [steps] one by one over the current screen. Steps whose target is
/// not on screen are left out. Completes with false if the user skipped.
Future<bool> showTutorial(
    BuildContext context, List<TutorialStep> steps) async {
  final present = steps.where((s) => s.target.currentContext != null).toList();
  if (present.isEmpty) return true;
  final finished = await Navigator.of(context).push<bool>(
    PageRouteBuilder(
      opaque: false,
      pageBuilder: (_, __, ___) => _TutorialPage(steps: present),
      transitionsBuilder: (_, animation, __, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
  return finished ?? false;
}

class _TutorialPage extends StatefulWidget {
  const _TutorialPage({required this.steps});

  final List<TutorialStep> steps;

  @override
  State<_TutorialPage> createState() => _TutorialPageState();
}

class _TutorialPageState extends State<_TutorialPage> {
  int _index = 0;
  Rect? _hole;

  @override
  void initState() {
    super.initState();
    _show(0);
  }

  Future<void> _show(int index) async {
    setState(() {
      _index = index;
      _hole = null;
    });
    final target = widget.steps[index].target.currentContext;
    if (target != null) {
      await Scrollable.ensureVisible(
        target,
        alignment: 0.4,
        duration: const Duration(milliseconds: 250),
      );
    }
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || _index != index) return;
    final box = widget.steps[index].target.currentContext?.findRenderObject();
    setState(() {
      _hole = box is RenderBox && box.hasSize
          ? (box.localToGlobal(Offset.zero) & box.size).inflate(6)
          : null;
    });
  }

  bool get _isLast => _index == widget.steps.length - 1;

  void _next() => _isLast ? Navigator.pop(context, true) : _show(_index + 1);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final step = widget.steps[_index];
    final size = MediaQuery.sizeOf(context);
    final hole = _hole;
    // The card goes on the side of the screen with more room.
    final cardBelow = hole == null || hole.center.dy < size.height / 2;

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                if (hole != null && hole.contains(d.globalPosition)) _next();
              },
              child: CustomPaint(
                painter: _ScrimPainter(
                  hole,
                  Colors.black.withValues(alpha: 0.72),
                ),
              ),
            ),
          ),
          if (hole != null)
            Positioned.fromRect(
              rect: hole,
              child: IgnorePointer(
                child: _Ring(
                  key: ValueKey(_index),
                  color: theme.colorScheme.primary,
                  // Pulses unless the system asks for less motion.
                  pulse: !MediaQuery.disableAnimationsOf(context),
                ),
              ),
            ),
          Positioned(
            left: 16,
            right: 16,
            top: cardBelow ? (hole?.bottom ?? size.height / 3) + 16 : null,
            bottom: cardBelow ? null : size.height - hole.top + 16,
            child: _StepCard(
              key: ValueKey(_index),
              step: step,
              position: '${_index + 1} / ${widget.steps.length}',
              isLast: _isLast,
              onNext: _next,
              onBack: _index == 0 ? null : () => _show(_index - 1),
              onSkip: () => Navigator.pop(context, false),
            ),
          ),
        ],
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({super.key, required this.color, required this.pulse});

  final Color color;
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    final ring = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color, width: 2.5),
      ),
    );
    if (!pulse) return ring;
    return ring
        .animate(onPlay: (c) => c.repeat(reverse: true))
        .scaleXY(begin: 1, end: 1.06, duration: 700.ms);
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    super.key,
    required this.step,
    required this.position,
    required this.isLast,
    required this.onNext,
    required this.onBack,
    required this.onSkip,
  });

  final TutorialStep step;
  final String position;
  final bool isLast;
  final VoidCallback onNext;
  final VoidCallback? onBack;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      child: Card(
        elevation: 6,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.touch_app_rounded,
                      size: 18, color: theme.colorScheme.primary),
                  const SizedBox(width: 6),
                  Text(
                    step.gesture ?? tr('Tap'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    position,
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                step.title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                step.text,
                style: const TextStyle(fontSize: 14, height: 1.4),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  TextButton(onPressed: onSkip, child: Text(tr('Skip tour'))),
                  const Spacer(),
                  if (onBack != null)
                    TextButton(onPressed: onBack, child: Text(tr('Back'))),
                  const SizedBox(width: 4),
                  FilledButton(
                    onPressed: onNext,
                    child: Text(isLast ? tr('Got it') : tr('Next')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(duration: 200.ms).slideY(begin: 0.05);
  }
}

/// Darkens the screen except for the highlighted control.
class _ScrimPainter extends CustomPainter {
  const _ScrimPainter(this.hole, this.color);

  final Rect? hole;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scrim = Path()..addRect(Offset.zero & size);
    final h = hole;
    canvas.drawPath(
      h == null
          ? scrim
          : Path.combine(
              PathOperation.difference,
              scrim,
              Path()
                ..addRRect(
                    RRect.fromRectAndRadius(h, const Radius.circular(16))),
            ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_ScrimPainter old) =>
      old.hole != hole || old.color != color;
}
