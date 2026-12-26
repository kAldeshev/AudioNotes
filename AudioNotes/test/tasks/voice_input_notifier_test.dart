import 'package:audio_notes/features/tasks/data/services/continuous_dictation.dart';
import 'package:audio_notes/features/tasks/presentation/notifiers/voice_input_notifier.dart';
import 'package:audio_notes/features/tasks/presentation/state/voice_input_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_to_text/speech_to_text.dart';

class _FakeSpeech extends Fake implements SpeechToText {
  int listens = 0;

  @override
  bool get isListening => false;

  @override
  Future<bool> initialize({
    SpeechErrorListener? onError,
    SpeechStatusListener? onStatus,
    dynamic debugLogging = false,
    Duration finalTimeout = SpeechToText.defaultFinalTimeout,
    List<SpeechConfigOption>? options,
  }) async =>
      true;

  @override
  Future<dynamic> listen({
    SpeechResultListener? onResult,
    Duration? listenFor,
    Duration? pauseFor,
    String? localeId,
    SpeechSoundLevelChange? onSoundLevelChange,
    dynamic cancelOnError = false,
    dynamic partialResults = true,
    dynamic onDevice = false,
    ListenMode listenMode = ListenMode.confirmation,
    dynamic sampleRate = 0,
    SpeechListenOptions? listenOptions,
  }) async {
    listens++;
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> cancel() async {}
}

class _FakeDictation implements ContinuousDictation {
  _FakeDictation({this.supported = true});

  final bool supported;
  late DictationListener listener;
  bool stopped = false;

  @override
  Future<bool> start(List<String> languages, DictationListener listener) async {
    this.listener = listener;
    return supported;
  }

  @override
  Future<void> stop() async => stopped = true;

  @override
  Future<void> cancel() async {}
}

void main() {
  late _FakeSpeech speech;
  late _FakeDictation dictation;

  VoiceInputNotifier create({bool supported = true}) {
    speech = _FakeSpeech();
    dictation = _FakeDictation(supported: supported);
    final notifier = VoiceInputNotifier(
      language: 'ru',
      speech: speech,
      dictation: dictation,
    );
    addTearDown(notifier.dispose);
    return notifier;
  }

  test('keeps the words that arrive after Stop', () async {
    final notifier = create();
    await notifier.startListening();
    dictation.listener.onPartial('купить молоко завтра в');

    final stopping = notifier.stopListening();
    await pumpEventQueue();
    expect(dictation.stopped, isTrue);
    expect(notifier.state.status, VoiceInputStatus.finishing);

    dictation.listener
      ..onSegment('купить молоко завтра в 9:00 утра')
      ..onEnd();
    await stopping;
    expect(notifier.state.isDone, isTrue);
    expect(notifier.state.transcribedText, 'купить молоко завтра в 9:00 утра');
  });

  test('joins phrases spoken with pauses, repeated words included', () async {
    final notifier = create();
    await notifier.startListening();
    dictation.listener
      ..onPartial('купить')
      ..onSegment('купить хлеб')
      ..onPartial('хлеб')
      ..onSegment('хлеб чёрный');
    expect(notifier.state.transcribedText, 'купить хлеб хлеб чёрный');
    expect(speech.listens, 0);
  });

  test('falls back to short sessions when the phone cannot', () async {
    final notifier = create(supported: false);
    await notifier.startListening();
    expect(speech.listens, 1);
    expect(notifier.state.isListening, isTrue);
  });

  test('a recognizer that gives up midway keeps the text', () async {
    final notifier = create();
    await notifier.startListening();
    dictation.listener
      ..onSegment('позвонить в банк')
      ..onUnavailable(5);
    await pumpEventQueue();
    expect(speech.listens, 1);
    expect(notifier.state.transcribedText, 'позвонить в банк');
  });

  test('cancelling while finishing does not bring the text back', () async {
    final notifier = create();
    await notifier.startListening();
    dictation.listener.onPartial('лишнее');
    final stopping = notifier.stopListening();
    await pumpEventQueue();
    await notifier.cancelListening();
    dictation.listener.onEnd();
    await stopping.timeout(const Duration(seconds: 8));
    expect(notifier.state.status, VoiceInputStatus.idle);
    expect(notifier.state.transcribedText, isEmpty);
  });
}
