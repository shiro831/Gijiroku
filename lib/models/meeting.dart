import 'segment.dart';

class Meeting {
  Meeting({
    required this.id,
    required this.title,
    required this.startedAt,
    this.durationSec = 0,
    List<Segment>? segments,
    this.summary = '',
    this.minutes = '',
    this.client = '',
    this.project = '',
    List<String>? participants,
  }) : segments = segments ?? [],
       participants = participants ?? [];

  final String id;
  String title;
  DateTime startedAt;
  int durationSec;
  List<Segment> segments;
  String summary;
  String minutes;

  /// クライアント名
  String client;

  /// 案件名
  String project;

  /// 参加者
  List<String> participants;

  bool get hasInfo =>
      client.isNotEmpty || project.isNotEmpty || participants.isNotEmpty;

  /// 議事録・メール等に載せる会議情報（Markdown）
  String infoMarkdown() {
    final b = StringBuffer();
    if (client.isNotEmpty) b.writeln('- クライアント: $client');
    if (project.isNotEmpty) b.writeln('- 案件: $project');
    if (participants.isNotEmpty) {
      b.writeln('- 参加者: ${participants.join('、')}');
    }
    return b.toString().trim();
  }

  bool get isEmpty =>
      segments.where((s) => !s.removed).isEmpty &&
      summary.isEmpty &&
      minutes.isEmpty &&
      !hasInfo;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'startedAt': startedAt.toIso8601String(),
    'durationSec': durationSec,
    'segments': segments
        .where((s) => !s.removed)
        .map((s) => s.toJson())
        .toList(),
    'summary': summary,
    'minutes': minutes,
    'client': client,
    'project': project,
    'participants': participants,
  };

  factory Meeting.fromJson(Map<String, dynamic> j) => Meeting(
    id: (j['id'] as String?) ?? '',
    title: (j['title'] as String?) ?? '無題の会議',
    startedAt:
        DateTime.tryParse((j['startedAt'] as String?) ?? '') ?? DateTime.now(),
    durationSec: ((j['durationSec'] as num?) ?? 0).toInt(),
    segments: ((j['segments'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => Segment.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    summary: (j['summary'] as String?) ?? '',
    minutes: (j['minutes'] as String?) ?? '',
    client: (j['client'] as String?) ?? '',
    project: (j['project'] as String?) ?? '',
    participants: ((j['participants'] as List?) ?? [])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList(),
  );
}
