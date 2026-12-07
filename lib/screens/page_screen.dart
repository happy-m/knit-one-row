// 쪽을 고르고 차트 영역을 손가락으로 감싼 뒤 격자를 자동으로 맞춘다
import 'dart:async';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../model/detect.dart';
import '../theme.dart';
import 'knit_screen.dart';

class PageScreen extends StatefulWidget {
  const PageScreen({super.key, required this.doc, required this.name});

  final PdfDocument doc;
  final String name;

  @override
  State<PageScreen> createState() => _PageScreenState();
}

class _PageScreenState extends State<PageScreen> {
  int _index = 0;
  ui.Image? _image;
  bool _loading = true;
  String? _error;
  bool _finding = false;

  /// 사용자가 감싼 영역 (쪽 기준 0~1). 없으면 쪽 전체에서 찾는다
  Rect? _area;
  Offset? _dragStart;

  int get _count => widget.doc.pages.length;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _area = null;
    });
    final want = _index;
    ui.Image? img;
    String? err;
    try {
      img = await renderPage(widget.doc.pages[want]).timeout(const Duration(seconds: 40));
      if (img == null) err = '이 쪽을 그리지 못했습니다.';
    } catch (e) {
      err = '이 쪽을 그리지 못했습니다.\n$e';
    }
    if (!mounted || want != _index) return;
    setState(() {
      _image = img;
      _error = err;
      _loading = false;
    });
  }

  void _go(int d) {
    final n = (_index + d).clamp(0, _count - 1);
    if (n == _index) return;
    _index = n;
    _load();
  }

  Future<void> _find() async {
    setState(() => _finding = true);
    Detected? found;
    try {
      found = await detectGrid(widget.doc.pages[_index], _area ?? const Rect.fromLTWH(0, 0, 1, 1));
    } catch (_) {
      found = null;
    }
    if (!mounted) return;
    setState(() => _finding = false);
    if (found == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('격자를 찾지 못했습니다. 차트를 손가락으로 끌어 감싼 뒤 다시 눌러 주세요.')),
      );
      return;
    }
    final start = await showDialog<int>(context: context, builder: (_) => _ConfirmDialog(found: found!));
    if (start == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => KnitScreen(found: found!, rowStart: start, title: widget.name)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final img = _image;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(onPressed: _index > 0 ? () => _go(-1) : null, icon: const Icon(Icons.chevron_left)),
                Text('${_index + 1} / $_count쪽', style: const TextStyle(fontWeight: FontWeight.w700)),
                IconButton(onPressed: _index < _count - 1 ? () => _go(1) : null, icon: const Icon(Icons.chevron_right)),
              ],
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
                              Offset norm(Offset p) => Offset(
                                    (p.dx / size.width).clamp(0.0, 1.0),
                                    (p.dy / size.height).clamp(0.0, 1.0),
                                  );
                              return GestureDetector(
                                onPanStart: (d) => setState(() {
                                  _dragStart = norm(d.localPosition);
                                  _area = null;
                                }),
                                onPanUpdate: (d) {
                                  final s = _dragStart;
                                  if (s == null) return;
                                  setState(() => _area = Rect.fromPoints(s, norm(d.localPosition)));
                                },
                                onPanEnd: (_) {
                                  final a = _area;
                                  // 너무 작게 끌린 것은 실수로 보고 지운다
                                  if (a != null && (a.width < 0.03 || a.height < 0.02)) setState(() => _area = null);
                                },
                                child: CustomPaint(painter: _PagePainter(img, _area), size: size),
                              );
                            },
                          ),
                        ),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text(
                _area == null ? '차트를 손가락으로 끌어 대충 감싸 주세요. 감싸지 않으면 쪽에서 가장 큰 차트를 찾습니다.' : '감싼 곳에서 격자를 찾습니다. 다시 끌면 새로 잡습니다.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Palette.muted, fontSize: 13),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _loading || _finding ? null : _find,
                  child: Text(_finding ? '격자 찾는 중…' : '격자 자동으로 맞추기'),
                ),
              ),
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
    canvas.drawRect(r, Paint()..color = Palette.mocha.withValues(alpha: 0.12));
    canvas.drawRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Palette.mocha,
    );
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
    final g = f.grid;
    final aspect = (g.xs.last - g.xs.first + 28) / (g.ys.last - g.ys.first + 28);
    return AlertDialog(
      backgroundColor: Palette.white,
      title: const Text('격자를 자동으로 맞췄어요', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 200,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    height: 200,
                    width: 200 * aspect,
                    child: CustomPaint(painter: GridPainter(f, showLines: true)),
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
                Expanded(child: Text(n.read ? '맨 아래 단 번호 (도안에서 읽음)' : '맨 아래 단 번호')),
                SizedBox(
                  width: 90,
                  child: TextField(
                    controller: _start,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              '빨간 선이 칸에 맞는지 봐 주세요. 미리보기는 옆으로 밀어 볼 수 있습니다.',
              style: TextStyle(fontSize: 12, color: Palette.muted),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('다시 잡기')),
        FilledButton(
          onPressed: () {
            final v = int.tryParse(_start.text.trim());
            Navigator.of(context).pop(v != null && v >= 0 ? v : n.rowStart);
          },
          child: const Text('이대로 쓰기'),
        ),
      ],
    );
  }
}
