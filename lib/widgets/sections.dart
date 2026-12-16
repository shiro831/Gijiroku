import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/app_settings.dart';
import '../models/segment.dart';
import '../services/meeting_controller.dart';
import '../theme.dart';
import 'glass_card.dart';
import 'markdown_view.dart';

/// 自動で末尾へスクロールする固定高さリスト
class _AutoScrollList extends StatefulWidget {
  const _AutoScrollList({
    required this.itemCount,
    required this.itemBuilder,
    required this.height,
    this.footer,
    required this.empty,
    this.fill = false,
  });

  /// true: 親の高さいっぱいに広がる（タブ画面用。Expanded内で使う）
  final bool fill;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double height;
  final Widget? footer;
  final Widget empty;

  @override
  State<_AutoScrollList> createState() => _AutoScrollListState();
}

class _AutoScrollListState extends State<_AutoScrollList> {
  final _sc = ScrollController();
  bool _stick = true;

  @override
  void initState() {
    super.initState();
    _sc.addListener(() {
      if (!_sc.hasClients) return;
      _stick = _sc.position.pixels >= _sc.position.maxScrollExtent - 40;
    });
  }

  @override
  void didUpdateWidget(covariant _AutoScrollList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_stick) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_sc.hasClients) {
          _sc.animateTo(
            _sc.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasFooter = widget.footer != null;
    if (widget.itemCount == 0 && !hasFooter) {
      return widget.fill
          ? Center(child: widget.empty)
          : SizedBox(height: 120, child: Center(child: widget.empty));
    }
    if (widget.fill) {
      return Scrollbar(
        controller: _sc,
        child: ListView.builder(
          controller: _sc,
          padding: const EdgeInsets.only(right: 6),
          itemCount: widget.itemCount + (hasFooter ? 1 : 0),
          itemBuilder: (ctx, i) => i == widget.itemCount
              ? widget.footer!
              : widget.itemBuilder(ctx, i),
        ),
      );
    }
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: widget.height),
      child: Scrollbar(
        controller: _sc,
        child: ListView.builder(
          controller: _sc,
          shrinkWrap: true,
          padding: const EdgeInsets.only(right: 6),
          itemCount: widget.itemCount + (hasFooter ? 1 : 0),
          itemBuilder: (ctx, i) => i == widget.itemCount
              ? widget.footer!
              : widget.itemBuilder(ctx, i),
        ),
      ),
    );
  }
}

/// タブ画面では残りの高さいっぱいに広げる
Widget _fillWrap(bool fill, Widget child) =>
    fill ? Expanded(child: child) : child;

class _EmptyHint extends StatelessWidget {
  const _EmptyHint(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: GColors.textDim, size: 28),
      const SizedBox(height: 8),
      Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: GColors.textDim,
          fontSize: 12.5,
          height: 1.5,
        ),
      ),
    ],
  );
}

// ───────────────────────── 文字起こし ─────────────────────────

class TranscriptSection extends StatelessWidget {
  const TranscriptSection({super.key, required this.c, this.fill = false});
  final MeetingController c;
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final segs = c.segments;
    final pendingHq = segs.where((s) => s.pendingHq).length;
    return GlassCard(
      expand: fill,
      accent: GColors.accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
        children: [
          SectionHeader(
            icon: Icons.subject_rounded,
            title: '文字起こし',
            en: 'TRANSCRIPT',
            sub: '${segs.length}件',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (c.pendingChunks > 0)
                  const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: TagChip(
                      '送信中',
                      color: GColors.accent2,
                      icon: Icons.cloud_upload_outlined,
                    ),
                  ),
                if (pendingHq > 0)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: TagChip('▲高精度化待ち $pendingHq', color: GColors.warn),
                  ),
                IconButton(
                  tooltip: '文字起こしをコピー（対訳込み）',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.copy_rounded,
                    size: 18,
                    color: GColors.textSub,
                  ),
                  onPressed: segs.isEmpty
                      ? null
                      : () {
                          Clipboard.setData(
                            ClipboardData(text: c.transcriptWithTranslation()),
                          );
                          c.toast('文字起こし（対訳込み）をコピーしました');
                        },
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _fillWrap(
            fill,
            _AutoScrollList(
              fill: fill,
              height: 300,
              itemCount: segs.length,
              empty: const _EmptyHint(
                Icons.mic_none_rounded,
                'マイクボタンで録音を開始すると\nここにリアルタイムで文字起こしが表示されます',
              ),
              footer: c.interim.isNotEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        '${c.interim}…',
                        style: const TextStyle(
                          color: GColors.textDim,
                          fontStyle: FontStyle.italic,
                          fontSize: 14,
                        ),
                      ),
                    )
                  : null,
              itemBuilder: (ctx, i) => _SegmentTile(c: c, s: segs[i]),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentTile extends StatelessWidget {
  const _SegmentTile({required this.c, required this.s});
  final MeetingController c;
  final Segment s;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onLongPress: () => _edit(context),
      onDoubleTap: () => _edit(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 58,
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  formatClock(s.recT),
                  style: const TextStyle(
                    fontSize: 11,
                    color: GColors.textDim,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (s.speaker != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        s.speaker!,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: GColors.accent2,
                        ),
                      ),
                    ),
                  Text(
                    s.text,
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.55,
                      color: s.draft ? GColors.textDim : GColors.text,
                    ),
                  ),
                  if (s.pendingHq)
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Text(
                        '▲高精度化待ち',
                        style: TextStyle(fontSize: 10.5, color: GColors.warn),
                      ),
                    ),
                ],
              ),
            ),
            if (s.source != 'browser')
              Padding(
                padding: const EdgeInsets.only(left: 6, top: 4),
                child: Icon(
                  s.source == 'import' ? Icons.upload_file : Icons.auto_awesome,
                  size: 12,
                  color: GColors.accent.withValues(alpha: 0.7),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context) async {
    final tc = TextEditingController(text: s.text);
    final sc = TextEditingController(text: s.speaker ?? '');
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('発言を編集', style: TextStyle(fontSize: 17)),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (c.meeting.participants.isNotEmpty) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final p in c.meeting.participants)
                        ActionChip(
                          label: Text(
                            p,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => sc.text = p,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: sc,
                decoration: const InputDecoration(
                  labelText: '話者（任意）',
                  hintText: '例: 田中',
                  prefixIcon: Icon(Icons.person_outline, size: 18),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: tc,
                maxLines: 5,
                minLines: 2,
                decoration: const InputDecoration(labelText: '発言内容'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'delete'),
            child: const Text('削除', style: TextStyle(color: GColors.rec)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('キャンセル'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (res == 'save') {
      c.editSegment(s, text: tc.text, speaker: sc.text);
    } else if (res == 'delete') {
      c.deleteSegment(s);
    }
  }
}

// ───────────────────────── 翻訳 ─────────────────────────

class TranslationSection extends StatelessWidget {
  const TranslationSection({super.key, required this.c, this.fill = false});
  final MeetingController c;
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final segs = c.segments.where((s) => (s.tr ?? '').isNotEmpty).toList();
    final mode = c.settings.translateMode;
    return GlassCard(
      expand: fill,
      accent: GColors.accent2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
        children: [
          SectionHeader(
            icon: Icons.translate_rounded,
            title: '翻訳',
            en: 'TRANSLATION',
            sub: mode.label,
            color: GColors.accent2,
            trailing: c.translating
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: GColors.accent2,
                    ),
                  )
                : IconButton(
                    tooltip: '全発言を再翻訳',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.refresh_rounded,
                      size: 18,
                      color: GColors.textSub,
                    ),
                    onPressed: c.segments.isEmpty || !c.settings.hasApiKey
                        ? null
                        : c.retranslateAll,
                  ),
          ),
          const SizedBox(height: 10),
          _fillWrap(
            fill,
            _AutoScrollList(
              fill: fill,
              height: 260,
              itemCount: segs.length,
              empty: _EmptyHint(
                Icons.translate_rounded,
                !c.settings.hasApiKey
                    ? '翻訳にはOpenAI APIキーが必要です（⚙設定）'
                    : mode == TranslateMode.off
                    ? '翻訳はオフになっています'
                    : '日本語の発言は英語に、英語の発言は日本語に\n自動で翻訳されます',
              ),
              itemBuilder: (ctx, i) {
                final s = segs[i];
                final label = (s.trLang ?? 'en').toUpperCase();
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 2, right: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color:
                              (label == 'EN' ? GColors.accent2 : GColors.accent)
                                  .withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: label == 'EN'
                                ? GColors.accent2
                                : GColors.accent,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.tr!,
                              style: const TextStyle(
                                fontSize: 14.5,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              s.text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: GColors.textDim,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── ライブ要約 ─────────────────────────

class SummarySection extends StatelessWidget {
  const SummarySection({super.key, required this.c, this.fill = false});
  final MeetingController c;
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final every = c.settings.summaryEvery;
    return GlassCard(
      expand: fill,
      accent: GColors.ok,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
        children: [
          SectionHeader(
            icon: Icons.insights_rounded,
            title: 'ライブ要約',
            en: 'LIVE SUMMARY',
            sub: every == 0 ? '自動更新オフ' : '$every件ごと更新',
            color: GColors.ok,
            trailing: c.summarizing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: GColors.ok,
                    ),
                  )
                : TextButton.icon(
                    onPressed: () => c.updateSummary(manual: true),
                    icon: const Icon(Icons.autorenew_rounded, size: 16),
                    label: const Text('更新', style: TextStyle(fontSize: 12.5)),
                    style: TextButton.styleFrom(
                      foregroundColor: GColors.ok,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
          ),
          const SizedBox(height: 8),
          if (c.meeting.summary.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: _SummaryChip(
                      '前提・事実関係',
                      Icons.fact_check_outlined,
                      GColors.accent2,
                    ),
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: _SummaryChip(
                      '決定事項',
                      Icons.gavel_rounded,
                      GColors.accent,
                    ),
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: _SummaryChip(
                      'アクション',
                      Icons.task_alt_rounded,
                      GColors.ok,
                    ),
                  ),
                ],
              ),
            )
          else
            _fillWrap(
              fill,
              fill
                  ? SingleChildScrollView(
                      child: MdView(c.meeting.summary, compact: true),
                    )
                  : MdView(c.meeting.summary, compact: true),
            ),
        ],
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 14),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color.withValues(alpha: 0.22)),
    ),
    child: Column(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 12,
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 2),
        const Text('—', style: TextStyle(fontSize: 11, color: GColors.textDim)),
      ],
    ),
  );
}
