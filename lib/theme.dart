import 'package:flutter/material.dart';

/// 落ち着いたクール系ビジネスパレット（スレート × ディープティール）
class GColors {
  static const bgTop = Color(0xFF0B1220);
  static const bgMid = Color(0xFF111C2E);
  static const bgBottom = Color(0xFF0E2A33);
  static const accent = Color(0xFF5FB3C9); // 落ち着いたシアン
  static const accent2 = Color(0xFF7C8FD6); // スレートブルー
  static const text = Color(0xFFE6EDF5);
  static const textSub = Color(0xFF94A3B8);
  static const textDim = Color(0xFF64748B);
  static const rec = Color(0xFFE0626A);
  static const ok = Color(0xFF5BBF9A);
  static const warn = Color(0xFFD9A55B);
  static const glass = Color(0x14FFFFFF);
  static const glassBorder = Color(0x22FFFFFF);

  static const headerGradient = LinearGradient(
    colors: [Color(0xFF16324A), Color(0xFF1C2D4F), Color(0xFF233056)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const accentGradient = LinearGradient(
    colors: [Color(0xFF4F9FB8), Color(0xFF6A7FC8)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const bgGradient = LinearGradient(
    colors: [bgTop, bgMid, bgBottom],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
}

ThemeData buildTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: GColors.accent,
        brightness: Brightness.dark,
      ).copyWith(
        primary: GColors.accent,
        secondary: GColors.accent2,
        surface: const Color(0xFF142033),
        error: GColors.rec,
      );
  const font = [
    'Noto Sans JP',
    'Hiragino Sans',
    'Yu Gothic',
    'Meiryo',
    'sans-serif',
  ];
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: GColors.bgTop,
    fontFamilyFallback: font,
    textTheme: ThemeData.dark().textTheme.apply(
      bodyColor: GColors.text,
      displayColor: GColors.text,
      fontFamilyFallback: font,
    ),
    cardTheme: CardThemeData(
      color: GColors.glass,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: const Color(0xFF15233A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0x0FFFFFFF),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: GColors.glassBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: GColors.glassBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: GColors.accent, width: 1.4),
      ),
      labelStyle: const TextStyle(color: GColors.textSub),
      hintStyle: const TextStyle(color: GColors.textDim),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Color(0xFF1E2E48),
      contentTextStyle: TextStyle(color: GColors.text),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: GColors.accent,
        foregroundColor: const Color(0xFF06202A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    dividerColor: GColors.glassBorder,
  );
}
