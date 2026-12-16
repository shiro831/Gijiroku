import 'package:flutter/material.dart';

import '../models/app_settings.dart';
import '../services/meeting_controller.dart';
import '../theme.dart';
import '../widgets/glass_card.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.c});
  final MeetingController c;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  AppSettings get s => widget.c.settings;
  late final _apiKey = TextEditingController(text: s.apiKey);
  late final _custom = TextEditingController(text: s.customModel);
  late final _to = TextEditingController(text: s.emailTo);
  late final _svc = TextEditingController(text: s.emailServiceId);
  late final _tpl = TextEditingController(text: s.emailTemplateId);
  late final _pub = TextEditingController(text: s.emailPublicKey);
  late final _minTpl = TextEditingController(text: s.minutesTemplate);
  bool _showKey = false;
  bool _testing = false;
  String? _testResult;
  bool _testOk = false;

  @override
  void dispose() {
    for (final c in [_apiKey, _custom, _to, _svc, _tpl, _pub, _minTpl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save({bool pop = false}) async {
    s.apiKey = _apiKey.text.trim();
    s.customModel = _custom.text.trim();
    s.emailTo = _to.text.trim();
    s.emailServiceId = _svc.text.trim();
    s.emailTemplateId = _tpl.text.trim();
    s.emailPublicKey = _pub.text.trim();
    s.minutesTemplate = _minTpl.text.trim().isEmpty
        ? AppSettings.defaultMinutesTemplate
        : _minTpl.text.trim();
    await s.save();
    widget.c.refresh();
    if (pop && mounted) {
      Navigator.pop(context);
      widget.c.toast('設定を保存しました');
    }
  }

  Future<void> _test() async {
    s.apiKey = _apiKey.text.trim();
    s.customModel = _custom.text.trim();
    setState(() {
      _testing = true;
      _testResult = null;
    });
    try {
      final r = await widget.c.api.testConnection(s.effectiveChatModel);
      _testOk = !r.contains('見つかりません');
      _testResult = r;
    } catch (e) {
      _testOk = false;
      _testResult = '接続失敗: $e';
    }
    if (mounted) setState(() => _testing = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: const BoxDecoration(gradient: GColors.bgGradient),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 12, 6),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => _save(pop: true),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const Text(
                      '設定',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () => _save(pop: true),
                      child: const Text('保存'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  children: [
                    _group(Icons.key_rounded, 'OpenAI API', [
                      TextField(
                        controller: _apiKey,
                        obscureText: !_showKey,
                        decoration: InputDecoration(
                          labelText: 'APIキー（sk-...）',
                          suffixIcon: IconButton(
                            icon: Icon(
                              _showKey
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                              size: 18,
                            ),
                            onPressed: () =>
                                setState(() => _showKey = !_showKey),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'キーはこの端末（ローカルストレージ）にのみ保存され、送信先は api.openai.com のみです。共有PCでは使用後に消去してください。',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: GColors.textDim,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _dropdown<String>(
                        'ChatGPTモデル（翻訳・要約・議事録）',
                        s.chatModel,
                        {
                          for (final m in AppSettings.chatModels)
                            m: m == 'custom' ? 'カスタム（モデルID入力）' : m,
                        },
                        (v) => setState(() => s.chatModel = v),
                      ),
                      if (s.chatModel == 'custom') ...[
                        const SizedBox(height: 10),
                        TextField(
                          controller: _custom,
                          decoration: const InputDecoration(labelText: 'モデルID'),
                        ),
                      ],
                      const SizedBox(height: 12),
                      _dropdown<String>(
                        '書き起こしモデル',
                        s.transcribeModel,
                        {for (final m in AppSettings.transcribeModels) m: m},
                        (v) => setState(() => s.transcribeModel = v),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: _testing ? null : _test,
                            icon: _testing
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.wifi_tethering, size: 17),
                            label: const Text('接続テスト'),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () async {
                              await AppSettings.clearApiKey();
                              s.apiKey = '';
                              _apiKey.clear();
                              setState(() {});
                              widget.c.toast('APIキーを消去しました');
                            },
                            child: const Text(
                              'キーを消去',
                              style: TextStyle(color: GColors.rec),
                            ),
                          ),
                        ],
                      ),
                      if (_testResult != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            _testResult!,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: _testOk ? GColors.ok : GColors.rec,
                            ),
                          ),
                        ),
                    ]),
                    _group(Icons.graphic_eq_rounded, '文字起こし', [
                      for (final m in TranscribeMode.values)
                        _ModeTile(
                          mode: m,
                          selected: s.mode == m,
                          onTap: () => setState(() => s.mode = m),
                        ),
                      const SizedBox(height: 10),
                      _dropdown<String>(
                        '音声認識言語（標準・ハイブリッド）',
                        s.recogLang,
                        const {
                          'ja-JP': '日本語（ja-JP）',
                          'en-US': 'English（en-US）',
                        },
                        (v) => setState(() => s.recogLang = v),
                      ),
                      const SizedBox(height: 12),
                      _dropdown<String>(
                        'OpenAI書き起こしの言語',
                        s.apiLangHint,
                        const {
                          'auto': '自動判別（日英混在向け）',
                          'ja': '日本語に固定',
                          'en': '英語に固定',
                        },
                        (v) => setState(() => s.apiLangHint = v),
                      ),
                    ]),
                    _group(Icons.tune_rounded, '音質（会議室向け）', [
                      _switch(
                        'ノイズ抑制',
                        s.noiseSuppress,
                        (v) => s.noiseSuppress = v,
                      ),
                      _switch(
                        'エコーキャンセル',
                        s.echoCancel,
                        (v) => s.echoCancel = v,
                      ),
                      _switch('自動ゲイン調整', s.autoGain, (v) => s.autoGain = v),
                    ]),
                    _group(Icons.translate_rounded, '翻訳・要約', [
                      _dropdown<TranslateMode>(
                        '翻訳モード',
                        s.translateMode,
                        {for (final m in TranslateMode.values) m: m.label},
                        (v) => setState(() => s.translateMode = v),
                      ),
                      const SizedBox(height: 12),
                      _dropdown<int>(
                        'ライブ要約の自動更新',
                        s.summaryEvery,
                        const {
                          6: '発言6件ごと',
                          12: '発言12件ごと',
                          20: '発言20件ごと',
                          0: 'オフ（手動のみ）',
                        },
                        (v) => setState(() => s.summaryEvery = v),
                      ),
                    ]),
                    _group(Icons.article_outlined, '議事録テンプレート', [
                      TextField(
                        controller: _minTpl,
                        maxLines: 7,
                        minLines: 4,
                        style: const TextStyle(fontSize: 13),
                        decoration: const InputDecoration(
                          labelText: '見出し構成（Markdown）',
                          alignLabelWithHint: true,
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => setState(
                            () => _minTpl.text =
                                AppSettings.defaultMinutesTemplate,
                          ),
                          child: const Text('既定に戻す'),
                        ),
                      ),
                    ]),
                    _group(Icons.mail_outline_rounded, 'メール送付（EmailJS）', [
                      TextField(
                        controller: _to,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: '既定の送付先メールアドレス',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _svc,
                        decoration: const InputDecoration(
                          labelText: 'Service ID',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _tpl,
                        decoration: const InputDecoration(
                          labelText: 'Template ID',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _pub,
                        decoration: const InputDecoration(
                          labelText: 'Public Key',
                        ),
                      ),
                      const SizedBox(height: 6),
                      _switch(
                        '議事録生成後に自動送付',
                        s.autoSendEmail,
                        (v) => s.autoSendEmail = v,
                      ),
                      const Text(
                        'テンプレート変数: {{to_email}} {{subject}} {{minutes}} {{summary}} {{transcript}} {{client}} {{project}} {{participants}}\n未設定時はメール下書き（mailto）とコピーで送付できます。',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: GColors.textDim,
                          height: 1.5,
                        ),
                      ),
                    ]),
                    _group(Icons.history_rounded, '履歴', [
                      _switch(
                        '会議を端末に自動保存',
                        s.saveHistory,
                        (v) => s.saveHistory = v,
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('すべての履歴を削除しますか？'),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text('キャンセル'),
                                  ),
                                  FilledButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: const Text('削除'),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true) {
                              await widget.c.history.clear();
                              widget.c.toast('履歴を削除しました');
                            }
                          },
                          child: const Text(
                            '履歴をすべて削除',
                            style: TextStyle(color: GColors.rec),
                          ),
                        ),
                      ),
                    ]),
                    _group(Icons.lock_clock_outlined, '画面ロック中の録音', [
                      const Text(
                        'Androidアプリ: 録音中は通知に「動作中」を表示し、画面ロック・他アプリ使用中でも'
                        '録音と文字起こしを続けます（初回は通知とマイクの許可が必要です）。\n\n'
                        'ブラウザ(Safari/Chrome): 画面ロックやタブ切替でマイクが止まる仕様のため、'
                        '録音中は画面の自動消灯を防止します。画面を暗くしたいときは、画面ロックではなく'
                        '下のタブ「Black」を使ってください（録音は止まりません）。',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.6,
                          color: GColors.textSub,
                        ),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    const Center(
                      child: Text(
                        '議ログ Gilog · Meeting Scribe  v2.0',
                        style: TextStyle(
                          fontSize: 11,
                          color: GColors.textDim,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _group(IconData icon, String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(icon: icon, title: title),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    ),
  );

  Widget _switch(String label, bool value, void Function(bool) onChanged) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(label, style: const TextStyle(fontSize: 14)),
        value: value,
        onChanged: (v) => setState(() => onChanged(v)),
      );

  Widget _dropdown<T>(
    String label,
    T value,
    Map<T, String> items,
    void Function(T) onChanged,
  ) {
    return DropdownButtonFormField<T>(
      initialValue: items.containsKey(value) ? value : items.keys.first,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      dropdownColor: Colors.white,
      borderRadius: BorderRadius.circular(12),
      items: [
        for (final e in items.entries)
          DropdownMenuItem(
            value: e.key,
            child: Text(e.value, style: const TextStyle(fontSize: 14)),
          ),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.mode,
    required this.selected,
    required this.onTap,
  });
  final TranscribeMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: selected
                ? GColors.accent.withValues(alpha: 0.12)
                : const Color(0xFFF7F9FC),
            border: Border.all(
              color: selected
                  ? GColors.accent.withValues(alpha: 0.6)
                  : GColors.glassBorder,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                size: 18,
                color: selected ? GColors.accent : GColors.textDim,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          mode.label,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        if (mode == TranscribeMode.hybrid) ...[
                          const SizedBox(width: 6),
                          const TagChip('推奨', color: GColors.ok),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      mode.description,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: GColors.textSub,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
