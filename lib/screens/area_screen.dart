// 격자 맞추기 1단계: 차트 영역을 지정하면 격자 선을 찾아 자동으로 맞춘다
import 'dart:async';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../model/detect.dart';
import '../model/models.dart';
import '../theme.dart';
import '../widgets/chart_painter.dart';
import '../widgets/common.dart';
import 'mode_screen.dart';

class AreaScreen extends StatefulWidget {
  const AreaScreen({super.key, required this.project, required this.part});

  final Project project;
  final Part part;

  @override
  State<AreaScreen> createState() => _AreaScreenState();
}

class _AreaScreenState extends State<AreaScreen> {
  ui.Image? _image;
  String? _error;
  bool _loading = true;
  bool _finding = false;
  Rect? _area;

  /// 끌기 시작한 점의 맞은편 모서리 (새로 그릴 때는 시작점)
  Offset? _anchor;

  @override
  void initState() {
    super.initState();
    _area = widget.part.area;
    _load();
  }

  Future<void> _load() async {
    final page = widget.project.doc.pages[widget.part.page - 1];
    try {
      final img = await renderPage(page).timeout(const Duration(seconds: 40));
      if (!mounted) return;
      setState(() {
        _image = img;
        _error = img == null ? '이 쪽을 그리지 못했습니다.' : null;
        _loading = false;
      });
      if (_area == null) await _propose(false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '이 쪽을 그리지 못했습니다.\n$e';
          _loading = false;
        });
      }
    }
  }

  /// 쪽에서 격자 선을 찾아 가장 큰 차트를 잡는다
  Future<void> _propose(bool manual) async {
    setState(() => _finding = true);
    Detected? g;
    try {
      g = await detectGrid(widget.project.doc.pages[widget.part.page - 1], const Rect.fromLTWH(0, 0, 1, 1));
    } catch (_) {
      g = null;
    }
    if (!mounted) return;
    setState(() => _finding = false);
    if (g == null) {
      if (manual) toast(context, '이 페이지에서는 차트를 찾지 못했습니다. 손가락으로 끌어 직접 감싸주세요.');
      return;
    }
    const pad = 0.012;
    final b = g.bounds;
    setState(() {
      _area = Rect.fromLTRB(
        (b.left - pad).clamp(0.0, 1.0),
        (b.top - pad).clamp(0.0, 1.0),
        (b.right + pad).clamp(0.0, 1.0),
        (b.bottom + pad).clamp(0.0, 1.0),
      );
    });
    widget.part.area = _area;
    toast(context, '차트 영역을 자동으로 잡았습니다. 맞지 않으면 모서리를 끌어 고치세요.');
  }

  Future<void> _next() async {
    final area = _area;
    if (area == null) return;
    final part = widget.part;
    part.area = area;
    setState(() => _finding = true);
    Detected? found;
    try {
      found = await detectGrid(widget.project.doc.pages[part.page - 1], area);
    } catch (_) {
      found = null;
    }
    if (!mounted) return;
    setState(() => _finding = false);
    if (found == null) {
      toast(context, '격자를 찾지 못했습니다. 차트를 다시 감싸 주세요. (직접 맞추기는 아직 옮기는 중입니다)');
      return;
    }
    final start = await showDialog<int>(context: context, builder: (_) => _ConfirmDialog(found: found!));
    if (start == null || !mounted) return;
    part
      ..xs = found.xs
      ..ys = found.ys
      ..rowStart = start
      ..colStart = found.numbers.colStart
      ..rtl = found.numbers.rtl
      ..row = start
      ..done = false;
    // 격자가 영역 밖으로 나갔으면 영역을 그만큼 넓힌다
    part.area = area.expandToInclude(found.bounds.inflate(0.004));
    Store.touch();
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => ModeScreen(project: widget.project, part: part)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final img = _image;
    final part = widget.part;
    return Scaffold(
      appBar: appHeader(context, '격자 맞추기', sub: '${part.name} · ${part.page}쪽'),
      body: SafeArea(
        child: Column(
          children: [
            const Steps(now: 1),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '차트 영역을 자동으로 잡아 둡니다. 원하는 차트만 쓰려면 모서리를 끌어 고치세요. '),
                    TextSpan(text: '대충', style: TextStyle(fontWeight: FontWeight.w800)),
                    TextSpan(text: ' 감싸면 격자 선을 찾아 칸을 자동으로 맞춥니다.'),
                  ],
                ),
                style: TextStyle(fontSize: 14, height: 1.45, color: Palette.ink),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _error != null
                    ? Center(child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Palette.mark)))
                    : _loading || img == null
                        ? const Center(child: CircularProgressIndicator())
                        : Center(
                            child: AspectRatio(
                              aspectRatio: img.width / img.height,
                              child: LayoutBuilder(
                                builder: (context, box) {
                                  final size = box.biggest;
                                  Offset norm(Offset p) =>
                                      Offset((p.dx / size.width).clamp(0.0, 1.0), (p.dy / size.height).clamp(0.0, 1.0));
                                  return GestureDetector(
                                    onPanStart: (d) {
                                      final a = _area;
                                      final p = d.localPosition;
                                      Offset? anchor;
                                      if (a != null) {
                                        // 모서리 가까이에서 시작하면 그 모서리를 끌어 크기를 고친다
                                        final corners = [a.topLeft, a.topRight, a.bottomLeft, a.bottomRight];
                                        final opposite = [a.bottomRight, a.bottomLeft, a.topRight, a.topLeft];
                                        for (var i = 0; i < 4; i++) {
                                          final c = Offset(corners[i].dx * size.width, corners[i].dy * size.height);
                                          if ((c - p).distance < 36) anchor = opposite[i];
                                        }
                                      }
                                      setState(() {
                                        _anchor = anchor ?? norm(p);
                                        if (anchor == null) _area = null;
                                      });
                                    },
                                    onPanUpdate: (d) {
                                      final s = _anchor;
                                      if (s == null) return;
                                      setState(() => _area = Rect.fromPoints(s, norm(d.localPosition)));
                                    },
                                    onPanEnd: (_) {
                                      final a = _area;
                                      // 너무 작게 끌린 것은 실수로 보고 예전 영역으로 되돌린다
                                      if (a != null && (a.width < 0.03 || a.height < 0.02)) {
                                        setState(() => _area = widget.part.area);
                                      } else {
                                        widget.part.area = a;
                                      }
                                      _anchor = null;
                                    },
                                    child: CustomPaint(painter: _PagePainter(img, _area), size: size),
                                  );
                                },
                              ),
                            ),
                          ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                '손가락으로 끌어서 그리고, 모서리를 끌어 크기를 고칩니다.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Palette.muted, fontSize: 12.5),
              ),
            ),
            TextButton(
              onPressed: _loading || _finding ? null : () => _propose(true),
              child: const Text('차트 영역 자동으로 다시 잡기', style: TextStyle(decoration: TextDecoration.underline, color: Palette.ink)),
            ),
            Footer(
              children: [
                OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('뒤로')),
                FilledButton(
                  onPressed: _area == null || _loading || _finding ? null : _next,
                  child: Text(_finding ? '격자 찾는 중…' : '다음: 격자 맞추기'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PagePainter extends CustomPainter {
  _PagePainter(this.image, this.area);

  final ui.Image image;
  final Rect? area;

  @override
  void paint(Canvas canvas, Size size) {
    final dst = Offset.zero & size;
    canvas.drawRect(dst, Paint()..color = Colors.white);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      dst,
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.drawRect(
      dst,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = Palette.line,
    );
    final a = area;
    if (a == null) return;
    final r = Rect.fromLTRB(a.left * size.width, a.top * size.height, a.right * size.width, a.bottom * size.height);
    // 영역 밖은 살짝 어둡게
    final shade = Paint()..color = const Color(0x332F3B33);
    canvas.drawRect(Rect.fromLTRB(0, 0, size.width, r.top), shade);
    canvas.drawRect(Rect.fromLTRB(0, r.bottom, size.width, size.height), shade);
    canvas.drawRect(Rect.fromLTRB(0, r.top, r.left, r.bottom), shade);
    canvas.drawRect(Rect.fromLTRB(r.right, r.top, size.width, r.bottom), shade);
    canvas.drawRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Palette.mocha,
    );
    final dot = Paint()..color = Palette.mocha;
    for (final c in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
      canvas.drawCircle(c, 7, Paint()..color = Colors.white);
      canvas.drawCircle(c, 5, dot);
    }
  }

  @override
  bool shouldRepaint(_PagePainter old) => old.image != image || old.area != area;
}

/// 찾은 격자를 보여주고 맨 아래 단 번호를 확인받는다. 돌려주는 값: 맨 아래 단 번호 (닫으면 null)
class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog({required this.found});

  final Detected found;

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  late final TextEditingController _start = TextEditingController(text: '${widget.found.numbers.rowStart}');

  @override
  void dispose() {
    _start.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.found;
    final n = f.numbers;
    final side = n.rtl ? '오른쪽' : '왼쪽';
    // 미리보기: 격자 범위에 여백을 조금 두고 보여준다
    final b = f.bounds;
    final view = Rect.fromLTRB(
      b.left - b.width * 0.01,
      b.top - b.height * 0.02,
      b.right + b.width * 0.01,
      b.bottom + b.height * 0.02,
    ).intersect(f.crop.rect);
    final imgAspect = (view.width / f.crop.rect.width * f.crop.image.width) / (view.height / f.crop.rect.height * f.crop.image.height);
    return AlertDialog(
      backgroundColor: Palette.white,
      insetPadding: const EdgeInsets.all(20),
      title: const Text('격자를 자동으로 맞췄어요', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 200,
              decoration: BoxDecoration(border: Border.all(color: Palette.line), borderRadius: BorderRadius.circular(10)),
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  height: 200,
                  width: 200 * imgAspect,
                  child: CustomPaint(
                    painter: ChartPainter(crop: f.crop, view: view, xs: f.xs, ys: f.ys, showLines: true),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${f.rows}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  const TextSpan(text: '단 × '),
                  TextSpan(text: '${f.cols}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  const TextSpan(text: '코'),
                  TextSpan(
                    text: '  · 코 번호 $side부터 ${n.colStart}~${n.colStart + f.cols - 1}번',
                    style: const TextStyle(fontSize: 12, color: Palette.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: Text(n.read ? '맨 아래 단 번호 (도안에서 읽음)' : '맨 아래 단 번호', style: const TextStyle(fontSize: 14))),
                SizedBox(
                  width: 90,
                  child: TextField(
                    controller: _start,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    decoration: inputDecoration(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              '빨간 선이 칸에 맞는지 봐 주세요. 미리보기는 옆으로 밀어 볼 수 있습니다. 단수나 코수가 다르면 다시 잡기를 누르세요.',
              style: TextStyle(fontSize: 12, color: Palette.muted, height: 1.4),
            ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        Row(
          children: [
            Expanded(child: OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('다시 잡기'))),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: () {
                  final v = int.tryParse(_start.text.trim());
                  Navigator.of(context).pop(v != null && v >= 0 ? v : n.rowStart);
                },
                child: const Text('이대로 쓰기'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
