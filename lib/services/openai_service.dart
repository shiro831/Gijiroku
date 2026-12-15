import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

class OpenAIException implements Exception {
  OpenAIException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// OpenAI API クライアント（送信先は api.openai.com のみ）
class OpenAIService {
  OpenAIService(this.apiKeyGetter);

  final String Function() apiKeyGetter;
  static const _base = 'https://api.openai.com/v1';

  Map<String, String> get _auth => {
    'Authorization': 'Bearer ${apiKeyGetter().trim()}',
  };

  void _ensureKey() {
    if (apiKeyGetter().trim().isEmpty) {
      throw OpenAIException('OpenAI APIキーが未設定です（⚙設定から入力してください）');
    }
  }

  String _errorOf(http.Response r) {
    try {
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      final msg = j['error']?['message'];
      if (msg is String) return 'OpenAI ${r.statusCode}: $msg';
    } catch (_) {}
    return 'OpenAI ${r.statusCode}: ${r.reasonPhrase ?? 'エラー'}';
  }

  Future<String> chat({
    required String model,
    required String system,
    required String user,
    double temperature = 0.2,
    bool json = false,
  }) async {
    _ensureKey();
    final r = await http
        .post(
          Uri.parse('$_base/chat/completions'),
          headers: {..._auth, 'Content-Type': 'application/json'},
          body: jsonEncode({
            'model': model,
            'temperature': temperature,
            if (json) 'response_format': {'type': 'json_object'},
            'messages': [
              {'role': 'system', 'content': system},
              {'role': 'user', 'content': user},
            ],
          }),
        )
        .timeout(const Duration(seconds: 120));
    if (r.statusCode != 200) throw OpenAIException(_errorOf(r));
    final j = jsonDecode(utf8.decode(r.bodyBytes));
    return ((j['choices'] as List).first['message']['content'] as String? ?? '')
        .trim();
  }

  /// 音声ファイルを書き起こし（完全なファイル1個を送る）
  Future<String> transcribe({
    required Uint8List bytes,
    required String filename,
    required String model,
    String? language,
    String? prompt,
  }) async {
    _ensureKey();
    final req = http.MultipartRequest(
      'POST',
      Uri.parse('$_base/audio/transcriptions'),
    );
    req.headers.addAll(_auth);
    req.fields['model'] = model;
    req.fields['response_format'] = 'json';
    if (language != null && language.isNotEmpty) {
      req.fields['language'] = language;
    }
    if (prompt != null && prompt.trim().isNotEmpty) {
      req.fields['prompt'] = prompt.trim();
    }
    req.files.add(
      http.MultipartFile.fromBytes('file', bytes, filename: filename),
    );
    final streamed = await req.send().timeout(const Duration(seconds: 300));
    final r = await http.Response.fromStream(streamed);
    if (r.statusCode != 200) throw OpenAIException(_errorOf(r));
    final j = jsonDecode(utf8.decode(r.bodyBytes));
    return ((j['text'] as String?) ?? '').trim();
  }

  /// 接続テスト（モデル一覧取得で疎通確認）
  Future<String> testConnection(String model) async {
    _ensureKey();
    final r = await http
        .get(Uri.parse('$_base/models/$model'), headers: _auth)
        .timeout(const Duration(seconds: 20));
    if (r.statusCode == 200) return '接続OK（モデル: $model 利用可能）';
    if (r.statusCode == 404) {
      final r2 = await http
          .get(Uri.parse('$_base/models'), headers: _auth)
          .timeout(const Duration(seconds: 20));
      if (r2.statusCode == 200) {
        return 'APIキーは有効ですが、モデル「$model」が見つかりません';
      }
      throw OpenAIException(_errorOf(r2));
    }
    throw OpenAIException(_errorOf(r));
  }
}
