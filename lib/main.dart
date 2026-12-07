import 'package:flutter/material.dart';

void main() => runApp(const KnitApp());

/// 색: 웹앱(뜨개한단)과 같은 Paper 바탕 + Mocha 버튼
class Palette {
  static const ink = Color(0xFF2F3B33);
  static const ground = Color(0xFFF5F5F3);
  static const line = Color(0xFFE3E3DF);
  static const mocha = Color(0xFF7A6252);
  static const highlight = Color(0xFFFFD86B);
}

class KnitApp extends StatelessWidget {
  const KnitApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '뜨개한단',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: Palette.ground,
        colorScheme: ColorScheme.fromSeed(seedColor: Palette.mocha, surface: Palette.ground),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('뜨개한단', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Palette.ink)),
            SizedBox(height: 8),
            Text('Knit One Row · Flutter 시험판', style: TextStyle(color: Palette.mocha)),
          ],
        ),
      ),
    );
  }
}
