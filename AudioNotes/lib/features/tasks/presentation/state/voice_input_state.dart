import 'package:equatable/equatable.dart';

enum VoiceInputStatus { idle, initializing, listening, done, error }

class VoiceInputState extends Equatable {
  final VoiceInputStatus status;
  final String transcribedText;
  final String? errorMessage;
  final double soundLevel;

  const VoiceInputState({
    this.status = VoiceInputStatus.idle,
    this.transcribedText = '',
    this.errorMessage,
    this.soundLevel = 0.0,
  });

  bool get isListening => status == VoiceInputStatus.listening;
  bool get isIdle => status == VoiceInputStatus.idle;
  bool get isDone => status == VoiceInputStatus.done;
  bool get hasText => transcribedText.trim().isNotEmpty;

  VoiceInputState copyWith({
    VoiceInputStatus? status,
    String? transcribedText,
    String? errorMessage,
    double? soundLevel,
  }) {
    return VoiceInputState(
      status: status ?? this.status,
      transcribedText: transcribedText ?? this.transcribedText,
      errorMessage: errorMessage,
      soundLevel: soundLevel ?? this.soundLevel,
    );
  }

  @override
  List<Object?> get props =>
      [status, transcribedText, errorMessage, soundLevel];
}
