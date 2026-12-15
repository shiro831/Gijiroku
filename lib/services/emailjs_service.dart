import 'dart:convert';

import 'package:http/http.dart' as http;

/// EmailJS REST API。テンプレート変数:
/// {{to_email}} {{subject}} {{minutes}} {{summary}} {{transcript}}
/// {{client}} {{project}} {{participants}}
class EmailJsService {
  static Future<void> send({
    required String serviceId,
    required String templateId,
    required String publicKey,
    required String toEmail,
    required String subject,
    required String minutes,
    required String summary,
    required String transcript,
    String client = '',
    String project = '',
    String participants = '',
  }) async {
    final r = await http
        .post(
          Uri.parse('https://api.emailjs.com/api/v1.0/email/send'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'service_id': serviceId.trim(),
            'template_id': templateId.trim(),
            'user_id': publicKey.trim(),
            'template_params': {
              'to_email': toEmail.trim(),
              'subject': subject,
              'minutes': minutes,
              'summary': summary,
              'transcript': transcript,
              'client': client,
              'project': project,
              'participants': participants,
            },
          }),
        )
        .timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) {
      throw Exception('EmailJS ${r.statusCode}: ${utf8.decode(r.bodyBytes)}');
    }
  }
}
