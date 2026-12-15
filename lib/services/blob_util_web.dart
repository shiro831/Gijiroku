import 'package:web/web.dart' as web;

/// 一時ファイル/BlobURLの解放
void releaseRecording(String path) {
  if (path.startsWith('blob:')) {
    try {
      web.URL.revokeObjectURL(path);
    } catch (_) {}
  }
}

const bool kIsWebPlatform = true;

String get _ua => web.window.navigator.userAgent;

/// Safari（macOS / iOS）。iOSのChrome/Edge等もWebKitのためSafari扱い
bool get isSafariLike {
  final ua = _ua;
  final ios =
      RegExp(r'iPhone|iPad|iPod').hasMatch(ua) ||
      (ua.contains('Macintosh') && web.window.navigator.maxTouchPoints > 1);
  if (ios) return true;
  return ua.contains('Safari') &&
      !RegExp(r'Chrome|Chromium|CriOS|Edg|OPR|Firefox|FxiOS').hasMatch(ua);
}

bool get isIOS {
  final ua = _ua;
  return RegExp(r'iPhone|iPad|iPod').hasMatch(ua) ||
      (ua.contains('Macintosh') && web.window.navigator.maxTouchPoints > 1);
}

/// MediaRecorderが指定MIMEに対応するか
bool mediaRecorderSupports(String mime) {
  try {
    return web.MediaRecorder.isTypeSupported(mime);
  } catch (_) {
    return false;
  }
}
