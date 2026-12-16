/// 録音中に画面ロック/バックグラウンドでも動作を続けるための仕組み。
/// Web: 画面の自動消灯を防止（Screen Wake Lock）。
/// Android: フォアグラウンドサービス(マイク) ＋ WakeLock で、ロック中も録音・認識を継続。
library;

export 'background_keeper_native.dart'
    if (dart.library.js_interop) 'background_keeper_web.dart';
