// 뜨기 화면: 차트 위에 지금 단을 띠로 표시하고 다음 단·이전 단으로 옮긴다
import 'package:material_ui/material_ui.dart';

import '../model/detect.dart';
import '../theme.dart';

/// 찾은 격자 범위(여백 14px 포함)의 그림을 그리고, 선이나 지금 단 띠를 겹친다
class GridPainter extends CustomPainter {
  GridPainter(this.found, {this.showLines = false, this.rowIndex});

  final Detected found;
  final bool showLines;

  /// 위에서부터 센 줄 번호 (0 = 맨 윗줄). null이면 띠를 그리지 않는다
  final int? rowIndex;

  static const double margin = 14;

  /// 그림에서 잘라 보여줄 범위 (px)
  static Rect source(Detected f) {
    final g = f.grid;
    return Rect.fromLTRB(
      (g.xs.first - margin).clamp(0.0, f.image.width.toDouble()),
      (g.ys.first - margin).clamp(0.0, f.image.height.toDouble()),
      (g.xs.last + margin).clamp(0.0, f.image.width.toDouble()),
      (g.ys.last + margin).clamp(0.0, f.image.height.toDouble()),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final src = source(found);
    final dst = Offset.zero & size;
    canvas.drawRect(dst, Paint()..color = Colors.white);
    canvas.drawImageRect(found.image, src, dst, Paint()..filterQuality = FilterQuality.medium);
    final sx = size.width / src.width;
    final sy = size.height / src.height;
    double x(double v) => (v - src.left) * sx;
    double y(double v) => (v - src.top) * sy;
    final g = found.grid;
    if (showLines) {
      final p = Paint()
        ..color = Palette.mark.withValues(alpha: 0.75)
        ..strokeWidth = 1;
      for (final v in g.xs) {
        canvas.drawLine(Offset(x(v), y(g.ys.first)), Offset(x(v), y(g.ys.last)), p);
      }
      for (final v in g.ys) {
        canvas.drawLine(Offset(x(g.xs.first), y(v)), Offset(x(g.xs.last), y(v)), p);
      }
    }
    final r = rowIndex;
    if (r != null && r >= 0 && r < g.rows) {
      final top = y(g.ys[r]);
      final bot = y(g.ys[r + 1]);
      canvas.drawRect(Rect.fromLTRB(0, top, size.width, bot), Paint()..color = Palette.highlight.withValues(alpha: 0.35));
      final line = Paint()
        ..color = Palette.highlightLine
        ..strokeWidth = 2;
      canvas.drawLine(Offset(0, top), Offset(size.width, top), line);
      canvas.drawLine(Offset(0, bot), Offset(size.width, bot), line);
    }
  }

  @override
  bool shouldRepaint(GridPainter old) => old.found != found || old.showLines != showLines || old.rowIndex != rowIndex;
}

class KnitScreen extends StatefulWidget {
  const KnitScreen({super.key, required this.found, required this.rowStart, required this.title});

  final Detected found;

  /// 맨 아래 단 번호
  final int rowStart;
  final String title;

  @override
  State<KnitScreen> createState() => _KnitScreenState();
}

class _KnitScreenState extends State<KnitScreen> {
  late int _row = widget.rowStart;
  bool _done = false;
  final _view = TransformationController();

  int get _last => widget.rowStart + widget.found.rows - 1;

  /// 단 번호 → 위에서부터 센 줄 번호
  int get _rowIndex => widget.found.rows - 1 - (_row - widget.rowStart);

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  void _next() {
    setState(() {
      if (_row >= _last) {
        _done = true;
      } else {
        _row++;
      }
    });
  }

  void _prev() {
    setState(() {
      if (_done) {
        _done = false;
      } else if (_row > widget.rowStart) {
        _row--;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.found;
    final src = GridPainter.source(f);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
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
                child: InteractiveViewer(
                  transformationController: _view,
                  minScale: 1,
                  maxScale: 12,
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: src.width / src.height,
                      child: CustomPaint(painter: GridPainter(f, rowIndex: _done ? null : _rowIndex)),
                    ),
                  ),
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
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Palette.white,
                          border: Border.all(color: Palette.ink, width: 1.5),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_done ? '완료' : '지금', style: const TextStyle(fontSize: 12, color: Palette.muted)),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text('$_row', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: Palette.ink)),
                                const SizedBox(width: 4),
                                const Text('단', style: TextStyle(fontWeight: FontWeight.w700)),
                                const SizedBox(width: 8),
                                Text('/ $_last', style: const TextStyle(color: Palette.muted)),
                              ],
                            ),
                            Text(
                              _done ? '마지막 단까지 떴습니다' : '두 손가락으로 확대, 끌어서 이동',
                              style: const TextStyle(fontSize: 12, color: Palette.muted),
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
                          Expanded(
                            child: FilledButton(
                              onPressed: _done ? null : _next,
                              child: Text(_done ? '완료' : '다음 단', style: const TextStyle(fontSize: 18)),
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(onPressed: _prev, child: const Icon(Icons.undo)),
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
