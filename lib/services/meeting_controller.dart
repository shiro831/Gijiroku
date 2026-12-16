import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/app_settings.dart';
import '../models/meeting.dart';
import '../models/segment.dart';
import 'ai_tasks.dart';
import 'blob_util.dart';
import 'browser_speech.dart';
import 'background_keeper.dart';
import 'chunk_recorder.dart';
import 'emailjs_service.dart';
import 'history_store.dart';
import 'openai_service.dart';

enum RecState { idle, recording, finishing }

/// 会議の録音・文字起こし・翻訳・要約・議事録を統括するコントローラ
class MeetingController extends ChangeNotifier {
  MeetingController(this.settings, this.history) {
    api = OpenAIService(() => settings.apiKey);
    ai = AiTasks(api, () => settings.effectiveChatModel);
    meeting = _newMeeting();
  }

  final AppSettings settings;
  final HistoryStore history;
  late final OpenAIService api;
  late final AiTasks ai;
  static const _uuid = Uuid();

  /// チャンク長（秒）
  static const chunkSec = 20;

  /// 最高精度モードの内部分割（秒）。25MB制限回避のため一定間隔で区切って保持
  static const bestSplitSec = 300;

  /// ハイブリッド照合の許容幅（秒）: 発言recTがチャンク窓[t0-lo, t1+hi]に入れば差し替え対象
  static const hybridLo = 2.0;
  static const hybridHi = 2.0;

  late Meeting meeting;
  RecState state = RecState.idle;
  TranscribeMode? activeMode;
  String interim = '';
  double level = 0;
  final List<double> levelHistory = List.filled(14, 0);
  String? statusMessage;
  bool translating = false;
  bool summarizing = false;
  bool generatingMinutes = false;
  bool transcribing = false;
  int pendingChunks = 0;

  /// UIに通知するエラー/情報（SnackBar用）
  final StreamController<String> _toast = StreamController.broadcast();
  Stream<String> get toasts => _toast.stream;
  void toast(String m) => _toast.add(m);

  final Stopwatch _sw = Stopwatch();
  int _baseElapsedSec = 0;
  Timer? _tick;
  Timer? _chunkTimer;
  Timer? _trTimer;
  BrowserSpeech? _speech;
  ChunkRecorder? _rec;
  final List<AudioChunk> _chunkQueue = [];
  bool _chunkWorker = false;
  final List<AudioChunk> _bestChunks = [];
  bool _levelOnlyRecorder = false;
  DateTime _lastTick = DateTime.now();
  double _lastReplacedHi = -1;

  final List<Segment> _trQueue = [];
  final List<Segment> _sinceSummary = [];

  double get elapsed => _baseElapsedSec + _sw.elapsedMilliseconds / 1000.0;
  List<Segment> get segments =>
      meeting.segments.where((s) => !s.removed).toList();
  bool get isRecording => state == RecState.recording;
  bool get busy =>
      state == RecState.finishing ||
      generatingMinutes ||
      transcribing ||
      pendingChunks > 0;

  Meeting _newMeeting() {
    final now = DateTime.now();
    return Meeting(
      id: _uuid.v4(),
      title:
          '会議 ${now.month}/${now.day} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
      startedAt: now,
    );
  }

  // ───────────────────────── 録音制御 ─────────────────────────

  Future<void> toggleRecording() async {
    if (state == RecState.recording) {
      await stop();
    } else if (state == RecState.idle) {
      await start();
    }
  }

  Future<void> start() async {
    var mode = settings.mode;
    final needsApi = mode != TranscribeMode.standard;
    if (needsApi && !settings.hasApiKey) {
      toast('このモードにはOpenAI APIキーが必要です（⚙設定）。標準モードで開始します');
      mode = TranscribeMode.standard;
    }

    _speech ??= BrowserSpeech();
    if (mode.usesBrowser && !_speech!.isSupported) {
      if (settings.hasApiKey) {
        toast('この環境はブラウザ音声認識に非対応のため「高精度」モードで開始します');
        mode = TranscribeMode.accurate;
      } else {
        toast('音声認識に非対応の環境です（Chrome/Edge/Safariを使用するか、APIキーを設定してください）');
        return;
      }
    }
    if (mode == TranscribeMode.hybrid && !_speech!.canShareMic) {
      toast(
        isSafariLike
            ? 'Safariではハイブリッド不可のため「高精度」モードで録音します'
            : 'この端末ではハイブリッド不可のため「高精度」モードで録音します',
      );
      mode = TranscribeMode.accurate;
    }

    if (meeting.segments.isEmpty && meeting.summary.isEmpty) {
      meeting.startedAt = DateTime.now();
    }
    activeMode = mode;
    _baseElapsedSec = meeting.durationSec;
    _sw
      ..reset()
      ..start();
    state = RecState.recording;
    statusMessage = '${mode.label}モードで録音中';
    _lastReplacedHi = -1;
    notifyListeners();

    // 画面ロック等でアプリが停止した場合の検知用
    _lastTick = DateTime.now();
    await BackgroundKeeper.enable();
    if (!BackgroundKeeper.backgroundCapable) {
      toast('画面を暗くしたい時は下の「Black」タブへ（画面ロックすると録音が止まります）');
    }

    // 音声レベル & 経過時間
    _tick = Timer.periodic(const Duration(milliseconds: 120), (_) {
      final now = DateTime.now();
      final gap = now.difference(_lastTick).inSeconds;
      _lastTick = now;
      if (gap >= 6 && state == RecState.recording) {
        toast('アプリが約$gap秒間停止していました（画面ロック等）。この間の音声は記録されていない可能性があります');
      }
      for (var i = 0; i < levelHistory.length - 1; i++) {
        levelHistory[i] = levelHistory[i + 1];
      }
      levelHistory[levelHistory.length - 1] = level;
      level *= 0.85;
      notifyListeners();
    });

    // 録音（チャンク/最高精度/レベル計測用）
    final needRecorder =
        mode != TranscribeMode.standard || _speech!.canShareMic;
    _levelOnlyRecorder = mode == TranscribeMode.standard;
    if (needRecorder) {
      _rec = ChunkRecorder(elapsed: () => elapsed)
        ..onLevel = (l) => level = max(level, l);
      try {
        await _rec!.start(
          noiseSuppress: settings.noiseSuppress,
          echoCancel: settings.echoCancel,
          autoGain: settings.autoGain,
        );
      } catch (e) {
        _rec = null;
        if (!_levelOnlyRecorder) {
          toast('マイクを開始できませんでした: $e');
          await _teardown();
          return;
        }
      }
      if (_rec != null) {
        final interval = switch (mode) {
          TranscribeMode.best => bestSplitSec,
          TranscribeMode.standard => 60,
          _ => chunkSec,
        };
        _chunkTimer = Timer.periodic(
          Duration(seconds: interval),
          (_) => _rotateChunk(),
        );
      }
    }

    // 即時認識
    if (mode.usesBrowser) {
      final sp = _speech!;
      sp.onFinal = (t) => _onBrowserFinal(t, mode == TranscribeMode.hybrid);
      sp.onInterim = (t) {
        interim = t;
        notifyListeners();
      };
      sp.onLevel = (l) => level = max(level, l);
      sp.onError = (e, fatal) {
        toast(e);
        if (fatal) stop();
      };
      final ok = await sp.start(settings.recogLang);
      if (!ok && mode == TranscribeMode.standard) {
        await _teardown();
        return;
      }
    }

    _trTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _flushTranslations(),
    );
  }

  Future<void> _rotateChunk() async {
    final r = _rec;
    if (r == null || state != RecState.recording) return;
    try {
      final c = await r.rotate();
      if (c == null) return;
      if (_levelOnlyRecorder) return; // 破棄
      if (activeMode == TranscribeMode.best) {
        _bestChunks.add(c);
      } else {
        _enqueueChunk(c);
      }
    } catch (e) {
      toast('録音チャンクの切替に失敗: $e');
    }
  }

  Future<void> stop() async {
    if (state != RecState.recording) return;
    state = RecState.finishing;
    statusMessage = '停止処理中…';
    notifyListeners();
    _chunkTimer?.cancel();
    _chunkTimer = null;
    await _speech?.stop();
    interim = '';
    final mode = activeMode;
    final r = _rec;
    _rec = null;
    AudioChunk? last;
    if (r != null) {
      try {
        last = await r.stop();
      } catch (_) {}
    }
    _sw.stop();
    meeting.durationSec = elapsed.floor();
    _tick?.cancel();
    level = 0;
    levelHistory.fillRange(0, levelHistory.length, 0);

    if (!_levelOnlyRecorder && last != null) {
      if (mode == TranscribeMode.best) {
        _bestChunks.add(last);
      } else {
        _enqueueChunk(last); // 未送信チャンクも書き起こす
      }
    }
    if (mode == TranscribeMode.best && _bestChunks.isNotEmpty) {
      await _transcribeBest();
    }
    // チャンク処理の完了を待つ
    while (_chunkWorker || _chunkQueue.isNotEmpty) {
      await Future.delayed(const Duration(milliseconds: 200));
    }
    // ハイブリッドで差し替えられなかった下書きは確定扱い
    for (final s in meeting.segments) {
      if (s.pendingHq) {
        s.pendingHq = false;
        s.draft = false;
        _onSegmentFinalized(s);
      }
    }
    await _flushTranslations();
    _trTimer?.cancel();
    await BackgroundKeeper.disable();
    state = RecState.idle;
    activeMode = null;
    statusMessage = null;
    notifyListeners();
    await persist();
  }

  Future<void> _teardown() async {
    _tick?.cancel();
    _chunkTimer?.cancel();
    _trTimer?.cancel();
    await _speech?.stop();
    await _rec?.cancel();
    _rec = null;
    _sw.stop();
    await BackgroundKeeper.disable();
    state = RecState.idle;
    activeMode = null;
    statusMessage = null;
    notifyListeners();
  }

  // ───────────────────────── 文字起こし ─────────────────────────

  void _onBrowserFinal(String text, bool hybrid) {
    final t = elapsed;
    if (hybrid && t <= _lastReplacedHi) {
      return; // 既に高精度版で差し替え済みの区間
    }
    final s = Segment(
      id: _uuid.v4(),
      text: text,
      recT: t,
      draft: hybrid,
      pendingHq: hybrid,
      source: 'browser',
    );
    meeting.segments.add(s);
    if (!hybrid) _onSegmentFinalized(s);
    notifyListeners();
  }

  void _enqueueChunk(AudioChunk c) {
    _chunkQueue.add(c);
    pendingChunks = _chunkQueue.length + (_chunkWorker ? 1 : 0);
    notifyListeners();
    _runChunkWorker();
  }

  /// 次チャンクの録音と並行して、前チャンクを順次送信（パイプライン）
  Future<void> _runChunkWorker() async {
    if (_chunkWorker) return;
    _chunkWorker = true;
    while (_chunkQueue.isNotEmpty) {
      final c = _chunkQueue.removeAt(0);
      pendingChunks = _chunkQueue.length + 1;
      notifyListeners();
      String text = '';
      try {
        text = await api.transcribe(
          bytes: c.bytes,
          filename: c.filename,
          model: settings.transcribeModel,
          language: _apiLang(),
          prompt: _contextPrompt(),
        );
      } catch (e) {
        toast('書き起こし失敗（${formatClock(c.t0)}〜）: $e');
      }
      if (activeMode == TranscribeMode.hybrid ||
          meeting.segments.any((s) => s.pendingHq)) {
        _replaceHybrid(c, text);
      } else if (text.isNotEmpty) {
        _addApiSegments(text, c.t0, c.t1);
      }
    }
    _chunkWorker = false;
    pendingChunks = 0;
    notifyListeners();
  }

  String? _apiLang() => switch (settings.apiLangHint) {
    'ja' => 'ja',
    'en' => 'en',
    _ => null, // 自動判別（日英混在向け）
  };

  /// 直前2文を prompt として渡し、文切れを軽減
  String _contextPrompt() {
    // 固有名詞（クライアント・案件・参加者）を認識ヒントとして渡す
    final names = [
      if (meeting.client.isNotEmpty) meeting.client,
      if (meeting.project.isNotEmpty) meeting.project,
      ...meeting.participants,
    ];
    final hint = names.isEmpty ? '' : '用語: ${names.join('、')}。';
    return '$hint${_tailPrompt()}';
  }

  String _tailPrompt() {
    final done = meeting.segments
        .where((s) => !s.removed && !s.draft && s.text.isNotEmpty)
        .toList();
    if (done.isEmpty) return '';
    final tail = done
        .skip(max(0, done.length - 2))
        .map((s) => s.text)
        .join(' ');
    return tail.length > 400 ? tail.substring(tail.length - 400) : tail;
  }

  static List<String> splitSentences(String text) {
    final parts = text
        .split(RegExp(r'(?<=[。！？!?])\s*|(?<=\.)\s+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    // 短すぎる断片は結合
    final out = <String>[];
    for (final p in parts) {
      if (out.isNotEmpty && (out.last.length < 8 || p.length < 4)) {
        out[out.length - 1] = '${out.last} $p'.trim();
      } else {
        out.add(p);
      }
    }
    return out;
  }

  List<Segment> _makeSegments(String text, double t0, double t1, String src) {
    final sents = splitSentences(text);
    final span = max(0.1, t1 - t0);
    return [
      for (var i = 0; i < sents.length; i++)
        Segment(
          id: _uuid.v4(),
          text: sents[i],
          recT: t0 + span * i / max(1, sents.length),
          source: src,
        ),
    ];
  }

  void _addApiSegments(String text, double t0, double t1) {
    final news = _makeSegments(text, t0, t1, 'openai');
    meeting.segments.addAll(news);
    meeting.segments.sort((a, b) => a.recT.compareTo(b.recT));
    for (final s in news) {
      _onSegmentFinalized(s);
    }
    notifyListeners();
  }

  /// ハイブリッド: チャンク時刻窓に入る下書きを高精度版で差し替え
  void _replaceHybrid(AudioChunk c, String text) {
    final lo = c.t0 - hybridLo;
    final hi = c.t1 + hybridHi;
    final drafts = meeting.segments
        .where((s) => !s.removed && s.pendingHq && s.recT >= lo && s.recT <= hi)
        .toList();
    if (text.trim().isEmpty) {
      // 高精度版が空/失敗 → 下書きを確定扱い
      for (final d in drafts) {
        d.pendingHq = false;
        d.draft = false;
        _onSegmentFinalized(d);
      }
      notifyListeners();
      return;
    }
    for (final d in drafts) {
      d.removed = true;
      _trQueue.remove(d);
      _sinceSummary.remove(d);
    }
    meeting.segments.removeWhere((s) => s.removed);
    _lastReplacedHi = max(_lastReplacedHi, c.t1);
    _addApiSegments(text, c.t0, c.t1);
  }

  Future<void> _transcribeBest() async {
    transcribing = true;
    statusMessage = '全音声を高精度で書き起こし中…';
    notifyListeners();
    final chunks = List<AudioChunk>.from(_bestChunks);
    _bestChunks.clear();
    for (var i = 0; i < chunks.length; i++) {
      final c = chunks[i];
      statusMessage = '全音声を書き起こし中…（${i + 1}/${chunks.length}）';
      notifyListeners();
      try {
        final text = await api.transcribe(
          bytes: c.bytes,
          filename: c.filename,
          model: settings.transcribeModel,
          language: _apiLang(),
          prompt: _contextPrompt(),
        );
        if (text.isNotEmpty) _addApiSegments(text, c.t0, c.t1);
      } catch (e) {
        toast('一括書き起こしに失敗: $e');
      }
    }
    transcribing = false;
    notifyListeners();
  }

  /// 録音済み音声ファイルのインポート → 書き起こし
  Future<void> importAudio(Uint8List bytes, String filename) async {
    if (!settings.hasApiKey) {
      toast('インポートにはOpenAI APIキーが必要です（⚙設定）');
      return;
    }
    if (bytes.length > 25 * 1024 * 1024) {
      toast('ファイルが大きすぎます（25MBまで）');
      return;
    }
    transcribing = true;
    statusMessage = '「$filename」を書き起こし中…';
    notifyListeners();
    try {
      final text = await api.transcribe(
        bytes: bytes,
        filename: filename,
        model: settings.transcribeModel,
        language: _apiLang(),
        prompt: _contextPrompt(),
      );
      if (text.isEmpty) {
        toast('音声から文字を検出できませんでした');
      } else {
        final base = segments.isEmpty ? 0.0 : segments.last.recT + 1;
        final sents = splitSentences(text);
        final news = _makeSegments(
          text,
          base,
          base + sents.length * 5.0,
          'import',
        );
        meeting.segments.addAll(news);
        for (final s in news) {
          _onSegmentFinalized(s);
        }
        toast('${news.length}件の発言をインポートしました');
        await _flushTranslations();
      }
    } catch (e) {
      toast('インポート失敗: $e');
    }
    transcribing = false;
    statusMessage = null;
    notifyListeners();
    await persist();
  }

  // ───────────────────────── 翻訳 ─────────────────────────

  void _onSegmentFinalized(Segment s) {
    if (_targetFor(s) != null && !_trQueue.contains(s)) _trQueue.add(s);
    _sinceSummary.add(s);
    final n = settings.summaryEvery;
    if (n > 0 && _sinceSummary.length >= n && !summarizing) {
      updateSummary();
    }
  }

  String? _targetFor(Segment s) {
    if (!settings.hasApiKey) return null;
    final lang = s.lang;
    return switch (settings.translateMode) {
      TranslateMode.off => null,
      TranslateMode.auto => lang == 'ja' ? 'en' : 'ja',
      TranslateMode.ja2en => lang == 'ja' ? 'en' : null,
      TranslateMode.en2ja => lang == 'en' ? 'ja' : null,
    };
  }

  /// 言語別にバッチ化して翻訳（コスト節約）。キューはSegment参照で管理
  Future<void> _flushTranslations() async {
    if (translating) return;
    _trQueue.removeWhere((s) => s.removed || s.draft);
    if (_trQueue.isEmpty) return;
    translating = true;
    notifyListeners();
    final batch = List<Segment>.from(_trQueue.take(30));
    final groups = <String, List<Segment>>{};
    for (final s in batch) {
      final t = _targetFor(s);
      if (t == null) {
        _trQueue.remove(s);
        continue;
      }
      groups.putIfAbsent(t, () => []).add(s);
    }
    for (final e in groups.entries) {
      try {
        final res = await ai.translateBatch(
          e.value.map((s) => s.text).toList(),
          e.key,
        );
        for (var i = 0; i < e.value.length; i++) {
          final sg = e.value[i];
          sg.tr = res[i];
          sg.trLang = e.key;
          _trQueue.remove(sg);
        }
      } catch (err) {
        toast('翻訳エラー: $err');
        // 失敗分はキューから外す（無限リトライ防止）
        for (final sg in e.value) {
          _trQueue.remove(sg);
        }
      }
    }
    translating = false;
    notifyListeners();
  }

  Future<void> retranslateAll() async {
    for (final s in segments) {
      s.tr = null;
      s.trLang = null;
      if (_targetFor(s) != null && !_trQueue.contains(s)) _trQueue.add(s);
    }
    notifyListeners();
    while (_trQueue.isNotEmpty) {
      final before = _trQueue.length;
      await _flushTranslations();
      if (_trQueue.length >= before) break;
    }
  }

  // ───────────────────────── 要約・議事録 ─────────────────────────

  Future<void> updateSummary({bool manual = false}) async {
    if (summarizing) return;
    if (!settings.hasApiKey) {
      if (manual) toast('要約にはOpenAI APIキーが必要です（⚙設定）');
      return;
    }
    var recent = _sinceSummary.where((s) => !s.removed).toList();
    if (recent.isEmpty) {
      if (!manual) return;
      final all = segments.where((s) => !s.draft).toList();
      recent = all.skip(max(0, all.length - 40)).toList();
      if (recent.isEmpty) {
        toast('要約する発言がまだありません');
        return;
      }
    }
    summarizing = true;
    notifyListeners();
    try {
      final out = await ai.updateSummary(
        previous: meeting.summary,
        recent: recent,
      );
      meeting.summary = out;
      _sinceSummary.removeWhere((s) => recent.contains(s));
    } catch (e) {
      toast('要約エラー: $e');
    }
    summarizing = false;
    notifyListeners();
    unawaited(persist());
  }

  Future<bool> generateMinutes() async {
    if (!settings.hasApiKey) {
      toast('議事録生成にはOpenAI APIキーが必要です（⚙設定）');
      return false;
    }
    final segs = segments.where((s) => s.text.trim().isNotEmpty).toList();
    if (segs.isEmpty) {
      toast('発言ログがありません');
      return false;
    }
    generatingMinutes = true;
    notifyListeners();
    var ok = false;
    try {
      meeting.minutes = await ai.generateMinutes(
        segs: segs,
        summary: meeting.summary,
        template: settings.minutesTemplate,
        title: meeting.title,
        client: meeting.client,
        project: meeting.project,
        participants: meeting.participants,
        date: meeting.startedAt,
        durationSec: meeting.durationSec,
      );
      ok = true;
    } catch (e) {
      toast('議事録生成エラー: $e');
    }
    generatingMinutes = false;
    notifyListeners();
    await persist();
    if (ok &&
        settings.autoSendEmail &&
        settings.emailJsReady &&
        settings.emailTo.trim().isNotEmpty) {
      await sendEmail();
    }
    return ok;
  }

  // ───────────────────────── 送付・出力 ─────────────────────────

  String get emailSubject {
    final parts = [
      if (meeting.client.isNotEmpty) meeting.client,
      if (meeting.project.isNotEmpty) meeting.project,
    ];
    final pre = parts.isEmpty ? '' : '${parts.join(' / ')} ';
    return '【議事録】$pre${meeting.title}';
  }

  /// 対訳付き文字起こし（[EN]/[JA] を原文の下に併記）
  String transcriptWithTranslation() =>
      AiTasks.transcriptPlain(segments, withTr: true);

  /// 議事録＋ライブ要約＋文字起こし（対訳付き）のフルパッケージ
  String fullPackage() {
    final b = StringBuffer();
    if (meeting.minutes.isEmpty) {
      b.writeln('# 議事録：${meeting.title}');
      if (meeting.hasInfo) b.writeln('\n${meeting.infoMarkdown()}');
      b.writeln('\n（議事録未生成）');
    } else {
      b.writeln(meeting.minutes);
    }
    b.writeln('\n---\n\n## ライブ要約\n');
    b.writeln(meeting.summary.isEmpty ? '（なし）' : meeting.summary);
    b.writeln('\n---\n\n## 文字起こし（対訳付き）\n');
    final t = transcriptWithTranslation();
    b.writeln(t.isEmpty ? '（なし）' : t);
    b.writeln('\n— 議ログ Gilog · Meeting Scribe');
    return b.toString();
  }

  Future<bool> sendEmail({String? to}) async {
    final dest = (to ?? settings.emailTo).trim();
    if (!settings.emailJsReady) {
      toast('EmailJSが未設定です（メール下書き／コピーをご利用ください）');
      return false;
    }
    if (dest.isEmpty) {
      toast('送付先メールアドレスを入力してください');
      return false;
    }
    try {
      await EmailJsService.send(
        serviceId: settings.emailServiceId,
        templateId: settings.emailTemplateId,
        publicKey: settings.emailPublicKey,
        toEmail: dest,
        subject: emailSubject,
        minutes: meeting.minutes.isEmpty ? '（議事録未生成）' : meeting.minutes,
        summary: meeting.summary.isEmpty ? '（なし）' : meeting.summary,
        transcript: transcriptWithTranslation(),
        client: meeting.client,
        project: meeting.project,
        participants: meeting.participants.join('、'),
      );
      toast('メールを送信しました：$dest');
      return true;
    } catch (e) {
      toast('メール送信失敗: $e');
      return false;
    }
  }

  // ───────────────────────── 編集・履歴 ─────────────────────────

  void editSegment(Segment s, {String? text, String? speaker}) {
    if (text != null && text.trim() != s.text) {
      s.text = text.trim();
      s.tr = null;
      s.trLang = null;
      if (_targetFor(s) != null && !_trQueue.contains(s)) _trQueue.add(s);
      unawaited(_flushTranslations());
    }
    if (speaker != null) {
      s.speaker = speaker.trim().isEmpty ? null : speaker.trim();
    }
    notifyListeners();
    unawaited(persist());
  }

  void deleteSegment(Segment s) {
    s.removed = true;
    _trQueue.remove(s);
    _sinceSummary.remove(s);
    meeting.segments.remove(s);
    notifyListeners();
    unawaited(persist());
  }

  /// クライアント名・案件・参加者を更新（録音中も編集可）
  void updateInfo({
    String? client,
    String? project,
    List<String>? participants,
  }) {
    if (client != null) meeting.client = client.trim();
    if (project != null) meeting.project = project.trim();
    if (participants != null) {
      meeting.participants = participants
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();
    }
    notifyListeners();
    unawaited(persist());
  }

  /// 過去の会議から入力候補を収集
  List<String> get knownClients => _collect((m) => [m.client]);
  List<String> get knownProjects => _collect((m) => [m.project]);
  List<String> get knownParticipants => _collect((m) => m.participants);

  List<String> _collect(List<String> Function(Meeting) f) {
    final seen = <String>{};
    for (final m in history.all()) {
      for (final v in f(m)) {
        if (v.trim().isNotEmpty) seen.add(v.trim());
      }
    }
    return seen.toList();
  }

  void renameMeeting(String title) {
    if (title.trim().isEmpty) return;
    meeting.title = title.trim();
    notifyListeners();
    unawaited(persist());
  }

  Future<void> persist() async {
    if (!settings.saveHistory) return;
    try {
      await history.save(meeting);
    } catch (e) {
      if (kDebugMode) debugPrint('persist failed: $e');
    }
  }

  Future<void> newMeeting() async {
    if (state != RecState.idle) return;
    await persist();
    meeting = _newMeeting();
    _trQueue.clear();
    _sinceSummary.clear();
    interim = '';
    notifyListeners();
  }

  Future<void> openMeeting(Meeting m) async {
    if (state != RecState.idle) return;
    await persist();
    meeting = m;
    _trQueue.clear();
    _sinceSummary.clear();
    notifyListeners();
  }

  /// 設定変更などの外部からの再描画要求
  void refresh() => notifyListeners();

  @override
  void dispose() {
    _tick?.cancel();
    _chunkTimer?.cancel();
    _trTimer?.cancel();
    _toast.close();
    super.dispose();
  }
}
