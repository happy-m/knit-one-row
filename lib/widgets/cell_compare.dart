// 지금 단의 칸을 길게 누르면: 그 칸을 크게 잘라 기호표 위에 띄워 눈으로 견줘 본다 (기호를 자동으로 읽지는 않는다)
import 'package:material_ui/material_ui.dart';

import '../data/docs.dart';
import '../logic/detect.dart';
import '../models/models.dart';
import '../theme.dart';
import 'dialogs.dart';
import 'legend.dart';
import 'zoom.dart';

/// cell: 누른 칸 (쪽 기준 0~1), label: '20단 10번 칸'
Future<void> showCellCompare(BuildContext context, Project proj, {required int page, required Rect cell, required String label}) async {
  final doc = await proj.openDoc();
  // 옆 칸이 살짝 보이게 조금 넉넉히 자른다
  final crop = await renderCrop(doc.pages[page - 1], cell.inflate(cell.width * 0.12), longSide: 400);
  if (!context.mounted) return;
  await showSheet<void>(context, '누른 칸 · $label', (ctx) => [_CellCompare(project: proj, cell: crop)]);
}

class _CellCompare extends StatefulWidget {
  const _CellCompare({required this.project, required this.cell});

  final Project project;
  final Crop? cell;

  @override
  State<_CellCompare> createState() => _CellCompareState();
}

class _CellCompareState extends State<_CellCompare> {
  List<Crop>? _legends;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final doc = await widget.project.openDoc();
    final out = <Crop>[];
    for (final l in widget.project.legends) {
      final c = await renderCrop(doc.pages[l.page - 1], l.area, longSide: 1800);
      if (c != null) out.add(c);
    }
    if (mounted) setState(() => _legends = out);
  }

  @override
  Widget build(BuildContext context) {
    final cell = widget.cell;
    final legends = _legends;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: Palette.white,
                  border: Border.all(color: Palette.ink, width: 1.5),
                  borderRadius: BorderRadius.circular(8),
                ),
                clipBehavior: Clip.antiAlias,
                child: cell == null ? null : RawImage(image: cell.image, fit: BoxFit.contain, filterQuality: FilterQuality.high),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text('기호표와 비교해 보세요', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Palette.ink)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (legends == null)
            const SizedBox(height: 120, child: Center(child: CircularProgressIndicator()))
          else if (legends.isEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(border: Border.all(color: Palette.line), borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('도안의 기호표를 감싸 두면 여기에 같이 보여요.', style: TextStyle(fontSize: 14, color: Palette.ink)),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton(
                      onPressed: () async {
                        if (await setupLegend(context, widget.project)) _load();
                      },
                      child: const Text('기호표 영역 잡기'),
                    ),
                  ),
                ],
              ),
            )
          else
            Container(
              height: (MediaQuery.sizeOf(context).height * 0.42).clamp(200.0, 380.0),
              decoration: BoxDecoration(border: Border.all(color: Palette.line), borderRadius: BorderRadius.circular(12)),
              clipBehavior: Clip.antiAlias,
              child: ZoomBox(
                aspect: 1 / legends.fold(0.0, (s, c) => s + c.image.height / c.image.width),
                maxScale: 6,
                margin: const EdgeInsets.all(6),
                child: Column(
                  children: [
                    for (final c in legends) Expanded(flex: (c.image.height / c.image.width * 1000).round(), child: RawImage(image: c.image, fit: BoxFit.fill)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
