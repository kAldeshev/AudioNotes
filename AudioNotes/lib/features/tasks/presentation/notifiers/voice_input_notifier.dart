import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/l10n/l10n.dart';
import '../state/voice_input_state.dart';

/// The recognizer locale for a voice language setting. "Automatic" lists
/// both languages, starting with the app's own; the recognizer then detects
/// and switches between them while the user speaks (Android 14+).
String speechLocaleFor(String? setting) {
  switch (setting) {
    case 'ru':
      return 'ru-RU';
    case 'en':
      return 'en-US';
    default:
      return L10n.current == AppLocale.en ? 'en-US|ru-RU' : 'ru-RU|en-US';
  }
}

class VoiceInputNotifier extends StateNotifier<VoiceInputState> {
  static const _restartDelay = Duration(milliseconds: 1000);

  final SpeechToText _speech;
  final List<String> _completedSegments = [];
  Stopwatch _stopwatch = Stopwatch();
  Timer? _durationTimer;
  Timer? _restartTimer;
  Timer? _sessionRotationTimer;
  String _currentSegment = '';
  String _localeId = 'ru-RU';
  bool _stopRequested = false;
  bool _disposed = false;

  VoiceInputNotifier()
      : _speech = SpeechToText(),
        super(const VoiceInputState());

  Future<void> startListening() async {
    _cancelTimers();
    _completedSegments.clear();
    _currentSegment = '';
    _stopRequested = false;
    _stopwatch = Stopwatch();
    final prefs = await SharedPreferences.getInstance();
    _localeId = speechLocaleFor(prefs.getString(AppConstants.voiceLanguageKey));
    state = const VoiceInputState(status: VoiceInputStatus.initializing);

    final available = await _speech.initialize(
      onError: (error) {
        if (_isRecoverableRecognitionError(error.errorMsg)) {
          // Device speech services often terminate their native session early.
          // Preserve recognized words and start another segment.
          _scheduleRecognitionRestart();
          return;
        }
        _handleError(error.errorMsg);
      },
      onStatus: _handleStatus,
    );

    if (_disposed) return;
    if (!available) {
      state = state.copyWith(
        status: VoiceInputStatus.error,
        errorMessage: tr('Speech recognition is not available on this device.'),
      );
      return;
    }

    _stopwatch.start();
    state = state.copyWith(status: VoiceInputStatus.listening);
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final elapsed = _stopwatch.elapsed;
      state = state.copyWith(
        elapsed: elapsed < AppConstants.maxRecordingDuration
            ? elapsed
            : AppConstants.maxRecordingDuration,
      );
      if (elapsed >= AppConstants.maxRecordingDuration) {
        unawaited(stopListening());
      }
    });

    await _startRecognitionSession();
  }

  Future<void> _startRecognitionSession() async {
    if (_disposed ||
        _stopRequested ||
        !state.isListening ||
        !_stopwatch.isRunning) {
      return;
    }

    final remaining = AppConstants.maxRecordingDuration - _stopwatch.elapsed;
    if (remaining <= Duration.zero) {
      await stopListening();
      return;
    }

    // Android may deliver done/error callbacks out of order while rotating
    // recognition sessions. Commit partial text before opening the next session
    // so a restart cannot erase the previous segment.
    _commitCurrentSegment();
    try {
      await _speech.listen(
        onResult: _onResult,
        onSoundLevelChange: (level) {
          if (!_disposed && state.isListening) {
            state = state.copyWith(soundLevel: level.clamp(0.0, 10.0));
          }
        },
        listenOptions: SpeechListenOptions(
          listenFor: remaining < AppConstants.listenTimeout
              ? remaining
              : AppConstants.listenTimeout,
          pauseFor: AppConstants.pauseTimeout,
          localeId: _localeId,
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
        ),
      );
      // Several Android speech services cap one recognition session at about
      // 15–20 seconds. Rotate early so an ongoing one-minute dictation survives
      // that native limit instead of losing the rest of the utterance.
      _sessionRotationTimer?.cancel();
      _sessionRotationTimer = Timer(
        const Duration(seconds: 12),
        () => unawaited(_rotateRecognitionSession()),
      );
    } catch (error) {
      _handleError(error.toString());
    }
  }

  void _handleStatus(String status) {
    if (status != 'done' && status != 'notListening') return;
    _scheduleRecognitionRestart();
  }

  Future<void> _rotateRecognitionSession() async {
    if (_disposed || _stopRequested || !state.isListening) return;
    try {
      if (_speech.isListening) await _speech.stop();
    } catch (_) {
      // The platform may have closed the session between the check and stop.
    }
    _scheduleRecognitionRestart();
  }

  void _scheduleRecognitionRestart() {
    if (_disposed ||
        _stopRequested ||
        !state.isListening ||
        (_restartTimer?.isActive ?? false)) {
      return;
    }

    _sessionRotationTimer?.cancel();
    _restartTimer = Timer(_restartDelay, () {
      if (_disposed || _stopRequested || !state.isListening) return;

      // Android may report the end of a session before its native recognizer
      // has fully released the microphone. Wait for it before starting again.
      if (_speech.isListening) {
        _scheduleRecognitionRestart();
        return;
      }

      _commitCurrentSegment();
      if (_stopwatch.elapsed >= AppConstants.maxRecordingDuration) {
        unawaited(stopListening());
        return;
      }

      unawaited(_startRecognitionSession());
    });
  }

  Future<void> stopListening() async {
    if (!state.isListening || _stopRequested) return;

    _stopRequested = true;
    _restartTimer?.cancel();
    _sessionRotationTimer?.cancel();
    await _speech.stop();
    _finishListening();
  }

  Future<void> cancelListening() async {
    _stopRequested = true;
    _cancelTimers();
    _stopwatch.stop();
    await _speech.cancel();
    reset();
  }

  void reset() {
    _cancelTimers();
    _stopwatch.stop();
    _completedSegments.clear();
    _currentSegment = '';
    _stopRequested = false;
    state = const VoiceInputState();
  }

  void _onResult(SpeechRecognitionResult result) {
    if (_disposed || !state.isListening) return;

    final recognizedWords = result.recognizedWords.trim();
    if (recognizedWords.isEmpty) return;

    // Some recognizers (Samsung's among them) start a new utterance inside
    // the same session and send only its words. Keep the earlier ones.
    if (_startsNewUtterance(_currentSegment, recognizedWords)) {
      _completedSegments.add(_currentSegment.trim());
    }
    _currentSegment = recognizedWords;
    state = state.copyWith(
      transcribedText: _combinedText,
      elapsed: _stopwatch.elapsed < AppConstants.maxRecordingDuration
          ? _stopwatch.elapsed
          : AppConstants.maxRecordingDuration,
    );
  }

  /// True when [next] doesn't revise [current] but replaces it with
  /// something unrelated and shorter: a fresh utterance, not a correction.
  static bool _startsNewUtterance(String current, String next) {
    final cur = current.trim().toLowerCase();
    final nxt = next.trim().toLowerCase();
    if (cur.isEmpty || nxt.length >= cur.length) return false;
    final curFirst = cur.split(RegExp(r'\s+')).first;
    final nxtFirst = nxt.split(RegExp(r'\s+')).first;
    return curFirst != nxtFirst && !cur.contains(nxt);
  }

  void _commitCurrentSegment() {
    final segment = _currentSegment.trim();
    if (segment.isNotEmpty) _completedSegments.add(segment);
    _currentSegment = '';
    state = state.copyWith(transcribedText: _combinedText);
  }

  String get _combinedText => [
        ..._completedSegments,
        if (_currentSegment.trim().isNotEmpty) _currentSegment.trim(),
      ].join(' ').trim();

  bool _isRecoverableRecognitionError(String raw) {
    final message = raw.toLowerCase();
    // Keep the overall dictation alive across transient/vendor-specific native
    // recognizer errors. Permission and missing-service errors need user action.
    return !message.contains('permission') &&
        !message.contains('recognizer_not_found') &&
        !message.contains('recognition service unavailable') &&
        !message.contains('insufficient_permissions');
  }

  void _handleError(String raw) {
    if (_disposed || _stopRequested) return;

    _commitCurrentSegment();
    _stopwatch.stop();
    _cancelTimers();
    state = state.copyWith(
      status: VoiceInputStatus.error,
      errorMessage: _friendlyError(raw),
      transcribedText: _combinedText,
      soundLevel: 0.0,
    );
  }

  void _finishListening() {
    _cancelTimers();
    _commitCurrentSegment();
    _stopwatch.stop();
    final elapsed = _stopwatch.elapsed;
    state = state.copyWith(
      status: VoiceInputStatus.done,
      transcribedText: _combinedText,
      soundLevel: 0.0,
      elapsed: elapsed < AppConstants.maxRecordingDuration
          ? elapsed
          : AppConstants.maxRecordingDuration,
    );
  }

  void _cancelTimers() {
    _durationTimer?.cancel();
    _restartTimer?.cancel();
    _sessionRotationTimer?.cancel();
    _durationTimer = null;
    _restartTimer = null;
    _sessionRotationTimer = null;
  }

  String _friendlyError(String raw) {
    if (raw.contains('network')) {
      return tr('No internet. Offline recognition may be limited.');
    }
    if (raw.contains('permission')) return 'Microphone permission denied.';
    return tr('Could not recognize speech. Please try again.');
  }

  @override
  void dispose() {
    _disposed = true;
    _stopRequested = true;
    _cancelTimers();
    _stopwatch.stop();
    unawaited(_speech.cancel());
    super.dispose();
  }
}
