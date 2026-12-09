// 기호 설명(범례): 도안에서 영역을 잡아 두고 뜨기 화면 위에 띄운다 (웹앱 sheets/legend.js)
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../data/store.dart';
import '../logic/detect.dart';
import '../models/models.dart';
import '../theme.dart';
import 'common.dart';
import 'dialogs.dart';
import 'icons.dart';
import 'rect_picker.dart';
import 'zoom.dart';

/// 기호 설명이 있을 법한 쪽: 뜨개 약어·기호 이름이 많이 나오는 쪽.
/// '기호·약어' 같은 제목 낱말은 더 무겁게 세고, 파트로 쓰는 차트 쪽은 빼며, 비슷하면 앞쪽(설명 쪽)을 고른다
Future<int> guessLegendPage(PdfDocument doc, {Set<int> skip = const {}}) async {
  final head = RegExp(r'기호|약어|범례|symbol|legend|abbreviation', caseSensitive: false);
  final word = RegExp(r'겉뜨기|안뜨기|걸러뜨기|걸기코|오른코|왼코|겹치기|K2tog|SSK|SSP|P2tog|M1[LR]?|yo\b', caseSensitive: false);
  var best = 1;
  var bestScore = 0.0;
  for (var n = 1; n <= doc.pages.length; n++) {
    if (skip.contains(n)) continue;
    try {
      final t = (await doc.pages[n - 1].loadStructuredText()).fullText;
      final score = head.allMatches(t).length * 5 + word.allMatches(t).length - n * 0.05;
      if (score > bestScore) {
        bestScore = score;
        best = n;
      }
    } catch (_) {}
  }
  return best;
}

/// 감싸 둔 기호표 영역들을 그림으로 (기호표 창, 칸 비교 창이 같이 쓴다)
Future<List<Crop>> loadLegendCrops(Project proj, [List<Legend>? legends]) async {
  final doc = await proj.openDoc();
  final out = <Crop>[];
  for (final l in legends ?? proj.legends) {
    final c = await renderCrop(doc.pages[l.page - 1], l.area, longSide: 1800);
    if (c != null) out.add(c);
  }
  return out;
}

String legendPages(Project p) => {for (final l in p.legends) l.page}.join('·');

/// 쪽에서 사각형 영역 하나를 고른다. 쪽은 ‹ › 로 넘긴다
class RegionPickScreen extends StatefulWidget {
  const RegionPickScreen({super.key, required this.project, required this.title, required this.page, this.area, this.intro});

  final Project project;
  final String title;
  final int page;
  final Rect? area;

  /// 처음 쓸 때 위에 보일 안내 한 줄
  final String? intro;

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

  /// 앞뒤 쪽으로. 끝에서 넘기면 반대쪽 끝으로 돌아간다 (마지막 쪽 다음은 1쪽)
  void _step(int d) {
    final total = widget.project.pages;
    final n = (_page - 1 + d) % total + 1;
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
                  Expanded(child: Text(widget.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Palette.ink))),
                  IconBtn(paths: Ico.close, label: '닫기', onTap: () => Navigator.of(context).pop()),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(width: 48, child: OutlinedButton(onPressed: () => _step(-1), style: OutlinedButton.styleFrom(padding: EdgeInsets.zero), child: const Text('‹', style: TextStyle(fontSize: 22)))),
                SizedBox(width: 120, child: Text('$_page쪽 / ${widget.project.pages}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Palette.ink))),
                SizedBox(width: 48, child: OutlinedButton(onPressed: () => _step(1), style: OutlinedButton.styleFrom(padding: EdgeInsets.zero), child: const Text('›', style: TextStyle(fontSize: 22)))),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.intro != null) ...[
                    Text(widget.intro!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Palette.ink, height: 1.4)),
                    const SizedBox(height: 4),
                  ],
                  const Text('기호 설명 부분을 손가락으로 끌어서 감싸주세요. 모서리를 끌면 크기를 바꿉니다.', style: hintStyle),
                ],
              ),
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
                // 닫기는 위의 X로 한다
                FilledButton(onPressed: _area == null ? null : () => Navigator.of(context).pop(Legend(_page, _area!)), child: const Text('영역 저장')),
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
  final chartPages = {for (final x in proj.parts) ...x.pages};
  final page = old?.page ?? (last != null ? (last.page + 1).clamp(1, proj.pages) : await guessLegendPage(await proj.openDoc(), skip: chartPages));
  if (!context.mounted) return false;
  final r = await push<Legend>(
    context,
    RegionPickScreen(
      project: proj,
      title: old != null ? '기호 설명 ${i! + 1} 다시 잡기' : '기호 설명 영역 ${L.length + 1}',
      page: page,
      area: old?.area,
      intro: L.isEmpty ? '도안의 기호표를 감싸 두면 뜨는 중에 언제든 볼 수 있어요.' : null,
    ),
    fullscreen: true,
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
      body: '${proj.legends.length}군데(${legendPages(proj)}쪽)를 저장했어요. 다른 쪽이나 같은 쪽의 다른 곳에도 기호 설명이 있으면 이어서 추가할 수 있어요.',
      cancel: '완료',
      ok: '영역 추가',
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
    final out = await loadLegendCrops(widget.project, _shown);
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
        borderRadius: BorderRadius.circular(12),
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
                TextButton(onPressed: widget.onEdit, child: const Text('영역 고치기', style: TextStyle(fontSize: 14, color: Palette.ink, decoration: TextDecoration.underline))),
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
