import 'package:flutter/material.dart';

/// 明るくクールなビジネスパレット（アイスブルー × ミストラベンダー × ディープネイビー文字）
class GColors {
  // 背景
  static const bgTop = Color(0xFFF3F7FB);
  static const bgMid = Color(0xFFEAF1F8);
  static const bgBottom = Color(0xFFEEF0FA);

  // アクセント
  static const accent = Color(0xFF2B8CA8); // ディープティール
  static const accent2 = Color(0xFF5B6FD0); // スレートブルー
  static const ok = Color(0xFF2E9C7A); // セージグリーン
  static const warn = Color(0xFFC98A2B); // アンバー
  static const rec = Color(0xFFE05A66); // コーラルレッド

  // 文字
  static const text = Color(0xFF1B2638);
  static const textSub = Color(0xFF55637A);
  static const textDim = Color(0xFF8E9AB0);

  // ガラス
  static const glass = Color(0xB3FFFFFF);
  static const glassBorder = Color(0xFFE1E8F2);
  static const surface = Colors.white;
  static const sheet = Color(0xFFFAFCFE);

  static const headerGradient = LinearGradient(
    colors: [Color(0xFF2B8CA8), Color(0xFF4A7CC9), Color(0xFF6A6FD3)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const accentGradient = LinearGradient(
    colors: [Color(0xFF2FA0B8), Color(0xFF5B6FD0)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const bgGradient = LinearGradient(
    colors: [bgTop, bgMid, bgBottom],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static List<BoxShadow> softShadow = [
    BoxShadow(
      color: const Color(0xFF3A5A8C).withValues(alpha: 0.08),
      blurRadius: 24,
      offset: const Offset(0, 8),
    ),
    BoxShadow(
      color: const Color(0xFF3A5A8C).withValues(alpha: 0.04),
      blurRadius: 4,
      offset: const Offset(0, 1),
    ),
  ];
}

/// 日本語は Zen Kaku Gothic New、英数字見出しは Outfit
const kJaFont = 'ZenKakuGothicNew';
const kLatinFont = 'Outfit';
const kFontFallback = [
  'ZenKakuGothicNew',
  'Hiragino Sans',
  'Hiragino Kaku Gothic ProN',
  'Yu Gothic',
  'Meiryo',
  'Noto Sans JP',
  'sans-serif',
];

ThemeData buildTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: GColors.accent,
        brightness: Brightness.light,
      ).copyWith(
        primary: GColors.accent,
        secondary: GColors.accent2,
        surface: GColors.surface,
        onSurface: GColors.text,
        error: GColors.rec,
      );
  final baseText = ThemeData.light().textTheme.apply(
    bodyColor: GColors.text,
    displayColor: GColors.text,
    fontFamily: kJaFont,
    fontFamilyFallback: kFontFallback,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: kJaFont,
    fontFamilyFallback: kFontFallback,
    scaffoldBackgroundColor: GColors.bgTop,
    textTheme: baseText,
    cardTheme: CardThemeData(
      color: GColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: GColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titleTextStyle: const TextStyle(
        fontFamily: kJaFont,
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: GColors.text,
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: GColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: GColors.sheet,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFF5F8FC),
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
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: GColors.text,
      contentTextStyle: const TextStyle(
        color: Colors.white,
        fontFamily: kJaFont,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: GColors.accent,
        foregroundColor: Colors.white,
        textStyle: const TextStyle(
          fontFamily: kJaFont,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: GColors.accent,
        side: const BorderSide(color: GColors.glassBorder),
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Colors.white : null,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? GColors.accent : null,
      ),
    ),
    dividerColor: GColors.glassBorder,
  );
}
