import 'package:flutter/material.dart';

import '../models/meeting.dart';
import '../models/segment.dart';
import '../services/meeting_controller.dart';
import '../theme.dart';
import '../widgets/glass_card.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.c});
  final MeetingController c;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late List<Meeting> _items = widget.c.history.all();
  String _q = '';

  void _reload() => setState(() => _items = widget.c.history.all());

  @override
  Widget build(BuildContext context) {
    final list = _q.isEmpty
        ? _items
        : _items
              .where(
                (m) =>
                    m.title.contains(_q) ||
                    m.client.contains(_q) ||
                    m.project.contains(_q) ||
                    m.participants.any((p) => p.contains(_q)) ||
                    m.minutes.contains(_q) ||
                    m.segments.any((s) => s.text.contains(_q)),
              )
              .toList();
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
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const Text(
                      '会議履歴',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${_items.length}件',
                      style: const TextStyle(
                        color: GColors.textSub,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: TextField(
                  onChanged: (v) => setState(() => _q = v.trim()),
                  decoration: const InputDecoration(
                    hintText: '会議名・クライアント・案件・参加者・発言を検索',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                  ),
                ),
              ),
              Expanded(
                child: list.isEmpty
                    ? const Center(
                        child: Text(
                          '保存された会議はありません',
                          style: TextStyle(color: GColors.textDim),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (ctx, i) => _tile(list[i]),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tile(Meeting m) {
    final d = m.startedAt;
    final isCurrent = m.id == widget.c.meeting.id;
    return GestureDetector(
      onTap: () async {
        await widget.c.openMeeting(m);
        if (mounted) Navigator.pop(context);
      },
      child: GlassCard(
        accent: isCurrent ? GColors.accent : null,
        padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (m.client.isNotEmpty || m.project.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (m.client.isNotEmpty) m.client,
                        if (m.project.isNotEmpty) m.project,
                      ].join(' / '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: GColors.accent2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    '${d.year}/${d.month}/${d.day} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}'
                    '  ·  ${formatClock(m.durationSec)}  ·  発言${m.segments.length}件',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: GColors.textSub,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [
                      if (isCurrent)
                        const TagChip('表示中', color: GColors.accent),
                      if (m.minutes.isNotEmpty)
                        const TagChip(
                          '議事録あり',
                          color: GColors.ok,
                          icon: Icons.check,
                        ),
                      if (m.participants.isNotEmpty)
                        TagChip(
                          '参加者${m.participants.length}名',
                          color: GColors.textSub,
                          icon: Icons.group_outlined,
                        ),
                      if (m.summary.isNotEmpty)
                        const TagChip('要約あり', color: GColors.accent2),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: '削除',
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: GColors.textDim,
              ),
              onPressed: isCurrent
                  ? null
                  : () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('会議を削除しますか？'),
                          content: Text(m.title),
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
                        await widget.c.history.delete(m.id);
                        _reload();
                      }
                    },
            ),
          ],
        ),
      ),
    );
  }
}
