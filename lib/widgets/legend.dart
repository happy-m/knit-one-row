// 기호 설명(범례): 도안에서 영역을 잡아 두고 뜨기 화면 위에 띄운다 (웹앱 sheets/legend.js)
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../model/detect.dart';
import '../model/models.dart';
import '../theme.dart';
import 'common.dart';
import 'dialogs.dart';
import 'icons.dart';
import 'rect_picker.dart';
import 'zoom.dart';

/// 기호 설명이 있을 법한 페이지: 뜨개 약어·기호 이름이 가장 많이 나오는 페이지
Future<int> guessLegendPage(PdfDocument doc) async {
  final re = RegExp(r'기호|약어|범례|겉뜨기|안뜨기|걸러뜨기|K2tog|SSK|SSP|P2tog|M1[LR]?|yo\b|symbol|legend', caseSensitive: false);
  var best = 1, bestN = 0;
  for (var n = 1; n <= doc.pages.length; n++) {
    try {
      final c = re.allMatches((await doc.pages[n - 1].loadStructuredText()).fullText).length;
      if (c > bestN) {
        bestN = c;
        best = n;
      }
    } catch (_) {}
  }
  return best;
}

String legendPages(Project p) => {for (final l in p.legends) l.page}.join('·');

/// 쪽에서 사각형 영역 하나를 고른다. 쪽은 ‹ › 로 넘긴다
class RegionPickScreen extends StatefulWidget {
  const RegionPickScreen({super.key, required this.project, required this.title, required this.page, this.area});

  final Project project;
  final String title;
  final int page;
  final Rect? area;

  @override
  State<RegionPickScreen> createState() => _RegionPickScreenState();
}

class _RegionPickScreenState extends State<RegionPickScreen> {
  late int _page = widget.page;
  late Rect? _area = widget.area ?? const Rect.fromLTWH(0.1, 0.1, 0.8, 0.4);
  ui.Image? _img;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _img = null);
    final doc = await widget.project.openDoc();
    final img = await renderPage(doc.pages[_page - 1], longSide: 1600);
    if (mounted) setState(() => _img = img);
  }

  void _step(int d) {
    final n = (_page + d).clamp(1, widget.project.pages);
    if (n == _page) return;
    _page = n;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final img = _img;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 8, 6),
              child: Row(
                children: [
                  Expanded(child: Text(widget.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Palette.ink))),
                  IconBtn(paths: Ico.close, label: '닫기', onTap: () => Navigator.of(context).pop()),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(width: 48, child: OutlinedButton(onPressed: () => _step(-1), style: OutlinedButton.styleFrom(padding: EdgeInsets.zero), child: const Text('‹', style: TextStyle(fontSize: 22)))),
                SizedBox(width: 120, child: Text('$_page쪽 / ${widget.project.pages}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Palette.ink))),
                SizedBox(width: 48, child: OutlinedButton(onPressed: () => _step(1), style: OutlinedButton.styleFrom(padding: EdgeInsets.zero), child: const Text('›', style: TextStyle(fontSize: 22)))),
              ],
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 10, 20, 10),
              child: Text('기호 설명 부분을 손가락으로 끌어서 감싸주세요. 모서리를 끌면 크기를 바꿉니다.', style: hintStyle),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: img == null
                    ? const Center(child: CircularProgressIndicator())
                    : RectPicker(image: img, area: _area, onChanged: (a) => setState(() => _area = a)),
              ),
            ),
            Footer(
              children: [
                OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('취소')),
                FilledButton(onPressed: _area == null ? null : () => Navigator.of(context).pop(Legend(_page, _area!)), child: const Text('저장')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 영역 하나 추가 (i가 있으면 그 영역 다시 잡기). 저장했으면 true
Future<bool> pickLegend(BuildContext context, Project proj, [int? i]) async {
  final L = proj.legends;
  final old = i != null ? L[i] : null;
  final last = L.isEmpty ? null : L.last;
  final page = old?.page ?? (last != null ? (last.page + 1).clamp(1, proj.pages) : await guessLegendPage(await proj.openDoc()));
  if (!context.mounted) return false;
  final r = await Navigator.of(context).push<Legend>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => RegionPickScreen(
        project: proj,
        title: old != null ? '기호 설명 ${i! + 1} 다시 잡기' : '기호 설명 영역 ${L.length + 1}',
        page: page,
        area: old?.area,
      ),
    ),
  );
  if (r == null) return false;
  if (old != null) {
    L[i!] = r;
  } else {
    L.add(r);
  }
  Store.touch();
  return true;
}

/// 처음 등록: 영역을 잡고, 다른 페이지에도 있으면 이어서 더 잡는다
Future<bool> setupLegend(BuildContext context, Project proj) async {
  if (!await pickLegend(context, proj)) return false;
  while (context.mounted) {
    final more = await confirm(
      context,
      title: '기호 설명이 더 있나요?',
      body: '지금까지 ${proj.legends.length}군데 (${legendPages(proj)}쪽). 다른 페이지나 같은 페이지 다른 곳에도 기호 설명이 있으면 더 잡을 수 있어요.',
      ok: '더 잡기',
    );
    if (!more || !context.mounted || !await pickLegend(context, proj)) break;
  }
  return true;
}

/// 기호 설명 영역 고치기 (추가·다시 잡기·빼기). 바뀌었으면 true
Future<bool> manageLegends(BuildContext context, Project proj) async {
  final L = proj.legends;
  final v = await sheet<String>(context, '기호 설명 영역', [
    const SheetItem('+ 영역 추가', 'add'),
    for (final (i, l) in L.indexed) ...[
      SheetItem('${i + 1}. ${l.page}쪽 다시 잡기', 're:$i'),
      SheetItem('${i + 1}. ${l.page}쪽 빼기', 'rm:$i', danger: true),
    ],
  ]);
  if (v == null || !context.mounted) return false;
  if (v == 'add') return pickLegend(context, proj);
  final k = v.split(':');
  final n = int.parse(k[1]);
  if (k[0] == 're') return pickLegend(context, proj, n);
  L.removeAt(n);
  Store.touch();
  return true;
}

/// 뜨기 화면 위에 띄우는 기호 설명 (여러 영역은 위아래로 이어 붙여 보여 준다)
class LegendPanel extends StatefulWidget {
  const LegendPanel({super.key, required this.project, required this.onClose, required this.onEdit});

  final Project project;
  final VoidCallback onClose;
  final VoidCallback onEdit;

  @override
  State<LegendPanel> createState() => _LegendPanelState();
}

class _LegendPanelState extends State<LegendPanel> {
  List<Crop>? _crops;
  late List<Legend> _shown = [...widget.project.legends];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(LegendPanel old) {
    super.didUpdateWidget(old);
    final now = widget.project.legends;
    if (now.length != _shown.length || [for (var i = 0; i < now.length; i++) now[i] != _shown[i]].any((x) => x)) {
      _shown = [...now];
      _load();
    }
  }

  Future<void> _load() async {
    final doc = await widget.project.openDoc();
    final out = <Crop>[];
    for (final l in _shown) {
      final c = await renderCrop(doc.pages[l.page - 1], l.area, longSide: 1800);
      if (c != null) out.add(c);
    }
    if (mounted) setState(() => _crops = out);
  }

  @override
  Widget build(BuildContext context) {
    final crops = _crops;
    // 그림들을 같은 너비로 맞춰 위아래로 쌓는다
    final aspect = crops == null || crops.isEmpty
        ? 1.0
        : 1 / crops.fold(0.0, (s, c) => s + c.image.height / c.image.width);
    return Container(
      decoration: BoxDecoration(
        color: Palette.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Palette.line),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 6))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 4, 0),
            child: Row(
              children: [
                Expanded(child: Text('기호 설명 · ${legendPages(widget.project)}쪽', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Palette.ink))),
                TextButton(onPressed: widget.onEdit, child: const Text('영역 고치기', style: TextStyle(fontSize: 13, color: Palette.ink, decoration: TextDecoration.underline))),
                IconBtn(paths: Ico.close, label: '기호 설명 닫기', onTap: widget.onClose),
              ],
            ),
          ),
          Expanded(
            child: crops == null
                ? const Center(child: CircularProgressIndicator())
                : ZoomBox(
                    aspect: aspect,
                    maxScale: 6,
                    margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    child: Column(
                      children: [
                        for (final c in crops) Expanded(flex: (c.image.height / c.image.width * 1000).round(), child: RawImage(image: c.image, fit: BoxFit.fill)),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
