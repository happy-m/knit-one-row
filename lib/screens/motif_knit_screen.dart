// 모티브·원형 차트 뜨기 화면(뷰): 차트 위에 다 뜬 안쪽 단은 흐리게, 지금 단은 노란 띠로 보인다. 누른 것은 MotifKnitController에 넘긴다.
// 아래 조작부(단 카드·다음 단·이전 단·메모·반복 띠)는 기호 차트 뜨기 화면과 같은 것을 쓴다
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../logic/detect.dart';
import '../models/models.dart';
import '../widgets/chart_painter.dart';
import '../widgets/common.dart';
import '../widgets/ring_painter.dart';
import '../widgets/zoom.dart';
import 'knit/knit_controller.dart';
import 'knit/knit_shell.dart';
import 'motif/motif_knit_controller.dart';

class MotifKnitScreen extends StatefulWidget {
  const MotifKnitScreen({super.key, required this.project, required this.part});

  final Project project;
  final Part part;

  @override
  State<MotifKnitScreen> createState() => _MotifKnitScreenState();
}

class _MotifKnitScreenState extends State<MotifKnitScreen> with KnitShell<MotifKnitScreen> {
  @override
  KnitController get controller => _c;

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

  // ---- 화면 ----

  @override
  Widget build(BuildContext context) {
    final ring = _c.ring;
    return knitShell(
      body: chartSlot(error: _error, ready: _crop != null && ring != null, child: () => _chart(_crop!, ring!)),
      onRowCard: openRowMenu,
      pickStart: '반복 시작 단의 고리를 탭하세요',
      pickEnd: (from) => '시작 $from단 · 끝 단의 고리를 탭하세요',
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
