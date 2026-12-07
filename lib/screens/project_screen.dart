// 작품 화면: 파트 목록
import 'package:material_ui/material_ui.dart';

import '../model/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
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

  String _status(Part x) {
    if (!x.hasGrid) return '격자 맞추기 전 · ${x.page}쪽';
    if (!x.ready) return '뜨는 방식 정하기 전 · ${x.page}쪽';
    final mode = (x.round ?? false) ? '원통' : '평면';
    if (x.done) return '$mode · 완료';
    return '$mode · ${x.firstRow}~${x.lastRow}단 · ${x.page}쪽 · 지금 ${x.row}단';
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    return Scaffold(
      appBar: appHeader(context, p.name, sub: '${p.size.isNotEmpty ? '사이즈 ${p.size} · ' : ''}PDF ${p.pages}쪽'),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('파트', style: TextStyle(fontSize: 13, color: Palette.muted, fontWeight: FontWeight.w700)),
            ),
            if (p.parts.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text('아직 파트가 없습니다. 뜨는 순서대로 파트를 추가하세요.', style: TextStyle(color: Palette.muted, fontSize: 13)),
              ),
            for (final x in p.parts)
              GestureDetector(
                onTap: () => _openPart(x),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Palette.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: x.id == p.lastPartId ? Palette.ink : Palette.line, width: x.id == p.lastPartId ? 1.5 : 1),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(x.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Palette.ink)),
                            const SizedBox(height: 2),
                            Text(_status(x), style: const TextStyle(fontSize: 13, color: Palette.muted)),
                          ],
                        ),
                      ),
                      Text(x.ready ? '뜨기' : '설정', style: const TextStyle(color: Palette.mocha, fontWeight: FontWeight.w700)),
                      const Icon(Icons.chevron_right, color: Palette.mocha),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 4),
            OutlinedButton.icon(
              onPressed: () => _go(PartAddScreen(project: p)),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('파트 추가'),
            ),
          ],
        ),
      ),
    );
  }
}
