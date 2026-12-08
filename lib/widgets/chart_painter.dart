// 차트 그림 위에 격자 선이나 지금 단 띠를 겹쳐 그린다
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../model/detect.dart';
import '../model/gridfind.dart';
import '../theme.dart';

class ChartPainter extends CustomPainter {
  ChartPainter({
    required this.crop,
    required this.view,
    required this.blocks,
    this.showLines = false,
    this.band,
    this.zoom = 1,
    this.memoBands = const [],
  });

  /// 메모가 있는 단들의 위·아래 위치. 양 끝에 ✎ 표시
  final List<(double, double)> memoBands;

  /// 그려 둔 그림과 그 그림이 쪽의 어디인지
  final Crop crop;

  /// 화면에 보여줄 범위 (쪽 기준 0~1). 캔버스 전체에 맞춰 그린다
  final ui.Rect view;

  /// 격자 덩어리들 (선 위치는 쪽 기준 0~1)
  final List<GridBlock> blocks;
  final bool showLines;

  /// 지금 단의 위·아래 위치 (쪽 기준 0~1). null이면 띠를 그리지 않는다
  final (double, double)? band;

  /// 화면 확대 배율. 띠의 선 굵기가 확대해도 그대로 보이게 나눠 준다
  final double zoom;

  @override
  void paint(Canvas canvas, Size size) {
    final dst = Offset.zero & size;
    canvas.drawRect(dst, Paint()..color = Colors.white);
    final img = crop.image;
    final src = Rect.fromLTRB(
      (view.left - crop.rect.left) / crop.rect.width * img.width,
      (view.top - crop.rect.top) / crop.rect.height * img.height,
      (view.right - crop.rect.left) / crop.rect.width * img.width,
      (view.bottom - crop.rect.top) / crop.rect.height * img.height,
    );
    canvas.save();
    canvas.clipRect(dst);
    canvas.drawImageRect(img, src, dst, Paint()..filterQuality = FilterQuality.medium);
    double x(double v) => (v - view.left) / view.width * size.width;
    double y(double v) => (v - view.top) / view.height * size.height;
    if (showLines) {
      final p = Paint()
        ..color = Palette.mark.withValues(alpha: 0.8)
        ..strokeWidth = 1.2 / zoom;
      for (final b in blocks) {
        for (final v in b.xs) {
          canvas.drawLine(Offset(x(v), y(b.ys.first)), Offset(x(v), y(b.ys.last)), p);
        }
        for (final v in b.ys) {
          canvas.drawLine(Offset(x(b.xs.first), y(v)), Offset(x(b.xs.last), y(v)), p);
        }
      }
    }
    final r = band;
    if (r != null) {
      final top = y(r.$1);
      final bot = y(r.$2);
      canvas.drawRect(Rect.fromLTRB(0, top, size.width, bot), Paint()..color = Palette.highlight.withValues(alpha: 0.35));
      final line = Paint()
        ..color = Palette.highlightLine
        ..strokeWidth = 2 / zoom;
      canvas.drawLine(Offset(0, top), Offset(size.width, top), line);
      canvas.drawLine(Offset(0, bot), Offset(size.width, bot), line);
    }
    for (final (t, b) in memoBands) {
      final cy = (y(t) + y(b)) / 2;
      final r = 11 / zoom;
      for (final cx in [4 / zoom + r, size.width - 4 / zoom - r]) {
        canvas.drawCircle(Offset(cx, cy), r, Paint()..color = Palette.mark);
        // 흰 연필 표시
        final u = 1 / zoom;
        final pen = Paint()
          ..color = Colors.white
          ..strokeWidth = 2.4 * u
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(cx - 3.5 * u, cy + 3.5 * u), Offset(cx + 3.5 * u, cy - 3.5 * u), pen);
        canvas.drawLine(Offset(cx - 5 * u, cy + 5.5 * u), Offset(cx - 1 * u, cy + 5.5 * u), pen..strokeWidth = 1.4 * u);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ChartPainter old) =>
      old.crop != crop || old.view != view || old.showLines != showLines || old.band != band || old.blocks != blocks || old.zoom != zoom || old.memoBands.length != memoBands.length;
}
