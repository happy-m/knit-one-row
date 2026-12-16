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
import 'motif_setup_controller.dart';

class MotifSetupScreen extends StatefulWidget {
  const MotifSetupScreen({super.key, required this.project, required this.part});

  final Project project;
  final Part part;

  @override
  State<MotifSetupScreen> createState() => _MotifSetupScreenState();
}

class _MotifSetupScreenState extends State<MotifSetupScreen> {
  late final MotifSetupController _c = MotifSetupController(widget.part);
  ui.Image? _page;
  Crop? _crop;
  String? _error;

  final _view = TransformationController();
  Size _box = Size.zero;

  Part get _p => widget.part;
  Seg get _s => _c.seg;

  @override
  void initState() {
    super.initState();
    _c.addListener(_rebuild);
    _loadPage();
  }

  @override
  void dispose() {
    _c.removeListener(_rebuild);
    _c.dispose();
    _view.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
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
    setState(() => _crop = null);
    _c.toStep(1);
    _view.value = Matrix4.identity();
    try {
      final c = await renderCrop((await widget.project.openDoc()).pages[_s.page - 1], _c.area, longSide: 2400).timeout(const Duration(seconds: 40));
      if (!mounted) return;
      if (c == null) return setState(() => _error = '차트를 그리지 못했습니다.');
      _crop = c;
      // 쪽의 가로/세로 비율: 그림 한 픽셀이 쪽에서 차지하는 크기로 구한다
      _c.placeRing(c.rect, (c.image.width / c.rect.width) / (c.image.height / c.rect.height));
    } catch (e) {
      if (mounted) setState(() => _error = '차트를 그리지 못했습니다.\n$e');
    }
  }

  // ---- 그림 위 손가락: 그림 안 자리(px)를 쪽 기준 0~1로 바꿔 컨트롤러에 넘긴다 ----

  double get _zoom => _view.value.getMaxScaleOnAxis();

  Offset _norm(Offset o, Size size) {
    final r = _crop!.rect;
    return Offset(r.left + o.dx / size.width * r.width, r.top + o.dy / size.height * r.height);
  }

  void _down(Offset o, Size size) {
    final n = _norm(o, size);
    // 화면에서 20px 안이면 닿은 것으로, 8px 넘게 움직이면 끌기로 친다 (쪽 가로 단위로 바꿔서)
    final px = _px(size);
    _c.down(n.dx, n.dy, 20 * px, slop: 8 * px, grip: RingPainter.startGrip * px);
  }

  void _moveTo(Offset o, Size size) {
    final n = _norm(o, size);
    _c.moveTo(n.dx, n.dy);
  }

  /// 화면 1px이 쪽 가로 단위로 얼마인지
  double _px(Size size) => 1 / _zoom / size.width * _crop!.rect.width;

  void _tap(Offset o, Size size) {
    final n = _norm(o, size);
    switch (_c.tap(n.dx, n.dy, minGap: 5 * _px(size))) {
      case MotifTap.tooClose:
        toast(context, '이미 찍은 단과 너무 가까워요. 확대해서 찍어 주세요.');
      case MotifTap.inStart:
        toast(context, '시작 고리 안쪽이에요. 고리 밖을 탭하거나 시작 표시를 끌어 줄여 주세요.');
      case MotifTap.done || MotifTap.none:
        break;
    }
  }

  Future<void> _fillEven() async {
    if (!_c.canFillEven) return toast(context, '첫 단과 마지막 단이 끝나는 자리를 먼저 찍어 주세요.');
    final n = await keypad(context, lo: 2, hi: 300, current: _c.count, title: '전부 몇 단인가요?', action: '채우기', note: '첫 단과 마지막 단 사이를 같은 간격으로 나눕니다');
    if (n == null || !mounted) return;
    _c.fillEven(n);
  }

  // ---- 끝내기 ----

  Future<void> _finish(bool start) async {
    int? plain;
    if (_c.needsPlain) {
      // 경계를 찍지 않았으면 단 수만 세는 화면으로 쓴다
      plain = await keypad(context, lo: 1, hi: 999, current: _c.plainDefault, title: '전부 몇 단인가요?', action: '확인', note: '단 경계 없이 단 수만 셉니다');
      if (plain == null || !mounted) return;
    }
    _c.apply(plain: plain);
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
    final ring = _c.ring;
    final count = _c.count;
    final step = _c.step;
    return Scaffold(
      appBar: Header(title: '차트 맞추기', sub: '${_p.name} · ${_s.page}쪽'),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Steps(now: step + 1, labels: const ['영역', '가운데·모양', '단 경계']),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  switch (step) {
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
                  : step == 0
                      ? Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: _page == null ? const Center(child: CircularProgressIndicator()) : RectPicker(image: _page!, area: _c.area, onChanged: (a) => _c.setArea(a ?? _c.area)),
                        )
                      : _crop == null || ring == null
                          ? const Center(child: CircularProgressIndicator())
                          : _picture(_crop!, ring),
            ),
            if (step == 1 && ring != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Field(
                  label: '단이 어떤 모양으로 도나요?',
                  strong: true,
                  child: Choice<bool>(
                    value: ring.square,
                    options: const {false: '원', true: '사각'},
                    onChanged: _c.setSquare,
                  ),
                ),
              ),
            if (step == 2 && ring != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(count == 0 ? '아직 안 찍음' : '$count단까지 찍음', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Palette.mocha)),
                    Wrap(
                      spacing: 18,
                      children: [
                        for (final (label, onTap) in <(String, VoidCallback?)>[
                          ('방금 찍은 단 지우기', count == 0 ? null : _c.undoLast),
                          ('전체 지우기', count == 0 ? null : _c.clear),
                          ('같은 간격으로 채우기', _fillEven),
                          (_c.hasStart ? '시작 고리 빼기' : '시작 고리 넣기', _c.toggleStart),
                        ])
                          // 링크가 한 줄을 다 차지하지 않게 글자 너비만큼만
                          IntrinsicWidth(child: SizedBox(height: 36, child: LinkButton(label: label, onTap: onTap))),
                      ],
                    ),
                    const Text('점을 끌면 크기가, 가운데 표시를 끌면 위치가 바뀝니다. 점 가까이를 탭하면 새 단이 찍힙니다. 찍지 않고 넘어가면 단 수만 적고 띠 없이 셉니다.', style: hintStyle),
                  ],
                ),
              ),
            Footer(
              children: switch (step) {
                0 => [
                    OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('취소')),
                    FilledButton(onPressed: _page == null ? null : _toCenter, child: const Text('다음: 가운데·모양')),
                  ],
                1 => [
                    OutlinedButton(onPressed: () => _c.toStep(0), child: const Text('이전')),
                    FilledButton(onPressed: _crop == null ? null : () => _c.toStep(2), child: const Text('다음: 단 경계')),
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
                // 그림이 상자 안에서 차지하는 자리. 점이 그림 밖 여백에 놓여도 잡을 수 있게 상자 전체에서 손가락을 받는다
                final ratio = crop.image.width / crop.image.height;
                final fit = _box.width / _box.height > ratio ? Size(_box.height * ratio, _box.height) : Size(_box.width, _box.width / ratio);
                final origin = Offset((_box.width - fit.width) / 2, (_box.height - fit.height) / 2);
                Offset inPicture(Offset o) => _view.toScene(o) - origin;
                return Listener(
                  onPointerDown: (e) => _down(inPicture(e.localPosition), fit),
                  onPointerMove: (e) => _moveTo(inPicture(e.localPosition), fit),
                  onPointerUp: (_) => _c.up(),
                  onPointerCancel: (_) => _c.up(),
                  child: InteractiveViewer(
                  transformationController: _view,
                  minScale: 1,
                  maxScale: 10,
                  panEnabled: _c.drag == null,
                  scaleEnabled: _c.drag == null,
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: crop.image.width / crop.image.height,
                      child: LayoutBuilder(
                        builder: (context, cb) {
                          final size = cb.biggest;
                          return GestureDetector(
                            onTapUp: (d) => _tap(d.localPosition, size),
                            child: AnimatedBuilder(
                              animation: _view,
                              builder: (context, _) => CustomPaint(
                                size: size,
                                painter: RingPainter(crop: crop, ring: ring, zoom: _zoom, setup: true, showCenter: true, nextNo: _c.step == 2 ? ring.radii.length + 1 : null),
                              ),
                            ),
                          );
                        },
                      ),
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
