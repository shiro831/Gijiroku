import 'package:shared_preferences/shared_preferences.dart';

enum TranscribeMode { standard, hybrid, accurate, best }

extension TranscribeModeX on TranscribeMode {
  String get label => switch (this) {
    TranscribeMode.standard => '標準',
    TranscribeMode.hybrid => 'ハイブリッド',
    TranscribeMode.accurate => '高精度',
    TranscribeMode.best => '最高精度',
  };

  String get description => switch (this) {
    TranscribeMode.standard => 'ブラウザ音声認識（Chrome/Edge/Safari・無料・即時）',
    TranscribeMode.hybrid => '即時の下書き → 20秒ごとにOpenAI高精度版へ差し替え（推奨・Chrome/Edge）',
    TranscribeMode.accurate => 'OpenAI音声APIへ20秒チャンクで逐次送信（全ブラウザ対応）',
    TranscribeMode.best => '停止後に全音声を一括書き起こし',
  };

  bool get usesBrowser =>
      this == TranscribeMode.standard || this == TranscribeMode.hybrid;
  bool get usesChunks =>
      this == TranscribeMode.hybrid || this == TranscribeMode.accurate;
}

/// 翻訳モード: auto=発言ごと自動判定 / ja2en / en2ja / off
enum TranslateMode { auto, ja2en, en2ja, off }

extension TranslateModeX on TranslateMode {
  String get label => switch (this) {
    TranslateMode.auto => '自動（日⇄英）',
    TranslateMode.ja2en => '日→英のみ',
    TranslateMode.en2ja => '英→日のみ',
    TranslateMode.off => 'オフ',
  };
}

class AppSettings {
  String apiKey = '';
  String chatModel = 'gpt-4o-mini';
  String customModel = '';
  String transcribeModel = 'gpt-4o-mini-transcribe';
  TranscribeMode mode = TranscribeMode.hybrid;
  String recogLang = 'ja-JP';

  /// OpenAI音声APIの言語ヒント: auto（自動判別）/ ja / en
  String apiLangHint = 'auto';
  TranslateMode translateMode = TranslateMode.auto;
  int summaryEvery = 12; // 0 = オフ
  String emailTo = '';
  String emailServiceId = '';
  String emailTemplateId = '';
  String emailPublicKey = '';
  bool autoSendEmail = false;
  bool noiseSuppress = true;
  bool echoCancel = true;
  bool autoGain = true;
  String minutesTemplate = defaultMinutesTemplate;
  bool saveHistory = true;

  static const chatModels = [
    'gpt-4o-mini',
    'gpt-4o',
    'gpt-4.1-mini',
    'gpt-4.1',
    'custom',
  ];
  static const transcribeModels = [
    'gpt-4o-mini-transcribe',
    'gpt-4o-transcribe',
    'whisper-1',
  ];

  static const _oldMinutesTemplate = '''## 会議概要
## 要点
## 決定事項
## アクション項目
## 今後の課題''';

  static const defaultMinutesTemplate = '''## 会議概要
## 前提・事実関係
## 要点
## 決定事項
## アクション項目
## 今後の課題''';

  String get effectiveChatModel =>
      chatModel == 'custom' && customModel.trim().isNotEmpty
      ? customModel.trim()
      : (chatModel == 'custom' ? 'gpt-4o-mini' : chatModel);

  bool get hasApiKey => apiKey.trim().isNotEmpty;
  bool get emailJsReady =>
      emailServiceId.trim().isNotEmpty &&
      emailTemplateId.trim().isNotEmpty &&
      emailPublicKey.trim().isNotEmpty;

  static Future<AppSettings> load() async {
    final p = await SharedPreferences.getInstance();
    final s = AppSettings();
    s.apiKey = p.getString('apiKey') ?? '';
    s.chatModel = p.getString('chatModel') ?? s.chatModel;
    s.customModel = p.getString('customModel') ?? '';
    s.transcribeModel = p.getString('transcribeModel') ?? s.transcribeModel;
    s.mode =
        TranscribeMode.values[(p.getInt('mode') ?? 1).clamp(
          0,
          TranscribeMode.values.length - 1,
        )];
    s.recogLang = p.getString('recogLang') ?? s.recogLang;
    s.apiLangHint = p.getString('apiLangHint') ?? s.apiLangHint;
    s.translateMode =
        TranslateMode.values[(p.getInt('translateMode') ?? 0).clamp(
          0,
          TranslateMode.values.length - 1,
        )];
    s.summaryEvery = p.getInt('summaryEvery') ?? 12;
    s.emailTo = p.getString('emailTo') ?? '';
    s.emailServiceId = p.getString('emailServiceId') ?? '';
    s.emailTemplateId = p.getString('emailTemplateId') ?? '';
    s.emailPublicKey = p.getString('emailPublicKey') ?? '';
    s.autoSendEmail = p.getBool('autoSendEmail') ?? false;
    s.noiseSuppress = p.getBool('noiseSuppress') ?? true;
    s.echoCancel = p.getBool('echoCancel') ?? true;
    s.autoGain = p.getBool('autoGain') ?? true;
    final savedTpl = p.getString('minutesTemplate');
    s.minutesTemplate =
        (savedTpl == null || savedTpl.trim() == _oldMinutesTemplate)
        ? defaultMinutesTemplate
        : savedTpl;
    s.saveHistory = p.getBool('saveHistory') ?? true;
    return s;
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('apiKey', apiKey.trim());
    await p.setString('chatModel', chatModel);
    await p.setString('customModel', customModel);
    await p.setString('transcribeModel', transcribeModel);
    await p.setInt('mode', mode.index);
    await p.setString('recogLang', recogLang);
    await p.setString('apiLangHint', apiLangHint);
    await p.setInt('translateMode', translateMode.index);
    await p.setInt('summaryEvery', summaryEvery);
    await p.setString('emailTo', emailTo);
    await p.setString('emailServiceId', emailServiceId);
    await p.setString('emailTemplateId', emailTemplateId);
    await p.setString('emailPublicKey', emailPublicKey);
    await p.setBool('autoSendEmail', autoSendEmail);
    await p.setBool('noiseSuppress', noiseSuppress);
    await p.setBool('echoCancel', echoCancel);
    await p.setBool('autoGain', autoGain);
    await p.setString('minutesTemplate', minutesTemplate);
    await p.setBool('saveHistory', saveHistory);
  }

  static Future<void> clearApiKey() async {
    final p = await SharedPreferences.getInstance();
    await p.remove('apiKey');
  }
}
