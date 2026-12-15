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
  }) : segments = segments ?? [];

  final String id;
  String title;
  DateTime startedAt;
  int durationSec;
  List<Segment> segments;
  String summary;
  String minutes;

  bool get isEmpty =>
      segments.where((s) => !s.removed).isEmpty &&
      summary.isEmpty &&
      minutes.isEmpty;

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
  );
}
