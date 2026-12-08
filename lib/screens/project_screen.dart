// 작품 화면: 파트 목록
import 'package:material_ui/material_ui.dart';

import '../model/models.dart';
import '../model/progress.dart';
import '../model/storage.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/icons.dart';
import '../widgets/memo.dart';
import '../widgets/part_badge.dart';
import 'area_screen.dart';
import 'open_part.dart';
import 'doc_screen.dart';
import 'info_screen.dart';
import 'part_add_screen.dart';

class ProjectScreen extends StatefulWidget {
  const ProjectScreen({super.key, required this.project});

  final Project project;

  @override
  State<ProjectScreen> createState() => _ProjectScreenState();
}

class _ProjectScreenState extends State<ProjectScreen> {
  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    Store.changed.addListener(_onChanged);
  }

  @override
  void dispose() {
    Store.changed.removeListener(_onChanged);
    super.dispose();
  }

  Future<void> _go(Widget screen) async {
    await push<void>(context, screen);
    Store.touch();
  }

  void _openPart(Part part) {
    final p = widget.project;
    _go(partScreen(p, part));
  }

  /// 작품 메뉴 (웹앱의 작품 설정)
  Future<void> _projectMenu() async {
    final p = widget.project;
    final v = await sheet(context, p.name, const [
      SheetItem('작품 이름 바꾸기', 'rename'),
      SheetItem('내 사이즈', 'size'),
      SheetItem('작품 정보 (실·바늘·게이지·날짜·메모)', 'info'),
      SheetItem('작품 삭제', 'delete', danger: true),
    ]);
    if (!mounted || v == null) return;
    if (v == 'info') return _go(InfoScreen(project: p));
    if (v == 'rename') {
      final n = await ask(context, '작품 이름', value: p.name);
      if (n == null) return;
      p.name = n;
    } else if (v == 'size') {
      final n = await ask(context, '내 사이즈', value: p.size, label: '사이즈 이름 (화면에 계속 표시합니다)', placeholder: '예: M');
      if (n == null) return;
      p.size = n;
    } else if (v == 'delete') {
      final ok = await confirm(
        context,
        title: '${p.name} 삭제',
        body: '도안 PDF와 모든 파트, 진행 기록이 이 기기에서 지워집니다. 되돌릴 수 없습니다.',
        ok: '삭제',
        danger: true,
      );
      if (!ok || !mounted) return;
      Store.projects.remove(p);
      await Storage.deleteProject(p.id, photos: p.info.photoIds);
      Store.touch();
      if (mounted) Navigator.of(context).pop();
      return;
    }
    Store.touch();
  }

  /// 파트 메뉴 (웹앱의 파트 설정)
  Future<void> _partMenu(Part part) async {
    final p = widget.project;
    final i = p.parts.indexOf(part);
    final v = await sheet(context, part.name, [
      const SheetItem('격자 다시 맞추기', 'cal'),
      const SheetItem('이름·형태·페이지 고치기', 'edit'),
      SheetItem(part.memos.isEmpty ? '단 메모 달기' : '단 메모 (${part.memos.length}개)', 'memos'),
      const SheetItem('복제 (왼팔·오른팔처럼 같은 차트를 한 번 더)', 'dup'),
      if (i > 0) const SheetItem('위로 옮기기', 'up'),
      if (i < p.parts.length - 1) const SheetItem('아래로 옮기기', 'down'),
      if (part.touched || part.done) const SheetItem('진행 위치를 처음으로', 'reset'),
      const SheetItem('파트 삭제', 'delete', danger: true),
    ]);
    if (!mounted || v == null) return;
    switch (v) {
      case 'cal':
        return _go(AreaScreen(project: p, part: part));
      case 'edit':
        return _go(PartAddScreen(project: p, part: part));
      case 'memos':
        await memoList(context, part, curRow: part.row);
      case 'dup':
        final n = await ask(context, '새 파트 이름', value: '${part.name} 2', label: '같은 격자 설정을 쓰고, 진행 위치는 처음부터 시작합니다');
        if (n == null) return;
        p.parts.insert(i + 1, part.copyAs(Store.uid(), n));
      case 'up' || 'down':
        final j = v == 'up' ? i - 1 : i + 1;
        p.parts[i] = p.parts[j];
        p.parts[j] = part;
      case 'reset':
        final ok = await confirm(context, title: '진행 위치를 처음으로', body: '${part.name}의 현재 단을 지우고 첫 단부터 시작합니다.', ok: '처음으로');
        if (!ok) return;
        part.resetProgress();
      case 'delete':
        final ok = await confirm(context, title: '${part.name} 삭제', body: '격자 설정과 진행 기록이 지워집니다. 되돌릴 수 없습니다.', ok: '삭제', danger: true);
        if (!ok) return;
        p.parts.remove(part);
        if (p.lastPartId == part.id) p.lastPartId = null;
    }
    Store.touch();
  }

  /// 도안 보기·작품 정보 버튼 하나 (반 폭)
  Widget _half(String icon, String label, VoidCallback onTap) => SizedBox(
        height: 48,
        child: OutlinedButton(
          onPressed: onTap,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [LineIcon(icon, size: 17, color: Palette.ink), const SizedBox(width: 6), Text(label)],
          ),
        ),
      );

  /// 적어 둔 작품 정보 개수 (예: 실 2 · 바늘 1 · 메모 3)
  String _infoSummary() {
    final i = widget.project.info;
    return [
      if (i.yarns.isNotEmpty) '실 ${i.yarns.length}',
      if (i.needles.isNotEmpty) '바늘 ${i.needles.length}',
      if (i.hasGauge) '게이지',
      if (i.memos.isNotEmpty) '메모 ${i.memos.length}',
      if (widget.project.videos.isNotEmpty) '영상 ${widget.project.videos.length}',
      if (i.start.isNotEmpty) i.end.isEmpty ? '진행 중' : '완성',
    ].join(' · ');
  }

  String _meta(Part x) {
    final bits = <String>[];
    if (x.ready) bits.add((x.round ?? false) ? '원통' : '평면');
    if (x.hasGrid) bits.add('${x.firstRow}~${x.lastRow}단');
    bits.add(x.pagesLabel);
    if (x.ranges.isNotEmpty) bits.add('구간 반복 ${x.ranges.length}개');
    if (x.whole != null) bits.add('전체 ${x.whole!.times == null ? '횟수 미정' : '${x.whole!.times}번'}');
    return bits.join(' · ');
  }

  /// 파트 카드. 지금 뜨는 파트(마지막으로 연 파트)만 진하게 테두리를 두르고 '이어 뜨기'를 붙인다
  Widget _partCard(int i, Part x) {
    final p = widget.project;
    final current = x.id == p.lastPartId && (x.status == PartStatus.active || x.status == PartStatus.ready);
    final showBar = x.status != PartStatus.setup;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        onTap: () => _openPart(x),
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: EdgeInsets.fromLTRB(14, 8, 4, showBar ? 12 : 8),
          decoration: BoxDecoration(
            color: x.status == PartStatus.setup ? Palette.ground : Palette.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: current ? Palette.ink : Palette.line, width: current ? 2 : 1),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  SizedBox(width: 20, child: Text('${i + 1}', style: numStyle(size: 14, color: Palette.muted))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(x.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Palette.ink)),
                            ),
                            if (current) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                decoration: BoxDecoration(color: Palette.highlight, borderRadius: BorderRadius.circular(6)),
                                child: const Text('이어 뜨기', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Palette.ink)),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(_meta(x), style: const TextStyle(fontSize: 12, color: Palette.muted)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (x.status == PartStatus.active)
                    Text('${x.row}/${x.lastRow}', style: numStyle(size: 14, color: current ? Palette.ink : Palette.muted))
                  else
                    PartBadge(part: x),
                  IconBtn(paths: Ico.more, label: '${x.name} 설정', onTap: () => _partMenu(x)),
                ],
              ),
              if (showBar)
                Padding(
                  padding: const EdgeInsets.only(left: 32, right: 10, top: 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: x.progressFrac,
                      minHeight: 4,
                      backgroundColor: Palette.track,
                      color: x.done ? Palette.mocha : Palette.highlightLine,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    return Scaffold(
      appBar: Header(
        title: p.name,
        sub: '${p.size.isNotEmpty ? '사이즈 ${p.size} · ' : ''}PDF ${p.pages}쪽',
        right: [IconBtn(paths: Ico.more, label: '작품 설정', onTap: _projectMenu)],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Row(
              children: [
                Expanded(child: _half(Ico.file, '도안 보기', () => _go(DocScreen(project: p)))),
                const SizedBox(width: 8),
                Expanded(child: _half(Ico.memo, '작품 정보', () => _go(InfoScreen(project: p)))),
              ],
            ),
            if (_infoSummary().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(_infoSummary(), textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, color: Palette.muted)),
              ),
            const SizedBox(height: 18),
            const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('뜨는 순서', style: labelStyle)),
            if (p.parts.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text('아직 파트가 없습니다. 뜨는 순서대로 파트를 추가하세요.', style: hintStyle),
              ),
            for (final (i, x) in p.parts.indexed) _partCard(i, x),
            Center(
              child: TextButton(
                onPressed: () => _go(PartAddScreen(project: p)),
                style: TextButton.styleFrom(
                  foregroundColor: Palette.mocha,
                  minimumSize: const Size(160, 48),
                  textStyle: const TextStyle(fontFamily: 'Pretendard', fontSize: 15, fontWeight: FontWeight.w700),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [LineIcon(Ico.plus, size: 18, stroke: 2.2, color: Palette.mocha), SizedBox(width: 6), Text('파트 추가')],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
