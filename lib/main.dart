import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'models/app_settings.dart';
import 'screens/home_screen.dart';
import 'services/history_store.dart';
import 'services/meeting_controller.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );
  final settings = await AppSettings.load();
  final history = HistoryStore();
  try {
    await history.init();
  } catch (_) {}
  runApp(GisokuApp(controller: MeetingController(settings, history)));
}

class GisokuApp extends StatelessWidget {
  const GisokuApp({super.key, required this.controller});
  final MeetingController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '議速 Gisoku',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('ja', 'JP'),
      supportedLocales: const [Locale('ja', 'JP'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: HomeScreen(c: controller),
    );
  }
}
