import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:record/record.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Android: フォアグラウンドサービス(microphone)で画面ロック中も録音を継続。
class BackgroundKeeper {
  static bool _inited = false;
  static bool _on = false;

  static bool get backgroundCapable => Platform.isAndroid;

  static void _init() {
    if (_inited) return;
    _inited = true;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'gilog_running',
        channelName: '議ログ 動作中',
        channelDescription: 'バックグラウンドで動作している間に表示されます',
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: false,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
  }

  static Future<void> enable() async {
    _on = true;
    try {
      await WakelockPlus.enable();
    } catch (_) {}
    if (!Platform.isAndroid) return;
    try {
      _init();
      // 通知の許可（Android 13+）。拒否されてもサービス自体は動く
      final np = await FlutterForegroundTask.checkNotificationPermission();
      if (np != NotificationPermission.granted) {
        await FlutterForegroundTask.requestNotificationPermission();
      }
      // マイク権限が無い状態でmicrophone型サービスを起動すると失敗するため先に確認
      final rec = AudioRecorder();
      final ok = await rec.hasPermission();
      await rec.dispose();
      if (!ok) return;
      if (await FlutterForegroundTask.isRunningService) return;
      await FlutterForegroundTask.startService(
        serviceId: 4101,
        serviceTypes: [ForegroundServiceTypes.microphone],
        notificationTitle: '議ログ',
        notificationText: '動作中',
      );
    } catch (e) {
      if (kDebugMode) debugPrint('foreground service failed: $e');
    }
  }

  static Future<void> disable() async {
    _on = false;
    try {
      await WakelockPlus.disable();
    } catch (_) {}
    if (!Platform.isAndroid) return;
    try {
      if (await FlutterForegroundTask.isRunningService) {
        await FlutterForegroundTask.stopService();
      }
    } catch (_) {}
  }

  static Future<void> reapply() async {
    if (!_on) return;
    try {
      await WakelockPlus.enable();
    } catch (_) {}
  }
}
