import 'dart:async';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import 'blob_util.dart';

/// 録音済みの完全な音声ファイル1個
class AudioChunk {
  AudioChunk(this.bytes, this.filename, this.t0, this.t1);
  final Uint8List bytes;
  final String filename;

  /// 録音経過秒の窓 [t0, t1]
  final double t0;
  final double t1;
}

/// チャンク録音。
///
/// webm は先頭チャンクにしかヘッダーが付かないため、timeslice 断片を送ると
/// OpenAI が "audio file might be corrupted" を返す。そこでチャンクごとに
/// レコーダーを再起動し「完全なファイル」を1個ずつ取り出す。
/// Web では次のレコーダーを先に起動してから前のレコーダーを止める
/// （オーバーラップ切替で取りこぼしなし）。
class ChunkRecorder {
  ChunkRecorder({required this.elapsed});

  /// 録音開始からの経過秒を返す関数
  final double Function() elapsed;

  AudioRecorder? _active;
  double _activeT0 = 0;
  int _seq = 0;
  bool _running = false;
  RecordConfig _config = const RecordConfig();
  String _ext = 'webm';
  Timer? _ampTimer;
  bool _overlap = true;

  /// 録音フォーマット（表示用）
  String get format => _ext;

  void Function(double level)? onLevel;

  bool get isRunning => _running;

  Future<bool> hasPermission() async {
    final r = AudioRecorder();
    try {
      return await r.hasPermission();
    } finally {
      await r.dispose();
    }
  }

  Future<void> start({
    bool noiseSuppress = true,
    bool echoCancel = true,
    bool autoGain = true,
  }) async {
    if (kIsWeb) {
      // Chrome/Edge/Firefox は webm(opus)、Safari は mp4(AAC) で録音
      final webm =
          mediaRecorderSupports('audio/webm; codecs=opus') ||
          mediaRecorderSupports('audio/webm;codecs=opus');
      final mp4 =
          mediaRecorderSupports('audio/mp4;codecs=mp4a') ||
          mediaRecorderSupports('audio/mp4;codecs=mp4a.40.2') ||
          mediaRecorderSupports('audio/aac');
      final useMp4 = (isSafariLike && mp4) || (!webm && mp4);
      if (!webm && !mp4) {
        // MediaRecorder非対応の古いブラウザ → WAV（容量大・確実）
        _config = RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
          noiseSuppress: noiseSuppress,
          echoCancel: echoCancel,
          autoGain: autoGain,
        );
        _ext = 'wav';
      } else {
        _config = RecordConfig(
          encoder: useMp4 ? AudioEncoder.aacLc : AudioEncoder.opus,
          bitRate: 64000,
          numChannels: 1,
          noiseSuppress: noiseSuppress,
          echoCancel: echoCancel,
          autoGain: autoGain,
        );
        _ext = useMp4 ? 'm4a' : 'webm';
      }
      // Safari(特にiOS)は同時に2つのマイク取得をすると先の録音が無音化するため
      // オーバーラップ切替をしない
      _overlap = !isSafariLike;
    } else {
      _overlap = false;
      _config = RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 48000,
        sampleRate: 16000,
        numChannels: 1,
        noiseSuppress: noiseSuppress,
        echoCancel: echoCancel,
        autoGain: autoGain,
      );
      _ext = 'm4a';
    }
    _running = true;
    _active = await _startNew();
    _activeT0 = elapsed();
    _ampTimer = Timer.periodic(const Duration(milliseconds: 120), (_) async {
      final r = _active;
      if (r == null) return;
      try {
        final a = await r.getAmplitude();
        // dBFS(-60..0) → 0..1
        onLevel?.call(((a.current + 60) / 60).clamp(0.0, 1.0));
      } catch (_) {}
    });
  }

  Future<String> _newPath() async {
    _seq++;
    if (kIsWeb) return 'gisoku_chunk_$_seq.$_ext';
    final dir = await getTemporaryDirectory();
    return '${dir.path}/gisoku_chunk_${DateTime.now().millisecondsSinceEpoch}_$_seq.$_ext';
  }

  Future<AudioRecorder> _startNew() async {
    final r = AudioRecorder();
    await r.start(_config, path: await _newPath());
    return r;
  }

  /// レコーダーを停止して録音パス（BlobURL/ファイル）を返す
  Future<String?> _stopOnly(AudioRecorder r) async {
    String? path;
    try {
      path = await r.stop();
    } catch (_) {}
    await r.dispose();
    return path;
  }

  /// 録音パスから完全な音声ファイルを読み出す
  Future<AudioChunk?> _read(String? path, double t0, double t1) async {
    if (path == null) return null;
    try {
      final bytes = await XFile(path).readAsBytes();
      releaseRecording(path);
      if (bytes.length < 1200) return null; // ほぼ無音/空ファイル
      return AudioChunk(bytes, 'chunk_$_seq.$_ext', t0, t1);
    } catch (e) {
      if (kDebugMode) debugPrint('chunk read failed: $e');
      return null;
    }
  }

  Future<AudioChunk?> _finish(AudioRecorder r, double t0, double t1) async =>
      _read(await _stopOnly(r), t0, t1);

  /// 現在のチャンクを締めて次のチャンクを開始（録音継続）
  Future<AudioChunk?> rotate() async {
    final old = _active;
    if (!_running || old == null) return null;
    final t0 = _activeT0;
    final t1 = elapsed();
    if (_overlap) {
      // 先に次を起動 → 前を停止（オーバーラップ）
      final next = await _startNew();
      _active = next;
      _activeT0 = t1;
      return _finish(old, t0, t1);
    } else {
      // Android / Safari はマイク同時使用不可のため
      // 停止 → 即座に次を開始 → その後で読み出し（隙間を最小化）
      _active = null;
      final path = await _stopOnly(old);
      if (_running) {
        _active = await _startNew();
        _activeT0 = elapsed();
      }
      return _read(path, t0, t1);
    }
  }

  /// 停止して最後の（未送信）チャンクを返す
  Future<AudioChunk?> stop() async {
    _running = false;
    _ampTimer?.cancel();
    _ampTimer = null;
    final r = _active;
    _active = null;
    if (r == null) return null;
    return _finish(r, _activeT0, elapsed());
  }

  /// 破棄（音声は使わない）
  Future<void> cancel() async {
    _running = false;
    _ampTimer?.cancel();
    final r = _active;
    _active = null;
    if (r != null) {
      try {
        final p = await r.stop();
        if (p != null) releaseRecording(p);
      } catch (_) {}
      await r.dispose();
    }
  }
}
