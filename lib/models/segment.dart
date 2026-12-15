/// 発言セグメント。
///
/// 翻訳キューはテキスト文字列ではなくこのオブジェクト参照で管理する
/// （`tr` / `trLang` の関係を壊さないこと）。
class Segment {
  Segment({
    required this.id,
    required this.text,
    required this.recT,
    this.draft = false,
    this.pendingHq = false,
    this.tr,
    this.trLang,
    this.source = 'browser',
    this.speaker,
  });

  final String id;
  String text;

  /// 録音開始からの経過秒（ハイブリッド照合に使用）
  double recT;

  /// ブラウザ認識の下書き（グレー表示）
  bool draft;

  /// 高精度版への差し替え待ち（▲高精度化待ち）
  bool pendingHq;

  /// 翻訳結果
  String? tr;

  /// 翻訳先言語 'en' | 'ja'
  String? trLang;

  /// browser | openai | import
  String source;

  /// 話者ラベル（任意・手動付与）
  String? speaker;

  /// 差し替え等で削除済み（翻訳キューで参照が残っていてもスキップする）
  bool removed = false;

  static final RegExp _jaChars = RegExp(
    r'[\u3040-\u30ff\u3400-\u9fff\uff66-\uff9f]',
  );

  /// 日本語文字（かな/漢字）を含むかで言語判定
  String get lang => _jaChars.hasMatch(text) ? 'ja' : 'en';

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'recT': recT,
    'draft': draft,
    'tr': tr,
    'trLang': trLang,
    'source': source,
    'speaker': speaker,
  };

  factory Segment.fromJson(Map<String, dynamic> j) => Segment(
    id: (j['id'] as String?) ?? '',
    text: (j['text'] as String?) ?? '',
    recT: ((j['recT'] as num?) ?? 0).toDouble(),
    draft: (j['draft'] as bool?) ?? false,
    tr: j['tr'] as String?,
    trLang: j['trLang'] as String?,
    source: (j['source'] as String?) ?? 'browser',
    speaker: j['speaker'] as String?,
  );
}

String formatClock(num seconds) {
  final s = seconds.floor();
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final sec = s % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(h)}:${two(m)}:${two(sec)}';
}
