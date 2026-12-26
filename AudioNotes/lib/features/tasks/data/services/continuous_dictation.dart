import 'package:flutter/services.dart';

/// What the dictation engine reports while the user speaks.
abstract interface class DictationListener {
  /// The words of the phrase being spoken; each call replaces the previous.
  void onPartial(String text);

  /// A finished phrase. The next partial starts a new one.
  void onSegment(String text);

  /// Loudness from 0 to 10.
  void onLevel(double level);

  /// Everything said has been recognized.
  void onEnd();

  /// The recognizer cannot go on; [code] is Android's SpeechRecognizer error.
  void onUnavailable(int code);
}

/// Dictation from one uninterrupted recording (Android 13+). See
/// ContinuousDictation.kt.
class ContinuousDictation {
  static const _channel = MethodChannel('com.audionotes.audio_notes/dictation');
  static int _lastId = 0;

  int? _id;

  /// Starts listening. False when the phone can't do it: use another way.
  Future<bool> start(List<String> languages, DictationListener listener) async {
    final id = _id = ++_lastId;
    _channel.setMethodCallHandler((call) async {
      final event = call.arguments as Map<Object?, Object?>;
      // Late events of an earlier dictation.
      if (event['id'] != _id) return;
      final value = event['value'];
      switch (call.method) {
        case 'partial':
          listener.onPartial(value! as String);
        case 'segment':
          listener.onSegment(value! as String);
        case 'level':
          listener.onLevel((value! as num).toDouble());
        case 'end':
          listener.onEnd();
        case 'error':
          listener.onUnavailable(value! as int);
      }
    });
    try {
      return await _channel.invokeMethod<bool>(
            'start',
            {'id': id, 'languages': languages},
          ) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Stops the microphone; [DictationListener.onEnd] follows once the last
  /// words are recognized.
  Future<void> stop() => _call('stop');

  Future<void> cancel() {
    _id = null;
    return _call('cancel');
  }

  Future<void> _call(String method) async {
    try {
      await _channel.invokeMethod<void>(method);
    } on PlatformException {
      // Nothing is running.
    } on MissingPluginException {
      // Not Android.
    }
  }
}
