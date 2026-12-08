// 파트 추가: 이름, 도안 형태, 차트가 있는 페이지
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../model/detect.dart';
import '../model/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/icons.dart';
import '../widgets/zoom.dart';
import 'area_screen.dart';

class PartAddScreen extends StatefulWidget {
  const PartAddScreen({super.key, required this.project, this.part});

  final Project project;

  /// 있으면 이 파트의 페이지를 다시 고른다 (격자 맞추기의 '페이지 다시 고르기')
  final Part? part;

  @override
  State<PartAddScreen> createState() => _PartAddScreenState();
}

class _PartAddScreenState extends State<PartAddScreen> {
  late final _name = TextEditingController(text: widget.part?.name ?? '');
  late PartKind _kind = widget.part?.kind ?? PartKind.chart;
  late int? _page = widget.part?.page;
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
      _thumbs.putIfAbsent(page, () => widget.project.openDoc().then((d) => renderPage(d.pages[page - 1], longSide: 260)));

  Future<void> _tap(int page) async {
    if (_page == page) {
      setState(() => _page = null);
      return;
    }
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(fullscreenDialog: true, builder: (_) => _PagePreview(project: widget.project, page: page)),
    );
    if (ok == true && mounted) setState(() => _page = page);
  }

  void _next() {
    final old = widget.part;
    if (old != null) {
      if (old.page != _page) {
        old
          ..page = _page!
          ..area = null
          ..blocks = null;
      }
      old
        ..name = _name.text.trim()
        ..kind = _kind;
      Store.touch();
      Navigator.of(context).pop();
      return;
    }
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
      appBar: Header(title: widget.part == null ? '파트 추가' : '페이지 다시 고르기', sub: '${p.name}${p.size.isNotEmpty ? ' · 사이즈 ${p.size}' : ''}'),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    sliver: SliverList.list(
                      children: [
                        Field(label: '파트 이름', child: TextField(controller: _name, style: inputStyle, decoration: inputDecoration(hint: '예: 뒷판'))),
                        Field(
                          label: '도안 형태',
                          strong: true,
                          child: Seg<PartKind>(
                            value: _kind,
                            options: const {PartKind.chart: '기호 차트', PartKind.circ: '원형 차트', PartKind.text: '글 설명만'},
                            onChanged: (k) {
                              if (k != PartKind.chart) {
                                toast(context, '원형 차트와 글 설명은 아직 옮기는 중입니다. 지금은 기호 차트만 됩니다.');
                                return;
                              }
                              setState(() => _kind = k);
                            },
                          ),
                        ),
                        const Text('차트가 있는 페이지를 고르세요', style: labelStyle),
                        const SizedBox(height: 6),
                        const Text(
                          '페이지를 탭하면 크게 보고 고를 수 있습니다. 고른 페이지를 다시 누르면 빠집니다.',
                          style: hintStyle,
                        ),
                        const SizedBox(height: 10),
                      ],
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    sliver: SliverGrid.builder(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        mainAxisExtent: 142,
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
                                    borderRadius: BorderRadius.circular(6),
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
                                        Positioned(
                                          left: 4,
                                          top: 4,
                                          child: Container(
                                            width: 26,
                                            height: 26,
                                            decoration: const BoxDecoration(color: Palette.mocha, shape: BoxShape.circle),
                                            child: Center(child: Text('1', style: numStyle(size: 13, color: Colors.white))),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text('$page', style: numStyle(size: 12, color: on ? Palette.ink : Palette.muted)),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            Footer(children: [FilledButton(onPressed: can ? _next : null, child: Text(widget.part == null ? '다음: 영역 지정' : '이 페이지로 바꾸기'))]),
          ],
        ),
      ),
    );
  }
}

/// 페이지를 크게 보고 고를지 정한다 (웹앱의 페이지 미리보기: 전체 화면, 확대 가능)
class _PagePreview extends StatelessWidget {
  const _PagePreview({required this.project, required this.page});

  final Project project;
  final int page;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 8, 6),
              child: Row(
                children: [
                  Expanded(child: Text('$page쪽', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Palette.ink))),
                  IconBtn(paths: Ico.close, label: '닫기', onTap: () => Navigator.of(context).pop(false)),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: FutureBuilder<ui.Image?>(
                  future: project.openDoc().then((d) => renderPage(d.pages[page - 1], longSide: 1600)),
                  builder: (context, snap) => snap.data == null
                      ? const CircularProgressIndicator()
                      : ZoomBox(
                          margin: const EdgeInsets.symmetric(horizontal: 20),
                          aspect: snap.data!.width / snap.data!.height,
                          maxScale: 8,
                          child: RawImage(image: snap.data, fit: BoxFit.fill),
                        ),
                ),
              ),
            ),
            Footer(
              children: [
                OutlinedButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('닫기')),
                FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('이 페이지로 고르기')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
