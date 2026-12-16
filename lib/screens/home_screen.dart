import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../models/app_settings.dart';
import '../services/export_util.dart';
import '../services/meeting_controller.dart';
import '../theme.dart';
import '../widgets/glass_card.dart';
import '../widgets/meeting_info_card.dart';
import '../widgets/record_panel.dart';
import '../widgets/sections.dart';
import 'history_screen.dart';
import 'minutes_sheet.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.c});
  final MeetingController c;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  StreamSubscription<String>? _sub;
  MeetingController get c => widget.c;

  @override
  void initState() {
    super.initState();
    _sub = c.toasts.listen((m) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(m), duration: const Duration(seconds: 3)),
        );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!c.settings.hasApiKey) {
        c.toast('⚙設定でOpenAI APIキーを入力すると、高精度文字起こし・翻訳・要約が使えます');
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _push(Widget w) => Navigator.of(context).push(
    PageRouteBuilder(
      pageBuilder: (_, _, _) => w,
      transitionsBuilder: (_, a, _, child) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.03),
            end: Offset.zero,
          ).animate(a),
          child: child,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => Scaffold(
        backgroundColor: GColors.bgTop,
        body: Container(
          decoration: const BoxDecoration(gradient: GColors.bgGradient),
          child: Stack(
            children: [
              // 背景の控えめな光
              Positioned(
                top: -120,
                right: -80,
                child: _glow(
                  const Color(0xFFB9C6F5).withValues(alpha: 0.55),
                  360,
                ),
              ),
              Positioned(
                bottom: 80,
                left: -120,
                child: _glow(
                  const Color(0xFFA8E0EA).withValues(alpha: 0.50),
                  340,
                ),
              ),
              SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Column(
                      children: [
                        _header(),
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(14, 10, 14, 110),
                            children: [
                              _titleRow(),
                              const SizedBox(height: 10),
                              MeetingInfoCard(c: c),
                              const SizedBox(height: 14),
                              RecordPanel(c: c, onModeTap: _pickMode),
                              if (c.statusMessage != null &&
                                  !c.isRecording) ...[
                                const SizedBox(height: 10),
                                _statusBar(c.statusMessage!),
                              ],
                              const SizedBox(height: 14),
                              TranscriptSection(c: c),
                              const SizedBox(height: 14),
                              TranslationSection(c: c),
                              const SizedBox(height: 14),
                              SummarySection(c: c),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(left: 0, right: 0, bottom: 0, child: _bottomBar()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _glow(Color color, double size) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    ),
  );

  /// sticky・1行スリムヘッダー
  Widget _header() {
    return Container(
      height: 54,
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 0),
      padding: const EdgeInsets.only(left: 14, right: 4),
      decoration: BoxDecoration(
        gradient: GColors.headerGradient,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3F6FB5).withValues(alpha: 0.28),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          const Text(
            '議ログ',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: 3,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 10),
          const Flexible(
            child: Text(
              'MEETING SCRIBE',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: kLatinFont,
                fontSize: 9.5,
                letterSpacing: 1.6,
                color: Color(0xDDFFFFFF),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: '会議履歴',
            onPressed: c.isRecording ? null : () => _push(HistoryScreen(c: c)),
            icon: const Icon(Icons.history_rounded, color: Colors.white),
          ),
          PopupMenuButton<String>(
            tooltip: 'メニュー',
            icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
            onSelected: _onMenu,
            itemBuilder: (_) => [
              _menuItem(
                'new',
                Icons.add_rounded,
                '新しい会議',
                enabled: !c.busy && !c.isRecording,
              ),
              _menuItem(
                'import',
                Icons.upload_file_rounded,
                '音声ファイルをインポート',
                enabled: !c.busy && !c.isRecording,
              ),
              _menuItem('copy', Icons.copy_all_rounded, '全文コピー'),
              _menuItem('md', Icons.download_rounded, 'Markdown保存'),
            ],
          ),
          IconButton(
            tooltip: '設定',
            onPressed: c.isRecording ? null : () => _push(SettingsScreen(c: c)),
            icon: const Icon(
              Icons.settings_outlined,
              color: Colors.white,
              semanticLabel: '設定',
            ),
          ),
        ],
      ),
    );
  }

  PopupMenuItem<String> _menuItem(
    String v,
    IconData i,
    String t, {
    bool enabled = true,
  }) => PopupMenuItem(
    value: v,
    enabled: enabled,
    child: Row(
      children: [
        Icon(i, size: 18, color: enabled ? GColors.textSub : GColors.textDim),
        const SizedBox(width: 12),
        Text(t, style: const TextStyle(fontSize: 14)),
      ],
    ),
  );

  Future<void> _onMenu(String v) async {
    switch (v) {
      case 'new':
        if (c.segments.isNotEmpty) {
          final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('新しい会議を始めますか？'),
              content: const Text('現在の会議は履歴に保存されます。'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('キャンセル'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('開始'),
                ),
              ],
            ),
          );
          if (ok != true) return;
        }
        await c.newMeeting();
      case 'import':
        final r = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: [
            'mp3',
            'm4a',
            'wav',
            'webm',
            'mp4',
            'mpeg',
            'mpga',
            'ogg',
            'flac',
          ],
          withData: true,
        );
        final f = r?.files.single;
        if (f?.bytes != null) await c.importAudio(f!.bytes!, f.name);
      case 'copy':
        await ExportUtil.copy(c.fullPackage());
        c.toast('議事録＋要約＋文字起こし（対訳）をコピーしました');
      case 'md':
        final ok = await ExportUtil.saveMarkdown(
          '${ExportUtil.safeName(c.meeting.title)}.md',
          c.fullPackage(),
        );
        if (ok) c.toast('Markdownを保存しました');
    }
  }

  Widget _titleRow() {
    final d = c.meeting.startedAt;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: c.isRecording ? null : _rename,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        c.meeting.title,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.edit_outlined,
                      size: 14,
                      color: GColors.textDim,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Text(
            '${d.year}/${d.month}/${d.day}',
            style: const TextStyle(fontSize: 12, color: GColors.textDim),
          ),
        ],
      ),
    );
  }

  Widget _statusBar(String m) => GlassCard(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    child: Row(
      children: [
        const SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            m,
            style: const TextStyle(fontSize: 13, color: GColors.textSub),
          ),
        ),
      ],
    ),
  );

  Future<void> _rename() async {
    final tc = TextEditingController(text: c.meeting.title);
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('会議名'),
        content: TextField(controller: tc, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('キャンセル'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, tc.text),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (r != null) c.renameMeeting(r);
  }

  Future<void> _pickMode() async {
    final m = await showModalBottomSheet<TranscribeMode>(
      context: context,
      backgroundColor: GColors.sheet,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '文字起こしモード',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              for (final m in TranscribeMode.values)
                ListTile(
                  onTap: () => Navigator.pop(ctx, m),
                  leading: Icon(
                    c.settings.mode == m
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: c.settings.mode == m
                        ? GColors.accent
                        : GColors.textDim,
                  ),
                  title: Row(
                    children: [
                      Text(m.label),
                      if (m == TranscribeMode.hybrid) ...[
                        const SizedBox(width: 6),
                        const TagChip('推奨', color: GColors.ok),
                      ],
                    ],
                  ),
                  subtitle: Text(
                    m.description,
                    style: const TextStyle(
                      fontSize: 12,
                      color: GColors.textSub,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (m != null) {
      c.settings.mode = m;
      await c.settings.save();
      c.refresh();
    }
  }

  Widget _bottomBar() {
    return Container(
      padding: EdgeInsets.fromLTRB(
        14,
        12,
        14,
        12 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            GColors.bgBottom.withValues(alpha: 0),
            GColors.bgBottom.withValues(alpha: 0.96),
          ],
          begin: Alignment.topCenter,
          end: Alignment.center,
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 732),
          child: Row(
            children: [
              Expanded(
                child: _barButton(
                  icon: Icons.description_outlined,
                  label: c.generatingMinutes ? '生成中…' : '議事録生成',
                  gradient: GColors.accentGradient,
                  onTap: c.isRecording || c.generatingMinutes
                      ? null
                      : () async {
                          if (c.meeting.minutes.isEmpty) {
                            unawaited(c.generateMinutes());
                          }
                          await showMinutesSheet(context, c);
                        },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _barButton(
                  icon: c.settings.emailJsReady
                      ? Icons.send_rounded
                      : Icons.mail_outline_rounded,
                  label: 'メール送付',
                  onTap: c.isRecording
                      ? null
                      : () => showMinutesSheet(context, c),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _barButton({
    required IconData icon,
    required String label,
    VoidCallback? onTap,
    Gradient? gradient,
  }) {
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Ink(
            height: 50,
            decoration: BoxDecoration(
              gradient: gradient,
              color: gradient == null ? Colors.white : null,
              borderRadius: BorderRadius.circular(14),
              border: gradient == null
                  ? Border.all(color: GColors.glassBorder)
                  : null,
              boxShadow: gradient != null
                  ? [
                      BoxShadow(
                        color: GColors.accent2.withValues(alpha: 0.30),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ]
                  : GColors.softShadow,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: gradient != null ? Colors.white : GColors.accent,
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: gradient != null ? Colors.white : GColors.text,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
