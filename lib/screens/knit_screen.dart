// 뜨기 화면: 차트 위에 지금 단을 띠로 표시하고 다음 단·이전 단으로 옮긴다
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../logic/detect.dart';
import '../logic/pieces.dart';
import '../logic/progress.dart';
import '../logic/row_guide.dart';
import '../logic/stitch_cells.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/cell_compare.dart';
import '../widgets/chart_painter.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/keypad.dart';
import '../widgets/legend.dart';
import '../widgets/memo.dart';
import '../widgets/pieces_sheet.dart';
import '../widgets/reps.dart';
import '../widgets/row_menu.dart';
import '../widgets/seg_chips.dart';
import '../widgets/videos.dart';
import '../widgets/zoom.dart';
import 'doc_screen.dart';
import 'knit/controls.dart';
import 'knit/top_bar.dart';
import 'open_part.dart';

class KnitScreen extends StatefulWidget {
  const KnitScreen({super.key, required this.project, required this.part});

  final Project project;
  final Part part;

  @override
  State<KnitScreen> createState() => _KnitScreenState();
}

class _KnitScreenState extends State<KnitScreen> {
  Crop? _crop;
  String? _error;
  final _view = TransformationController();

  /// 차트가 보이는 창의 크기 (지금 단을 따라갈 때 쓴다)
  Size _viewport = Size.zero;
  bool _placed = false;

  /// 한 단이 화면에서 이 정도 높이(px)로 보이게 처음 확대한다 (파트마다 마지막으로 보던 크기를 기억한다)
  static const double _rowPx = 26;

  /// 확대하지 않았을 때 한 단의 높이(px)와, 마지막으로 적어 둔 확대 정도
  double _rowH1 = 0;
  double _lastScale = 0;

  /// 손으로 확대·축소하면 그 크기를 파트에 적어 둔다
  void _rememberZoom() {
    final s = _view.value.getMaxScaleOnAxis();
    if (!_placed || _rowH1 <= 0 || (s - _lastScale).abs() < 0.001) return;
    _lastScale = s;
    _p.rowPx = s * _rowH1;
    Store.saveSoon();
  }

  /// 지금 화면에 띄운 구간 (차트가 여러 쪽에 걸친 파트는 단이 넘어가면 바뀐다)
  late int _seg = _p.segIndexFor(_p.row);
  Seg get _s => _p.segs[_seg];

  /// 구간 i의 차트를 띄운다
  Future<void> _showSeg(int i) async {
    setState(() {
      _placed = false;
      _seg = i;
      _crop = null;
    });
    _view.value = Matrix4.identity();
    await _load();
  }

  /// 단이 바뀐 뒤: 다른 구간으로 넘어갔으면 그 구간 차트로 바꾸고, 아니면 지금 단을 따라간다
  Future<void> _settle({bool note = false}) async {
    final want = _p.segIndexFor(_p.row);
    if (want == _seg) {
      _follow();
    } else {
      await _showSeg(want);
      if (note && mounted) toast(context, '${_s.page}쪽 차트로 넘어왔어요');
    }
    if (mounted) await _maybeAskPieces();
  }

  // ---- 나뉜 조각 ----

  bool _askedPieces = false;

  /// 나뉜 단에 처음 왔으면 조각을 어떻게 뜰지 한 번 묻는다
  Future<void> _maybeAskPieces() async {
    final p = _p;
    if (_askedPieces || p.done || p.pieceMode != null) return;
    final z = p.zoneAt(p.row);
    if (z == null) return;
    _askedPieces = true;
    if (await askPieces(context, p, z) && mounted) {
      setState(() {});
      _follow();
      _touch();
    }
  }

  /// 조각 칩: 다른 조각으로 바꿔 뜨기
  Future<void> _switchPiece() async {
    final p = _p;
    final z = p.apartZone;
    if (z == null) return;
    int? to;
    if (z.count == 2) {
      to = 1 - p.piece;
    } else {
      to = await sheet<int>(context, '바꿔 뜰 조각', [
        for (var k = 0; k < z.count; k++)
          if (k != p.piece) SheetItem('${pieceName(k, z.count)} 조각', k),
      ]);
    }
    if (to == null || !mounted) return;
    setState(() => p
      ..switchPiece(to!)
      ..touched = true);
    _settle();
    _touch();
    toast(context, '${p.pieceLabel} ${p.row}단으로 바꿨어요');
  }

  /// 단(쪽 기준 위·아래)의 화면 y 위치. ChartMarksPainter와 같은 계산
  (double, double) _screenYs(Crop crop, Size size, (double, double) band) {
    final aspect = crop.image.width / crop.image.height;
    var ch = size.width / aspect;
    if (ch > size.height) ch = size.height;
    final oy = (size.height - ch) / 2;
    final m = _view.value;
    final s = m.getMaxScaleOnAxis();
    final ty = m.storage[13];
    double y(double v) => (oy + (v - crop.rect.top) / crop.rect.height * ch) * s + ty;
    return (y(band.$1), y(band.$2));
  }

  /// 지금 단이 창 가운데에 오게 옮긴다. first면 확대 정도와 좌우 위치도 정한다
  void _follow({bool first = false}) {
    final crop = _crop;
    final vp = _viewport;
    if (crop == null || vp.isEmpty) return;
    final p = _p;
    // 확대하지 않았을 때 차트는 창 너비에 맞춰 가운데에 놓인다
    var w = vp.width;
    var h = w * crop.image.height / crop.image.width;
    if (h > vp.height) {
      h = vp.height;
      w = h * crop.image.width / crop.image.height;
    }
    final left = (vp.width - w) / 2;
    final top = (vp.height - h) / 2;
    final band = _s.bandOf(p.row);
    final rowH = (band.$2 - band.$1) / crop.rect.height * h;
    _rowH1 = rowH;
    final yc = top + ((band.$1 + band.$2) / 2 - crop.rect.top) / crop.rect.height * h;
    final m = _view.value;
    var s = m.getMaxScaleOnAxis();
    var tx = m.storage[12];
    if (first) {
      s = ((p.rowPx ?? _rowPx) / rowH).clamp(1.0, 14.0);
      _lastScale = s;
      // 격자의 가운데가 창 가운데에 오게 (좁아지는 차트는 가운데부터 칸이 있다)
      final gb = _s.bounds;
      final gx = left + (gb.center.dx - crop.rect.left) / crop.rect.width * w;
      tx = vp.width / 2 - gx * s;
    }
    final ty = (vp.height / 2 - yc * s).clamp(vp.height - vp.height * s, 0.0);
    // 이 단에서 뜨는 칸이 화면에 하나도 안 보이면(되돌아뜨기·나뉜 조각) 뜨기 시작하는 칸이 보이게 옆으로 옮긴다
    final spans = p.bandXIn(_s);
    if (spans != null && spans.isNotEmpty) {
      double sx(double v) => (left + (v - crop.rect.left) / crop.rect.width * w) * s;
      final seen = spans.any((e) => sx(e.$2) + tx > 0 && sx(e.$1) + tx < vp.width);
      if (!seen) {
        final fr = p.readsFromRight(p.row);
        final start = fr ? sx(spans.last.$2) : sx(spans.first.$1);
        tx = fr ? vp.width * 0.85 - start : vp.width * 0.15 - start;
      }
    }
    tx = tx.clamp(vp.width - vp.width * s, 0.0);
    _view.value = Matrix4.diagonal3Values(s, s, 1)..setTranslationRaw(tx, ty, 0);
  }

  Part get _p => widget.part;

  /// 화면에 보여줄 범위: 사용자가 잡은 영역 (번호 칸까지 보이게)
  Rect get _show {
    final b = _s.bounds;
    final a = _s.area ?? b;
    final r = a.expandToInclude(b.inflate(0.004));
    return Rect.fromLTRB(r.left.clamp(0.0, 1.0), r.top.clamp(0.0, 1.0), r.right.clamp(0.0, 1.0), r.bottom.clamp(0.0, 1.0));
  }

  @override
  void initState() {
    super.initState();
    widget.project.lastPartId = _p.id;
    // 연 것도 '뜬' 것으로 본다 (홈 목록이 최근 순)
    WidgetsBinding.instance.addPostFrameCallback((_) => _touch());
    // 홈 화면 위젯에서 단을 옮기고 돌아오면 다시 그린다
    Store.changed.addListener(_onStore);
    _p.syncPieces();
    _checkCells();
    _view.addListener(_rememberZoom);
    _load();
  }

  Future<void> _load() async {
    try {
      final c = await renderCrop((await widget.project.openDoc()).pages[_s.page - 1], _show, longSide: 2600).timeout(const Duration(seconds: 40));
      if (!mounted) return;
      setState(() {
        _crop = c;
        _error = c == null ? '차트를 그리지 못했습니다.' : null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _maybeAskPieces();
      });
    } catch (e) {
      if (mounted) setState(() => _error = '차트를 그리지 못했습니다.\n$e');
    }
  }

  /// 고친 것을 저장하고, 이 작품을 최근에 뜬 작품으로 적는다
  void _touch() {
    widget.project.markUsed();
    Store.touch();
  }

  /// 예전에 만든 파트: 단마다 뜨는 칸을 한 번 찾아 둔다 (코 번호·코 수 안내에 쓴다)
  Future<void> _checkCells() async {
    final todo = [for (final sg in _p.segs) if (sg.hasGrid && !sg.cellsChecked) sg];
    if (todo.isEmpty) return;
    try {
      final doc = await widget.project.openDoc();
      for (final sg in todo) {
        await fillInsideCells(doc, sg);
      }
      _touch();
      if (mounted) {
        setState(() {});
        await _maybeAskPieces();
      }
    } catch (_) {}
  }

  void _onStore() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    Store.changed.removeListener(_onStore);
    _view.dispose();
    super.dispose();
  }

  void _next() {
    late StepResult res;
    setState(() {
      res = _p.nextRow();
      _p.touched = true;
    });
    _settle(note: true);
    _touch();
    // 평소에는 알림 없이 넘어간다. 반복이 새로 시작될 때만 짧게 알린다
    if (res == StepResult.piece) {
      final z = _p.zoneAt(_p.row);
      final was = _p.piecesDone.isEmpty || z == null ? '' : '${pieceName(_p.piecesDone.last, z.count)} 조각을 다 떴어요 · ';
      toast(context, '$was이제 ${_p.pieceLabel} ${_p.row}단부터 떠요', duration: const Duration(seconds: 4));
      return;
    }
    final note = repNote(_p, res);
    if (note != null) toast(context, note, duration: const Duration(milliseconds: 1800));
  }

  void _prev() {
    var ok = false;
    setState(() => ok = _p.prevRow());
    if (!ok) {
      toast(context, '첫 단입니다');
      return;
    }
    _settle(note: true);
    _touch();
  }

  // ---- 도안을 탭해서 하는 일: 칸 표시, 반복 단 고르기, 핀 꽂기 ----

  /// 반복 시작·끝 단을 고르는 중이면 (첫 단, 끝날 때 알릴 곳)
  int? _pickFrom;
  Completer<(int, int)?>? _picking;

  /// 다음 탭에 꽂을 핀 종류
  String? _arming;

  Future<(int, int)?> _pickRows() {
    _picking?.complete(null);
    final c = Completer<(int, int)?>();
    setState(() {
      _picking = c;
      _pickFrom = null;
    });
    return c.future;
  }

  void _endPick((int, int)? v) {
    final c = _picking;
    setState(() {
      _picking = null;
      _pickFrom = null;
    });
    c?.complete(v);
  }

  void _chartTap(double x, double y) {
    final p = _p;
    final sg = _s;
    final r = sg.rowAtY(y);
    if (_picking != null) {
      final f = _pickFrom;
      if (f == null) {
        setState(() => _pickFrom = r);
      } else {
        _endPick((f < r ? f : r, f < r ? r : f));
      }
      return;
    }
    final k = _arming;
    if (k != null) {
      // 칸 한가운데에 맞춰 꽂는다. 코 번호는 그 단에서 뜨기 시작하는 쪽 끝부터 센다
      final fr = p.readsFromRight(r);
      final c = sg.stitchAt(r, x, fromRight: fr, runs: p.runsAt(sg, r));
      final span = c == null ? null : sg.stitchSpan(r, c, fromRight: fr, runs: p.runsAt(sg, r));
      final where = c == null ? '$r단' : '$r단 $c번 칸';
      setState(() {
        _arming = null;
        p.pins[k] = KnitPin(x: span == null ? x : (span.$1 + span.$2) / 2, y: sg.rowCenter(r), label: where, at: DateTime.now().millisecondsSinceEpoch, seg: _seg);
      });
      _touch();
      toast(context, '${pinKinds[k]} 핀을 꽂았습니다 · $where');
      return;
    }
    if (p.done) return;
    if (r != p.row) {
      toast(context, '다른 단으로 가려면 그 단을 길게 누르세요');
      return;
    }
    final c = sg.stitchAt(r, x, fromRight: p.readsFromRight(r), runs: p.runsAt(sg, r));
    if (c == null) {
      toast(context, '이 단에서는 뜨지 않는 칸이에요');
      return;
    }
    setState(() {
      p
        ..mark = p.mark == c ? null : c
        ..touched = true;
    });
    _touch();
  }

  void _chartLongPress(double x, double y) {
    if (_picking != null || _arming != null) return _chartTap(x, y);
    final p = _p, sg = _s;
    final r = sg.rowAtY(y);
    if (r != p.row || p.done) return _goTo(r);
    // 지금 단의 칸을 길게 누르면 그 칸을 크게 잘라 기호표와 견줘 본다
    final fr = p.readsFromRight(r);
    final c = sg.stitchAt(r, x, fromRight: fr, runs: p.runsAt(sg, r));
    final span = c == null ? null : sg.stitchSpan(r, c, fromRight: fr, runs: p.runsAt(sg, r));
    if (c == null || span == null) return toast(context, '이 단에서는 뜨지 않는 칸이에요');
    final (t, b) = sg.bandOf(r);
    showCellCompare(context, widget.project, page: sg.page, cell: Rect.fromLTRB(span.$1, t, span.$2, b), label: '$r단 $c번 칸');
  }

  /// 핀 꽂기 시작 (다음 탭에 꽂힌다) / 핀 빼기
  void _armPin(String k) {
    setState(() => _arming = k);
    toast(context, '${pinKinds[k]} 핀을 꽂을 자리를 도안에서 탭하세요', duration: const Duration(seconds: 5));
  }

  void _unpin(String k) {
    setState(() => _p.pins.remove(k));
    _touch();
    toast(context, '${pinKinds[k]} 핀을 뺐습니다');
  }

  // ---- 단 카드 메뉴와 그 안의 도구들 ----

  Future<void> _rowMenu() async {
    final p = _p;
    final a = await rowMenu(context, p, p.row);
    if (!mounted || a == null) return;
    switch (a.act) {
      case RowAct.jump:
        final r = await keypad(context, lo: p.firstRow, hi: p.lastRow, current: p.row);
        if (r != null && mounted) _goTo(r);
      case RowAct.memo:
        await _memo();
      case RowAct.reps:
        await _reps();
      case RowAct.memoList:
        final r = await memoList(context, p, canJump: true, curRow: p.row);
        if (!mounted) return;
        if (r != null) {
          _goTo(r);
        } else {
          setState(() {});
        }
      case RowAct.pin:
        _armPin(a.kind!);
      case RowAct.unpin:
        _unpin(a.kind!);
      case RowAct.pieces:
        final z = p.zoneAt(p.row) ?? p.splitZones.first;
        if (await askPieces(context, p, z) && mounted) {
          setState(() {});
          _settle();
          _touch();
        }
    }
  }

  Future<void> _memo() async {
    if (await editMemo(context, _p, _p.row) && mounted) setState(() {});
  }

  Future<void> _reps() async {
    if (await repeatSheet(context, _p, _pickRows)) {
      if (mounted) setState(() {});
      _settle();
    }
  }

  void _goTo(int r) {
    final p = _p;
    if (r < p.firstRow || r > p.lastRow) {
      toast(context, '${p.firstRow}~${p.lastRow}단 사이로 적어주세요');
      return;
    }
    setState(() {
      p
        ..jumpTo(r)
        ..touched = true;
    });
    _settle();
    _touch();
    toast(context, '$r단으로 이동했습니다');
  }

  // ---- 위쪽 줄: 파트 바꾸기, 기호 설명 ----

  Future<void> _switch() async {
    final proj = widget.project;
    final pick = await pickPart(context, proj, _p);
    if (pick == null || pick.id == _p.id || !mounted) return;
    await replaceWith(context, partScreen(proj, pick));
  }

  /// 기호 설명을 띄우는지
  bool _legend = false;

  Future<void> _toggleLegend() async {
    if (_legend) return setState(() => _legend = false);
    if (widget.project.legends.isEmpty && !await setupLegend(context, widget.project)) return;
    if (mounted && widget.project.legends.isNotEmpty) setState(() => _legend = true);
  }

  // ---- 화면 ----

  Widget _chart(Crop crop) {
    final p = _p;
    return LayoutBuilder(
      builder: (context, box) {
        // 테두리 1px과 바깥 여백(좌우 12)을 뺀 창 크기
        _viewport = Size(box.maxWidth - 24 - 2, box.maxHeight - 12 - 2);
        if (!_placed) {
          _placed = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _follow(first: true);
          });
        }
        return ZoomBox(
          aspect: crop.image.width / crop.image.height,
          controller: _view,
          maxScale: 14,
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          // 칸 표시·핀·메모 표시는 확대 바깥에서 늘 같은 크기로 그린다
          overlay: [
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _view,
                  builder: (context, _) => CustomPaint(
                    painter: ChartMarksPainter(
                      view: crop.rect,
                      aspect: crop.image.width / crop.image.height,
                      matrix: _view.value,
                      band: p.bandIn(_s),
                      mark: p.markSpanIn(_s),
                      markLabel: p.mark == null ? null : '${p.mark}번 칸',
                      repBands: p.repBandsIn(_s),
                      memoBands: p.memoBandsIn(_s),
                      pins: [
                        for (final e in p.pins.entries)
                          if (e.value.seg == _seg) (e.key, e.value.x, e.value.y),
                      ],
                      rowLabel: p.done ? null : '${p.row}단',
                      rowArrow: (p.round ?? false) || p.rightSideNow ? '←' : '→',
                      shapeMarks: p.shapeMarksIn(_s),
                      turns: p.turnsIn(_s),
                    ),
                  ),
                ),
              ),
            ),
            // 지금 단이 화면 밖이면 위·아래 끝의 꼬리표를 눌러 그 단으로 간다
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, box) => AnimatedBuilder(
                  animation: _view,
                  builder: (context, _) {
                    final b = p.bandIn(_s);
                    if (b == null || p.done) return const SizedBox.shrink();
                    final ys = _screenYs(crop, box.biggest, b);
                    final t = rowTag(box.biggest, ys.$1, ys.$2, '${p.row}단', '←');
                    if (!t.offscreen) return const SizedBox.shrink();
                    return Stack(children: [
                      Positioned.fromRect(
                        rect: t.rect.inflate(6),
                        child: Semantics(
                          button: true,
                          label: '지금 단으로 가기',
                          child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _follow),
                        ),
                      ),
                    ]);
                  },
                ),
              ),
            ),
          ],
          child: LayoutBuilder(
            builder: (context, cb) {
              // 화면 위치 → 쪽 기준 위치
              Offset norm(Offset o) => Offset(
                    crop.rect.left + o.dx / cb.maxWidth * crop.rect.width,
                    crop.rect.top + o.dy / cb.maxHeight * crop.rect.height,
                  );
              return GestureDetector(
                onTapUp: (d) {
                  final n = norm(d.localPosition);
                  _chartTap(n.dx, n.dy);
                },
                onLongPressStart: (d) {
                  final n = norm(d.localPosition);
                  _chartLongPress(n.dx, n.dy);
                },
                child: AnimatedBuilder(
                  animation: _view,
                  builder: (context, _) => CustomPaint(
                    size: cb.biggest,
                    painter: ChartPainter(
                      crop: crop,
                      view: crop.rect,
                      blocks: _s.blocks!,
                      band: p.bandIn(_s),
                      bandX: p.bandXIn(_s),
                      dim: p.dimIn(_s),
                      zoom: _view.value.getMaxScaleOnAxis(),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final proj = widget.project;
    final crop = _crop;
    final memoHere = p.done ? null : p.memoAt(p.row);
    final repBar = repBarText(p);
    final picking = _picking != null;
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: Column(
                children: [
                  KnitTopBar(
                    project: proj,
                    part: p,
                    legendOn: _legend,
                    onSwitch: _switch,
                    onLegend: _toggleLegend,
                    onVideo: () => videoMenu(context, proj),
                    onDoc: () => push<void>(context, DocScreen(project: proj)),
                  ),
                  if (p.segs.length > 1)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SegChips(
                        labels: [for (final x in p.segs) '${x.page}쪽 · ${x.firstRow}~${x.lastRow}단'],
                        current: _seg,
                        here: p.segIndexFor(p.row),
                        onTap: (i) async {
                          if (i == _seg) return;
                          await _showSeg(i);
                          final at = p.segIndexFor(p.row);
                          if (i != at && mounted) toast(context, '${p.segs[i].page}쪽 차트를 보는 중입니다. 지금 단은 ${p.segs[at].page}쪽에 있어요.');
                        },
                      ),
                    ),
                  Expanded(
                    child: _error != null
                        ? Center(child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Palette.mark)))
                        : crop == null
                            ? const Center(child: CircularProgressIndicator())
                            : _chart(crop),
                  ),
                  if (memoHere != null) MemoCard(memo: memoHere, onTap: _memo),
                  KnitControls(part: p, onRowCard: _rowMenu, onNext: _next, onPrev: _prev, onMemo: _memo, onPiece: _switchPiece),
                  if (repBar != null) RepBar(text: repBar, onTap: _reps),
                ],
              ),
            ),
            if (_legend)
              Positioned(
                left: 10,
                right: 10,
                top: 64,
                height: (MediaQuery.sizeOf(context).height * 0.48).clamp(0.0, 420.0),
                child: LegendPanel(
                  project: proj,
                  onClose: () => setState(() => _legend = false),
                  onEdit: () async {
                    await manageLegends(context, proj);
                    if (mounted) setState(() => _legend = proj.legends.isNotEmpty);
                  },
                ),
              ),
            if (picking || _arming != null)
              Positioned(
                left: 12,
                right: 12,
                top: 10,
                child: PickBar(
                  text: picking
                      ? (_pickFrom == null ? '반복 시작 단을 도안에서 탭하세요' : '시작 $_pickFrom단 · 끝 단을 탭하세요')
                      : '${pinKinds[_arming]} 핀을 꽂을 자리를 탭하세요',
                  onCancel: () => picking ? _endPick(null) : setState(() => _arming = null),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
