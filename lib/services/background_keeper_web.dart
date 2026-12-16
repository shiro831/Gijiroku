import 'package:wakelock_plus/wakelock_plus.dart';

/// Web版: ブラウザは画面ロック中のマイクを止めるため、
/// 自動消灯を防止し「Blackタブ」で画面を暗くして使う想定。
class BackgroundKeeper {
  static bool _on = false;

  /// 画面ロック中も録音を継続できるか
  static const bool backgroundCapable = false;

  static Future<void> enable() async {
    _on = true;
    try {
      await WakelockPlus.enable();
    } catch (_) {}
  }

  static Future<void> disable() async {
    _on = false;
    try {
      await WakelockPlus.disable();
    } catch (_) {}
  }

  /// アプリ復帰時にWake Lockを取り直す（ブラウザは非表示で解除するため）
  static Future<void> reapply() async {
    if (_on) await enable();
  }
}
