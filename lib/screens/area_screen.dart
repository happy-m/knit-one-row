// 격자 맞추기 1단계: 차트 영역을 지정하면 격자 선을 찾아 자동으로 맞춘다
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../model/detect.dart';
import '../model/models.dart';
import '../theme.dart';
import '../widgets/chart_painter.dart';
import '../widgets/common.dart';
import '../widgets/zoom.dart';
import 'cal_points_screen.dart';
import 'mode_screen.dart';
import 'part_add_screen.dart';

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
    try {
      final page = (await widget.project.openDoc()).pages[widget.part.page - 1];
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
      g = await detectGrid((await widget.project.openDoc()).pages[widget.part.page - 1], const Rect.fromLTWH(0, 0, 1, 1));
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

  /// 페이지 다시 고르기: 파트 추가 화면을 고치기로 열고, 바뀌면 새 페이지로 다시 그린다
  Future<void> _repick() async {
    final before = widget.part.page;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PartAddScreen(project: widget.project, part: widget.part)),
    );
    if (!mounted || widget.part.page == before) return;
    setState(() {
      _image = null;
      _area = null;
      _loading = true;
    });
    await _load();
  }

  Future<void> _next() async {
    final area = _area;
    if (area == null) return;
    final part = widget.part;
    if (part.area != area) {
      // 영역이 바뀌면 예전 기준점은 다시 잡도록 지운다
      part
        ..calRows = null
        ..calCols = null;
    }
    part.area = area;
    setState(() => _finding = true);
    Detected? found;
    try {
      found = await detectGrid((await widget.project.openDoc()).pages[part.page - 1], area);
    } catch (_) {
      found = null;
    }
    if (!mounted) return;
    setState(() => _finding = false);
    // 격자를 못 찾았거나 확인 창에서 '직접 맞추기'를 고르면 번호 칸 두 곳으로 맞춘다
    final start = found == null
        ? -1
        : await Navigator.of(context).push<int>(
            MaterialPageRoute<int>(fullscreenDialog: true, builder: (_) => _ConfirmDialog(found: found!)),
          );
    if (start == null || !mounted) return;
    if (start < 0) {
      if (found == null) toast(context, '격자 선을 찾지 못했습니다. 번호 칸 두 곳으로 맞춰주세요.');
      Store.touch();
      final ok = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(builder: (_) => CalPointsScreen(project: widget.project, part: part, isRow: true, hint: found)),
      );
      if (ok == true && mounted) {
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(builder: (_) => ModeScreen(project: widget.project, part: part)),
        );
      }
      return;
    }
    final g = found!;
    part
      ..calRows = null
      ..calCols = null
      ..blocks = g.blocks
      ..rowStart = start
      ..colStart = g.numbers.colStart
      ..rtl = g.numbers.rtl
      ..row = start
      ..done = false;
    // 격자가 영역 밖으로 나갔으면 영역을 그만큼 넓힌다
    part.area = area.expandToInclude(g.bounds.inflate(0.004));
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
      appBar: Header(title: '격자 맞추기', sub: '${part.name} · ${part.page}쪽'),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            const Steps(now: 1),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Text(
                '뜰 차트를 감싸 주세요. 자동으로 잡아 둔 영역이 맞으면 그대로 다음을 누르면 됩니다. 위아래로 나뉜 차트는 함께 감싸면 한 파트로 이어집니다.',
                style: TextStyle(fontSize: 15, height: 1.5, color: Palette.ink),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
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
                                        // (가장 가까운 모서리 하나만, 아주 가까울 때만. 그 밖에서 시작하면 새로 그린다)
                                        var best = 20.0;
                                        for (var i = 0; i < 4; i++) {
                                          final c = Offset(corners[i].dx * size.width, corners[i].dy * size.height);
                                          final dist = (c - p).distance;
                                          if (dist < best) {
                                            best = dist;
                                            anchor = opposite[i];
                                          }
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
              padding: EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Text(
                '손가락으로 끌어 새로 감싸거나 모서리의 점을 끌어 고칩니다. 정확히 맞추지 않아도 격자 선을 찾아 칸을 맞춥니다.',
                textAlign: TextAlign.center,
                style: hintStyle,
              ),
            ),
            LinkButton(label: '차트 영역 자동으로 다시 잡기', onTap: _loading || _finding ? null : () => _propose(true)),
            Footer(
              children: [
                OutlinedButton(onPressed: _finding ? null : _repick, child: const Text('페이지 다시 고르기')),
                FilledButton(
                  onPressed: _area == null || _loading || _finding ? null : _next,
                  child: Text(_finding ? '격자 찾는 중…' : '다음: 격자 확인'),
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
    // 웹앱의 .rect: 빨간 2px 테두리, 옅은 빨간 칠, 흰 바탕에 빨간 테두리의 손잡이
    canvas.drawRect(r, Paint()..color = const Color(0x14D7263D));
    canvas.drawRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Palette.mark,
    );
    for (final c in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
      final h = Rect.fromCenter(center: c, width: 16, height: 16);
      canvas.drawOval(h, Paint()..color = Colors.white);
      canvas.drawOval(
        h.deflate(1.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Palette.mark,
      );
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
  final _view = TransformationController();
  bool _lines = true;

  @override
  void dispose() {
    _start.dispose();
    _view.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.found;
    final n = f.numbers;
    final side = n.rtl ? '오른쪽' : '왼쪽';
    // 격자 범위에 여백을 조금 두고 보여준다 (옆의 번호 칸도 보이게)
    final b = f.bounds;
    final view = Rect.fromLTRB(
      b.left - b.width * 0.06,
      b.top - b.height * 0.08,
      b.right + b.width * 0.06,
      b.bottom + b.height * 0.08,
    ).intersect(f.crop.rect);
    final aspect = (view.width / f.crop.rect.width * f.crop.image.width) / (view.height / f.crop.rect.height * f.crop.image.height);
    final muted = const TextStyle(fontSize: 12, color: Palette.muted);
    return Scaffold(
      appBar: Header(title: '격자 확인', sub: '빨간 선이 칸에 맞는지 확대해서 봐 주세요', onBack: () => Navigator.of(context).pop()),
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Steps(now: 2),
            Expanded(
              child: ZoomBox(
                aspect: aspect,
                controller: _view,
                maxScale: 24,
                margin: const EdgeInsets.symmetric(horizontal: 20),
                overlay: [
                  Positioned(
                    left: 8,
                    bottom: 8,
                    child: GestureDetector(
                      onTap: () => setState(() => _lines = !_lines),
                      child: Container(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Palette.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Palette.line),
                        ),
                        child: Text(_lines ? '빨간 선 숨기기' : '빨간 선 보기', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Palette.ink)),
                      ),
                    ),
                  ),
                ],
                child: AnimatedBuilder(
                  animation: _view,
                  builder: (context, _) => CustomPaint(
                    painter: ChartPainter(
                      crop: f.crop,
                      view: view,
                      blocks: f.blocks,
                      showLines: _lines,
                      zoom: _view.value.getMaxScaleOnAxis(),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${f.rows}', style: numStyle(size: 22)),
                    const TextSpan(text: '단 × '),
                    TextSpan(text: '${f.cols}', style: numStyle(size: 22)),
                    const TextSpan(text: '코'),
                    if (f.blocks.length > 1) TextSpan(text: '  · 차트 ${f.blocks.length}개를 이어서', style: muted),
                    TextSpan(text: '  · 코 번호 $side부터 ${n.colStart}~${n.colStart + f.cols - 1}번', style: muted),
                  ],
                ),
                style: const TextStyle(fontSize: 15, color: Palette.ink),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Row(
                children: [
                  Expanded(child: Text(n.read ? '맨 아래 단 번호 (도안에서 읽음)' : '맨 아래 단 번호', style: labelStyle)),
                  SizedBox(
                    width: 96,
                    child: TextField(
                      controller: _start,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      style: inputStyle,
                      decoration: inputDecoration(),
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text('빨간 선이 칸에 맞는지 봐 주세요. 단수나 코수가 다르면 직접 맞추기를 누르세요.', style: hintStyle),
            ),
            Footer(
              children: [
                OutlinedButton(onPressed: () => Navigator.of(context).pop(-1), child: const Text('직접 맞추기')),
                FilledButton(
                  onPressed: () {
                    final v = int.tryParse(_start.text.trim());
                    Navigator.of(context).pop(v != null && v >= 0 ? v : n.rowStart);
                  },
                  child: const Text('이대로 쓰기'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
