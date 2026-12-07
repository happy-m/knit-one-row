// 파트 추가: 이름, 도안 형태, 차트가 있는 페이지
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../model/detect.dart';
import '../model/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'area_screen.dart';

class PartAddScreen extends StatefulWidget {
  const PartAddScreen({super.key, required this.project});

  final Project project;

  @override
  State<PartAddScreen> createState() => _PartAddScreenState();
}

class _PartAddScreenState extends State<PartAddScreen> {
  final _name = TextEditingController();
  PartKind _kind = PartKind.chart;
  int? _page;
  final Map<int, Future<ui.Image?>> _thumbs = {};

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<ui.Image?> _thumb(int page) =>
      _thumbs.putIfAbsent(page, () => renderPage(widget.project.doc.pages[page - 1], longSide: 260));

  Future<void> _tap(int page) async {
    if (_page == page) {
      setState(() => _page = null);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _PagePreview(project: widget.project, page: page),
    );
    if (ok == true && mounted) setState(() => _page = page);
  }

  void _next() {
    final part = Part(id: Store.uid(), name: _name.text.trim(), kind: _kind, page: _page!);
    widget.project.parts.add(part);
    Store.touch();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => AreaScreen(project: widget.project, part: part)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final can = _name.text.trim().isNotEmpty && _page != null;
    return Scaffold(
      appBar: appHeader(context, '파트 추가', sub: '${p.name}${p.size.isNotEmpty ? ' · 사이즈 ${p.size}' : ''}'),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    sliver: SliverList.list(
                      children: [
                        Field(label: '파트 이름', child: TextField(controller: _name, decoration: inputDecoration(hint: '예: 뒷판'))),
                        Field(
                          label: '도안 형태',
                          child: Seg<PartKind>(
                            value: _kind,
                            options: const {PartKind.chart: '기호 차트', PartKind.circ: '원형 차트', PartKind.text: '글 설명'},
                            onChanged: (k) {
                              if (k != PartKind.chart) {
                                toast(context, '원형 차트와 글 설명은 아직 옮기는 중입니다. 지금은 기호 차트만 됩니다.');
                                return;
                              }
                              setState(() => _kind = k);
                            },
                          ),
                        ),
                        const Text('차트가 있는 페이지를 고르세요', style: TextStyle(fontSize: 13, color: Palette.muted, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        const Text(
                          '페이지를 탭하면 크게 보고 고를 수 있습니다. 고른 페이지를 다시 누르면 빠집니다.',
                          style: TextStyle(fontSize: 12.5, color: Palette.muted, height: 1.4),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    sliver: SliverGrid.builder(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 0.66,
                      ),
                      itemCount: p.pages,
                      itemBuilder: (context, i) {
                        final page = i + 1;
                        final on = _page == page;
                        return GestureDetector(
                          onTap: () => _tap(page),
                          child: Column(
                            children: [
                              Expanded(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Palette.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: on ? Palette.mocha : Palette.line, width: on ? 3 : 1),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      FutureBuilder<ui.Image?>(
                                        future: _thumb(page),
                                        builder: (context, snap) => snap.data == null
                                            ? const SizedBox.shrink()
                                            : RawImage(image: snap.data, fit: BoxFit.contain),
                                      ),
                                      if (on)
                                        const Positioned(
                                          right: 6,
                                          top: 6,
                                          child: CircleAvatar(
                                            radius: 12,
                                            backgroundColor: Palette.mocha,
                                            child: Icon(Icons.check, size: 16, color: Colors.white),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text('$page쪽', style: TextStyle(fontSize: 12, fontWeight: on ? FontWeight.w800 : FontWeight.w400, color: on ? Palette.ink : Palette.muted)),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            Footer(children: [FilledButton(onPressed: can ? _next : null, child: const Text('다음: 영역 지정'))]),
          ],
        ),
      ),
    );
  }
}

/// 페이지를 크게 보고 고를지 정한다
class _PagePreview extends StatelessWidget {
  const _PagePreview({required this.project, required this.page});

  final Project project;
  final int page;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Palette.white,
      insetPadding: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$page쪽', style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Flexible(
              child: FutureBuilder<ui.Image?>(
                future: renderPage(project.doc.pages[page - 1], longSide: 1400),
                builder: (context, snap) => snap.data == null
                    ? const SizedBox(height: 240, child: Center(child: CircularProgressIndicator()))
                    : InteractiveViewer(maxScale: 6, child: RawImage(image: snap.data, fit: BoxFit.contain)),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: OutlinedButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('닫기'))),
                const SizedBox(width: 8),
                Expanded(child: FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('이 페이지로 고르기'))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
