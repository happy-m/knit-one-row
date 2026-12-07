import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'screens/page_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await pdfrxFlutterInitialize();
  runApp(const KnitApp());
}

class KnitApp extends StatelessWidget {
  const KnitApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '뜨개한단',
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      home: const HomeScreen(),
    );
  }
}

/// 시험판 첫 화면: 도안 PDF를 고른다
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _busy = false;
  String? _error;

  /// 지금 하고 있는 일 (어디서 멈췄는지 화면에서 보이게)
  String _step = '';

  Future<void> _pick() async {
    setState(() => _error = null);
    try {
      // 고르는 동안에는 버튼을 막지 않는다 (브라우저에 따라 '취소'를 알려 주지 않아 기다림이 끝나지 않을 수 있다)
      const pdf = XTypeGroup(
        label: 'PDF',
        extensions: ['pdf'],
        mimeTypes: ['application/pdf'],
        uniformTypeIdentifiers: ['com.adobe.pdf'],
      );
      final file = await openFile(acceptedTypeGroups: const [pdf]);
      if (file == null || !mounted) return;
      setState(() => _busy = true);
      setState(() => _step = '파일 읽는 중… (${file.name})');
      final bytes = await file.readAsBytes().timeout(const Duration(seconds: 30));
      setState(() => _step = 'PDF 여는 중… (${(bytes.length / 1024 / 1024).toStringAsFixed(1)}MB)');
      final doc = await PdfDocument.openData(bytes, sourceName: file.name).timeout(const Duration(seconds: 40));
      if (!mounted) return;
      setState(() => _step = '');
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => PageScreen(doc: doc, name: file.name)),
      );
      await doc.dispose();
    } catch (e) {
      if (mounted) setState(() => _error = '여기서 멈췄습니다: $_step\n$e');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _step = '';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '뜨개한단',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: Palette.ink),
              ),
              const SizedBox(height: 6),
              const Text(
                'Knit One Row · Flutter 시험판',
                textAlign: TextAlign.center,
                style: TextStyle(color: Palette.mocha),
              ),
              const SizedBox(height: 28),
              const Text(
                '기호 차트가 있는 도안 PDF를 골라 주세요.\n차트를 감싸면 격자를 자동으로 맞추고, 한 단씩 따라갈 수 있습니다.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Palette.muted, height: 1.5),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _busy ? null : _pick,
                child: Text(_busy ? '여는 중…' : '도안 PDF 고르기'),
              ),
              if (_step.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(_step, textAlign: TextAlign.center, style: const TextStyle(color: Palette.muted, fontSize: 13)),
              ],
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Palette.mark)),
              ],
              const SizedBox(height: 24),
              const Text('시험판 0.2.2', textAlign: TextAlign.center, style: TextStyle(color: Palette.muted, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}
