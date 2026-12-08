// 뜨기 화면: 차트 위에 지금 단을 띠로 표시하고 다음 단·이전 단으로 옮긴다
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../model/detect.dart';
import '../model/models.dart';
import '../model/progress.dart';
import '../theme.dart';
import '../widgets/chart_painter.dart';
import '../widgets/common.dart';
import '../widgets/icons.dart';
import '../widgets/memo.dart';
import '../widgets/reps.dart';
import '../widgets/zoom.dart';
import '../widgets/legend.dart';
import '../widgets/videos.dart';
import 'area_screen.dart';
import 'doc_screen.dart';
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

  /// 단 카드 메뉴에서 고른 핀 동작
  void _pinAct(String act) {
    final un = act.startsWith('unpin');
    final k = act.substring(un ? 5 : 3);
    if (un) {
      setState(() => _p.pins.remove(k));
      Store.touch();
      toast(context, '${pinKinds[k]} 핀을 뺐습니다');
    } else {
      setState(() => _arming = k);
      toast(context, '${pinKinds[k]} 핀을 꽂을 자리를 도안에서 탭하세요', duration: const Duration(seconds: 5));
    }
  }

  /// 기호 설명을 띄우는지
  bool _legend = false;

  Future<void> _toggleLegend() async {
    if (_legend) return setState(() => _legend = false);
    if (widget.project.legends.isEmpty && !await setupLegend(context, widget.project)) return;
    if (mounted && widget.project.legends.isNotEmpty) setState(() => _legend = true);
  }

  Widget _topBtn(String label, VoidCallback onTap, {bool on = false}) => SizedBox(
        height: 44,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 11),
            side: on ? const BorderSide(color: Palette.ink, width: 2) : null,
            textStyle: const TextStyle(fontFamily: 'Pretendard', fontSize: 14, fontWeight: FontWeight.w600),
          ),
          child: Text(label),
        ),
      );

  Future<void> _reps() async {
    if (await repeatSheet(context, _p, _pickRows)) {
      if (mounted) setState(() {});
      _follow();
    }
  }

  /// 단 카드를 눌렀을 때: 단 이동, 메모 입력, 메모 목록
  Future<void> _rowMenu() async {
    final p = _p;
    final act = await rowMenu(context, p, p.row);
    if (!mounted || act == null) return;
    if (act == 'jump') return _jump();
    if (act == 'reps') return _reps();
    if (act.contains('pin')) return _pinAct(act);
    if (act == 'memo') {
      if (await editMemo(context, p, p.row)) setState(() {});
      return;
    }
    final r = await memoList(context, p, canJump: true, curRow: p.row);
    if (!mounted) return;
    if (r != null) {
      _goTo(r);
    } else {
      setState(() {});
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

  /// 단 번호를 적어 바로 옮긴다 (웹앱의 단 카드 → 이동)
  Future<void> _jump() async {
    final p = _p;
    final c = TextEditingController(text: '${p.row}');
    final r = await showDialog<int>(
      context: context,
      builder: (ctx) {
        void done() => Navigator.of(ctx).pop(int.tryParse(c.text.trim()));
        return AlertDialog(
          backgroundColor: Palette.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('단 이동', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Palette.ink)),
          content: Field(
            label: '몇 단으로 갈까요? (${p.firstRow}~${p.lastRow})',
            child: TextField(controller: c, autofocus: true, keyboardType: TextInputType.number, style: inputStyle, decoration: inputDecoration(), onSubmitted: (_) => done()),
          ),
          actions: [
            OutlinedButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('취소')),
            FilledButton(onPressed: done, child: const Text('이동')),
          ],
        );
      },
    );
    c.dispose();
    if (r == null || !mounted) return;
    _goTo(r);
  }

  /// 다른 파트로 바꾸기
  Future<void> _switch() async {
    final proj = widget.project;
    final pick = await showModalBottomSheet<Part>(
      context: context,
      backgroundColor: Palette.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('파트 바꾸기', style: labelStyle),
              const SizedBox(height: 8),
              for (final (i, x) in proj.parts.indexed)
                GestureDetector(
                  onTap: () => Navigator.of(ctx).pop(x),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    constraints: const BoxConstraints(minHeight: 52),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Palette.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: x.id == _p.id ? Palette.ink : Palette.line, width: x.id == _p.id ? 2 : 1),
                    ),
                    child: Row(
                      children: [
                        SizedBox(width: 20, child: Text('${i + 1}', style: numStyle(size: 14, color: Palette.muted))),
                        const SizedBox(width: 12),
                        Expanded(child: Text(x.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Palette.ink))),
                        if (x.status == 'active') Text('${x.row}단', style: numStyle(size: 14)),
                        if (x.status == 'done') const LineIcon(Ico.check, size: 16, color: Palette.mocha),
                        if (x.status == 'setup') const Text('격자 맞추기', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Palette.mark)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (pick == null || pick.id == _p.id || !mounted) return;
    final screen = pick.ready
        ? KnitScreen(project: proj, part: pick)
        : pick.hasGrid
            ? ModeScreen(project: proj, part: pick)
            : AreaScreen(project: proj, part: pick);
    await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final crop = _crop;
    final rs = p.rightSideNow;
    final repBar = repBarText(p);
    final round = p.round ?? false;
    final proj = widget.project;
    final idx = proj.parts.indexOf(p);
    final memoHere = p.done ? null : p.memoAt(p.row);
    final nextM = p.done ? null : p.nextMemo(p.row);
    final memoHint = memoHere != null
        ? '이 단에 메모'
        : nextM != null
            ? '다음 메모 ${nextM.row}단 · ${nextM.row - p.row}단 남음'
            : null;
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(child: _body(context, p, crop, rs, round, proj, idx, memoHere, memoHint, repBar)),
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
            if (_picking != null || _arming != null)
              Positioned(
                left: 12,
                right: 12,
                top: 10,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                  decoration: BoxDecoration(
                    color: Palette.ink,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 20, offset: Offset(0, 6))],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _picking != null
                              ? (_pickFrom == null ? '반복 시작 단을 도안에서 탭하세요' : '시작 ${_pickFrom}단 · 끝 단을 탭하세요')
                              : '${pinKinds[_arming]} 핀을 꽂을 자리를 탭하세요',
                          style: const TextStyle(fontSize: 14, color: Colors.white, fontWeight: FontWeight.w600),
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          if (_picking != null) {
                            _endPick(null);
                          } else {
                            setState(() => _arming = null);
                          }
                        },
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 36),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: const Color(0x2EFFFFFF), borderRadius: BorderRadius.circular(10)),
                          child: const Text('취소', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context, Part p, Crop? crop, bool rs, bool round, Project proj, int idx, RowMemo? memoHere, String? memoHint, String? repBar) {
    return Column(
          children: [
            // 위쪽 줄 (웹앱의 .k-top): 뒤로, 파트 바꾸기, 읽는 방향
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: [
                  IconBtn(paths: Ico.back, label: '파트 목록으로', onTap: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Semantics(
                      button: true,
                      label: '다른 파트로 바꾸기',
                      child: GestureDetector(
                        onTap: _switch,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 44),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Palette.line)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Palette.ink, height: 1.25)),
                                    Text(
                                      '${proj.size.isNotEmpty ? '사이즈 ${proj.size} · ' : ''}파트 ${idx + 1}/${proj.parts.length}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 11, color: Palette.muted),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              const LineIcon(Ico.chev, size: 18, color: Palette.ink),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Palette.line)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        LineIcon(p.done ? Ico.check : (rs ? Ico.left : Ico.right), size: 16, color: Palette.ink),
                        const SizedBox(width: 6),
                        Text(p.done ? '완료' : (round ? '원통' : (rs ? '겉면' : '안면')), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Palette.ink)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  _topBtn('기호', _toggleLegend, on: _legend),
                  const SizedBox(width: 6),
                  _topBtn('영상', () => videoMenu(context, widget.project)),
                  const SizedBox(width: 6),
                  _topBtn('도안', () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DocScreen(project: widget.project)))),
                ],
              ),
            ),
            Expanded(
              child: _error != null
                  ? Center(child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Palette.mark)))
                  : crop == null
                      ? const Center(child: CircularProgressIndicator())
                      : LayoutBuilder(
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
                                    band: p.done ? null : p.bandOf(p.rowIndexOf(p.row)),
                                    memoBands: [
                                      for (final m in p.memos)
                                        if (m.row >= p.firstRow && m.row <= p.lastRow) p.bandOf(p.rowIndexOf(m.row)),
                                    ],
                                    zoom: _view.value.getMaxScaleOnAxis(),
                                    mark: p.done || p.mark == null ? null : p.colSpan(p.mark!),
                                    markLabel: p.mark == null ? null : '${p.mark}번 칸',
                                    repBands: [
                                      for (final g in p.ranges)
                                        if (g.from <= p.lastRow && g.to >= p.firstRow)
                                          (
                                            p.bandOf(p.rowIndexOf(g.to.clamp(p.firstRow, p.lastRow))).$1,
                                            p.bandOf(p.rowIndexOf(g.from.clamp(p.firstRow, p.lastRow))).$2,
                                          ),
                                    ],
                                    pins: [for (final e in p.pins.entries) (e.key, e.value.x, e.value.y)],
                                  ),
                                ),
                                    ),
                                  );
                                },
                              ),
                            );
                          },
                        ),
            ),
            // 메모 카드: 메모가 있는 단에 오면 한 번 깜빡여 알린다. 누르면 고치기
            if (memoHere != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(p.row),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 900),
                  builder: (context, t, child) => Transform.scale(
                    scale: 0.96 + 0.04 * Curves.easeOut.transform(t),
                    child: GestureDetector(
                      onTap: () async {
                        if (await editMemo(context, p, p.row)) setState(() {});
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: Color.lerp(const Color(0xFFFDE7EA), Palette.white, t < 0.6 ? 0 : (t - 0.6) / 0.4),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Palette.mark, width: 2),
                        ),
                        child: child,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${p.row}단 메모', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Palette.mark)),
                      const SizedBox(height: 2),
                      Text(memoHere.text, style: const TextStyle(fontSize: 15, height: 1.4, color: Palette.ink)),
                    ],
                  ),
                ),
              ),
            // 아래 조작부 (웹앱의 .k-ctrl): 왼쪽 단 카드, 오른쪽 다음 단과 되돌리기
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 12,
                      child: Semantics(
                        button: true,
                        label: '단 이동·메모',
                        child: GestureDetector(
                          onTap: _rowMenu,
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                            decoration: BoxDecoration(
                              color: Palette.white,
                              border: Border.all(color: Palette.ink),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  children: [
                                    Expanded(child: Text(p.done ? '완료' : '지금', style: const TextStyle(fontSize: 12, color: Palette.muted))),
                                    const LineIcon(Ico.edit, size: 14, color: Palette.ink),
                                    const SizedBox(width: 3),
                                    const Text('이동·핀', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Palette.ink)),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Text('${p.row}', style: numStyle(size: 34, height: 1.1)),
                                    const SizedBox(width: 6),
                                    const Text('단', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Palette.ink)),
                                    const SizedBox(width: 6),
                                    Text('/ ${p.lastRow}', style: numStyle(size: 14, color: Palette.muted)),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  p.done
                                      ? '${p.name} 완료'
                                      : (round ? '원통 · 오른쪽에서 왼쪽' : '${rs ? '겉면 · 왼쪽' : '안면 · 오른쪽'}으로 읽기'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13, color: Palette.ink),
                                ),
                                if (p.hasReps && !p.done)
                                  Text.rich(
                                    TextSpan(children: [
                                      const TextSpan(text: '처음부터 '),
                                      TextSpan(text: '${p.knitIndex + 1}', style: numStyle(size: 12, color: Palette.muted)),
                                      const TextSpan(text: '단째'),
                                    ]),
                                    style: const TextStyle(fontSize: 12, color: Palette.muted),
                                  ),
                                if (memoHint != null)
                                  Row(children: [
                                    if (memoHere != null) const Padding(padding: EdgeInsets.only(right: 3), child: LineIcon(Ico.memo, size: 13, stroke: 2.4, color: Palette.mark)),
                                    Flexible(child: Text(
                                    memoHint,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: memoHere != null ? FontWeight.w700 : FontWeight.w500,
                                      color: memoHere != null ? Palette.mark : Palette.muted,
                                    ),
                                  )),
                                  ]),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 10,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 60),
                              child: FilledButton(
                                onPressed: p.done ? null : _next,
                                style: FilledButton.styleFrom(
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  disabledBackgroundColor: Palette.muted,
                                  disabledForegroundColor: Colors.white,
                                  textStyle: const TextStyle(fontFamily: 'Pretendard', fontSize: 24, fontWeight: FontWeight.w700),
                                ),
                                child: Text(p.done ? '완료' : '다음 단'),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 46,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: Semantics(
                                    label: '이전 단',
                                    child: OutlinedButton(
                                      onPressed: _prev,
                                      style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                                      child: const LineIcon(Ico.undo, size: 20, color: Palette.ink),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Semantics(
                                    label: '메모 입력',
                                    child: OutlinedButton(
                                      onPressed: () async {
                                        if (await editMemo(context, p, p.row)) setState(() {});
                                      },
                                      style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                                      child: const LineIcon(Ico.memo, size: 18, color: Palette.ink),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (repBar != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: GestureDetector(
                  onTap: _reps,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3EEEA),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Palette.mocha),
                    ),
                    child: Row(
                      children: [
                        const LineIcon(Ico.repeat, size: 16, color: Palette.mocha),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            repBar,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Palette.mocha),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
  }
}
