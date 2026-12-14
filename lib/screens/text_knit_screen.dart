// 글 설명 도안 뜨기 화면(뷰): 설명 영역을 크게 보여 주고 읽는 줄에 형광펜 띠를 둔다. 누른 것은 TextKnitController에 넘긴다.
// 아래 조작부(단 카드·다음 단·이전 단·메모·반복 띠)는 기호 차트 뜨기 화면과 같은 것을 쓴다
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../logic/detect.dart';
import '../logic/progress.dart';
import '../logic/rep_text.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/chart_painter.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/keypad.dart';
import '../widgets/legend.dart';
import '../widgets/memo.dart';
import '../widgets/reps.dart';
import '../widgets/row_menu.dart';
import '../widgets/seg_chips.dart';
import '../widgets/videos.dart';
import '../widgets/zoom.dart';
import 'doc_screen.dart';
import 'knit/controls.dart';
import 'knit/knit_controller.dart';
import 'knit/top_bar.dart';
import 'open_part.dart';
import 'text/text_knit_controller.dart';

class TextKnitScreen extends StatefulWidget {
  const TextKnitScreen({super.key, required this.project, required this.part});

  final Project project;
  final Part part;

  @override
  State<TextKnitScreen> createState() => _TextKnitScreenState();
}

class _TextKnitScreenState extends State<TextKnitScreen> {
  late final TextKnitController _c = TextKnitController(project: widget.project, part: widget.part);
  StreamSubscription<KnitEvent>? _sub;

  Part get _p => _c.part;

  @override
  void initState() {
    super.initState();
    _c.open();
    _c.addListener(_rebuild);
    _sub = _c.events.listen(_onEvent);
    WidgetsBinding.instance.addPostFrameCallback((_) => _c.save());
    Store.changed.addListener(_c.refresh);
    _view.addListener(_rememberZoom);
    _load();
    _c.loadLines().then((_) {
      if (mounted && !_placed) setState(() {});
    });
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

  void _onEvent(KnitEvent e) {
    if (!mounted) return;
    switch (e) {
      case KnitMessage(:final text, :final duration):
        toast(context, text, duration: duration);
      case KnitFollow():
        _follow();
      case KnitShowSeg():
        _reloadSeg();
      case KnitAskPieces() || KnitCompareCell():
        break;
    }
  }

  // ---- 설명 그림과 확대 (화면만의 상태) ----

  Crop? _crop;
  String? _error;
  final _view = TransformationController();
  Size _viewport = Size.zero;
  bool _placed = false;

  /// 한 줄이 화면에서 이 정도 높이(px)로 보이게 처음 확대한다 (파트마다 마지막으로 보던 크기를 기억한다)
  static const double _linePx = 16;

  /// 확대하지 않았을 때 한 줄의 높이(px)와, 마지막으로 적어 둔 확대 정도
  double _lineH1 = 0;
  double _lastScale = 0;

  void _rememberZoom() {
    final s = _view.value.getMaxScaleOnAxis();
    if (!_placed || _lineH1 <= 0 || (s - _lastScale).abs() < 0.001) return;
    _lastScale = s;
    _c.rememberRowPx(s * _lineH1);
  }

  Future<void> _reloadSeg() async {
    setState(() {
      _placed = false;
      _crop = null;
    });
    _view.value = Matrix4.identity();
    await _load();
  }

  Future<void> _load() async {
    try {
      final sg = _c.s;
      final area = sg.area ?? const Rect.fromLTWH(0, 0, 1, 1);
      final c = await renderCrop((await widget.project.openDoc()).pages[sg.page - 1], area, longSide: 2600).timeout(const Duration(seconds: 40));
      if (!mounted) return;
      setState(() {
        _crop = c;
        _error = c == null ? '설명을 그리지 못했습니다.' : null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '설명을 그리지 못했습니다.\n$e');
    }
  }

  void _onLayout(Size size) {
    _viewport = size;
    // 글 줄을 다 읽은 뒤에 한 번 자리를 잡는다 (줄 높이로 확대 정도를 정한다)
    if (_placed || _c.lines == null) return;
    _placed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _follow(first: true);
    });
  }

  /// 읽는 줄이 창 위쪽 1/3쯤에 오게 옮긴다. first면 확대 정도와 좌우 위치(왼쪽 끝)도 정한다
  void _follow({bool first = false}) {
    final crop = _crop;
    final vp = _viewport;
    if (crop == null || vp.isEmpty) return;
    var w = vp.width;
    var h = w * crop.image.height / crop.image.width;
    if (h > vp.height) {
      h = vp.height;
      w = h * crop.image.width / crop.image.height;
    }
    final left = (vp.width - w) / 2;
    final top = (vp.height - h) / 2;
    final lh = _c.lineHeight;
    if (lh != null) _lineH1 = lh / crop.rect.height * h;
    final m = _view.value;
    var s = m.getMaxScaleOnAxis();
    var tx = m.storage[12];
    var ty = m.storage[13];
    if (first) {
      s = _lineH1 > 0 ? ((_p.rowPx ?? _linePx) / _lineH1).clamp(1.0, 14.0) : 1.0;
      _lastScale = s;
      tx = -left * s;
      ty = -top * s;
    }
    final l = _p.line;
    if (l != null && l.seg == _c.seg && !_p.done) {
      final yc = top + ((l.top + l.bot) / 2 - crop.rect.top) / crop.rect.height * h;
      ty = vp.height * 0.35 - yc * s;
    }
    tx = tx.clamp(vp.width - vp.width * s, 0.0);
    ty = ty.clamp(vp.height - vp.height * s, 0.0);
    _view.value = Matrix4.diagonal3Values(s, s, 1)..setTranslationRaw(tx, ty, 0);
  }

  // ---- 창 띄우기 ----

  Future<void> _rowMenu() async {
    final p = _p;
    final a = await rowMenu(context, p, p.shownRow);
    if (!mounted || a == null) return;
    switch (a.act) {
      case RowAct.jump:
        // 처음부터 센 단으로 옮긴다 (반복 포함)
        final r = await keypad(context, lo: 1, hi: p.totalRows ?? 9999, current: p.shownRow);
        if (r != null && mounted) _c.goToKnit(r);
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
        break;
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
                        labels: [for (final (i, x) in p.segs.indexed) '${i + 1} · ${x.page}쪽'],
                        current: _c.seg,
                        here: p.line?.seg,
                        onTap: _c.showSeg,
                      ),
                    ),
                  Expanded(
                    child: _error != null
                        ? Center(child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Palette.mark)))
                        : crop == null
                            ? const Center(child: CircularProgressIndicator())
                            : _TextView(
                                crop: crop,
                                part: p,
                                segIndex: _c.seg,
                                view: _view,
                                onLayout: _onLayout,
                                onTap: _c.tap,
                              ),
                  ),
                  if (p.line == null && !p.done)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
                      child: Text('읽는 줄을 탭하면 형광펜이 옮겨가고, 그 단의 줄로 기억합니다.', textAlign: TextAlign.center, style: hintStyle),
                    ),
                  if (memoHere != null) MemoCard(memo: memoHere, onTap: _memo),
                  KnitControls(part: p, onRowCard: _rowMenu, onNext: _c.next, onPrev: _c.prev, onMemo: _memo),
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
                      ? (_c.pickFrom == null ? "반복 시작 단의 줄('5단: …')을 탭하세요" : '시작 ${_c.pickFrom}단 · 끝 단의 줄을 탭하세요')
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

/// 설명 그림: 확대·이동, 읽는 줄 띠와 핀. 탭하면 쪽 기준 위치로 알린다
class _TextView extends StatelessWidget {
  const _TextView({required this.crop, required this.part, required this.segIndex, required this.view, required this.onLayout, required this.onTap});

  final Crop crop;
  final Part part;
  final int segIndex;
  final TransformationController view;
  final ValueChanged<Size> onLayout;
  final void Function(double x, double y) onTap;

  /// 이 구간에 있는 읽는 줄의 위·아래 (쪽 기준). 띠를 그리지 않으면 null
  (double, double)? get _band {
    final l = part.line;
    return l == null || part.done || l.seg != segIndex ? null : (l.top, l.bot);
  }

  @override
  Widget build(BuildContext context) {
    final band = _band;
    return LayoutBuilder(
      builder: (context, box) {
        onLayout(Size(box.maxWidth - 24 - 2, box.maxHeight - 12 - 2));
        return ZoomBox(
          aspect: crop.image.width / crop.image.height,
          controller: view,
          maxScale: 14,
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          overlay: [
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: view,
                  builder: (context, _) => CustomPaint(
                    painter: ChartMarksPainter(
                      view: crop.rect,
                      aspect: crop.image.width / crop.image.height,
                      matrix: view.value,
                      pins: [
                        for (final e in part.pins.entries)
                          if (e.value.seg == segIndex) (e.key, e.value.x, e.value.y),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
          child: LayoutBuilder(
            builder: (context, cb) {
              Offset norm(Offset o) => Offset(
                    crop.rect.left + o.dx / cb.maxWidth * crop.rect.width,
                    crop.rect.top + o.dy / cb.maxHeight * crop.rect.height,
                  );
              return GestureDetector(
                onTapUp: (d) {
                  final n = norm(d.localPosition);
                  onTap(n.dx, n.dy);
                },
                child: AnimatedBuilder(
                  animation: view,
                  builder: (context, _) => CustomPaint(
                    size: cb.biggest,
                    painter: ChartPainter(
                      crop: crop,
                      view: crop.rect,
                      blocks: const [],
                      band: band,
                      zoom: view.value.getMaxScaleOnAxis(),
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
}
