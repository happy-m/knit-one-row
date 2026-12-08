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
    this.mark,
    this.markLabel,
    this.repBands = const [],
    this.pins = const [],
  });

  /// 지금 단에서 표시한 칸의 왼쪽·오른쪽 (쪽 기준)
  final (double, double)? mark;
  final String? markLabel;

  /// 구간 반복의 위·아래 (왼쪽 가장자리에 꺾쇠)
  final List<(double, double)> repBands;

  /// 핀: 종류, x, y (쪽 기준)
  final List<(String, double, double)> pins;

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
    final u = 1 / zoom;
    // 표시한 칸: 빨간 테두리와 위에 번호 꼬리표
    final mk = mark;
    if (r != null && mk != null) {
      final rect = Rect.fromLTRB(x(mk.$1), y(r.$1), x(mk.$2), y(r.$2));
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(4 * u)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * u
          ..color = Palette.mark,
      );
      if (markLabel != null) {
        final tp = TextPainter(
          text: TextSpan(text: markLabel, style: TextStyle(fontFamily: 'Pretendard', fontSize: 13 * u, fontWeight: FontWeight.w700, color: Colors.white)),
          textDirection: TextDirection.ltr,
        )..layout();
        final tag = Rect.fromCenter(center: Offset(rect.center.dx, rect.top - 4 * u - (tp.height + 4 * u) / 2), width: tp.width + 12 * u, height: tp.height + 4 * u);
        canvas.drawRRect(RRect.fromRectAndRadius(tag, Radius.circular(6 * u)), Paint()..color = Palette.mark);
        tp.paint(canvas, tag.center - Offset(tp.width / 2, tp.height / 2));
      }
    }
    // 구간 반복: 왼쪽 가장자리에 꺾쇠
    for (final (t, b) in repBands) {
      final path = Path()
        ..moveTo(7 * u, y(t))
        ..lineTo(1 * u, y(t))
        ..lineTo(1 * u, y(b))
        ..lineTo(7 * u, y(b));
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * u
          ..color = Palette.mocha,
      );
    }
    for (final (t, b) in memoBands) {
      final cy = (y(t) + y(b)) / 2;
      final r = 11 / zoom;
      for (final cx in [4 / zoom + r, size.width - 4 / zoom - r]) {
        canvas.drawCircle(Offset(cx, cy), r, Paint()..color = Palette.mark);
        // 흰 연필 표시
        final pen = Paint()
          ..color = Colors.white
          ..strokeWidth = 2.4 * u
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(cx - 3.5 * u, cy + 3.5 * u), Offset(cx + 3.5 * u, cy - 3.5 * u), pen);
        canvas.drawLine(Offset(cx - 5 * u, cy + 5.5 * u), Offset(cx - 1 * u, cy + 5.5 * u), pen..strokeWidth = 1.4 * u);
      }
    }
    // 핀: 뾰족한 끝이 꽂은 자리를 가리킨다
    for (final (k, px, py) in pins) {
      final tip = Offset(x(px), y(py));
      final color = switch (k) { 'S' => const Color(0xFF3E7CB1), 'E' => Palette.mark, _ => const Color(0xFF5E8C61) };
      final c = tip + Offset(0, -21 * u);
      final rr = 13 * u;
      final drop = Path()
        ..addOval(Rect.fromCircle(center: c, radius: rr))
        ..moveTo(c.dx - rr * 0.7, c.dy + rr * 0.7)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(c.dx + rr * 0.7, c.dy + rr * 0.7)
        ..close();
      canvas.drawShadow(drop, Colors.black, 2 * u, false);
      canvas.drawPath(drop, Paint()..color = Colors.white);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale((rr - 2 * u) / rr);
      canvas.translate(-c.dx, -c.dy);
      canvas.drawPath(drop, Paint()..color = color);
      canvas.restore();
      final tp = TextPainter(
        text: TextSpan(text: k, style: TextStyle(fontFamily: 'Pretendard', fontSize: (k.length > 1 ? 10 : 13) * u, fontWeight: FontWeight.w800, color: Colors.white)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ChartPainter old) =>
      old.crop != crop || old.view != view || old.showLines != showLines || old.band != band || old.blocks != blocks || old.zoom != zoom || old.memoBands.length != memoBands.length || old.mark != mark || old.repBands.length != repBands.length || old.pins.length != pins.length || true;
}
