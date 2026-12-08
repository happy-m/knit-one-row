// 도안 전체 보기: 모든 쪽을 위아래로 이어 보여 주고 −/+나 두 손가락으로 크기를 바꾼다 (웹앱 openDoc)
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../data/store.dart';
import '../logic/detect.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/icons.dart';

class DocScreen extends StatefulWidget {
  const DocScreen({super.key, required this.project});

  final Project project;

  @override
  State<DocScreen> createState() => _DocScreenState();
}

class _DocScreenState extends State<DocScreen> {
  static const _min = 1.0, _max = 5.0;

  /// 지금 크기 (화면 폭 대비 배율)
  double _scale = 1;
  PdfDocument? _doc;
  final _v = ScrollController();
  final _h = ScrollController();
  final Map<(int, int), Future<ui.Image?>> _imgs = {};

  // 두 손가락 확대: 손가락이 닿아 있는 동안은 화면을 늘려 보여 주기만 하고, 떼면 그 크기로 다시 그린다
  final Map<int, Offset> _pts = {};
  double? _d0;
  double _pinch = 1;
  Offset _focal = Offset.zero;

  @override
  void initState() {
    super.initState();
    widget.project.openDoc().then((d) {
      if (mounted) setState(() => _doc = d);
    });
  }

  @override
  void dispose() {
    _v.dispose();
    _h.dispose();
    super.dispose();
  }

  /// 크기를 바꾸되, [focal](보이는 화면 안의 점) 아래에 있던 곳이 그 자리에 그대로 있게 스크롤을 맞춘다
  void _setScale(double next, Offset focal) {
    final n = next.clamp(_min, _max);
    final r = n / _scale;
    final x = (_h.hasClients ? _h.offset : 0) + focal.dx;
    final y = (_v.hasClients ? _v.offset : 0) + focal.dy;
    setState(() {
      _scale = n;
      _pinch = 1;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_h.hasClients) _h.jumpTo((x * r - focal.dx).clamp(0.0, _h.position.maxScrollExtent));
      if (_v.hasClients) _v.jumpTo((y * r - focal.dy).clamp(0.0, _v.position.maxScrollExtent));
    });
  }

  Size _box = Size.zero;

  void _zoom(int d) => _setScale(d > 0 ? _scale * 1.5 : _scale / 1.5, _box.center(Offset.zero));

  double _dist() {
    final p = _pts.values.toList();
    return (p[0] - p[1]).distance;
  }

  void _down(PointerDownEvent e) {
    _pts[e.pointer] = e.localPosition;
    if (_pts.length == 2) {
      final p = _pts.values.toList();
      setState(() {
        _d0 = _dist();
        _focal = (p[0] + p[1]) / 2;
        _pinch = 1;
      });
    }
  }

  void _move(PointerMoveEvent e) {
    if (!_pts.containsKey(e.pointer)) return;
    _pts[e.pointer] = e.localPosition;
    final d0 = _d0;
    if (d0 == null || _pts.length < 2 || d0 < 1) return;
    setState(() => _pinch = (_dist() / d0).clamp(_min / _scale, _max / _scale));
  }

  void _up(PointerEvent e) {
    _pts.remove(e.pointer);
    if (_d0 != null && _pts.length < 2) {
      _d0 = null;
      _setScale(_scale * _pinch, _focal);
    }
  }

  Widget _btn(String t, String label, VoidCallback onTap) => Semantics(
        button: true,
        label: label,
        child: SizedBox(
          width: 44,
          height: 44,
          child: OutlinedButton(onPressed: onTap, style: OutlinedButton.styleFrom(padding: EdgeInsets.zero), child: Text(t, style: const TextStyle(fontSize: 20))),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final doc = _doc;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
              child: Row(
                children: [
                  const Expanded(child: Text('도안', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Palette.ink))),
                  _btn('−', '축소', () => _zoom(-1)),
                  const SizedBox(width: 6),
                  _btn('+', '확대', () => _zoom(1)),
                  const SizedBox(width: 6),
                  IconBtn(paths: Ico.close, label: '닫기', onTap: () => Navigator.of(context).pop()),
                ],
              ),
            ),
            Expanded(
              child: doc == null
                  ? const Center(child: CircularProgressIndicator())
                  : LayoutBuilder(
                      builder: (context, box) {
                        _box = box.biggest;
                        final pinching = _d0 != null;
                        final physics = pinching ? const NeverScrollableScrollPhysics() : null;
                        final cw = (box.maxWidth - 24) * _scale;
                        // 그림 해상도는 계단식으로 (조금씩 바뀔 때마다 다시 그리지 않게)
                        final longSide = ((cw * MediaQuery.devicePixelRatioOf(context)).clamp(600.0, 3000.0) / 300).ceil() * 300.0;
                        final view = SingleChildScrollView(
                          controller: _h,
                          physics: physics,
                          scrollDirection: Axis.horizontal,
                          child: SizedBox(
                            width: cw + 24,
                            height: box.maxHeight,
                            child: ListView.builder(
                              controller: _v,
                              physics: physics,
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                              itemCount: doc.pages.length,
                              itemBuilder: (context, i) {
                                final pg = doc.pages[i];
                                final f = _imgs.putIfAbsent((i, longSide.round()), () => renderPage(pg, longSide: longSide));
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: SizedBox(
                                    width: cw,
                                    height: cw * pg.height / pg.width,
                                    child: Stack(
                                      children: [
                                        Positioned.fill(
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(color: Palette.white, border: Border.all(color: Palette.line)),
                                            child: FutureBuilder(
                                              future: f,
                                              builder: (_, s) => s.data == null ? const SizedBox() : RawImage(image: s.data, fit: BoxFit.fill),
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          left: 8,
                                          top: 8,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(color: const Color(0xCC2F3B33), borderRadius: BorderRadius.circular(8)),
                                            child: Text('${i + 1}쪽', style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w600)),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        );
                        return Listener(
                          onPointerDown: _down,
                          onPointerMove: _move,
                          onPointerUp: _up,
                          onPointerCancel: _up,
                          child: ClipRect(
                            child: Transform.scale(
                              scale: _pinch,
                              alignment: Alignment.topLeft,
                              origin: _focal,
                              child: view,
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
