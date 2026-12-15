import 'dart:convert';

import '../models/segment.dart';
import 'openai_service.dart';

/// 翻訳・要約・議事録のプロンプト群
class AiTasks {
  AiTasks(this.api, this.modelGetter);
  final OpenAIService api;
  final String Function() modelGetter;

  /// 同一翻訳先のテキストをまとめて翻訳（バッチ）
  Future<List<String>> translateBatch(List<String> texts, String target) async {
    if (texts.isEmpty) return [];
    final targetName = target == 'en' ? '英語' : '日本語';
    final sys =
        'あなたは会議の同時通訳者です。入力のJSON配列 "items" の各要素を'
        '自然で簡潔なビジネス$targetNameに翻訳してください。'
        '固有名詞・数値は正確に保持し、意訳しすぎないこと。'
        '出力は {"t": [翻訳1, 翻訳2, ...]} 形式のJSONのみ。要素数と順序は入力と必ず一致させること。';
    final out = await api.chat(
      model: modelGetter(),
      system: sys,
      user: jsonEncode({'items': texts}),
      json: true,
    );
    try {
      final j = jsonDecode(out);
      final list = (j['t'] as List).map((e) => e.toString()).toList();
      if (list.length == texts.length) return list;
      // 要素数不一致時は足りない分を空に
      return List.generate(texts.length, (i) => i < list.length ? list[i] : '');
    } catch (_) {
      if (texts.length == 1) return [out];
      throw OpenAIException('翻訳結果の解析に失敗しました');
    }
  }

  static String transcriptPlain(List<Segment> segs, {bool withTr = false}) {
    final b = StringBuffer();
    for (final s in segs) {
      if (s.removed || s.text.trim().isEmpty) continue;
      final sp = s.speaker != null && s.speaker!.isNotEmpty
          ? '${s.speaker}: '
          : '';
      b.writeln('[${formatClock(s.recT)}] $sp${s.text}');
      if (withTr && (s.tr ?? '').isNotEmpty) {
        b.writeln('  [${(s.trLang ?? 'en').toUpperCase()}] ${s.tr}');
      }
    }
    return b.toString().trim();
  }

  /// ライブ要約（前回要約＋最新ログで更新）
  Future<String> updateSummary({
    required String previous,
    required List<Segment> recent,
  }) async {
    const sys =
        'あなたは優秀な会議書記です。会議の進行中に「ライブ要約」を更新します。'
        '前回の要約と最新の発言ログを統合し、日本語のMarkdownで以下の3見出しのみを、この順で出力してください。\n'
        '### 前提・事実関係\n### 決定事項\n### アクション\n'
        '【前提・事実関係】会議の前提となる背景・現状・経緯、発言で示された客観的な事実（数値・日付・状況・制約条件など）。'
        '意見や提案・決定ではなく、確認された事実のみを記載。\n'
        '【決定事項】会議で合意・決定された内容。\n'
        '【アクション】今後のタスク。可能なら「担当・期限」を併記。\n'
        '各見出しの下は箇条書き（- ）。該当なしは「- （なし）」。'
        '推測で事実を作らないこと。前置き・後書きは不要。';
    final user =
        '【前回の要約】\n${previous.isEmpty ? '（なし）' : previous}\n\n'
        '【最新の発言ログ】\n${transcriptPlain(recent)}';
    return api.chat(model: modelGetter(), system: sys, user: user);
  }

  /// 議事録生成
  Future<String> generateMinutes({
    required List<Segment> segs,
    required String summary,
    required String template,
    required String title,
    String client = '',
    String project = '',
    List<String> participants = const [],
    required DateTime date,
    required int durationSec,
  }) async {
    final sys =
        'あなたはプロの議事録作成者です。会議の全発言ログから、日本語のMarkdown議事録を作成してください。'
        '次の見出し構成に厳密に従うこと:\n$template\n'
        '・前提・事実関係には、背景・現状・客観的に確認された事実（数値・日付・制約条件など）のみを箇条書きで記載し、意見・提案・決定事項は含めない。ライブ要約の「前提・事実関係」も参考にする\n'
        '・要点は簡潔な箇条書き\n・決定事項は明確に\n・アクション項目は「- [ ] 内容（担当／期限）」形式（不明な場合は「未定」）\n'
        '・発言にない事実は書かない\n・冒頭に「# 議事録：会議名」と日時・所要時間を記載し、'
        'クライアント・案件・参加者が与えられていれば会議概要に必ず明記\n'
        '・アクション項目の担当者は、参加者名と発言内容から判断できる場合のみ記載\n'
        '前置き・後書きは不要。';
    final user =
        '会議名: $title\n'
        '${client.isNotEmpty ? 'クライアント: $client\n' : ''}'
        '${project.isNotEmpty ? '案件: $project\n' : ''}'
        '${participants.isNotEmpty ? '参加者: ${participants.join('、')}\n' : ''}'
        '日時: ${date.year}/${date.month}/${date.day} '
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}\n'
        '所要時間: ${formatClock(durationSec)}\n\n'
        '【ライブ要約（参考）】\n${summary.isEmpty ? '（なし）' : summary}\n\n'
        '【全発言ログ（対訳は参考）】\n${transcriptPlain(segs, withTr: true)}';
    return api.chat(model: modelGetter(), system: sys, user: user);
  }
}
