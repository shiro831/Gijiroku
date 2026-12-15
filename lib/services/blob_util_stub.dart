import 'dart:io';

/// 一時ファイル/BlobURLの解放
void releaseRecording(String path) {
  try {
    final f = File(path);
    if (f.existsSync()) f.deleteSync();
  } catch (_) {}
}

const bool kIsWebPlatform = false;

bool get isSafariLike => false;
bool get isIOS => false;
bool mediaRecorderSupports(String mime) => false;
