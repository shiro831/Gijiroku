/// 即時音声認識の抽象（Web: Web Speech API / Android: speech_to_text）
library;

export 'browser_speech_stub.dart'
    if (dart.library.js_interop) 'browser_speech_web.dart';

typedef SpeechTextCallback = void Function(String text);
typedef SpeechErrorCallback = void Function(String error, bool fatal);

abstract class BrowserSpeechBase {
  SpeechTextCallback? onFinal;
  SpeechTextCallback? onInterim;
  SpeechErrorCallback? onError;

  /// 0.0〜1.0 の音量（取得できる環境のみ）
  void Function(double level)? onLevel;

  bool get isSupported;

  /// 録音（MediaRecorder等）と同時にマイクを使えるか
  bool get canShareMic;

  Future<bool> start(String lang);
  Future<void> stop();
}
