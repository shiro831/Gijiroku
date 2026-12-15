import 'dart:async';

import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'browser_speech.dart';

/// Android 等: speech_to_text を連続再開して擬似ストリーミング認識
class BrowserSpeech extends BrowserSpeechBase {
  final SpeechToText _stt = SpeechToText();
  bool _running = false;
  bool _ready = false;
  String _lang = 'ja-JP';
  bool _supported = true;

  @override
  bool get isSupported => _supported;

  /// Android ではネイティブ認識と録音のマイク同時使用ができない
  @override
  bool get canShareMic => false;

  @override
  Future<bool> start(String lang) async {
    _lang = lang;
    if (!_ready) {
      _ready = await _stt.initialize(
        onError: (e) {
          final code = e.errorMsg;
          if (code == 'error_no_match' || code == 'error_speech_timeout') {
            return;
          }
          final fatal =
              code == 'error_permission' ||
              code == 'error_insufficient_permissions';
          if (fatal) _running = false;
          onError?.call('音声認識エラー: $code', fatal);
        },
        onStatus: (s) {
          if ((s == 'done' || s == 'notListening') && _running) {
            Future.delayed(const Duration(milliseconds: 200), _listen);
          }
        },
      );
      if (!_ready) {
        _supported = false;
        onError?.call('この端末では音声認識が利用できません', true);
        return false;
      }
    }
    _running = true;
    _listen();
    return true;
  }

  void _listen() {
    if (!_running || _stt.isListening) return;
    _stt.listen(
      onResult: _onResult,
      onSoundLevelChange: (l) {
        onLevel?.call(((l + 2) / 12).clamp(0.0, 1.0));
      },
      listenOptions: SpeechListenOptions(
        localeId: _lang.replaceAll('-', '_'),
        listenFor: const Duration(minutes: 5),
        pauseFor: const Duration(seconds: 6),
        partialResults: true,
        listenMode: ListenMode.dictation,
        cancelOnError: false,
      ),
    );
  }

  void _onResult(SpeechRecognitionResult r) {
    final t = r.recognizedWords.trim();
    if (r.finalResult) {
      onInterim?.call('');
      if (t.isNotEmpty) onFinal?.call(t);
    } else {
      onInterim?.call(t);
    }
  }

  @override
  Future<void> stop() async {
    _running = false;
    try {
      await _stt.stop();
    } catch (_) {}
  }
}
