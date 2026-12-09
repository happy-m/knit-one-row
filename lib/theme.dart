import 'package:material_ui/material_ui.dart';

/// 색: 웹앱(뜨개한단, app.css의 :root)과 같은 값
class Palette {
  static const ink = Color(0xFF2F3B33);
  static const ground = Color(0xFFF5F5F3);
  static const white = Color(0xFFFFFFFF);
  static const line = Color(0xFFE3E3DF);
  static const mocha = Color(0xFF7A6252);

  /// 모카를 아주 옅게 (조각 칩, 고른 핀 바탕)
  static const mochaSoft = Color(0xFFF3EEEA);
  static const highlight = Color(0xFFFFD86B);
  static const highlightLine = Color(0xFFE8B400);
  static const mark = Color(0xFFD9645A);

  /// 보조 글자 (웹앱의 --sub)
  static const muted = Color(0xFF6E766D);

  /// 진행 고리의 빈 부분
  static const track = Color(0xFFE9E9E5);
}

/// 숫자 글꼴 (웹앱의 .num: 고정폭, 굵기 600)
TextStyle numStyle({double size = 14, Color color = Palette.ink, double? height}) =>
    TextStyle(fontFamily: 'Mono', fontFamilyFallback: const ['Pretendard'], fontWeight: FontWeight.w600, fontSize: size, color: color, height: height);

ThemeData appTheme() {
  const font = 'Pretendard';
  return ThemeData(
    useMaterial3: true,
    fontFamily: font,
    scaffoldBackgroundColor: Palette.ground,
    splashFactory: NoSplash.splashFactory,
    highlightColor: const Color(0x00000000),
    colorScheme: ColorScheme.fromSeed(seedColor: Palette.mocha, surface: Palette.ground, primary: Palette.mocha),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: Palette.mocha),
    // 웹앱의 .btn.primary: 높이 48, 둥글기 12, 15px 600
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.mocha,
        foregroundColor: Colors.white,
        disabledBackgroundColor: Palette.mocha.withValues(alpha: 0.35),
        disabledForegroundColor: Colors.white,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontFamily: font, fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    // 웹앱의 .btn: 흰 바탕, 테두리, 높이 44(아래 버튼 줄에서는 48)
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Palette.ink,
        backgroundColor: Palette.white,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        side: const BorderSide(color: Palette.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontFamily: font, fontSize: 14, fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Palette.ink,
        minimumSize: const Size(0, 44),
        textStyle: const TextStyle(fontFamily: font, fontSize: 14, fontWeight: FontWeight.w400),
      ),
    ),
  );
}

/// 도안 핀 색: S 파랑, E 빨강, M1·M2 초록
Color pinColor(String kind) => switch (kind) { 'S' => const Color(0xFF3E7CB1), 'E' => Palette.mark, _ => const Color(0xFF5E8C61) };
