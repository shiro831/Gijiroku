import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

import '../theme.dart';

class MdView extends StatelessWidget {
  const MdView(this.data, {super.key, this.compact = false});
  final String data;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(
      color: GColors.text,
      fontSize: compact ? 13.5 : 14.5,
      height: 1.6,
    );
    return MarkdownBody(
      data: data,
      selectable: true,
      styleSheet: MarkdownStyleSheet(
        p: base,
        listBullet: base.copyWith(color: GColors.accent),
        h1: base.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
        h2: base.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: GColors.accent,
        ),
        h3: base.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: const Color(0xFFA9C7E8),
        ),
        h2Padding: const EdgeInsets.only(top: 10),
        h3Padding: const EdgeInsets.only(top: 8),
        strong: base.copyWith(fontWeight: FontWeight.w700),
        code: base.copyWith(
          backgroundColor: Colors.white.withValues(alpha: 0.06),
          fontFamily: 'monospace',
        ),
        horizontalRuleDecoration: const BoxDecoration(
          border: Border(top: BorderSide(color: GColors.glassBorder)),
        ),
        blockSpacing: compact ? 6 : 10,
      ),
    );
  }
}
