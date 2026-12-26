import 'package:equatable/equatable.dart';

enum VoiceInputStatus {
  idle,
  initializing,
  listening,

  /// The microphone is off, the last words are still being recognized.
  finishing,
  done,
  error,
}

class VoiceInputState extends Equatable {
  final VoiceInputStatus status;
  final String transcribedText;
  final String? errorMessage;
  final double soundLevel;
  final Duration elapsed;

  const VoiceInputState({
    this.status = VoiceInputStatus.idle,
    this.transcribedText = '',
    this.errorMessage,
    this.soundLevel = 0.0,
    this.elapsed = Duration.zero,
  });

  bool get isListening => status == VoiceInputStatus.listening;
  bool get isFinishing => status == VoiceInputStatus.finishing;
  bool get isIdle => status == VoiceInputStatus.idle;
  bool get isDone => status == VoiceInputStatus.done;
  bool get hasText => transcribedText.trim().isNotEmpty;

  VoiceInputState copyWith({
    VoiceInputStatus? status,
    String? transcribedText,
    String? errorMessage,
    double? soundLevel,
    Duration? elapsed,
  }) {
    return VoiceInputState(
      status: status ?? this.status,
      transcribedText: transcribedText ?? this.transcribedText,
      errorMessage: errorMessage,
      soundLevel: soundLevel ?? this.soundLevel,
      elapsed: elapsed ?? this.elapsed,
    );
  }

  @override
  List<Object?> get props =>
      [status, transcribedText, errorMessage, soundLevel, elapsed];
}
