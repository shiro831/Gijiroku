import 'dart:async';

import 'package:flutter/material.dart';

import '../services/meeting_controller.dart';
import '../theme.dart';
import 'glass_card.dart';

/// 会議情報（クライアント名・案件・参加者）入力カード
class MeetingInfoCard extends StatefulWidget {
  const MeetingInfoCard({super.key, required this.c});
  final MeetingController c;

  @override
  State<MeetingInfoCard> createState() => _MeetingInfoCardState();
}

class _MeetingInfoCardState extends State<MeetingInfoCard> {
  MeetingController get c => widget.c;
  late final TextEditingController _client;
  late final TextEditingController _project;
  final TextEditingController _participant = TextEditingController();
  final FocusNode _participantFocus = FocusNode();
  final FocusNode _clientFocus = FocusNode();
  final FocusNode _projectFocus = FocusNode();
  String _meetingId = '';
  bool _expanded = true;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _client = TextEditingController(text: c.meeting.client);
    _project = TextEditingController(text: c.meeting.project);
    _meetingId = c.meeting.id;
    _expanded = !c.meeting.hasInfo || c.segments.isEmpty;
  }

  @override
  void didUpdateWidget(covariant MeetingInfoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncIfMeetingChanged();
  }

  void _syncIfMeetingChanged() {
    if (_meetingId != c.meeting.id) {
      _meetingId = c.meeting.id;
      _client.text = c.meeting.client;
      _project.text = c.meeting.project;
      _participant.clear();
      _expanded = !c.meeting.hasInfo || c.segments.isEmpty;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _client.dispose();
    _project.dispose();
    _participant.dispose();
    _participantFocus.dispose();
    _clientFocus.dispose();
    _projectFocus.dispose();
    super.dispose();
  }

  void _saveText() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      c.updateInfo(client: _client.text, project: _project.text);
    });
  }

  void _addParticipants(String raw) {
    final names = raw
        .split(RegExp(r'[,、，;；\n]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (names.isEmpty) return;
    c.updateInfo(participants: [...c.meeting.participants, ...names]);
    _participant.clear();
    _participantFocus.requestFocus();
  }

  void _removeParticipant(String name) {
    c.updateInfo(
      participants: c.meeting.participants.where((p) => p != name).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    _syncIfMeetingChanged();
    final m = c.meeting;
    return GlassCard(
      accent: GColors.accent2,
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => setState(() => _expanded = !_expanded),
            child: SectionHeader(
              icon: Icons.badge_outlined,
              title: '会議情報',
              en: 'MEETING INFO',
              color: GColors.accent2,
              sub: _expanded ? null : _summaryLine(),
              trailing: Icon(
                _expanded
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                color: GColors.textDim,
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            sizeCurve: Curves.easeOutCubic,
            crossFadeState: _expanded
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            firstChild: Padding(
              padding: const EdgeInsets.only(top: 14, right: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, cons) {
                      final wide = cons.maxWidth > 520;
                      final clientField = _suggestField(
                        controller: _client,
                        label: 'クライアント名',
                        hint: '例：株式会社〇〇',
                        icon: Icons.apartment_rounded,
                        options: c.knownClients,
                        focusNode: _clientFocus,
                      );
                      final projectField = _suggestField(
                        controller: _project,
                        label: '案件',
                        hint: '例：新システム導入 定例会',
                        icon: Icons.work_outline_rounded,
                        options: c.knownProjects,
                        focusNode: _projectFocus,
                      );
                      if (wide) {
                        return Row(
                          children: [
                            Expanded(child: clientField),
                            const SizedBox(width: 10),
                            Expanded(child: projectField),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          clientField,
                          const SizedBox(height: 10),
                          projectField,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  _participantInput(),
                  if (m.participants.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final p in m.participants) _participantChip(p),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            secondChild: m.participants.isEmpty
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final p in m.participants)
                          _participantChip(p, removable: false),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  String? _summaryLine() {
    final m = c.meeting;
    final parts = [
      if (m.client.isNotEmpty) m.client,
      if (m.project.isNotEmpty) m.project,
    ];
    if (parts.isEmpty && m.participants.isEmpty) return 'タップして入力';
    return parts.isEmpty ? '参加者 ${m.participants.length}名' : parts.join(' / ');
  }

  Widget _suggestField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required List<String> options,
    required FocusNode focusNode,
  }) {
    return RawAutocomplete<String>(
      textEditingController: controller,
      focusNode: focusNode,
      optionsBuilder: (v) {
        final q = v.text.trim();
        if (q.isEmpty) return const Iterable<String>.empty();
        return options.where((o) => o.contains(q) && o != q).take(6);
      },
      onSelected: (_) => _saveText(),
      fieldViewBuilder: (ctx, tc, focus, onSubmit) => TextField(
        controller: tc,
        focusNode: focus,
        onChanged: (_) => _saveText(),
        onSubmitted: (_) {
          onSubmit();
          _saveText();
        },
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: Icon(icon, size: 18, color: GColors.textSub),
        ),
      ),
      optionsViewBuilder: (ctx, onSelected, opts) =>
          _optionsView(onSelected, opts),
    );
  }

  Widget _participantInput() {
    final known = c.knownParticipants;
    return RawAutocomplete<String>(
      textEditingController: _participant,
      focusNode: _participantFocus,
      optionsBuilder: (v) {
        final q = v.text.trim();
        if (q.isEmpty) return const Iterable<String>.empty();
        return known
            .where((o) => o.contains(q) && !c.meeting.participants.contains(o))
            .take(6);
      },
      onSelected: _addParticipants,
      fieldViewBuilder: (ctx, tc, focus, onSubmit) => TextField(
        controller: tc,
        focusNode: focus,
        textInputAction: TextInputAction.done,
        onSubmitted: _addParticipants,
        onChanged: (v) {
          if (v.contains(',') || v.contains('、') || v.contains('，')) {
            _addParticipants(v);
          }
        },
        decoration: InputDecoration(
          labelText: '参加者',
          hintText: '名前を入力して Enter（「、」区切りで複数可）',
          prefixIcon: const Icon(
            Icons.group_outlined,
            size: 18,
            color: GColors.textSub,
          ),
          suffixIcon: IconButton(
            tooltip: '参加者を追加',
            icon: const Icon(Icons.add_circle_rounded, color: GColors.accent2),
            onPressed: () => _addParticipants(_participant.text),
          ),
        ),
      ),
      optionsViewBuilder: (ctx, onSelected, opts) =>
          _optionsView(onSelected, opts),
    );
  }

  Widget _optionsView(
    AutocompleteOnSelected<String> onSelected,
    Iterable<String> opts,
  ) {
    return Align(
      alignment: Alignment.topLeft,
      child: Material(
        color: Colors.white,
        elevation: 6,
        shadowColor: const Color(0x223A5A8C),
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 220, maxWidth: 360),
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 6),
            shrinkWrap: true,
            children: [
              for (final o in opts)
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.history_rounded,
                    size: 16,
                    color: GColors.textDim,
                  ),
                  title: Text(o, style: const TextStyle(fontSize: 14)),
                  onTap: () => onSelected(o),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _participantChip(String name, {bool removable = true}) {
    final initial = name.characters.first;
    return Container(
      padding: EdgeInsets.fromLTRB(4, 4, removable ? 4 : 10, 4),
      decoration: BoxDecoration(
        color: GColors.accent2.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: GColors.accent2.withValues(alpha: 0.20)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: GColors.accentGradient,
            ),
            child: Text(
              initial,
              style: const TextStyle(
                fontSize: 11,
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            name,
            style: const TextStyle(
              fontSize: 13,
              color: GColors.text,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (removable)
            InkWell(
              customBorder: const CircleBorder(),
              onTap: () => _removeParticipant(name),
              child: const Padding(
                padding: EdgeInsets.all(3),
                child: Icon(
                  Icons.close_rounded,
                  size: 15,
                  color: GColors.textDim,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
