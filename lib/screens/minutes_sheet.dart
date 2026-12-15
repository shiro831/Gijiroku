import 'package:flutter/material.dart';

import '../services/export_util.dart';
import '../services/meeting_controller.dart';
import '../theme.dart';
import '../widgets/markdown_view.dart';

/// 議事録モーダル（送付・コピー・MD保存はフルパッケージ）
Future<void> showMinutesSheet(BuildContext context, MeetingController c) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _MinutesSheet(c: c),
  );
}

class _MinutesSheet extends StatefulWidget {
  const _MinutesSheet({required this.c});
  final MeetingController c;

  @override
  State<_MinutesSheet> createState() => _MinutesSheetState();
}

class _MinutesSheetState extends State<_MinutesSheet> {
  late final TextEditingController _to = TextEditingController(
    text: widget.c.settings.emailTo,
  );
  bool _sending = false;

  @override
  void dispose() {
    _to.dispose();
    super.dispose();
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final h = MediaQuery.of(context).size.height;
        return Container(
          height: h * 0.9,
          decoration: const BoxDecoration(
            color: Color(0xFF111C2E),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: GColors.glassBorder)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: GColors.textDim,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.description_outlined,
                        color: GColors.accent,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          '議事録',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: c.generatingMinutes
                            ? null
                            : c.generateMinutes,
                        icon: const Icon(Icons.autorenew_rounded, size: 18),
                        label: Text(c.meeting.minutes.isEmpty ? '生成' : '再生成'),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: c.generatingMinutes
                      ? const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(),
                              SizedBox(height: 14),
                              Text(
                                '議事録を生成しています…',
                                style: TextStyle(color: GColors.textSub),
                              ),
                            ],
                          ),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                          child: c.meeting.minutes.isEmpty
                              ? const Padding(
                                  padding: EdgeInsets.only(top: 60),
                                  child: Center(
                                    child: Text(
                                      'まだ議事録がありません。\n「生成」を押してください。',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: GColors.textDim),
                                    ),
                                  ),
                                )
                              : MdView(c.meeting.minutes),
                        ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _to,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                hintText: '送付先メールアドレス',
                                prefixIcon: Icon(
                                  Icons.alternate_email,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            onPressed: _sending ? null : _send,
                            icon: _sending
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Icon(
                                    c.settings.emailJsReady
                                        ? Icons.send_rounded
                                        : Icons.drafts_outlined,
                                    size: 18,
                                  ),
                            label: Text(c.settings.emailJsReady ? '送信' : '下書き'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                await ExportUtil.copy(c.fullPackage());
                                _snack('議事録＋要約＋文字起こし（対訳）をコピーしました');
                              },
                              icon: const Icon(Icons.copy_rounded, size: 17),
                              label: const Text('全文コピー'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final ok = await ExportUtil.saveMarkdown(
                                  '${ExportUtil.safeName(c.meeting.title)}.md',
                                  c.fullPackage(),
                                );
                                if (ok) _snack('Markdownを保存しました');
                              },
                              icon: const Icon(
                                Icons.download_rounded,
                                size: 17,
                              ),
                              label: const Text('MD保存'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _send() async {
    final c = widget.c;
    final to = _to.text.trim();
    if (to.isNotEmpty && to != c.settings.emailTo) {
      c.settings.emailTo = to;
      await c.settings.save();
    }
    if (c.settings.emailJsReady) {
      setState(() => _sending = true);
      await c.sendEmail(to: to);
      if (mounted) setState(() => _sending = false);
    } else {
      final ok = await ExportUtil.openMailDraft(
        to: to,
        subject: c.emailSubject,
        body: c.fullPackage(),
      );
      if (!ok) _snack('メールアプリを開けませんでした。「全文コピー」をご利用ください');
    }
  }
}
