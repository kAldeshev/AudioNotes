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

    // Everything on the gradient reads in white.
    final onGlass = theme.copyWith(
      colorScheme: theme.colorScheme.copyWith(
        primary: Colors.white,
        onPrimary: context.palette.gradientEnd,
        onSurface: Colors.white,
        onSurfaceVariant: Colors.white.withValues(alpha: 0.78),
        outline: Colors.white.withValues(alpha: 0.6),
        outlineVariant: Colors.white.withValues(alpha: 0.3),
        tertiary: Colors.white,
        secondary: Colors.white,
        surfaceContainerHigh: Colors.white.withValues(alpha: 0.16),
        error: const Color(0xFFFFD2CC),
      ),
    );

    return Container(
      margin: const EdgeInsets.all(Space.md),
      decoration: BoxDecoration(
        gradient: context.palette.gradient,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 48,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Theme(
        data: onGlass,
        child: Builder(
          builder: (context) {
            final theme = Theme.of(context);
            return SafeArea(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _StatusHeader(
                        status: voiceState.status,
                        elapsed: voiceState.elapsed,
                        theme: theme,
                      ),
                      if (voiceState.errorMessage != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          voiceState.errorMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      _TimerRing(
                        elapsed: voiceState.elapsed,
                        level: voiceState.soundLevel,
                        active: voiceState.isListening,
                      ),
                      const SizedBox(height: 16),
                      WaveformVisualizer(
                        soundLevel: voiceState.soundLevel,
                        isActive: voiceState.isListening,
                        color: Colors.white,
                      ),
                      const SizedBox(height: 16),
                      _TranscriptBox(
                        text: voiceState.transcribedText,
                        theme: theme,
                      ),
                      const SizedBox(height: 16),
                      const VoiceHints(),
                      const SizedBox(height: 20),
                      _ActionRow(
                        voiceState: voiceState,
                        onStop: () => ref
                            .read(voiceInputProvider.notifier)
                            .stopListening(),
                        onConfirm: () =>
                            _confirmTask(voiceState.transcribedText),
                        onCancel: _cancel,
                        theme: theme,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A white ring with the elapsed time inside and a warm wave at the bottom
/// that rises with the voice.
class _TimerRing extends StatelessWidget {
  const _TimerRing({
    required this.elapsed,
    required this.level,
    required this.active,
  });

  final Duration elapsed;
  final double level;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final seconds = elapsed.inSeconds.clamp(0, 60);
    final text = '${(seconds ~/ 60).toString().padLeft(2, '0')}:'
        '${(seconds % 60).toString().padLeft(2, '0')}';
    // 0.18 at rest, up to 0.5 when loud.
    final fill = active ? 0.18 + (level / 10).clamp(0.0, 1.0) * 0.32 : 0.12;
    return SizedBox.square(
      dimension: 168,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ClipOval(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: fill),
                duration: const Duration(milliseconds: 180),
                curve: AppMotion.curve,
                builder: (context, f, _) => Container(
                  height: 168 * f,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        context.palette.voice.withValues(alpha: 0.55),
                        context.palette.voice.withValues(alpha: 0.9),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
            ),
          ),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 40,
              fontWeight: FontWeight.w300,
              letterSpacing: -1,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusHeader extends StatelessWidget {
  final VoiceInputStatus status;
  final Duration elapsed;
  final ThemeData theme;

  const _StatusHeader({
    required this.status,
    required this.elapsed,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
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
  final ThemeData theme;

  const _TranscriptBox({required this.text, required this.theme});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AppMotion.duration,
      curve: AppMotion.curve,
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 80, maxHeight: 200),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(18),
      ),
      child: text.isEmpty
          ? Center(
              child: Text(
                tr('Your words will appear here…'),
                style: TextStyle(
                  fontSize: 14,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                  fontStyle: FontStyle.italic,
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
  final ThemeData theme;

  const _ActionRow({
    required this.voiceState,
    required this.onStop,
    required this.onConfirm,
    required this.onCancel,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Cancel
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onCancel,
            icon: const Icon(Icons.close_rounded),
            label: Text(tr('Cancel')),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white70, width: 1.5),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
        const SizedBox(width: 12),
        // Main action
        Expanded(
          flex: 2,
          child: voiceState.isListening
              ? FilledButton.icon(
                  onPressed: onStop,
                  icon: const Icon(Icons.stop_rounded),
                  label: Text(tr('Stop')),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: context.palette.gradientEnd,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                )
              : FilledButton.icon(
                  onPressed: voiceState.hasText ? onConfirm : null,
                  icon: const Icon(Icons.add_task_rounded),
                  label: Text(tr('Add Task')),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
        ),
      ],
    );
  }
}
