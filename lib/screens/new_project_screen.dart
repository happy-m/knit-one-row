// 새 작품: 고른 PDF로 작품을 만든다
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../model/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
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

  void _create() {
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
      bytes: widget.bytes,
      doc: widget.doc,
    );
    Store.projects.add(proj);
    Store.touch();
    // 작품 화면을 깔고 그 위에 파트 추가를 연다 (뒤로 가면 작품 화면)
    final nav = Navigator.of(context);
    nav.pushReplacement(MaterialPageRoute<void>(builder: (_) => ProjectScreen(project: proj)));
    nav.push(MaterialPageRoute<void>(builder: (_) => PartAddScreen(project: proj)));
  }

  @override
  Widget build(BuildContext context) {
    final mb = (widget.bytes.length / 1048576).toStringAsFixed(1);
    return Scaffold(
      appBar: appHeader(context, '새 작품', sub: '도안 PDF로 만들기'),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    margin: const EdgeInsets.only(bottom: 18),
                    decoration: BoxDecoration(
                      color: Palette.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Palette.line),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.description_outlined, color: Palette.mocha),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(widget.fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text('${widget.doc.pages.length}쪽 · ${mb}MB', style: const TextStyle(fontSize: 12.5, color: Palette.muted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Field(label: '작품 이름', child: TextField(controller: _name, decoration: inputDecoration())),
                  Field(
                    label: '내가 뜰 사이즈 (선택)',
                    hint: '사이즈별로 차트가 따로 있는 도안이면 적어두세요. 화면에 계속 표시합니다.',
                    child: TextField(controller: _size, decoration: inputDecoration(hint: '예: M')),
                  ),
                ],
              ),
            ),
            Footer(children: [FilledButton(onPressed: _create, child: const Text('작품 만들고 파트 추가하기'))]),
          ],
        ),
      ),
    );
  }
}
