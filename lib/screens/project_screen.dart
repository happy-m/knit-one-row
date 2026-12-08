// 작품 화면: 파트 목록
import 'package:material_ui/material_ui.dart';

import '../model/info.dart';
import '../model/models.dart';
import '../model/storage.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/icons.dart';
import '../widgets/memo.dart';
import 'area_screen.dart';
import 'doc_screen.dart';
import 'info_screen.dart';
import 'knit_screen.dart';
import 'mode_screen.dart';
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
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    Store.touch();
  }

  void _openPart(Part part) {
    final p = widget.project;
    if (part.ready) {
      _go(KnitScreen(project: p, part: part));
    } else if (part.hasGrid) {
      _go(ModeScreen(project: p, part: part));
    } else {
      _go(AreaScreen(project: p, part: part));
    }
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
      await Storage.deleteProject(p.id);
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

  Widget _infoCard() {
    final p = widget.project;
    final lines = infoLines(p.info);
    if (lines.isEmpty) {
      return DashedButton(label: '작품 정보 적기 (실·바늘·게이지·날짜·메모)', onTap: () => _go(InfoScreen(project: p)));
    }
    return GestureDetector(
      onTap: () => _go(InfoScreen(project: p)),
      child: CardBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Expanded(child: Text('작품 정보', style: labelStyle)),
                Text('고치기', style: TextStyle(fontSize: 12, color: Palette.muted)),
              ],
            ),
            const SizedBox(height: 8),
            for (final (k, v) in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 64, child: Text(k, style: const TextStyle(fontSize: 13, color: Palette.muted, height: 1.45))),
                    Expanded(child: Text(v, style: const TextStyle(fontSize: 14, color: Palette.ink, height: 1.45))),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _meta(Part x) {
    final bits = <String>[];
    if (x.ready) bits.add((x.round ?? false) ? '원통' : '평면');
    if (x.hasGrid) bits.add('${x.firstRow}~${x.lastRow}단');
    bits.add('${x.page}쪽');
    if (x.ranges.isNotEmpty) bits.add('구간 반복 ${x.ranges.length}개');
    if (x.whole != null) bits.add('전체 ${x.whole!.times == null ? '횟수 미정' : '${x.whole!.times}번'}');
    return bits.join(' · ');
  }

  Widget _badge(Part x) {
    switch (x.status) {
      case 'setup':
        return const Text('격자 맞추기', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Palette.mark));
      case 'done':
        return const Row(mainAxisSize: MainAxisSize.min, children: [
          LineIcon(Ico.check, size: 16, color: Palette.mocha),
          SizedBox(width: 4),
          Text('완료', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Palette.mocha)),
        ]);
      case 'active':
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
          decoration: BoxDecoration(color: Palette.highlight, borderRadius: BorderRadius.circular(6)),
          child: Text('${x.row}단', style: numStyle(size: 14)),
        );
      default:
        return const Text('시작 전', style: TextStyle(fontSize: 12, color: Palette.muted));
    }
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
            SizedBox(
              height: 48,
              child: OutlinedButton(onPressed: () => _go(DocScreen(project: p)), child: const Text('도안 보기')),
            ),
            const SizedBox(height: 12),
            _infoCard(),
            const SizedBox(height: 16),
            const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('뜨는 순서', style: labelStyle)),
            if (p.parts.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text('아직 파트가 없습니다. 뜨는 순서대로 파트를 추가하세요.', style: hintStyle),
              ),
            for (final (i, x) in p.parts.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GestureDetector(
                  onTap: () => _openPart(x),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 60),
                    padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
                    decoration: BoxDecoration(
                      color: x.status == 'setup' ? Palette.ground : Palette.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: (x.status == 'active' || x.id == p.lastPartId) ? Palette.ink : Palette.line, width: (x.status == 'active' || x.id == p.lastPartId) ? 2 : 1),
                    ),
                    child: Row(
                      children: [
                        SizedBox(width: 20, child: Text('${i + 1}', style: numStyle(size: 14, color: Palette.muted))),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(x.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Palette.ink)),
                              const SizedBox(height: 2),
                              Text(_meta(x), style: const TextStyle(fontSize: 12, color: Palette.muted)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _badge(x),
                        IconBtn(paths: Ico.more, label: '${x.name} 설정', onTap: () => _partMenu(x)),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 4),
            DashedButton(label: '파트 추가', onTap: () => _go(PartAddScreen(project: p))),
          ],
        ),
      ),
    );
  }
}
