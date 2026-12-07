// 차트 그림 위에 격자 선이나 지금 단 띠를 겹쳐 그린다
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../model/detect.dart';
import '../theme.dart';

class ChartPainter extends CustomPainter {
  ChartPainter({
    required this.crop,
    required this.view,
    required this.xs,
    required this.ys,
    this.showLines = false,
    this.rowIndex,
    this.zoom = 1,
  });

  /// 그려 둔 그림과 그 그림이 쪽의 어디인지
  final Crop crop;

  /// 화면에 보여줄 범위 (쪽 기준 0~1). 캔버스 전체에 맞춰 그린다
  final ui.Rect view;

  /// 격자 선 (쪽 기준 0~1)
  final List<double> xs;
  final List<double> ys;
  final bool showLines;

  /// 위에서부터 센 줄 번호 (0 = 맨 윗줄). null이면 띠를 그리지 않는다
  final int? rowIndex;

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
      for (final v in xs) {
        canvas.drawLine(Offset(x(v), y(ys.first)), Offset(x(v), y(ys.last)), p);
      }
      for (final v in ys) {
        canvas.drawLine(Offset(x(xs.first), y(v)), Offset(x(xs.last), y(v)), p);
      }
    }
    final r = rowIndex;
    if (r != null && r >= 0 && r + 1 < ys.length) {
      final top = y(ys[r]);
      final bot = y(ys[r + 1]);
      canvas.drawRect(Rect.fromLTRB(0, top, size.width, bot), Paint()..color = Palette.highlight.withValues(alpha: 0.35));
      final line = Paint()
        ..color = Palette.highlightLine
        ..strokeWidth = 2 / zoom;
      canvas.drawLine(Offset(0, top), Offset(size.width, top), line);
      canvas.drawLine(Offset(0, bot), Offset(size.width, bot), line);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ChartPainter old) =>
      old.crop != crop || old.view != view || old.showLines != showLines || old.rowIndex != rowIndex || old.ys != ys || old.zoom != zoom;
}
