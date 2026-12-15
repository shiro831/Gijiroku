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
