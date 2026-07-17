import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../../core/constants/app_constants.dart';
import '../state/voice_input_state.dart';

class VoiceInputNotifier extends StateNotifier<VoiceInputState> {
  final SpeechToText _speech;

  VoiceInputNotifier()
      : _speech = SpeechToText(),
        super(const VoiceInputState());

  Future<void> startListening() async {
    state = state.copyWith(
      status: VoiceInputStatus.initializing,
      transcribedText: '',
      soundLevel: 0.0,
    );

    final available = await _speech.initialize(
      onError: (error) {
        state = state.copyWith(
          status: VoiceInputStatus.error,
          errorMessage: _friendlyError(error.errorMsg),
        );
      },
      onStatus: (status) {
        if ((status == 'done' || status == 'notListening') &&
            state.status == VoiceInputStatus.listening) {
          state = state.copyWith(status: VoiceInputStatus.done);
        }
      },
    );

    if (!available) {
      state = state.copyWith(
        status: VoiceInputStatus.error,
        errorMessage: 'Speech recognition is not available on this device.',
      );
      return;
    }

    await _speech.listen(
      onResult: _onResult,
      onSoundLevelChange: (level) {
        state = state.copyWith(soundLevel: level.clamp(0.0, 10.0));
      },
      listenOptions: SpeechListenOptions(
        listenFor: AppConstants.listenTimeout,
        pauseFor: AppConstants.pauseTimeout,
        localeId: AppConstants.defaultLocale,
      ),
    );

    state = state.copyWith(status: VoiceInputStatus.listening);
  }

  Future<void> stopListening() async {
    await _speech.stop();
    state = state.copyWith(status: VoiceInputStatus.done, soundLevel: 0.0);
  }

  Future<void> cancelListening() async {
    await _speech.cancel();
    reset();
  }

  void reset() {
    state = const VoiceInputState();
  }

  void _onResult(SpeechRecognitionResult result) {
    state = state.copyWith(transcribedText: result.recognizedWords);
  }

  String _friendlyError(String raw) {
    if (raw.contains('network')) {
      return 'No internet. Offline recognition may be limited.';
    }
    if (raw.contains('permission')) return 'Microphone permission denied.';
    return 'Could not recognize speech. Please try again.';
  }

  @override
  void dispose() {
    _speech.cancel();
    super.dispose();
  }
}
