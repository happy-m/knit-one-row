// 뜨기 화면(뷰): 차트 위에 지금 단을 띠로 표시하고, 누른 것을 KnitController에 넘긴다.
// 판단(다음 단·탭·조각·핀)은 컨트롤러가 하고, 이 화면은 그리기·확대·창 띄우기·안내만 한다
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../logic/chart/pieces.dart';
import '../logic/detect.dart';
import '../logic/progress.dart';
import '../logic/rep_text.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/cell_compare.dart';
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
import 'doc_screen.dart';
import 'knit/chart_view.dart';
import 'knit/controls.dart';
import 'knit/knit_controller.dart';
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
  late final KnitController _c = KnitController(project: widget.project, part: widget.part);
  StreamSubscription<KnitEvent>? _sub;

  Part get _p => _c.part;

  @override
  void initState() {
    super.initState();
    _c.open();
    _c.addListener(_rebuild);
    _sub = _c.events.listen(_onEvent);
    // 연 것도 '뜬' 것으로 본다 (홈 목록이 최근 순)
    WidgetsBinding.instance.addPostFrameCallback((_) => _c.save());
    // 홈 화면 위젯에서 단을 옮기고 돌아오면 다시 그린다
    Store.changed.addListener(_c.refresh);
    _c.loadCells();
    _view.addListener(_rememberZoom);
    _load();
  }

  @override
  void dispose() {
    Store.changed.removeListener(_c.refresh);
    _sub?.cancel();
    _c.removeListener(_rebuild);
    _c.dispose();
    _view.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  /// 컨트롤러가 알린 일을 화면에서 한다
  void _onEvent(KnitEvent e) {
    if (!mounted) return;
    switch (e) {
      case KnitMessage(:final text, :final duration):
        toast(context, text, duration: duration);
      case KnitFollow():
        _follow();
      case KnitShowSeg():
        _reloadSeg();
      case KnitAskPieces(:final zone):
        _askPieces(zone);
      case KnitCompareCell(:final page, :final cell, :final label):
        showCellCompare(context, widget.project, page: page, cell: Rect.fromLTRB(cell.left, cell.top, cell.right, cell.bottom), label: label);
    }
  }

  // ---- 차트 그림과 확대 (화면만의 상태) ----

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
    _c.rememberRowPx(s * _rowH1);
  }

  /// 컨트롤러가 고른 구간의 차트를 새로 그린다
  Future<void> _reloadSeg() async {
    setState(() {
      _placed = false;
      _crop = null;
    });
    _view.value = Matrix4.identity();
    await _load();
  }

  /// 화면에 보여줄 범위: 사용자가 잡은 영역 (번호 칸까지 보이게)
  Rect get _show {
    final b = _c.s.bounds;
    final a = _c.s.area ?? b;
    final r = a.expandToInclude(b.inflate(0.004));
    return Rect.fromLTRB(r.left.clamp(0.0, 1.0), r.top.clamp(0.0, 1.0), r.right.clamp(0.0, 1.0), r.bottom.clamp(0.0, 1.0));
  }

  Future<void> _load() async {
    try {
      final c = await renderCrop((await widget.project.openDoc()).pages[_c.s.page - 1], _show, longSide: 2600).timeout(const Duration(seconds: 40));
      if (!mounted) return;
      setState(() {
        _crop = c;
        _error = c == null ? '차트를 그리지 못했습니다.' : null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _c.maybeAskPieces();
      });
    } catch (e) {
      if (mounted) setState(() => _error = '차트를 그리지 못했습니다.\n$e');
    }
  }

  /// 차트 창 크기가 정해지면 기억하고, 처음 한 번은 지금 단에 맞춰 놓는다
  void _onChartLayout(Size size) {
    _viewport = size;
    if (_placed) return;
    _placed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _follow(first: true);
    });
  }

  /// 지금 단이 창 가운데에 오게 옮긴다. first면 확대 정도와 좌우 위치도 정한다
  void _follow({bool first = false}) {
    final crop = _crop;
    final vp = _viewport;
    if (crop == null || vp.isEmpty) return;
    final p = _p;
    final sg = _c.s;
    // 확대하지 않았을 때 차트는 창 너비에 맞춰 가운데에 놓인다
    var w = vp.width;
    var h = w * crop.image.height / crop.image.width;
    if (h > vp.height) {
      h = vp.height;
      w = h * crop.image.width / crop.image.height;
    }
    final left = (vp.width - w) / 2;
    final top = (vp.height - h) / 2;
    final band = sg.bandOf(p.row);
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
      final gb = sg.bounds;
      final gx = left + (gb.center.dx - crop.rect.left) / crop.rect.width * w;
      tx = vp.width / 2 - gx * s;
    }
    final ty = (vp.height / 2 - yc * s).clamp(vp.height - vp.height * s, 0.0);
    // 이 단에서 뜨는 칸이 화면에 하나도 안 보이면(되돌아뜨기·나뉜 조각) 뜨기 시작하는 칸이 보이게 옆으로 옮긴다
    final spans = p.bandXIn(sg);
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

  // ---- 창 띄우기 (고른 결과는 컨트롤러로) ----

  Future<void> _askPieces(SplitZone zone, {bool fromMenu = false}) async {
    if (await askPieces(context, _p, zone) && mounted) _c.piecesChosen(settleRow: fromMenu);
  }

  /// 조각 칩: 두 조각이면 바로, 더 많으면 골라서 바꿔 뜨기
  Future<void> _switchPiece() async {
    final others = _c.otherPieces;
    if (others.isEmpty) return;
    var to = others.length == 1 ? others.single : null;
    final z = _p.apartZone;
    if (to == null && z != null) {
      to = await sheet<int>(context, '바꿔 뜰 조각', [
        for (final k in others) SheetItem('${_p.pieceName(k, z)} 조각', k),
      ]);
    }
    if (to != null && mounted) _c.switchPiece(to);
  }

  Future<void> _rowMenu() async {
    final p = _p;
    final a = await rowMenu(context, p, p.row);
    if (!mounted || a == null) return;
    switch (a.act) {
      case RowAct.jump:
        final r = await keypad(context, lo: p.firstRow, hi: p.lastRow, current: p.row);
        if (r != null && mounted) _c.goTo(r);
      case RowAct.memo:
        await _memo();
      case RowAct.reps:
        await _reps();
      case RowAct.memoList:
        final r = await memoList(context, p, canJump: true, curRow: p.row);
        if (!mounted) return;
        if (r != null) {
          _c.goTo(r);
        } else {
          _c.memosChanged();
        }
      case RowAct.pin:
        _c.armPin(a.kind!);
      case RowAct.unpin:
        _c.unpin(a.kind!);
      case RowAct.pieces:
        await _askPieces(p.zoneAt(p.row) ?? p.splitZones.first, fromMenu: true);
    }
  }

  Future<void> _memo() async {
    if (await editMemo(context, _p, _p.row) && mounted) _c.memosChanged();
  }

  Future<void> _reps() async {
    if (await repeatSheet(context, _p, _c.pickRows)) _c.repsChanged();
  }

  Future<void> _switch() async {
    final proj = widget.project;
    final pick = await pickPart(context, proj, _p);
    if (pick == null || pick.id == _p.id || !mounted) return;
    await replaceWith(context, partScreen(proj, pick));
  }

  Future<void> _toggleLegend() async {
    if (_c.legendOn) return _c.setLegend(false);
    if (widget.project.legends.isEmpty && !await setupLegend(context, widget.project)) return;
    if (mounted && widget.project.legends.isNotEmpty) _c.setLegend(true);
  }

  // ---- 화면 ----

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final proj = widget.project;
    final crop = _crop;
    final memoHere = p.done ? null : p.memoAt(p.row);
    final repBar = repBarText(p);
    final picking = _c.picking != null;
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
                    legendOn: _c.legendOn,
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
                        current: _c.seg,
                        here: p.segIndexFor(p.row),
                        onTap: _c.showSeg,
                      ),
                    ),
                  Expanded(
                    child: _error != null
                        ? Center(child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Palette.mark)))
                        : crop == null
                            ? const Center(child: CircularProgressIndicator())
                            : KnitChartView(
                                crop: crop,
                                part: p,
                                seg: _c.s,
                                segIndex: _c.seg,
                                view: _view,
                                onLayout: _onChartLayout,
                                onTap: _c.tap,
                                onLongPress: _c.longPress,
                                onFollow: _follow,
                              ),
                  ),
                  if (memoHere != null) MemoCard(memo: memoHere, onTap: _memo),
                  KnitControls(part: p, onRowCard: _rowMenu, onNext: _c.next, onPrev: _c.prev, onMemo: _memo, onPiece: _switchPiece),
                  if (repBar != null) RepBar(text: repBar, onTap: _reps),
                ],
              ),
            ),
            if (_c.legendOn)
              Positioned(
                left: 10,
                right: 10,
                top: 64,
                height: (MediaQuery.sizeOf(context).height * 0.48).clamp(0.0, 420.0),
                child: LegendPanel(
                  project: proj,
                  onClose: () => _c.setLegend(false),
                  onEdit: () async {
                    await manageLegends(context, proj);
                    if (mounted) _c.setLegend(proj.legends.isNotEmpty);
                  },
                ),
              ),
            if (picking || _c.arming != null)
              Positioned(
                left: 12,
                right: 12,
                top: 10,
                child: PickBar(
                  text: picking
                      ? (_c.pickFrom == null ? '반복 시작 단을 도안에서 탭하세요' : '시작 ${_c.pickFrom}단 · 끝 단을 탭하세요')
                      : '${pinKinds[_c.arming]} 핀을 꽂을 자리를 탭하세요',
                  onCancel: () => picking ? _c.endPick(null) : _c.cancelArming(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
