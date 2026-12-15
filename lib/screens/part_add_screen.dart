// 파트 추가: 이름, 도안 형태, 차트가 있는 페이지
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../logic/detect.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/icons.dart';
import '../widgets/zoom.dart';
import 'area_screen.dart';
import 'motif/motif_setup_screen.dart';
import 'text/text_area_screen.dart';

class PartAddScreen extends StatefulWidget {
  const PartAddScreen({super.key, required this.project, this.part});

  final Project project;

  /// 있으면 이 파트의 이름·페이지를 고친다 (격자 맞추기의 '페이지 다시 고르기', 파트 메뉴의 고치기)
  final Part? part;

  @override
  State<PartAddScreen> createState() => _PartAddScreenState();
}

class _PartAddScreenState extends State<PartAddScreen> {
  late final _name = TextEditingController(text: widget.part?.name ?? '');
  late PartKind _kind = widget.part?.kind ?? PartKind.chart;
  /// 고른 쪽들, 고른 순서대로 (차트가 여러 쪽에 걸쳐 있으면 뜨는 순서대로 고른다)
  late final List<int> _pages = [...?widget.part?.pages];
  late final String _before = widget.part?.pages.join(',') ?? '';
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
    if (_pages.contains(page)) {
      setState(() => _pages.remove(page));
      return;
    }
    final label = _pages.isEmpty ? '이 쪽으로 고르기' : '${_pages.length + 1}번째로 고르기';
    // 미리보기를 닫았을 때 파트 이름 칸으로 포커스가 돌아가 키보드가 다시 올라오지 않게
    FocusManager.instance.primaryFocus?.unfocus();
    final ok = await push<bool>(context, _PagePreview(project: widget.project, page: page, pickLabel: label), fullscreen: true);
    if (ok == true && mounted) setState(() => _pages.add(page));
  }

  Future<void> _next() async {
    final old = widget.part;
    if (_kind == PartKind.circ && _pages.length > 1) {
      return toast(context, '모티브·원형 차트는 한 쪽만 고를 수 있어요. 차트가 여러 개면 파트를 나눠 주세요.');
    }
    if (old != null) {
      if (old.kind != _kind) {
        // 형태를 바꾸면 진행 위치는 처음으로. 잡아 둔 영역은 그대로 둔다
        final ok = await confirm(
          context,
          title: '도안 형태 바꾸기',
          body: '${_kind == PartKind.text ? '글 설명' : _kind == PartKind.circ ? '모티브·원형 차트' : '기호 차트'}로 바꾸면 ${old.isText ? '' : '격자 설정과 '}진행 위치가 처음으로 돌아갑니다. 영역은 그대로 둡니다.',
          ok: '바꾸기',
        );
        if (!ok || !mounted) return;
        for (final sg in old.segs) {
          final a = sg.area;
          sg
            ..clearGrid()
            ..area = a;
        }
        old
          ..kind = _kind
          ..resetProgress()
          ..lineAt = {}
          ..pins = {};
      }
      // 그대로 남은 쪽은 맞춰 둔 격자를 유지하고, 새로 고른 쪽만 빈 구간으로 둔다
      final keep = [...old.segs];
      old.segs = [
        for (final pg in _pages)
          () {
            final i = keep.indexWhere((s) => s.page == pg);
            return i < 0 ? Seg(pg) : keep.removeAt(i);
          }(),
      ];
      // 구간이 바뀌면 그 구간에 꽂았던 핀은 자리가 맞지 않으므로 뺀다
      if (old.pages.join(',') != _before) old.pins = {};
      old
        ..name = _name.text.trim()
        ..kind = _kind;
      Store.touch();
      Navigator.of(context).pop();
      return;
    }
    final part = Part(id: Store.uid(), name: _name.text.trim(), kind: _kind, pages: _pages);
    widget.project.parts.add(part);
    Store.touch();
    await replaceWith(
      context,
      part.isCirc
          ? MotifSetupScreen(project: widget.project, part: part)
          : part.isText
              ? TextAreaScreen(project: widget.project, part: part)
              : AreaScreen(project: widget.project, part: part),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final can = _name.text.trim().isNotEmpty && _pages.isNotEmpty;
    final many = _pages.length > 1;
    // 다음으로 못 넘어가는 이유 (버튼 위에 한 줄)
    final why = _name.text.trim().isEmpty ? '파트 이름을 적어 주세요' : (_pages.isEmpty ? '${_kind == PartKind.text ? '설명이' : '차트가'} 있는 쪽을 하나 이상 골라 주세요' : null);
    return Scaffold(
      appBar: Header(title: widget.part == null ? '파트 추가' : '파트 고치기', sub: '${p.name}${p.size.isNotEmpty ? ' · 사이즈 ${p.size}' : ''}'),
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
                          child: Choice<PartKind>(
                            value: _kind,
                            options: const {PartKind.chart: '기호 차트', PartKind.circ: '모티브·원형 차트', PartKind.text: '글 설명만'},
                            onChanged: (k) => setState(() => _kind = k),
                          ),
                        ),
                        Text(_kind == PartKind.text ? '설명이 있는 쪽' : '차트가 있는 쪽', style: labelStyle),
                        const SizedBox(height: 6),
                        const Text(
                          '누르면 크게 보고 고를 수 있어요. 고른 쪽을 다시 누르면 빠져요. 여러 쪽이면 뜨는 순서대로 고르세요.',
                          style: hintStyle,
                        ),
                        if (many)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text('고른 순서  ${_pages.map((p) => '$p쪽').join(' → ')}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Palette.mocha)),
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
                        final order = _pages.indexOf(page);
                        final on = order >= 0;
                        return GestureDetector(
                          onTap: () => _tap(page),
                          child: Column(
                            children: [
                              Expanded(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Palette.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: on ? Palette.ink : Palette.line, width: on ? 2 : 1),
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
                                            decoration: const BoxDecoration(color: Palette.ink, shape: BoxShape.circle),
                                            child: Center(child: Text('${order + 1}', style: numStyle(size: 14, color: Colors.white))),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text('$page쪽', style: TextStyle(fontSize: 12, fontWeight: on ? FontWeight.w700 : FontWeight.w400, color: on ? Palette.ink : Palette.muted)),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            if (why != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(why, style: const TextStyle(fontSize: 14, color: Palette.muted))),
            Footer(children: [FilledButton(onPressed: can ? _next : null, child: Text('${widget.part == null ? '다음: 영역 지정' : '저장'}${many ? ' (구간 ${_pages.length}개)' : ''}'))]),
          ],
        ),
      ),
    );
  }
}

/// 페이지를 크게 보고 고를지 정한다 (웹앱의 페이지 미리보기: 전체 화면, 확대 가능)
class _PagePreview extends StatelessWidget {
  const _PagePreview({required this.project, required this.page, required this.pickLabel});

  final String pickLabel;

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
                  Expanded(child: Text('$page쪽', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Palette.ink))),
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
                FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(pickLabel)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
