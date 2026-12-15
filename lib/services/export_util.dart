import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

class ExportUtil {
  static Future<void> copy(String text) =>
      Clipboard.setData(ClipboardData(text: text));

  /// mailto 下書き（長文は切り詰め）
  static Future<bool> openMailDraft({
    required String to,
    required String subject,
    required String body,
  }) async {
    const maxLen = 1800;
    var b = body;
    if (b.length > maxLen) {
      b = '${b.substring(0, maxLen)}\n\n…（文字数制限のため省略。全文は「コピー」をご利用ください）';
    }
    final uri = Uri(
      scheme: 'mailto',
      path: to.trim(),
      query:
          'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(b)}',
    );
    return launchUrl(uri);
  }

  static String safeName(String s) =>
      s.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');

  /// Markdownファイルとして保存（Web: ダウンロード / Android: 保存先選択）
  static Future<bool> saveMarkdown(String filename, String content) async {
    final bytes = Uint8List.fromList(utf8.encode(content));
    final path = await FilePicker.saveFile(
      dialogTitle: 'Markdownを保存',
      fileName: filename,
      type: FileType.custom,
      allowedExtensions: ['md'],
      bytes: bytes,
    );
    // Web は path=null でもダウンロード済み
    return kIsWeb || path != null;
  }
}
