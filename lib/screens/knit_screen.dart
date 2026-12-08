// 뜨기 화면: 차트 위에 지금 단을 띠로 표시하고 다음 단·이전 단으로 옮긴다
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../model/detect.dart';
import '../model/models.dart';
import '../model/progress.dart';
import '../theme.dart';
import '../widgets/chart_painter.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/legend.dart';
import '../widgets/memo.dart';
import '../widgets/reps.dart';
import '../widgets/row_menu.dart';
import '../widgets/videos.dart';
import '../widgets/zoom.dart';
import 'area_screen.dart';
import 'doc_screen.dart';
import 'knit/controls.dart';
import 'knit/top_bar.dart';
import 'mode_screen.dart';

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

  /// 한 단이 화면에서 이 정도 높이(px)로 보이게 처음 확대한다
  static const double _rowPx = 26;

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
    final band = p.bandOf(p.rowIndexOf(p.row));
    final rowH = (band.$2 - band.$1) / crop.rect.height * h;
    final yc = top + ((band.$1 + band.$2) / 2 - crop.rect.top) / crop.rect.height * h;
    final m = _view.value;
    var s = m.getMaxScaleOnAxis();
    var tx = m.storage[12];
    if (first) {
      s = (_rowPx / rowH).clamp(1.0, 14.0);
      // 격자의 가운데가 창 가운데에 오게 (좁아지는 차트는 가운데부터 칸이 있다)
      final gb = boundsOf(p.blocks!);
      final gx = left + (gb.center.dx - crop.rect.left) / crop.rect.width * w;
      tx = vp.width / 2 - gx * s;
    }
    final ty = (vp.height / 2 - yc * s).clamp(vp.height - vp.height * s, 0.0);
    tx = tx.clamp(vp.width - vp.width * s, 0.0);
    _view.value = Matrix4.diagonal3Values(s, s, 1)..setTranslationRaw(tx, ty, 0);
  }

  Part get _p => widget.part;

  /// 화면에 보여줄 범위: 사용자가 잡은 영역 (번호 칸까지 보이게)
  Rect get _show {
    final b = boundsOf(_p.blocks!);
    final a = _p.area ?? b;
    final r = a.expandToInclude(b.inflate(0.004));
    return Rect.fromLTRB(r.left.clamp(0.0, 1.0), r.top.clamp(0.0, 1.0), r.right.clamp(0.0, 1.0), r.bottom.clamp(0.0, 1.0));
  }

  @override
  void initState() {
    super.initState();
    widget.project.lastPartId = _p.id;
    _load();
  }

  Future<void> _load() async {
    try {
      final c = await renderCrop((await widget.project.openDoc()).pages[_p.page - 1], _show, longSide: 2600).timeout(const Duration(seconds: 40));
      if (!mounted) return;
      setState(() {
        _crop = c;
        _error = c == null ? '차트를 그리지 못했습니다.' : null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '차트를 그리지 못했습니다.\n$e');
    }
  }

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  void _next() {
    late StepResult res;
    setState(() {
      res = _p.nextRow();
      _p.touched = true;
    });
    _follow();
    Store.touch();
    // 평소에는 알림 없이 넘어간다. 반복이 새로 시작될 때만 짧게 알린다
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
    _follow();
    Store.touch();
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
    final r = p.rowAtY(y);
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
      // 칸 한가운데에 맞춰 꽂는다
      final c = p.colAtX(x);
      final span = p.colSpan(c)!;
      setState(() {
        _arming = null;
        p.pins[k] = KnitPin(x: (span.$1 + span.$2) / 2, y: p.rowCenter(r), label: '$r단 $c번 칸', at: DateTime.now().millisecondsSinceEpoch);
      });
      Store.touch();
      toast(context, '${pinKinds[k]} 핀을 꽂았습니다 · $r단 $c번 칸');
      return;
    }
    if (p.done) return;
    if (r != p.row) {
      toast(context, '다른 단으로 가려면 그 단을 길게 누르세요');
      return;
    }
    final c = p.colAtX(x);
    setState(() {
      p
        ..mark = p.mark == c ? null : c
        ..touched = true;
    });
    Store.touch();
  }

  void _chartLongPress(double x, double y) {
    if (_picking != null || _arming != null) return _chartTap(x, y);
    final r = _p.rowAtY(y);
    if (r != _p.row || _p.done) _goTo(r);
  }

  /// 핀 꽂기 시작 (다음 탭에 꽂힌다) / 핀 빼기
  void _armPin(String k) {
    setState(() => _arming = k);
    toast(context, '${pinKinds[k]} 핀을 꽂을 자리를 도안에서 탭하세요', duration: const Duration(seconds: 5));
  }

  void _unpin(String k) {
    setState(() => _p.pins.remove(k));
    Store.touch();
    toast(context, '${pinKinds[k]} 핀을 뺐습니다');
  }

  // ---- 단 카드 메뉴와 그 안의 도구들 ----

  Future<void> _rowMenu() async {
    final p = _p;
    final a = await rowMenu(context, p, p.row);
    if (!mounted || a == null) return;
    switch (a.act) {
      case RowAct.jump:
        final r = await askNumber(context, '단 이동', value: p.row, label: '몇 단으로 갈까요? (${p.firstRow}~${p.lastRow})', ok: '이동');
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
    }
  }

  Future<void> _memo() async {
    if (await editMemo(context, _p, _p.row) && mounted) setState(() {});
  }

  Future<void> _reps() async {
    if (await repeatSheet(context, _p, _pickRows)) {
      if (mounted) setState(() {});
      _follow();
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
    _follow();
    Store.touch();
    toast(context, '$r단으로 이동했습니다');
  }

  // ---- 위쪽 줄: 파트 바꾸기, 기호 설명 ----

  Future<void> _switch() async {
    final proj = widget.project;
    final pick = await pickPart(context, proj, _p);
    if (pick == null || pick.id == _p.id || !mounted) return;
    await replaceWith(
      context,
      pick.ready
          ? KnitScreen(project: proj, part: pick)
          : pick.hasGrid
              ? ModeScreen(project: proj, part: pick)
              : AreaScreen(project: proj, part: pick),
    );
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
                      blocks: p.blocks!,
                      band: p.currentBand,
                      zoom: _view.value.getMaxScaleOnAxis(),
                      memoBands: p.memoBands,
                      mark: p.markSpan,
                      markLabel: p.mark == null ? null : '${p.mark}번 칸',
                      repBands: p.repBands,
                      pins: [for (final e in p.pins.entries) (e.key, e.value.x, e.value.y)],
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
                  Expanded(
                    child: _error != null
                        ? Center(child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Palette.mark)))
                        : crop == null
                            ? const Center(child: CircularProgressIndicator())
                            : _chart(crop),
                  ),
                  if (memoHere != null) MemoCard(memo: memoHere, onTap: _memo),
                  KnitControls(part: p, onRowCard: _rowMenu, onNext: _next, onPrev: _prev, onMemo: _memo),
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
