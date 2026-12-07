import 'package:file_picker/file_picker.dart';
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

  Future<void> _pick() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['pdf']);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final doc = await PdfDocument.openData(bytes, sourceName: file.name);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => PageScreen(doc: doc, name: file.name)),
      );
      await doc.dispose();
    } catch (e) {
      if (mounted) setState(() => _error = 'PDF를 열지 못했습니다.\n$e');
    } finally {
      if (mounted) setState(() => _busy = false);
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
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Palette.mark)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
