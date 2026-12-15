// 모티브·원형 차트 그림 위에 단 고리를 그린다: 맞추기에서는 찍은 경계와 점, 뜨기에서는 다 뜬 안쪽을 흐리게 하고 지금 단에 노란 띠
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../logic/detect.dart';
import '../models/models.dart';
import '../theme.dart';

class RingPainter extends CustomPainter {
  RingPainter({required this.crop, required this.ring, this.zoom = 1, this.now, this.setup = false, this.showCenter = false, this.nextNo});

  final Crop crop;
  final Ring ring;

  /// 화면 확대 정도 (선 굵기와 점 크기를 화면에서 일정하게 하려고)
  final double zoom;

  /// 뜨기 화면: 지금 단. 다 떴으면 전체 단 수 + 1. null이면 띠를 그리지 않는다
  final int? now;

  /// 맞추기 화면: 찍은 경계를 모두 선과 번호 점으로 보인다
  final bool setup;
  final bool showCenter;

  /// 맞추기 화면: 다음에 찍을 단 번호 (가운데에서 오른쪽으로 뻗는 안내선 끝에 보인다)
  final int? nextNo;

  Offset _pt(Size size, double x, double y) => Offset((x - crop.rect.left) / crop.rect.width * size.width, (y - crop.rect.top) / crop.rect.height * size.height);

  /// 거리 r인 고리의 모양 (화면 좌표)
  Path _shape(Size size, double r) {
    final c = _pt(size, ring.cx, ring.cy);
    final rx = r / crop.rect.width * size.width;
    final ry = r * ring.aspect / crop.rect.height * size.height;
    final box = Rect.fromCenter(center: c, width: rx * 2, height: ry * 2);
    return ring.square ? (Path()..addRect(box)) : (Path()..addOval(box));
  }

  /// 경계 i의 점 자리 (가운데에서 오른쪽)
  Offset dotAt(Size size, double r) => _pt(size, ring.cx + r, ring.cy);

  @override
  void paint(Canvas canvas, Size size) {
    paintImage(canvas: canvas, rect: Offset.zero & size, image: crop.image, fit: BoxFit.fill, filterQuality: FilterQuality.medium);
    final k = 1 / zoom;
    final n = now;
    if (n != null && ring.hasRings) {
      if (n > 1) canvas.drawPath(_shape(size, ring.radii[(n - 2).clamp(0, ring.radii.length - 1)]), Paint()..color = Palette.ground.withValues(alpha: 0.72));
      if (n <= ring.radii.length) {
        final (a, b) = ring.bandOf(n);
        final outer = _shape(size, b);
        final band = Path()..fillType = PathFillType.evenOdd;
        band.addPath(outer, Offset.zero);
        if (a > 0) band.addPath(_shape(size, a), Offset.zero);
        canvas.drawPath(band, Paint()..color = Palette.highlight.withValues(alpha: 0.38));
        canvas.drawPath(
          outer,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5 * k
            ..color = Palette.highlightLine,
        );
      }
    }
    if (showCenter) {
      final c = _pt(size, ring.cx, ring.cy);
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * k
        ..color = Palette.mark;
      canvas.drawCircle(c, 8 * k, p);
      canvas.drawLine(c.translate(-13 * k, 0), c.translate(13 * k, 0), p..strokeWidth = 1.4 * k);
      canvas.drawLine(c.translate(0, -13 * k), c.translate(0, 13 * k), p);
    }
    if (!setup) return;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * k
      ..color = Palette.mocha;
    for (final r in ring.radii) {
      canvas.drawPath(_shape(size, r), line);
    }
    for (final (i, r) in ring.radii.indexed) {
      final d = dotAt(size, r);
      canvas.drawCircle(d, 9 * k, Paint()..color = Palette.mocha);
      _text(canvas, '${i + 1}', d, 10 * k, Palette.white);
    }
    final no = nextNo;
    if (no != null) {
      // 다음에 찍을 자리 쪽으로 뻗는 안내선
      final from = ring.radii.isEmpty ? _pt(size, ring.cx, ring.cy) : dotAt(size, ring.radii.last);
      canvas.drawLine(from, Offset(size.width, from.dy), line..strokeWidth = 1 * k);
    }
  }

  void _text(Canvas canvas, String s, Offset center, double size, Color color) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: color, height: 1)),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(RingPainter old) => true;
}
