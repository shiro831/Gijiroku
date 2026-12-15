import 'package:flutter_test/flutter_test.dart';
import 'package:gisoku_meeting_scribe/models/segment.dart';
import 'package:gisoku_meeting_scribe/services/meeting_controller.dart';

void main() {
  test('language detection', () {
    expect(Segment(id: '1', text: '今日の議題です', recT: 0).lang, 'ja');
    expect(Segment(id: '2', text: 'Let us start', recT: 0).lang, 'en');
  });
  test('sentence split', () {
    final s = MeetingController.splitSentences('本日は予算の件です。次に日程を決めます。OK.');
    expect(s.length, greaterThanOrEqualTo(2));
  });
  test('clock', () => expect(formatClock(3725), '01:02:05'));
}
