// 직접 맞추기 (웹앱 views/cal.js의 calPoints): 2단계 단 번호, 3단계 코 번호.
// 번호 칸 두 곳(A, B)을 찍거나 번호를 적으면 그 사이를 나눠 격자를 만든다
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../logic/calib.dart';
import '../logic/detect.dart';
import '../logic/gridfind.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/icons.dart';
import '../widgets/zoom.dart';

const _gl = Color(0xB3D7263D);
const _weak = Color(0x597A6252);
const _guide = Color(0x73D7263D);

class CalPointsScreen extends StatefulWidget {
  const CalPointsScreen({super.key, required this.project, required this.part, this.seg = 0, required this.isRow, this.hint});

  /// 맞출 구간 번호
  final int seg;

  final Project project;
  final Part part;

  /// true면 단 번호(2단계), false면 코 번호(3단계)
  final bool isRow;

  /// 자동으로 찾은 격자 (번호 글자가 없는 도안에서 처음 기준점으로 쓴다)
  final Detected? hint;

  @override
  State<CalPointsScreen> createState() => _CalPointsScreenState();
}

class _CalPointsScreenState extends State<CalPointsScreen> {
  late final String _key = widget.isRow ? 'y' : 'x';
  late final Pair _pair;
  Crop? _crop;
  List<NumberLabel> _labels = const [];
  String? _active;
  bool _grid = false;

  /// 조정 폭: 크게(칸 하나)인지 작게(1/5칸)인지
  bool _big = false;
  String? _error;
  final _view = TransformationController();
  final _nA = TextEditingController(), _nB = TextEditingController();
  final Map<String, Timer> _timers = {};

  Part get _p => widget.part;
  Seg get _s => _p.segs[widget.seg];

  @override
  void initState() {
    super.initState();
    if (widget.isRow) {
      _pair = _s.calRows ??= Pair();
    } else {
      _pair = _s.calCols ??= Pair();
    }
    _nA.text = _pair.a.n?.toString() ?? '';
    _nB.text = _pair.b.n?.toString() ?? '';
    _active = _nextActive();
    _grid = validPair(_pair, _key);
    _load();
  }

  @override
  void dispose() {
    for (final t in _timers.values) {
      t.cancel();
    }
    _view.dispose();
    _nA.dispose();
    _nB.dispose();
    super.dispose();
  }

  String? _nextActive() => _pair.a.at(_key) == null ? 'a' : _pair.b.at(_key) == null ? 'b' : null;
  Pin _pin(String k) => k == 'a' ? _pair.a : _pair.b;
  TextEditingController _ctl(String k) => k == 'a' ? _nA : _nB;

  /// 보여줄 범위: 영역에 번호 칸이 들어오도록 조금 넓힌다
  Rect get _show {
    final a = _s.area!;
    return Rect.fromLTRB(
      math.max(0, a.left - a.width * 0.04),
      math.max(0, a.top - a.height * 0.04),
      math.min(1, a.right + a.width * 0.04),
      math.min(1, a.bottom + a.height * 0.04),
    );
  }

  Future<void> _load() async {
    try {
      final page = (await widget.project.openDoc()).pages[_s.page - 1];
      final c = await renderCrop(page, _show, longSide: 2400).timeout(const Duration(seconds: 40));
      final s = _show;
      final labels = (await readNumberLabels(page)).where((l) => s.contains(Offset(l.cx, l.cy))).toList();
      if (!mounted) return;
      setState(() {
        _crop = c;
        _labels = labels;
        _error = c == null ? '차트를 그리지 못했습니다.' : null;
      });
      // 자동으로 찾은 격자가 있으면 그것에서 시작하고, 없으면 번호 칸 글자에서 찾는다
      if (!validPair(_pair, _key)) {
        if (!_fromHint()) _runAuto(quiet: true);
      }
    } catch (e) {
      if (mounted) setState(() => _error = '차트를 그리지 못했습니다.\n$e');
    }
  }

  void _changed() {
    Store.touch();
    setState(() {});
  }

  /// PDF 글자에서 번호 칸 줄을 찾아 양 끝을 기준점으로
  bool _runAuto({bool quiet = false}) {
    final f = autoDetect(_labels, _key);
    if (f == null) {
      if (!quiet) toast(context, '번호 칸을 찾지 못했습니다. 직접 찍어주세요.');
      return false;
    }
    _pair
      ..a = Pin.ofLabel(f.$1)
      ..b = Pin.ofLabel(f.$2);
    _nA.text = '${f.$1.n}';
    _nB.text = '${f.$2.n}';
    _pair
      ..table = buildTable(_labels, _pair, _key)
      ..fromGrid = false;
    _active = null;
    _grid = true;
    _changed();
    final ax = axis(_pair, _key);
    toast(context, '번호 칸을 자동으로 찾았습니다 (${ax.lo}~${ax.hi}). 빨간 선이 칸과 맞는지만 확인하세요.', duration: const Duration(milliseconds: 4500));
    return true;
  }

  /// 자동으로 찾은 격자를 그대로 기준점과 칸별 위치표로 옮긴다. 미세 조정은 여기서부터
  bool _fromHint() {
    final h = widget.hint;
    if (h == null || h.blocks.isEmpty) return false;
    final p = pairFromBlocks(
      h.blocks,
      isRow: widget.isRow,
      rowStart: widget.isRow ? h.numbers.rowStart : _s.rowStart,
      colStart: h.numbers.colStart,
      rtl: h.numbers.rtl,
    );
    _pair
      ..a = p.a
      ..b = p.b
      ..table = p.table
      ..fromGrid = true;
    _nA.text = '${_pair.a.n}';
    _nB.text = '${_pair.b.n}';
    _active = null;
    _grid = true;
    _changed();
    return true;
  }

  /// 차트를 찍었을 때 (쪽 기준 좌표)
  void _tap(double nx, double ny) {
    var k = _active;
    if (k == null) {
      final v = _key == 'y' ? ny : nx;
      k = (_pair.a.at(_key)! - v).abs() <= (_pair.b.at(_key)! - v).abs() ? 'a' : 'b';
    }
    final hit = nearestLabel(_labels, nx, ny);
    final p = _pin(k);
    p
      ..x = hit?.cx ?? nx
      ..y = hit?.cy ?? ny
      ..auto = hit != null
      ..est = false
      ..hw = hit?.hw ?? 0
      ..hh = hit?.hh ?? 0;
    if (hit != null) {
      p.n = hit.n;
      _ctl(k).text = '${hit.n}';
    }
    _pair
      ..table = buildTable(_labels, _pair, _key)
      ..fromGrid = false;
    final other = k == 'a' ? 'b' : 'a';
    _active = _pin(other).at(_key) == null ? other : null;
    if (validPair(_pair, _key)) _grid = true;
    _changed();
    if (hit == null) toast(context, '번호를 읽지 못했습니다. 아래 칸에 번호를 직접 적어주세요.');
  }

  /// 번호만 적어도 자리를 찾는다: PDF에 그 번호 글자가 있으면 그 칸, 없으면 영역 끝에 맞춰 대략
  String? _placeByNumber(String k) {
    final p = _pin(k), other = _pin(k == 'a' ? 'b' : 'a');
    final n = p.n;
    if (n == null) return null;
    final cands = _labels.where((l) => l.n == n).toList();
    if (cands.isNotEmpty) {
      final perpX = _key == 'y';
      final ref = perpX ? (other.x ?? p.x) : (other.y ?? p.y);
      final l = ref == null
          ? cands.first
          : cands.reduce((m, c) => ((perpX ? c.cx : c.cy) - ref).abs() < ((perpX ? m.cx : m.cy) - ref).abs() ? c : m);
      final np = Pin.ofLabel(l);
      if (k == 'a') {
        _pair.a = np;
      } else {
        _pair.b = np;
      }
      _pair
      ..table = buildTable(_labels, _pair, _key)
      ..fromGrid = false;
      return 'label';
    }
    bool est(Pin q) => q.at(_key) == null || q.est;
    if (!est(_pair.a) || !est(_pair.b) || other.n == null || other.n == n) return null;
    final a = _s.area!;
    final lo = math.min(_pair.a.n!, _pair.b.n!), hi = math.max(_pair.a.n!, _pair.b.n!);
    final cnt = hi - lo + 1;
    for (final q in [_pair.a, _pair.b]) {
      final t = (q.n! - lo + 0.5) / cnt; // 단: 1단이 아래, 코: 1번 칸이 오른쪽 (일반적인 기호 도안)
      if (_key == 'y') {
        q
          ..y = a.top + a.height * (1 - t)
          ..x = a.right - 0.01;
      } else {
        q
          ..x = a.left + a.width * (1 - t)
          ..y = a.bottom - 0.01;
      }
      q
        ..est = true
        ..auto = false;
    }
    _pair
      ..table = null
      ..fromGrid = false;
    return 'est';
  }

  void _typed(String k, String text) {
    final v = int.tryParse(text.replaceAll(RegExp(r'\D'), ''));
    _pin(k)
      ..n = v
      ..auto = false;
    _pair
      ..table = null
      ..fromGrid = false;
    _timers[k]?.cancel();
    _timers[k] = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      final how = _placeByNumber(k);
      if (how != null) {
        _active = _nextActive();
        if (validPair(_pair, _key)) _grid = true;
        if (how == 'est') toast(context, '차트 영역 끝에 맞춰 대략 잡았습니다. 빨간 선을 보고 미세 조정으로 맞춰주세요.', duration: const Duration(milliseconds: 4500));
      }
      _changed();
    });
    _changed();
  }

  /// 미세 조정: 격자 전체를 조금 옮기거나 간격을 넓히고 좁힌다 (한 번에 칸 크기의 1/5)
  void _tune(String t) {
    if (!validPair(_pair, _key)) {
      toast(context, '먼저 두 지점을 정해주세요');
      return;
    }
    final ax = axis(_pair, _key);
    // 한 번에 움직이는 양: 칸 하나의 1/5 또는 칸 하나
    final d = _big ? ax.pitch : ax.pitch / 5;
    double Function(double) map;
    if (t.startsWith('shift')) {
      final s = t == 'shift1' ? d : -d;
      map = (v) => v + s;
    } else {
      // 가운데를 기준으로 양 끝이 같이 벌어지거나 좁아진다. 전체 길이가 d만큼 바뀐다
      final a = _pair.a.at(_key)!, b = _pair.b.at(_key)!;
      final o = (a + b) / 2;
      final span = (b - a).abs();
      final k = 1 + (d / (span == 0 ? 1 : span)) * (t == 'scale1' ? 1 : -1);
      map = (v) => o + (v - o) * k;
    }
    _pair.a.set(_key, map(_pair.a.at(_key)!));
    _pair.b.set(_key, map(_pair.b.at(_key)!));
    if (_pair.table != null) _pair.table = [for (final (n, v) in _pair.table!) (n, map(v))];
    _grid = true;
    _changed();
  }

  Future<void> _next() async {
    if (widget.isRow) {
      final done = await push<bool>(context, CalPointsScreen(project: widget.project, part: _p, seg: widget.seg, isRow: false, hint: widget.hint));
      if (done == true && mounted) Navigator.of(context).pop(true);
      return;
    }
    final rows = _s.calRows;
    if (rows == null || !validPair(rows, 'y')) {
      toast(context, '단 번호를 먼저 맞춰주세요');
      return;
    }
    final r = blocksOf(rows, _pair);
    _s
      ..blocks = r.blocks
      ..cells = null
      ..cellsChecked = false
      ..rowStart = r.rowStart
      ..colStart = r.colStart
      ..rtl = r.rtl
      ..area = _s.area!.expandToInclude(boundsOf(r.blocks).inflate(0.004));
    Store.touch();
    // 단 번호 화면, 영역 화면 순으로 닫히고 영역 화면이 뜨는 방식으로 넘어간다
    Navigator.of(context).pop(true);
  }

  /// 지금 상태에 맞는 안내: 무엇이 잡혀 있고, 무엇을 하면 되는지
  List<InlineSpan> _lead() {
    const b = TextStyle(fontWeight: FontWeight.w700);
    final r = widget.isRow;
    final what = r ? '단' : '코';
    final ends = r ? '맨 아래 단(A)과 맨 위 단(B)' : '1번 코(A)와 마지막 코(B)';
    final move = r ? '▲▼' : '◀▶';
    final fix = TextSpan(text: ' 어긋나면 $move로 위치를, 간격 버튼으로 길이를 맞춰주세요.');
    if (_pair.fromGrid) {
      return [
        const TextSpan(text: '자동으로 찾은 격자를 불러왔습니다. '),
        TextSpan(text: '빨간 선이 $what마다 칸에 맞는지', style: b),
        const TextSpan(text: ' 확대해서 보세요.'),
        fix,
      ];
    }
    if (_pair.a.auto && _pair.b.auto && validPair(_pair, _key)) {
      return [
        TextSpan(text: '도안의 $what 번호를 읽어 $ends을 잡아 두었습니다. '),
        TextSpan(text: '빨간 선이 칸에 맞는지', style: b),
        const TextSpan(text: ' 확인하세요.'),
        fix,
      ];
    }
    if (validPair(_pair, _key)) {
      return [TextSpan(text: '빨간 선이 칸에 맞는지', style: b), const TextSpan(text: ' 확인하세요.'), fix];
    }
    return [
      TextSpan(text: '차트에서 $ends을 차례로 찍고,'),
      TextSpan(text: ' 그 칸의 $what 번호', style: b),
      const TextSpan(text: '를 아래에 적어주세요. 그 사이를 나눠 격자를 만듭니다.'),
    ];
  }

  Widget _pinBtn(String k) {
    final on = _active == k;
    final set = _pin(k).at(_key) != null;
    return GestureDetector(
      onTap: () => setState(() => _active = k),
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        decoration: BoxDecoration(
          color: Palette.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: on ? Palette.mark : Palette.line, width: on ? 2 : 1),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: Palette.mark, shape: BoxShape.circle),
              child: Text(k.toUpperCase(), style: numStyle(size: 12, color: Colors.white)),
            ),
            const SizedBox(width: 6),
            Text(on ? '찍을 차례' : set ? '다시 찍기' : '찍기', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: on ? Palette.mark : Palette.ink)),
          ],
        ),
      ),
    );
  }

  Widget _tuneBtn(String text, String t, String label) => Semantics(
        button: true,
        label: label,
        child: OutlinedButton(
          onPressed: () => _tune(t),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(44, 44),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            textStyle: const TextStyle(fontFamily: 'Pretendard', fontSize: 14, fontWeight: FontWeight.w600),
          ),
          child: Text(text),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final crop = _crop;
    final ok = validPair(_pair, _key);
    final unit = widget.isRow ? '단' : '번';
    Widget result;
    if (ok) {
      final ax = axis(_pair, _key);
      final read = _pair.table?.length ?? 0;
      result = Row(
        children: [
          const LineIcon(Ico.check, size: 18, color: Palette.mocha),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '${ax.lo}$unit부터 ${ax.hi}$unit까지 '),
                TextSpan(text: '${ax.count}${widget.isRow ? '단' : '칸'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(
                  text: _pair.fromGrid
                      ? ''
                      : read > 0
                      ? ' · 번호 칸 $read개를 읽어 ${widget.isRow ? '단' : '칸'}마다 위치를 맞췄습니다${read < ax.count ? ' (나머지는 사이를 나눠 계산)' : ''}'
                      : '으로 계산했습니다',
                ),
              ]),
              style: const TextStyle(fontSize: 14, height: 1.4, color: Palette.ink),
            ),
          ),
        ],
      );
    } else {
      final missing = [for (final k in ['a', 'b']) if (_pin(k).at(_key) == null) k.toUpperCase()];
      result = Text(
        missing.isNotEmpty ? '${missing.join(', ')} 지점을 차트에서 찍거나, 아래 칸에 번호를 적어주세요.' : '두 지점의 번호를 서로 다르게 적어주세요.',
        style: const TextStyle(fontSize: 14, height: 1.4, color: Palette.muted),
      );
    }
    final mq = MediaQuery.of(context);
    return Scaffold(
      appBar: Header(title: '격자 맞추기', sub: '${_p.name} · ${_s.page}쪽${_p.segs.length > 1 ? ' · 구간 ${widget.seg + 1}/${_p.segs.length}' : ''}'),
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Steps(now: widget.isRow ? 2 : 3),
            if (mq.viewInsets.bottom == 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Text.rich(
                  TextSpan(children: _lead()),
                  style: const TextStyle(fontSize: 16, height: 1.5, color: Palette.ink),
                ),
              ),
            Expanded(
              child: _error != null
                  ? Center(child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Palette.mark)))
                  : crop == null
                      ? const Center(child: CircularProgressIndicator())
                      : ZoomBox(
                          aspect: crop.image.width / crop.image.height,
                          controller: _view,
                          maxScale: 24,
                          margin: const EdgeInsets.symmetric(horizontal: 20),
                          child: LayoutBuilder(
                            builder: (context, box) => GestureDetector(
                              onTapUp: (d) {
                                final r = crop.rect;
                                _tap(
                                  r.left + d.localPosition.dx / box.maxWidth * r.width,
                                  r.top + d.localPosition.dy / box.maxHeight * r.height,
                                );
                              },
                              child: AnimatedBuilder(
                                animation: _view,
                                builder: (context, _) => CustomPaint(
                                  size: box.biggest,
                                  painter: _CalPainter(
                                    crop: crop,
                                    pair: _pair,
                                    key2: _key,
                                    rows: widget.isRow ? null : _s.calRows,
                                    grid: _grid && _active == null,
                                    active: _active,
                                    zoom: _view.value.getMaxScaleOnAxis(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        height: 32,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Palette.line)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final (big, label) in [(false, '1/5칸'), (true, '1칸')])
                              Semantics(
                                button: true,
                                selected: _big == big,
                                label: '조정 폭 $label',
                                child: GestureDetector(
                                  onTap: () => setState(() => _big = big),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(color: _big == big ? Palette.ink : null, borderRadius: BorderRadius.circular(12)),
                                    child: Text(
                                      label,
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _big == big ? Colors.white : Palette.muted),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  _tuneBtn(widget.isRow ? '▲' : '◀', 'shift-1', widget.isRow ? '격자를 위로' : '격자를 왼쪽으로'),
                  const SizedBox(width: 6),
                  _tuneBtn(widget.isRow ? '▼' : '▶', 'shift1', widget.isRow ? '격자를 아래로' : '격자를 오른쪽으로'),
                  const SizedBox(width: 6),
                  _tuneBtn('간격 −', 'scale-1', '간격 좁히기'),
                  const SizedBox(width: 6),
                  _tuneBtn('간격 +', 'scale1', '간격 넓히기'),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Row(
                children: [
                  for (final k in ['a', 'b']) ...[
                    if (k == 'b') const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _pinBtn(k),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _ctl(k),
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            style: numStyle(size: 16),
                            decoration: inputDecoration(hint: widget.isRow ? '단 번호' : '코 번호'),
                            onChanged: (v) => _typed(k, v),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Palette.line)),
              child: result,
            ),
            if (_labels.isNotEmpty) LinkButton(label: '번호 칸 자동으로 다시 찾기', onTap: () => _runAuto()),
            Footer(
              children: [
                OutlinedButton(
                  onPressed: () => setState(() => _grid = !_grid),
                  style: _grid ? OutlinedButton.styleFrom(side: const BorderSide(color: Palette.ink, width: 2)) : null,
                  child: const Text('격자 겹쳐 보기'),
                ),
                FilledButton(onPressed: ok ? _next : null, child: Text(widget.isRow ? '다음: 코 번호' : widget.seg + 1 < _p.segs.length ? '다음 구간 (${_p.segs[widget.seg + 1].page}쪽)' : '다음: 뜨는 방식')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CalPainter extends CustomPainter {
  _CalPainter({required this.crop, required this.pair, required this.key2, required this.rows, required this.grid, required this.active, required this.zoom});

  final Crop crop;
  final Pair pair;
  final String key2;

  /// 코 번호 단계에서 흐리게 같이 그릴 단 격자
  final Pair? rows;
  final bool grid;
  final String? active;
  final double zoom;

  @override
  void paint(Canvas canvas, Size size) {
    final r = crop.rect;
    canvas.drawImageRect(
      crop.image,
      Rect.fromLTWH(0, 0, crop.image.width.toDouble(), crop.image.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
    double px(double x) => (x - r.left) / r.width * size.width;
    double py(double y) => (y - r.top) / r.height * size.height;
    final w = 1 / zoom;
    void lines(Pair p, String k, Color c) {
      if (!validPair(p, k)) return;
      final ax = axis(p, k);
      if (ax.count > 600) return;
      final paint = Paint()
        ..color = c
        ..strokeWidth = w;
      for (final g in axisGroups(ax)) {
        for (final v in g) {
          if (k == 'y') {
            canvas.drawLine(Offset(0, py(v)), Offset(size.width, py(v)), paint);
          } else {
            canvas.drawLine(Offset(px(v), 0), Offset(px(v), size.height), paint);
          }
        }
      }
    }

    if (grid) {
      if (rows != null) lines(rows!, 'y', _weak);
      lines(pair, key2, _gl);
    }
    for (final k in ['a', 'b']) {
      final p = k == 'a' ? pair.a : pair.b;
      final v = p.at(key2);
      if (v == null) continue;
      final c = Offset(px(p.x ?? r.left), py(p.y ?? r.top));
      final ghost = active == k;
      final alpha = ghost ? 0.25 : 1.0;
      if (!ghost) {
        final g = Paint()
          ..color = _guide
          ..strokeWidth = 2 * w;
        if (key2 == 'y') {
          canvas.drawLine(Offset(0, c.dy), Offset(size.width, c.dy), g);
        } else {
          canvas.drawLine(Offset(c.dx, 0), Offset(c.dx, size.height), g);
        }
      }
      // 찍은 자리는 가운데가 빈 고리, 글자 표시는 비켜서 그려 번호 칸을 가리지 않는다
      canvas.drawCircle(
        c,
        7 * w,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * w
          ..color = Palette.mark.withValues(alpha: alpha),
      );
      final tag = c + Offset(21 * w, -21 * w);
      canvas.drawCircle(tag, 11 * w, Paint()..color = Palette.mark.withValues(alpha: alpha));
      final tp = TextPainter(
        text: TextSpan(text: k.toUpperCase(), style: TextStyle(fontFamily: 'Mono', fontSize: 12 * w, fontWeight: FontWeight.w700, color: Colors.white.withValues(alpha: alpha))),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, tag - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_CalPainter old) => true;
}

