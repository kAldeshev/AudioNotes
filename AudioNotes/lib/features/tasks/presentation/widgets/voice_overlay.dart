import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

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

    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 40,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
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
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                WaveformVisualizer(
                  soundLevel: voiceState.soundLevel,
                  isActive: voiceState.isListening,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 24),
                _TranscriptBox(
                  text: voiceState.transcribedText,
                  theme: theme,
                ),
                const SizedBox(height: 16),
                const VoiceHints(),
                const SizedBox(height: 20),
                _ActionRow(
                  voiceState: voiceState,
                  onStop: () =>
                      ref.read(voiceInputProvider.notifier).stopListening(),
                  onConfirm: () => _confirmTask(voiceState.transcribedText),
                  onCancel: _cancel,
                  theme: theme,
                ),
              ],
            ),
          ),
        ),
      ),
    )
        .animate()
        .slideY(begin: 0.3, duration: 300.ms, curve: Curves.easeOutCubic);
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
          'Initializing…',
          theme.colorScheme.secondary,
        ),
      VoiceInputStatus.listening => (
          Icons.mic_rounded,
          'Listening…',
          theme.colorScheme.primary,
        ),
      VoiceInputStatus.done => (
          Icons.check_circle_rounded,
          'Done',
          theme.colorScheme.tertiary,
        ),
      VoiceInputStatus.error => (
          Icons.error_outline_rounded,
          'Error',
          theme.colorScheme.error,
        ),
      VoiceInputStatus.idle => (
          Icons.mic_none_rounded,
          'Tap mic to start',
          theme.colorScheme.outline,
        ),
    };

    final seconds = elapsed.inSeconds.clamp(0, 60);
    final minutesText = (seconds ~/ 60).toString().padLeft(2, '0');
    final secondsText = (seconds % 60).toString().padLeft(2, '0');

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            if (status == VoiceInputStatus.listening) ...[
              const SizedBox(width: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  '$minutesText:$secondsText / 01:00',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ],
        ),
        if (status == VoiceInputStatus.listening) ...[
          const SizedBox(height: 8),
          Text(
            'Short pauses resume automatically. Recording stops after one minute.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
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
      duration: const Duration(milliseconds: 200),
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 80, maxHeight: 200),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: text.isEmpty
          ? Center(
              child: Text(
                'Your words will appear here…',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                  fontStyle: FontStyle.italic,
                ),
              ),
            )
          : SingleChildScrollView(
              child: Text(
                text,
                style: GoogleFonts.inter(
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
            label: const Text('Cancel'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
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
                  label: const Text('Stop'),
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.error,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                )
              : FilledButton.icon(
                  onPressed: voiceState.hasText ? onConfirm : null,
                  icon: const Icon(Icons.add_task_rounded),
                  label: const Text('Add Task'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}
