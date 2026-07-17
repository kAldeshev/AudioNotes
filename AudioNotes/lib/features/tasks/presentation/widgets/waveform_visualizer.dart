import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Animated waveform that reacts to the microphone sound level.
class WaveformVisualizer extends StatefulWidget {
  final double soundLevel; // 0.0 – 10.0
  final bool isActive;
  final Color color;

  const WaveformVisualizer({
    super.key,
    required this.soundLevel,
    required this.isActive,
    required this.color,
  });

  @override
  State<WaveformVisualizer> createState() => _WaveformVisualizerState();
}

class _WaveformVisualizerState extends State<WaveformVisualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  static const int _barCount = 20;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return SizedBox(
          height: 60,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(_barCount, (i) {
              final phase = (_controller.value + i / _barCount) % 1.0;
              final base = widget.isActive ? widget.soundLevel / 10.0 : 0.15;
              final sineHeight = math.sin(phase * math.pi * 2);
              final height =
                  math.max(4.0, (base + sineHeight * base * 0.5) * 50);

              return AnimatedContainer(
                duration: const Duration(milliseconds: 80),
                width: 3,
                height: height,
                decoration: BoxDecoration(
                  color: widget.color.withValues(
                    alpha: widget.isActive ? 0.8 : 0.3,
                  ),
                  borderRadius: BorderRadius.circular(2),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}
