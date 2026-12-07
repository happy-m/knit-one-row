// 작품 화면: 파트 목록
import 'package:material_ui/material_ui.dart';

import '../model/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/icons.dart';
import 'area_screen.dart';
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

  String _meta(Part x) {
    final bits = <String>[];
    if (x.ready) bits.add((x.round ?? false) ? '원통' : '평면');
    if (x.hasGrid) bits.add('${x.firstRow}~${x.lastRow}단');
    bits.add('${x.page}쪽');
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
      appBar: Header(title: p.name, sub: '${p.size.isNotEmpty ? '사이즈 ${p.size} · ' : ''}PDF ${p.pages}쪽'),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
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
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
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
