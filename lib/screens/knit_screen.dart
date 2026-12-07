// 뜨기 화면: 차트 위에 지금 단을 띠로 표시하고 다음 단·이전 단으로 옮긴다
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../model/detect.dart';
import '../model/models.dart';
import '../theme.dart';
import '../widgets/chart_painter.dart';
import '../widgets/common.dart';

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
    final r = p.rowIndexOf(p.row).clamp(0, p.rows - 1);
    final ys = p.ys!;
    final rowH = (ys[r + 1] - ys[r]) / crop.rect.height * h;
    final yc = top + ((ys[r] + ys[r + 1]) / 2 - crop.rect.top) / crop.rect.height * h;
    final m = _view.value;
    var s = m.getMaxScaleOnAxis();
    var tx = m.storage[12];
    if (first) {
      s = (_rowPx / rowH).clamp(1.0, 14.0);
      // 격자의 가운데가 창 가운데에 오게 (좁아지는 차트는 가운데부터 칸이 있다)
      final gx = left + ((p.xs!.first + p.xs!.last) / 2 - crop.rect.left) / crop.rect.width * w;
      tx = vp.width / 2 - gx * s;
    }
    final ty = (vp.height / 2 - yc * s).clamp(vp.height - vp.height * s, 0.0);
    tx = tx.clamp(vp.width - vp.width * s, 0.0);
    _view.value = Matrix4.diagonal3Values(s, s, 1)..setTranslationRaw(tx, ty, 0);
  }

  Part get _p => widget.part;

  /// 화면에 보여줄 범위: 사용자가 잡은 영역 (번호 칸까지 보이게)
  Rect get _show {
    final b = Rect.fromLTRB(_p.xs!.first, _p.ys!.first, _p.xs!.last, _p.ys!.last);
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
      final c = await renderCrop(widget.project.doc.pages[_p.page - 1], _show, longSide: 2600).timeout(const Duration(seconds: 40));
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
    setState(() {
      if (_p.row >= _p.lastRow) {
        _p.done = true;
      } else {
        _p.row++;
      }
      _p.touched = true;
    });
    _follow();
    Store.touch();
  }

  void _prev() {
    if (!_p.done && _p.row <= _p.firstRow) {
      toast(context, '첫 단입니다');
      return;
    }
    setState(() {
      if (_p.done) {
        _p.done = false;
      } else {
        _p.row--;
      }
    });
    _follow();
    Store.touch();
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final crop = _crop;
    final rs = p.isRightSide(p.row);
    final round = p.round ?? false;
    final proj = widget.project;
    return Scaffold(
      appBar: appHeader(
        context,
        p.name,
        sub: '${proj.size.isNotEmpty ? '사이즈 ${proj.size} · ' : ''}${proj.name}',
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(999), border: Border.all(color: Palette.line)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(p.done ? Icons.check : (rs ? Icons.arrow_back : Icons.arrow_forward), size: 16, color: Palette.ink),
                const SizedBox(width: 4),
                Text(p.done ? '완료' : (round ? '원통' : (rs ? '겉면' : '안면')), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Palette.ink)),
              ],
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                decoration: BoxDecoration(
                  color: Palette.white,
                  border: Border.all(color: Palette.line),
                  borderRadius: BorderRadius.circular(16),
                ),
                clipBehavior: Clip.antiAlias,
                child: _error != null
                    ? Center(child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Palette.mark)))
                    : crop == null
                        ? const Center(child: CircularProgressIndicator())
                        : LayoutBuilder(
                            builder: (context, box) {
                              _viewport = box.biggest;
                              if (!_placed) {
                                _placed = true;
                                WidgetsBinding.instance.addPostFrameCallback((_) {
                                  if (mounted) _follow(first: true);
                                });
                              }
                              return InteractiveViewer(
                            transformationController: _view,
                            minScale: 1,
                            maxScale: 14,
                            child: Center(
                              child: AspectRatio(
                                aspectRatio: crop.image.width / crop.image.height,
                                child: AnimatedBuilder(
                                  animation: _view,
                                  builder: (context, _) => CustomPaint(
                                    painter: ChartPainter(
                                      crop: crop,
                                      view: crop.rect,
                                      xs: p.xs!,
                                      ys: p.ys!,
                                      rowIndex: p.done ? null : p.rowIndexOf(p.row),
                                      zoom: _view.value.getMaxScaleOnAxis(),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                            },
                          ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 6,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                        decoration: BoxDecoration(
                          color: Palette.white,
                          border: Border.all(color: Palette.ink, width: 1.5),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.done ? '완료' : '지금', style: const TextStyle(fontSize: 12, color: Palette.muted)),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text('${p.row}', style: const TextStyle(fontSize: 36, height: 1.1, fontWeight: FontWeight.w800, color: Palette.ink)),
                                const SizedBox(width: 4),
                                const Text('단', style: TextStyle(fontWeight: FontWeight.w700)),
                                const SizedBox(width: 8),
                                Text('/ ${p.lastRow}', style: const TextStyle(color: Palette.muted, fontWeight: FontWeight.w700)),
                              ],
                            ),
                            Text(
                              p.done ? '${p.name} 완료' : (round ? '원통 · 왼쪽으로 읽기' : '${rs ? '겉면 · 왼쪽' : '안면 · 오른쪽'}으로 읽기'),
                              style: const TextStyle(fontSize: 12.5, color: Palette.muted),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: 60,
                            child: FilledButton(
                              onPressed: p.done ? null : _next,
                              child: Text(p.done ? '완료' : '다음 단', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 46,
                            child: OutlinedButton(onPressed: _prev, child: const Icon(Icons.undo, size: 20)),
                          ),
                        ],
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
}
