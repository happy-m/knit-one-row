// 모티브·원형 차트 맞추기: ① 차트 영역 ② 가운데와 모양(원·사각) ③ 단이 끝나는 자리를 가운데에서 바깥으로 하나씩 찍기.
// 단 수는 찍은 개수로 정해진다. 경계를 찍지 않으면 단 수만 적고 띠 없이 센다
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../data/store.dart';
import '../../logic/detect.dart';
import '../../models/models.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/keypad.dart';
import '../../widgets/rect_picker.dart';
import '../../widgets/ring_painter.dart';
import '../../widgets/zoom.dart';
import '../motif_knit_screen.dart';

class MotifSetupScreen extends StatefulWidget {
  const MotifSetupScreen({super.key, required this.project, required this.part});

  final Project project;
  final Part part;

  @override
  State<MotifSetupScreen> createState() => _MotifSetupScreenState();
}

class _MotifSetupScreenState extends State<MotifSetupScreen> {
  /// 0: 영역, 1: 가운데와 모양, 2: 단 경계
  int _step = 0;
  ui.Image? _page;
  Crop? _crop;
  String? _error;
  late Rect _area;
  Ring? _ring;

  final _view = TransformationController();
  Size _box = Size.zero;

  /// 끌고 있는 경계 점 번호, 가운데 표시면 -1 (없으면 null). 끄는 동안에는 그림이 움직이지 않게 한다
  int? _drag;

  /// 점을 누른 손가락을 뗄 때 새 경계가 찍히지 않게
  bool _onDot = false;

  Part get _p => widget.part;
  Seg get _s => _p.segs.first;

  @override
  void initState() {
    super.initState();
    _area = _s.area ?? const Rect.fromLTWH(0.05, 0.05, 0.9, 0.9);
    final r = _s.ring;
    // 고치는 중에 취소해도 원래 것이 바뀌지 않게 베껴서 쓴다
    _ring = r == null ? null : Ring.fromJson(r.toJson());
    _loadPage();
  }

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  Future<void> _loadPage() async {
    try {
      final img = await renderPage((await widget.project.openDoc()).pages[_s.page - 1]).timeout(const Duration(seconds: 40));
      if (!mounted) return;
      setState(() {
        _page = img;
        _error = img == null ? '이 쪽을 그리지 못했습니다.' : null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '이 쪽을 그리지 못했습니다.\n$e');
    }
  }

  /// 영역을 정한 뒤: 그 부분을 크게 그리고, 가운데를 영역 한가운데로 잡아 둔다
  Future<void> _toCenter() async {
    setState(() {
      _step = 1;
      _crop = null;
    });
    _view.value = Matrix4.identity();
    try {
      final c = await renderCrop((await widget.project.openDoc()).pages[_s.page - 1], _area, longSide: 2400).timeout(const Duration(seconds: 40));
      if (!mounted) return;
      if (c == null) return setState(() => _error = '차트를 그리지 못했습니다.');
      // 쪽의 가로/세로 비율: 그림 한 픽셀이 쪽에서 차지하는 크기로 구한다
      final aspect = (c.image.width / c.rect.width) / (c.image.height / c.rect.height);
      final old = _ring;
      final inside = old != null && c.rect.contains(Offset(old.cx, old.cy));
      setState(() {
        _crop = c;
        _ring = old != null && inside ? (old..aspect = aspect) : Ring(cx: c.rect.center.dx, cy: c.rect.center.dy, aspect: aspect, square: old?.square ?? false);
      });
    } catch (e) {
      if (mounted) setState(() => _error = '차트를 그리지 못했습니다.\n$e');
    }
  }

  // ---- 그림 위 손가락 ----

  double get _zoom => _view.value.getMaxScaleOnAxis();

  /// 그림 안 자리(px) → 쪽 기준 0~1
  Offset _norm(Offset o, Size size) {
    final r = _crop!.rect;
    return Offset(r.left + o.dx / size.width * r.width, r.top + o.dy / size.height * r.height);
  }

  /// 그 자리에 있는 경계 점 번호 (없으면 null)
  int? _dotAt(Offset o, Size size) {
    final ring = _ring!, r = _crop!.rect;
    final reach = 20 / _zoom;
    for (final (i, d) in ring.radii.indexed) {
      final at = Offset((ring.cx + d - r.left) / r.width * size.width, (ring.cy - r.top) / r.height * size.height);
      if ((at - o).distance <= reach) return i;
    }
    return null;
  }

  /// 그 자리가 가운데 표시인지
  bool _onCenter(Offset o, Size size) {
    final ring = _ring!, r = _crop!.rect;
    final at = Offset((ring.cx - r.left) / r.width * size.width, (ring.cy - r.top) / r.height * size.height);
    return (at - o).distance <= 20 / _zoom;
  }

  void _down(Offset o, Size size) {
    // 경계 점이 먼저, 그다음 가운데 표시 (가운데를 끌면 고리 전체가 같이 움직인다)
    final i = (_step == 2 ? _dotAt(o, size) : null) ?? (_onCenter(o, size) ? -1 : null);
    _onDot = i != null;
    if (i != null) setState(() => _drag = i);
  }

  void _moveTo(Offset o, Size size) {
    final i = _drag;
    if (i == null) return;
    final n = _norm(o, size);
    setState(() {
      if (i < 0) {
        _ring!
          ..cx = n.dx
          ..cy = n.dy;
      } else {
        _ring!.move(i, _ring!.dist(n.dx, n.dy));
      }
    });
  }

  void _up() {
    if (_drag != null) setState(() => _drag = null);
  }

  void _tap(Offset o, Size size) {
    if (_onDot) return;
    final n = _norm(o, size);
    final ring = _ring!;
    setState(() {
      if (_step == 1) {
        ring
          ..cx = n.dx
          ..cy = n.dy;
      } else {
        final d = ring.dist(n.dx, n.dy);
        if (d > 0.002) {
          ring
            ..add(d)
            ..plain = 0;
        }
      }
    });
  }

  Future<void> _fillEven() async {
    final ring = _ring!;
    if (ring.radii.length < 2) return toast(context, '첫 단과 마지막 단이 끝나는 자리를 먼저 찍어 주세요.');
    final n = await keypad(context, lo: 2, hi: 300, current: ring.radii.length);
    if (n == null || !mounted) return;
    setState(() => ring.fillEven(n));
  }

  // ---- 끝내기 ----

  Future<void> _finish(bool start) async {
    final ring = _ring!;
    if (!ring.hasRings) {
      // 경계를 찍지 않았으면 단 수만 세는 화면으로 쓴다
      final n = await keypad(context, lo: 1, hi: 999, current: ring.plain > 0 ? ring.plain : 10);
      if (n == null || !mounted) return;
      ring.plain = n;
    }
    _s
      ..area = _area
      ..ring = ring;
    if (_p.row > _p.lastRow) {
      _p
        ..row = _p.lastRow
        ..done = false;
    }
    Store.touch();
    if (!mounted) return;
    if (start) {
      await replaceWith(context, MotifKnitScreen(project: widget.project, part: _p));
    } else {
      Navigator.of(context).pop();
    }
  }

  // ---- 화면 ----

  @override
  Widget build(BuildContext context) {
    final ring = _ring;
    final count = ring?.radii.length ?? 0;
    return Scaffold(
      appBar: Header(title: '차트 맞추기', sub: '${_p.name} · ${_s.page}쪽'),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Steps(now: _step + 1, labels: const ['영역', '가운데·모양', '단 경계']),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  switch (_step) {
                    0 => '차트를 사각형으로 감싸주세요.',
                    1 => '차트 한가운데를 탭해 주세요. 표시를 끌어서 옮겨도 됩니다.',
                    _ => '가운데에서 바깥으로, ${count + 1}단이 끝나는 자리를 탭해 주세요.',
                  },
                  style: const TextStyle(fontSize: 16, height: 1.5, color: Palette.ink),
                ),
              ),
            ),
            Expanded(
              child: _error != null
                  ? Center(child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Palette.mark)))
                  : _step == 0
                      ? Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _page == null ? const Center(child: CircularProgressIndicator()) : RectPicker(image: _page!, area: _area, onChanged: (a) => setState(() => _area = a ?? _area)),
                        )
                      : _crop == null || ring == null
                          ? const Center(child: CircularProgressIndicator())
                          : _picture(_crop!, ring),
            ),
            if (_step == 1 && ring != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Field(
                  label: '단이 어떤 모양으로 도나요?',
                  strong: true,
                  child: Choice<bool>(
                    value: ring.square,
                    options: const {false: '원', true: '사각'},
                    onChanged: (v) => setState(() => ring.square = v),
                  ),
                ),
              ),
            if (_step == 2 && ring != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 14,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(count == 0 ? '아직 안 찍음' : '$count단까지 찍음', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Palette.mocha)),
                        LinkButton(label: '하나 지우기', onTap: count == 0 ? null : () => setState(() => ring.radii.removeLast())),
                        LinkButton(label: '전체 지우기', onTap: count == 0 ? null : () => setState(() => ring.radii.clear())),
                        LinkButton(label: '같은 간격으로 채우기', onTap: _fillEven),
                      ],
                    ),
                    const Text('찍은 점을 끌면 크기가, 가운데 표시를 끌면 위치가 바뀝니다. 찍지 않고 넘어가면 단 수만 적고 띠 없이 셉니다.', style: hintStyle),
                  ],
                ),
              ),
            Footer(
              children: switch (_step) {
                0 => [
                    OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('취소')),
                    FilledButton(onPressed: _page == null ? null : _toCenter, child: const Text('다음: 가운데·모양')),
                  ],
                1 => [
                    OutlinedButton(onPressed: () => setState(() => _step = 0), child: const Text('이전')),
                    FilledButton(onPressed: _crop == null ? null : () => setState(() => _step = 2), child: const Text('다음: 단 경계')),
                  ],
                _ => [
                    OutlinedButton(onPressed: () => _finish(false), child: const Text('저장하고 목록으로')),
                    FilledButton(onPressed: () => _finish(true), child: const Text('완료하고 뜨기 시작')),
                  ],
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 차트 그림: 두 손가락으로 확대하고, 탭으로 가운데나 단 경계를 찍는다
  Widget _picture(Crop crop, Ring ring) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: Palette.white, border: Border.all(color: Palette.line), borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, c) {
                _box = c.biggest;
                return InteractiveViewer(
                  transformationController: _view,
                  minScale: 1,
                  maxScale: 10,
                  panEnabled: _drag == null,
                  scaleEnabled: _drag == null,
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: crop.image.width / crop.image.height,
                      child: LayoutBuilder(
                        builder: (context, cb) {
                          final size = cb.biggest;
                          return Listener(
                            onPointerDown: (e) => _down(e.localPosition, size),
                            onPointerMove: (e) => _moveTo(e.localPosition, size),
                            onPointerUp: (_) => _up(),
                            onPointerCancel: (_) => _up(),
                            child: GestureDetector(
                              onTapUp: (d) => _tap(d.localPosition, size),
                              child: AnimatedBuilder(
                                animation: _view,
                                builder: (context, _) => CustomPaint(
                                  size: size,
                                  painter: RingPainter(crop: crop, ring: ring, zoom: _zoom, setup: true, showCenter: true, nextNo: _step == 2 ? ring.radii.length + 1 : null),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(right: 8, bottom: 8, child: ZoomButtons(onZoom: (f) => zoomBy(_view, _box, f, max: 10))),
        ],
      ),
    );
  }
}
