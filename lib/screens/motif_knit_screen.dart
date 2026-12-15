// 모티브·원형 차트 뜨기 화면(뷰): 차트 위에 다 뜬 안쪽 단은 흐리게, 지금 단은 노란 띠로 보인다. 누른 것은 MotifKnitController에 넘긴다.
// 아래 조작부(단 카드·다음 단·이전 단·메모·반복 띠)는 기호 차트 뜨기 화면과 같은 것을 쓴다
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../logic/detect.dart';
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
import '../widgets/ring_painter.dart';
import '../widgets/row_menu.dart';
import '../widgets/videos.dart';
import '../widgets/zoom.dart';
import 'doc_screen.dart';
import 'knit/controls.dart';
import 'knit/knit_controller.dart';
import 'knit/top_bar.dart';
import 'motif/motif_knit_controller.dart';
import 'open_part.dart';

class MotifKnitScreen extends StatefulWidget {
  const MotifKnitScreen({super.key, required this.project, required this.part});

  final Project project;
  final Part part;

  @override
  State<MotifKnitScreen> createState() => _MotifKnitScreenState();
}

class _MotifKnitScreenState extends State<MotifKnitScreen> {
  late final MotifKnitController _c = MotifKnitController(project: widget.project, part: widget.part);
  StreamSubscription<KnitEvent>? _sub;
  Crop? _crop;
  String? _error;
  final _view = TransformationController();

  Part get _p => _c.part;

  @override
  void initState() {
    super.initState();
    _c.open();
    _c.addListener(_rebuild);
    _sub = _c.events.listen(_onEvent);
    WidgetsBinding.instance.addPostFrameCallback((_) => _c.save());
    Store.changed.addListener(_c.refresh);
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

  void _onEvent(KnitEvent e) {
    if (!mounted) return;
    if (e case KnitMessage(:final text, :final duration)) toast(context, text, duration: duration);
  }

  Future<void> _load() async {
    try {
      final sg = _c.s;
      final area = sg.area ?? const Rect.fromLTWH(0, 0, 1, 1);
      final c = await renderCrop((await widget.project.openDoc()).pages[sg.page - 1], area, longSide: 2600).timeout(const Duration(seconds: 40));
      if (!mounted) return;
      setState(() {
        _crop = c;
        _error = c == null ? '차트를 그리지 못했습니다.' : null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '차트를 그리지 못했습니다.\n$e');
    }
  }

  // ---- 창 띄우기 ----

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
    final ring = _c.ring;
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
                  Expanded(
                    child: _error != null
                        ? Center(child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Palette.mark)))
                        : crop == null || ring == null
                            ? const Center(child: CircularProgressIndicator())
                            : _chart(crop, ring),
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
                      ? (_c.pickFrom == null ? '반복 시작 단의 고리를 탭하세요' : '시작 ${_c.pickFrom}단 · 끝 단의 고리를 탭하세요')
                      : '${pinKinds[_c.arming]} 핀을 꽂을 자리를 탭하세요',
                  onCancel: () => picking ? _c.endPick(null) : _c.cancelArming(),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _chart(Crop crop, Ring ring) {
    final p = _p;
    final aspect = crop.image.width / crop.image.height;
    return ZoomBox(
      aspect: aspect,
      controller: _view,
      maxScale: 14,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      overlay: [
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _view,
              builder: (context, _) => CustomPaint(
                painter: ChartMarksPainter(
                  view: crop.rect,
                  aspect: aspect,
                  matrix: _view.value,
                  pins: [for (final e in p.pins.entries) (e.key, e.value.x, e.value.y)],
                ),
              ),
            ),
          ),
        ),
      ],
      child: LayoutBuilder(
        builder: (context, cb) => GestureDetector(
          onTapUp: (d) => _c.tap(
            crop.rect.left + d.localPosition.dx / cb.maxWidth * crop.rect.width,
            crop.rect.top + d.localPosition.dy / cb.maxHeight * crop.rect.height,
          ),
          child: AnimatedBuilder(
            animation: _view,
            builder: (context, _) => CustomPaint(
              size: cb.biggest,
              painter: RingPainter(crop: crop, ring: ring, zoom: _view.value.getMaxScaleOnAxis(), now: p.done ? ring.n + 1 : p.row),
            ),
          ),
        ),
      ),
    );
  }
}
