import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'blob_util_web.dart';
import 'browser_speech.dart';

/// Web Speech API ラッパー（Chrome / Edge）。
/// continuous + interimResults で、onend 時は録音中なら自動再開する。
class BrowserSpeech extends BrowserSpeechBase {
  web.SpeechRecognition? _rec;
  bool _running = false;
  String _lang = 'ja-JP';
  int _restarts = 0;

  JSFunction? get _ctor {
    final g = globalContext;
    if (g.has('SpeechRecognition')) {
      return g['SpeechRecognition'] as JSFunction?;
    }
    if (g.has('webkitSpeechRecognition')) {
      return g['webkitSpeechRecognition'] as JSFunction?;
    }
    return null;
  }

  @override
  bool get isSupported => _ctor != null;

  /// Safari は音声認識(Siri)とMediaRecorderのマイク同時使用が不安定なため不可
  @override
  bool get canShareMic => !isSafariLike;

  @override
  Future<bool> start(String lang) async {
    final ctor = _ctor;
    if (ctor == null) {
      onError?.call(
        'このブラウザは音声認識に対応していません（Chrome / Edge / Safari を使用してください）',
        true,
      );
      return false;
    }
    _lang = lang;
    _running = true;
    _restarts = 0;
    _create(ctor);
    return true;
  }

  void _create(JSFunction ctor) {
    final rec = ctor.callAsConstructor<web.SpeechRecognition>();
    rec.lang = _lang;
    rec.continuous = true;
    rec.interimResults = true;
    rec.maxAlternatives = 1;
    rec.onresult = ((web.SpeechRecognitionEvent e) {
      _restarts = 0;
      final results = e.results;
      var interim = '';
      for (var i = e.resultIndex; i < results.length; i++) {
        final r = results.item(i);
        if (r.length == 0) continue;
        final t = r.item(0).transcript;
        if (r.isFinal) {
          final txt = t.trim();
          if (txt.isNotEmpty) onFinal?.call(txt);
        } else {
          interim += t;
        }
      }
      onInterim?.call(interim.trim());
    }).toJS;
    rec.onerror = ((web.SpeechRecognitionErrorEvent e) {
      final err = e.error;
      if (err == 'no-speech' || err == 'aborted') return;
      final fatal = err == 'not-allowed' || err == 'service-not-allowed';
      if (fatal) _running = false;
      onError?.call(_jaError(err), fatal);
    }).toJS;
    rec.onend = ((web.Event _) {
      onInterim?.call('');
      if (_running && _restarts < 50) {
        _restarts++;
        Future.delayed(const Duration(milliseconds: 250), () {
          if (!_running) return;
          try {
            rec.start();
          } catch (_) {
            final c = _ctor;
            if (c != null) _create(c);
          }
        });
      }
    }).toJS;
    _rec = rec;
    try {
      rec.start();
    } catch (e) {
      onError?.call('音声認識を開始できませんでした: $e', false);
    }
  }

  String _jaError(String code) => switch (code) {
    'not-allowed' => 'マイクの使用が許可されていません（ブラウザの権限設定を確認してください）',
    'service-not-allowed' => '音声認識サービスが利用できません（HTTPS・Chrome/Edgeが必要）',
    'network' => '音声認識のネットワークエラー（再接続を試みます）',
    'audio-capture' => 'マイクが見つかりません',
    'language-not-supported' => '指定した認識言語に対応していません',
    _ => '音声認識エラー: $code',
  };

  @override
  Future<void> stop() async {
    _running = false;
    try {
      _rec?.stop();
    } catch (_) {}
    _rec = null;
  }
}
