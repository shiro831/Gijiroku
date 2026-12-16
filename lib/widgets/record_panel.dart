import 'package:flutter/material.dart';

import '../models/app_settings.dart';
import '../models/segment.dart';
import '../services/meeting_controller.dart';
import '../theme.dart';
import 'glass_card.dart';

/// 録音ボタン＋音声レベルメーター（14本）＋タイマー
class RecordPanel extends StatelessWidget {
  const RecordPanel({super.key, required this.c, required this.onModeTap});
  final MeetingController c;
  final VoidCallback onModeTap;

  @override
  Widget build(BuildContext context) {
    final rec = c.isRecording;
    final mode = c.activeMode ?? c.settings.mode;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Row(
        children: [
          _MicButton(c: c),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      formatClock(
                        c.isRecording ? c.elapsed : c.meeting.durationSec,
                      ),
                      style: TextStyle(
                        fontFamily: kLatinFont,
                        fontSize: 30,
                        fontWeight: FontWeight.w300,
                        letterSpacing: 1.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: rec ? GColors.text : GColors.textSub,
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (rec)
                      const TagChip(
                        'REC',
                        color: GColors.rec,
                        icon: Icons.circle,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 26,
                  child: LevelMeter(levels: c.levelHistory, active: rec),
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: rec ? null : onModeTap,
                  borderRadius: BorderRadius.circular(20),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TagChip(
                        mode.label,
                        color: mode == TranscribeMode.hybrid
                            ? GColors.accent
                            : GColors.accent2,
                        icon: Icons.graphic_eq,
                      ),
                      const SizedBox(width: 6),
                      TagChip(
                        c.settings.recogLang == 'ja-JP'
                            ? '認識: 日本語'
                            : '認識: English',
                        color: GColors.textSub,
                      ),
                      if (!rec) ...[
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.expand_more,
                          size: 16,
                          color: GColors.textDim,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MicButton extends StatefulWidget {
  const _MicButton({required this.c});
  final MeetingController c;

  @override
  State<_MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<_MicButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final rec = c.isRecording;
    final finishing = c.state == RecState.finishing;
    if (rec && !_pulse.isAnimating) {
      _pulse.repeat();
    } else if (!rec && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.reset();
    }
    return Semantics(
      button: true,
      label: rec ? '録音を停止' : '録音を開始',
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) {
          final v = _pulse.value;
          return Container(
            width: 84,
            height: 84,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: (rec ? GColors.rec : GColors.accent).withValues(
                    alpha: rec ? 0.35 * (1 - v) : 0.22,
                  ),
                  blurRadius: rec ? 10 + 24 * v : 22,
                  spreadRadius: rec ? 2 + 8 * v : 0,
                ),
              ],
            ),
            child: child,
          );
        },
        child: Material(
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: rec
                  ? const LinearGradient(
                      colors: [Color(0xFFE0626A), Color(0xFFB8474F)],
                    )
                  : GColors.accentGradient,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.25),
                width: 1.5,
              ),
            ),
            child: InkWell(
              onTap: finishing || c.transcribing ? null : c.toggleRecording,
              child: Center(
                child: finishing
                    ? const SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        rec ? Icons.stop_rounded : Icons.mic_rounded,
                        size: 34,
                        color: Colors.white,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LevelMeter extends StatelessWidget {
  const LevelMeter({super.key, required this.levels, required this.active});
  final List<double> levels;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, cons) {
        final n = levels.length;
        final gap = 4.0;
        final w = ((cons.maxWidth - gap * (n - 1)) / n).clamp(2.0, 10.0);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (var i = 0; i < n; i++) ...[
              AnimatedContainer(
                duration: const Duration(milliseconds: 110),
                width: w,
                height: 4 + 22 * (active ? levels[i].clamp(0.0, 1.0) : 0),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  gradient: active
                      ? LinearGradient(
                          colors: [
                            GColors.accent.withValues(alpha: 0.9),
                            GColors.accent2.withValues(alpha: 0.9),
                          ],
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                        )
                      : null,
                  color: active
                      ? null
                      : GColors.textDim.withValues(alpha: 0.35),
                ),
              ),
              if (i < n - 1) SizedBox(width: gap),
            ],
          ],
        );
      },
    );
  }
}

/// 録音タブ以外で表示する細い録音バー（どのタブからでも開始/停止できる）
class MiniRecordBar extends StatelessWidget {
  const MiniRecordBar({super.key, required this.c});
  final MeetingController c;

  @override
  Widget build(BuildContext context) {
    final rec = c.isRecording;
    final finishing = c.state == RecState.finishing;
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: rec ? '録音を停止' : '録音を開始',
            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: finishing || c.transcribing ? null : c.toggleRecording,
                child: Ink(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: rec
                        ? const LinearGradient(
                            colors: [Color(0xFFE0626A), Color(0xFFB8474F)],
                          )
                        : GColors.accentGradient,
                  ),
                  child: finishing
                      ? const Padding(
                          padding: EdgeInsets.all(11),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          rec ? Icons.stop_rounded : Icons.mic_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            formatClock(rec ? c.elapsed : c.meeting.durationSec),
            style: TextStyle(
              fontFamily: kLatinFont,
              fontSize: 20,
              fontWeight: FontWeight.w300,
              letterSpacing: 1.2,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: rec ? GColors.text : GColors.textSub,
            ),
          ),
          const SizedBox(width: 10),
          if (rec) const TagChip('REC', color: GColors.rec, icon: Icons.circle),
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: 22,
              child: LevelMeter(levels: c.levelHistory, active: rec),
            ),
          ),
        ],
      ),
    );
  }
}
