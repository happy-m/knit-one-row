import 'package:material_ui/material_ui.dart';

/// 색: 웹앱(뜨개한단)과 같은 Paper 바탕 + Mocha 버튼
class Palette {
  static const ink = Color(0xFF2F3B33);
  static const ground = Color(0xFFF5F5F3);
  static const white = Color(0xFFFFFFFF);
  static const line = Color(0xFFE3E3DF);
  static const mocha = Color(0xFF7A6252);
  static const highlight = Color(0xFFFFD86B);
  static const highlightLine = Color(0xFFE8B400);
  static const mark = Color(0xFFD9645A);
  static const muted = Color(0xFF777777);
}

ThemeData appTheme() {
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Pretendard',
    scaffoldBackgroundColor: Palette.ground,
    colorScheme: ColorScheme.fromSeed(seedColor: Palette.mocha, surface: Palette.ground, primary: Palette.mocha),
    appBarTheme: const AppBarTheme(backgroundColor: Palette.ground, foregroundColor: Palette.ink, elevation: 0),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(textStyle: const TextStyle(fontFamily: 'Pretendard', fontSize: 14, fontWeight: FontWeight.w700)),
    ),
    snackBarTheme: const SnackBarThemeData(contentTextStyle: TextStyle(fontFamily: 'Pretendard', fontSize: 14, color: Colors.white)),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.mocha,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontFamily: 'Pretendard', fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Palette.ink,
        backgroundColor: Palette.white,
        minimumSize: const Size(0, 52),
        side: const BorderSide(color: Palette.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontFamily: 'Pretendard', fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
  );
}
