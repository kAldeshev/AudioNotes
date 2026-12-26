import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/motion.dart';
import '../../../../core/design/tokens.dart';
import '../../../../core/l10n/l10n.dart';
import '../providers/providers.dart';
import '../state/voice_input_state.dart';
import 'voice_hints.dart';
import 'waveform_visualizer.dart';

class VoiceOverlay extends ConsumerStatefulWidget {
  final void Function(String text) onTaskCreated;

  const VoiceOverlay({super.key, required this.onTaskCreated});

  @override
  ConsumerState<VoiceOverlay> createState() => _VoiceOverlayState();
}

class _VoiceOverlayState extends ConsumerState<VoiceOverlay> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(voiceInputProvider.notifier).startListening();
    });
  }

  void _confirmTask(String text) {
    widget.onTaskCreated(text);
    Navigator.of(context).pop();
  }

  void _cancel() {
    ref.read(voiceInputProvider.notifier).cancelListening();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final voiceState = ref.watch(voiceInputProvider);
    final theme = Theme.of(context);

    ref.listen<VoiceInputState>(voiceInputProvider, (prev, next) {
      if (next.isDone && next.hasText && mounted) {
        _confirmTask(next.transcribedText);
      }
    });

    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius:
          const BorderRadius.vertical(top: Radius.circular(Radii.sheet)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: ScrollEdgeFade(
                top: 0,
                bottom: 16,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    Space.lg,
                    Space.xl,
                    Space.lg,
                    Space.xs,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _StatusHeader(status: voiceState.status),
                      if (voiceState.errorMessage != null) ...[
                        const SizedBox(height: Space.xs),
                        Text(
                          voiceState.errorMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: scheme.error),
                        ),
                      ],
                      const SizedBox(height: Space.md),
                      _TimerDisc(
                        elapsed: voiceState.elapsed,
                        level: voiceState.soundLevel,
                        active: voiceState.isListening,
                      ),
                      const SizedBox(height: Space.xs),
                      WaveformVisualizer(
                        soundLevel: voiceState.soundLevel,
                        isActive: voiceState.isListening,
                        color: scheme.primary,
                      ),
                      const SizedBox(height: Space.md),
                      _TranscriptBox(text: voiceState.transcribedText),
                      const SizedBox(height: Space.md),
                      const VoiceHints(),
                    ],
                  ),
                ),
              ),
            ),
            // Stays put while the text above scrolls.
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.lg,
                Space.xs,
                Space.lg,
                Space.md,
              ),
              child: _ActionRow(
                voiceState: voiceState,
                onStop: () =>
                    ref.read(voiceInputProvider.notifier).stopListening(),
                onConfirm: () => _confirmTask(voiceState.transcribedText),
                onCancel: _cancel,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The elapsed time on a blue disc, with a halo that grows with the voice.
class _TimerDisc extends StatelessWidget {
  const _TimerDisc({
    required this.elapsed,
    required this.level,
    required this.active,
  });

  final Duration elapsed;
  final double level;
  final bool active;

  static const double _size = 116;
  static const double _haloSize = 160;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final seconds = elapsed.inSeconds.clamp(0, 60);
    final text = '${(seconds ~/ 60).toString().padLeft(2, '0')}:'
        '${(seconds % 60).toString().padLeft(2, '0')}';
    // Just behind the disc at rest, all the way out when loud.
    const rest = _size / _haloSize;
    final halo = active && !AppMotion.reduced(context)
        ? rest + (level / 10).clamp(0.0, 1.0) * (1 - rest)
        : rest;
    return SizedBox.square(
      dimension: _haloSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedScale(
            scale: halo,
            duration: const Duration(milliseconds: 180),
            curve: AppMotion.curve,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.primary.withValues(alpha: 0.18),
              ),
              child: const SizedBox.expand(),
            ),
          ),
          Container(
            width: _size,
            height: _size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: scheme.primary,
            ),
            child: Text(
              text,
              style: TextStyle(
                color: scheme.onPrimary,
                fontSize: 32,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.6,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusHeader extends StatelessWidget {
  final VoiceInputStatus status;

  const _StatusHeader({required this.status});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, label, color) = switch (status) {
      VoiceInputStatus.initializing => (
          Icons.hourglass_top_rounded,
          tr('Initializing…'),
          theme.colorScheme.secondary,
        ),
      VoiceInputStatus.listening => (
          Icons.mic_rounded,
          tr('Listening…'),
          theme.colorScheme.primary,
        ),
      VoiceInputStatus.finishing => (
          Icons.hourglass_bottom_rounded,
          tr('Recognizing the last words…'),
          theme.colorScheme.primary,
        ),
      VoiceInputStatus.done => (
          Icons.check_circle_rounded,
          tr('Done'),
          theme.colorScheme.tertiary,
        ),
      VoiceInputStatus.error => (
          Icons.error_outline_rounded,
          tr('Error'),
          theme.colorScheme.error,
        ),
      VoiceInputStatus.idle => (
          Icons.mic_none_rounded,
          tr('Tap mic to start'),
          theme.colorScheme.outline,
        ),
    };

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 17,
                letterSpacing: -0.2,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
        if (status == VoiceInputStatus.listening) ...[
          const SizedBox(height: 8),
          Text(
            tr('Short pauses resume automatically. Recording stops after one minute.'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.35,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _TranscriptBox extends StatelessWidget {
  final String text;

  const _TranscriptBox({required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedContainer(
      duration: AppMotion.duration,
      curve: AppMotion.curve,
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 80, maxHeight: 200),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      child: text.isEmpty
          ? Center(
              heightFactor: 1,
              child: Text(
                tr('Your words will appear here…'),
                style: TextStyle(
                  fontSize: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          : SingleChildScrollView(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 16,
                  height: 1.5,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final VoiceInputState voiceState;
  final VoidCallback onStop;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  const _ActionRow({
    required this.voiceState,
    required this.onStop,
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final listening = voiceState.isListening;
    return Row(
      children: [
        // Cancel
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onCancel,
            icon: const Icon(Icons.close_rounded),
            label: Text(tr('Cancel')),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
        const SizedBox(width: 12),
        // Main action
        Expanded(
          flex: 2,
          child: FilledButton.icon(
            onPressed: listening
                ? onStop
                : (voiceState.hasText && !voiceState.isFinishing
                    ? onConfirm
                    : null),
            icon: Icon(
              listening ? Icons.stop_rounded : Icons.add_task_rounded,
            ),
            label: Text(listening ? tr('Stop') : tr('Add Task')),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
      ],
    );
  }
}
