import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 真っ黒の画面。録音中であることが周囲から分からないよう、
/// 録音表示・タイマー・通知(トースト)などを一切出さない。
/// ダブルタップで元の画面に戻る。
class BlackScreen extends StatefulWidget {
  const BlackScreen({super.key, required this.onExit});
  final VoidCallback onExit;

  @override
  State<BlackScreen> createState() => _BlackScreenState();
}

class _BlackScreenState extends State<BlackScreen> {
  bool _hint = true;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _t = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _hint = false);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onDoubleTap: widget.onExit,
        child: SizedBox.expand(
          child: Align(
            alignment: const Alignment(0, 0.82),
            child: AnimatedOpacity(
              opacity: _hint ? 1 : 0,
              duration: const Duration(milliseconds: 700),
              child: const Text(
                'ダブルタップで戻る',
                style: TextStyle(color: Color(0xFF3C3C3C), fontSize: 12),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
