// 격자 맞추기 1단계: 차트 영역을 지정하면 격자 선을 찾아 자동으로 맞춘다
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../logic/detect.dart';
import '../logic/chart/stitch_cells.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/chart_painter.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/rect_picker.dart';
import '../widgets/seg_chips.dart';
import '../widgets/zoom.dart';
import 'cal_points_screen.dart';
import 'mode_screen.dart';
import 'open_part.dart';
import 'part_add_screen.dart';

class AreaScreen extends StatefulWidget {
  const AreaScreen({super.key, required this.project, required this.part, this.seg = 0});

  final Project project;
  final Part part;

  /// 맞출 구간 번호 (차트가 여러 쪽에 걸친 파트는 구간마다 맞춘다)
  final int seg;

  @override
  State<AreaScreen> createState() => _AreaScreenState();
}

class _AreaScreenState extends State<AreaScreen> {
  ui.Image? _image;
  String? _error;
  bool _loading = true;
  bool _finding = false;
  Rect? _area;

  Part get _p => widget.part;
  Seg get _s => _p.segs[widget.seg.clamp(0, _p.segs.length - 1)];
  bool get _last => widget.seg >= _p.segs.length - 1;

  @override
  void initState() {
    super.initState();
    _area = _s.area;
    _load();
  }

  Future<void> _load() async {
    try {
      final page = (await widget.project.openDoc()).pages[_s.page - 1];
      final img = await renderPage(page).timeout(const Duration(seconds: 40));
      if (!mounted) return;
      setState(() {
        _image = img;
        _error = img == null ? '이 쪽을 그리지 못했습니다.' : null;
        _loading = false;
      });
      if (_area == null) await _propose(false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '이 쪽을 그리지 못했습니다.\n$e';
          _loading = false;
        });
      }
    }
  }

  /// 쪽에서 격자 선을 찾아 가장 큰 차트를 잡는다
  Future<void> _propose(bool manual) async {
    setState(() => _finding = true);
    Detected? g;
    try {
      g = await detectGrid((await widget.project.openDoc()).pages[_s.page - 1], const Rect.fromLTWH(0, 0, 1, 1));
    } catch (_) {
      g = null;
    }
    if (!mounted) return;
    setState(() => _finding = false);
    if (g == null) {
      // 처음 열 때 못 찾아도 알린다 (아무 표시가 없으면 기다리게 된다)
      toast(context, manual ? '이 페이지에서는 차트를 찾지 못했습니다. 손가락으로 끌어 직접 감싸주세요.' : '차트를 자동으로 못 찾았어요. 손가락으로 끌어 감싸 주세요.');
      return;
    }
    const pad = 0.012;
    final b = g.bounds;
    setState(() {
      _area = Rect.fromLTRB(
        (b.left - pad).clamp(0.0, 1.0),
        (b.top - pad).clamp(0.0, 1.0),
        (b.right + pad).clamp(0.0, 1.0),
        (b.bottom + pad).clamp(0.0, 1.0),
      );
    });
    toast(context, '차트 영역을 자동으로 잡았습니다. 맞지 않으면 모서리를 끌어 고치세요.');
  }

  /// 페이지 다시 고르기: 파트 추가 화면을 고치기로 열고, 쪽이 바뀌면 이 화면을 새로 연다
  Future<void> _repick() async {
    final before = _p.pages.join(','), kind = _p.kind;
    await push<void>(context, PartAddScreen(project: widget.project, part: _p));
    if (!mounted) return;
    // 도안 형태를 바꿨으면 그 형태의 화면으로 (글 설명이면 설명 영역 잡기, 모티브면 모티브 맞추기)
    if (_p.kind != kind) return replaceWith(context, partScreen(widget.project, _p));
    if (_p.pages.join(',') == before) return;
    // 아직 맞추지 않은 첫 구간부터 다시
    final i = _p.segs.indexWhere((s) => !s.hasGrid);
    await replaceWith(context, AreaScreen(project: widget.project, part: _p, seg: i < 0 ? 0 : i));
  }

  /// 이 구간을 다 맞춘 뒤: 다음 구간이 있으면 그 구간으로, 없으면 뜨는 방식으로
  Future<void> _done() async {
    final p = _p;
    // 진행 중이던 단은 그대로 둔다. 새 단 범위를 벗어났을 때만 첫 단으로
    if (p.hasGrid && (p.row < p.firstRow || p.row > p.lastRow)) {
      p
        ..row = p.firstRow
        ..done = false;
    }
    Store.touch();
    await replaceWith(
      context,
      _last ? ModeScreen(project: widget.project, part: p) : AreaScreen(project: widget.project, part: p, seg: widget.seg + 1),
    );
  }

  Future<void> _next() async {
    final area = _area;
    if (area == null) return;
    final sg = _s;
    if (sg.area != area) {
      // 영역이 바뀌면 예전 기준점은 다시 잡도록 지운다
      sg
        ..calRows = null
        ..calCols = null;
    }
    sg.area = area;
    setState(() => _finding = true);
    Detected? found;
    List<List<(int, int)>>? cells;
    var marks = false;
    try {
      final page = (await widget.project.openDoc()).pages[sg.page - 1];
      found = await detectGrid(page, area);
      // 단마다 실제로 뜨는 칸 (옆선에서 늘리고 줄이는 차트)
      final g = found == null ? null : await renderGrayChroma(page, longSide: 2000);
      if (g != null) cells = findInsideCells(g.$1, g.$3, g.$4, found!.blocks, chroma: g.$2);
      if (found != null) marks = await hasShortRowMarks(page, found.bounds);
    } catch (_) {
      // 찾지 못했으면 직접 맞추기로 간다
    }
    if (!mounted) return;
    setState(() => _finding = false);
    // 단 번호를 읽지 못한 뒤쪽 구간은 앞 구간에 이어지는 번호를 먼저 권한다
    final prev = widget.seg > 0 ? _p.segs[widget.seg - 1] : null;
    final suggest = found == null
        ? 1
        : (!found.numbers.read && prev != null && prev.hasGrid)
            ? prev.lastRow + 1
            : found.numbers.rowStart;
    // 격자를 못 찾았거나 확인 창에서 '직접 맞추기'를 고르면 번호 칸 두 곳으로 맞춘다
    final start = found == null ? -1 : await push<int>(context, _ConfirmDialog(found: found, start: suggest, cells: cells), fullscreen: true);
    if (start == null || !mounted) return;
    if (start < 0) {
      if (found == null) toast(context, '격자 선을 찾지 못했습니다. 번호 칸 두 곳으로 맞춰주세요.');
      sg
        ..cells = null
        ..cellsChecked = false;
      Store.touch();
      final ok = await push<bool>(context, CalPointsScreen(project: widget.project, part: _p, seg: widget.seg, isRow: true, hint: found));
      if (ok == true && mounted) await _done();
      return;
    }
    final g = found!;
    sg
      ..calRows = null
      ..calCols = null
      ..blocks = g.blocks
      ..cells = cells
      ..shortMarks = marks
      ..cellsChecked = true
      ..rowStart = start
      ..colStart = g.numbers.colStart
      ..rtl = g.numbers.rtl
      // 격자가 영역 밖으로 나갔으면 영역을 그만큼 넓힌다
      ..area = area.expandToInclude(g.bounds.inflate(0.004));
    await _done();
  }

  @override
  Widget build(BuildContext context) {
    final img = _image;
    final part = widget.part;
    final many = part.segs.length > 1;
    return Scaffold(
      appBar: Header(title: '격자 맞추기', sub: '${part.name} · ${_s.page}쪽${many ? ' · 구간 ${widget.seg + 1}/${part.segs.length}' : ''}'),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            const Steps(now: 1),
            if (many)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: SegChips(
                    labels: [for (final (i, x) in part.segs.indexed) '${i + 1} · ${x.page}쪽${x.hasGrid ? ' · 맞춤' : ''}'],
                    current: widget.seg,
                    onTap: (i) {
                      if (i != widget.seg) replaceWith(context, AreaScreen(project: widget.project, part: part, seg: i));
                    },
                  ),
                ),
              ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Text(
                '뜰 차트를 감싸 주세요. 자동으로 잡아 둔 영역이 맞으면 그대로 다음을 누르면 됩니다. 위아래로 나뉜 차트는 함께 감싸면 한 파트로 이어집니다.',
                style: TextStyle(fontSize: 16, height: 1.5, color: Palette.ink),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _error != null
                    ? Center(child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Palette.mark)))
                    : _loading || img == null
                        ? const Center(child: CircularProgressIndicator())
                        : RectPicker(image: img, area: _area, onChanged: (a) => setState(() => _area = a)),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Text(
                '손가락으로 끌어 새로 감싸거나 모서리의 점을 끌어 고칩니다. 정확히 맞추지 않아도 격자 선을 찾아 칸을 맞춥니다.',
                textAlign: TextAlign.center,
                style: hintStyle,
              ),
            ),
            LinkButton(label: '차트 영역 자동으로 다시 잡기', onTap: _loading || _finding ? null : () => _propose(true)),
            Footer(
              children: [
                OutlinedButton(onPressed: _finding ? null : _repick, child: const Text('페이지 다시 고르기')),
                FilledButton(
                  onPressed: _area == null || _loading || _finding ? null : _next,
                  child: Text(_finding ? '격자 찾는 중…' : '다음: 격자 확인'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 찾은 격자를 보여주고 맨 아래 단 번호를 확인받는다. 돌려주는 값: 맨 아래 단 번호 (닫으면 null)
class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog({required this.found, required this.start, this.cells});

  final Detected found;

  /// 단마다 뜨는 칸 (못 찾았으면 null)
  final List<List<(int, int)>>? cells;

  /// 처음 보여 줄 맨 아래 단 번호
  final int start;

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  late final TextEditingController _start = TextEditingController(text: '${widget.start}');
  final _view = TransformationController();
  bool _lines = true;

  @override
  void dispose() {
    _start.dispose();
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.found;
    // 단마다 코 수: 가장 많은 단 기준으로 보여 준다
    final probe = Seg(1)
      ..blocks = f.blocks
      ..cells = widget.cells;
    final vary = probe.stitchesVary;
    // 격자 범위에 여백을 조금 두고 보여준다 (옆의 번호 칸도 보이게)
    // 칸 수가 적은 차트는 비율 여백만으로 두 자리 번호('16 ←')가 잘리므로 옆은 적어도 두 칸 너비만큼 둔다
    final b = f.bounds;
    final cols = f.blocks.fold(1, (a, x) => math.max(a, x.cols));
    final mx = math.max(b.width * 0.06, b.width / cols * 2);
    final view = Rect.fromLTRB(
      b.left - mx,
      b.top - b.height * 0.08,
      b.right + mx,
      b.bottom + b.height * 0.08,
    ).intersect(f.crop.rect);
    final aspect = (view.width / f.crop.rect.width * f.crop.image.width) / (view.height / f.crop.rect.height * f.crop.image.height);
    final muted = const TextStyle(fontSize: 12, color: Palette.muted);
    return Scaffold(
      appBar: Header(title: '격자 확인', sub: '빨간 선이 칸에 맞는지 확대해서 봐 주세요', onBack: () => Navigator.of(context).pop()),
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Steps(now: 2),
            Expanded(
              child: ZoomBox(
                aspect: aspect,
                controller: _view,
                maxScale: 24,
                margin: const EdgeInsets.symmetric(horizontal: 20),
                overlay: [
                  Positioned(
                    left: 8,
                    bottom: 8,
                    child: GestureDetector(
                      onTap: () => setState(() => _lines = !_lines),
                      child: Container(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Palette.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Palette.line),
                        ),
                        child: Text(_lines ? '빨간 선 숨기기' : '빨간 선 보기', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Palette.ink)),
                      ),
                    ),
                  ),
                ],
                child: AnimatedBuilder(
                  animation: _view,
                  builder: (context, _) => CustomPaint(
                    painter: ChartPainter(
                      crop: f.crop,
                      view: view,
                      blocks: f.blocks,
                      showLines: _lines,
                      zoom: _view.value.getMaxScaleOnAxis(),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${f.rows}', style: numStyle(size: 22)),
                    TextSpan(text: vary ? '단 · 최대 ' : '단 × '),
                    TextSpan(text: '${vary ? probe.maxStitches : f.cols}', style: numStyle(size: 22)),
                    const TextSpan(text: '코'),
                    if (vary) TextSpan(text: '  (단마다 코 수가 달라요)', style: muted),
                    if (f.blocks.length > 1) TextSpan(text: '  · 차트 ${f.blocks.length}개를 이어서', style: muted),
                  ],
                ),
                style: const TextStyle(fontSize: 16, color: Palette.ink),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Row(
                children: [
                  Expanded(child: Text(f.numbers.read ? '맨 아래 단 번호 (도안에서 읽음)' : '맨 아래 단 번호', style: labelStyle)),
                  SizedBox(
                    width: 96,
                    child: TextField(
                      controller: _start,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      style: inputStyle,
                      decoration: inputDecoration(),
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text('빨간 선이 칸에 맞는지 봐 주세요. 단수나 코수가 다르면 직접 맞추기를 누르세요.', style: hintStyle),
            ),
            Footer(
              children: [
                OutlinedButton(onPressed: () => Navigator.of(context).pop(-1), child: const Text('직접 맞추기')),
                FilledButton(
                  onPressed: () {
                    final v = int.tryParse(_start.text.trim());
                    Navigator.of(context).pop(v != null && v >= 0 ? v : widget.start);
                  },
                  child: const Text('이대로 쓰기'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
