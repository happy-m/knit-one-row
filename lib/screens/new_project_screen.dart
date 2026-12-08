// 새 작품: 고른 PDF로 작품을 만든다 (웹앱의 viewNew)
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../data/store.dart';
import '../data/video_prefetch.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/icons.dart';
import 'part_add_screen.dart';
import 'project_screen.dart';

class NewProjectScreen extends StatefulWidget {
  const NewProjectScreen({super.key, required this.fileName, required this.bytes, required this.doc});

  final String fileName;
  final Uint8List bytes;
  final PdfDocument doc;

  @override
  State<NewProjectScreen> createState() => _NewProjectScreenState();
}

class _NewProjectScreenState extends State<NewProjectScreen> {
  late final _name = TextEditingController(text: widget.fileName.replaceAll(RegExp(r'\.pdf$', caseSensitive: false), ''));
  final _size = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _size.dispose();
    super.dispose();
  }

  bool _saving = false;

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      toast(context, '작품 이름을 적어주세요.');
      return;
    }
    final proj = Project(
      id: Store.uid(),
      name: name,
      size: _size.text.trim(),
      fileName: widget.fileName,
      fileSize: widget.bytes.length,
      pages: widget.doc.pages.length,
      created: DateTime.now().millisecondsSinceEpoch,
    )..markUsed();
    setState(() => _saving = true);
    try {
      await Store.addProject(proj, widget.bytes, widget.doc);
      // 참고 영상(QR·링크)은 뒤에서 미리 찾아 둔다
      VideoPrefetch.start(proj);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      toast(context, '저장 공간에 도안을 넣지 못했습니다. ($e)');
      return;
    }
    if (!mounted) return;
    // 작품 화면을 깔고 그 위에 파트 추가를 연다 (뒤로 가면 작품 화면)
    final nav = Navigator.of(context);
    nav.pushReplacement(MaterialPageRoute<void>(builder: (_) => ProjectScreen(project: proj)));
    nav.push(MaterialPageRoute<void>(builder: (_) => PartAddScreen(project: proj)));
  }

  @override
  Widget build(BuildContext context) {
    final mb = (widget.bytes.length / 1048576).toStringAsFixed(1);
    return Scaffold(
      appBar: const Header(title: '새 작품', sub: '도안 PDF로 만들기'),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  CardBox(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(color: Palette.ground, borderRadius: BorderRadius.circular(8)),
                          child: const Center(child: LineIcon(Ico.file, size: 22, color: Palette.ink)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(widget.fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Palette.ink)),
                              const SizedBox(height: 2),
                              Text('${widget.doc.pages.length}쪽 · ${mb}MB', style: const TextStyle(fontSize: 12, color: Palette.muted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Field(label: '작품 이름', child: TextField(controller: _name, style: inputStyle, decoration: inputDecoration())),
                  Field(
                    label: '내가 뜰 사이즈 (선택)',
                    hint: '사이즈별로 차트가 따로 있는 도안이면 적어두세요. 화면에 계속 표시합니다.',
                    child: TextField(controller: _size, style: inputStyle, decoration: inputDecoration(hint: '예: M')),
                  ),
                ],
              ),
            ),
            Footer(children: [FilledButton(onPressed: _saving ? null : _create, child: Text(_saving ? '저장하는 중…' : '작품 만들고 파트 추가하기'))]),
          ],
        ),
      ),
    );
  }
}
