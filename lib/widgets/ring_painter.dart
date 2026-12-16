// 모티브·원형 차트 그림 위에 단 고리를 그린다: 맞추기에서는 찍은 경계와 점, 뜨기에서는 다 뜬 안쪽을 흐리게 하고 지금 단에 노란 띠
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../logic/detect.dart';
import '../models/models.dart';
import '../theme.dart';

class RingPainter extends CustomPainter {
  RingPainter({required this.crop, required this.ring, this.zoom = 1, this.now, this.setup = false, this.showCenter = false, this.nextNo});

  /// 시작 고리에서 '시작' 손잡이 가운데까지의 거리 (화면 px)
  static const startGrip = 24.0;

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
    if (ring.start > 0) {
      // 시작 고리: 점선, 왼쪽에 '시작' 손잡이
      canvas.drawPath(_dashed(_shape(size, ring.start), 5 * k, 3.5 * k), line);
      final at = _pt(size, ring.cx - ring.start, ring.cy);
      final grip = at.translate(-startGrip * k, 0);
      canvas.drawLine(at, grip, line..strokeWidth = 1.4 * k);
      final pill = RRect.fromRectAndRadius(Rect.fromCenter(center: grip, width: 36 * k, height: 22 * k), Radius.circular(11 * k));
      canvas.drawRRect(pill, Paint()..color = Palette.white);
      canvas.drawRRect(pill, line);
      _text(canvas, '시작', grip, 11 * k, Palette.mocha);
      line.strokeWidth = 1.8 * k;
    }
    // 경계마다 작은 점. 번호는 점 사이가 좁으면 5단마다와 마지막 단에만, 넓으면(확대하면) 모두
    final dots = [for (final r in ring.radii) dotAt(size, r)];
    var tight = false;
    for (var i = 1; i < dots.length; i++) {
      if ((dots[i].dx - dots[i - 1].dx) * zoom < 20) tight = true;
    }
    final last = dots.length - 1;
    for (final (i, d) in dots.indexed) {
      // 마지막 단 번호와 겹치는 5단째 번호는 뺀다
      final label = !tight || i == last || ((i + 1) % 5 == 0 && (dots[last].dx - d.dx) * zoom >= 20);
      canvas.drawCircle(d, (label ? 4.5 : 3.8) * k, Paint()..color = label ? Palette.mocha : Palette.white);
      canvas.drawCircle(d, (label ? 4.5 : 3.8) * k, line..strokeWidth = 1.5 * k);
      if (label) _text(canvas, '${i + 1}', d.translate(0, 14 * k), 12 * k, Palette.mocha, halo: true);
    }
    line.strokeWidth = 1.8 * k;
    final no = nextNo;
    if (no != null) {
      // 다음에 찍을 자리 쪽으로 뻗는 안내선
      final from = ring.radii.isEmpty ? _pt(size, ring.cx, ring.cy) : dotAt(size, ring.radii.last);
      canvas.drawLine(from, Offset(size.width, from.dy), line..strokeWidth = 1 * k);
    }
  }

  /// halo: 도안 선 위에서도 읽히게 글자 둘레를 희게
  void _text(Canvas canvas, String s, Offset center, double size, Color color, {bool halo = false}) {
    TextPainter make(TextStyle style) => TextPainter(text: TextSpan(text: s, style: style), textDirection: ui.TextDirection.ltr)..layout();
    final base = TextStyle(fontFamily: 'Pretendard', fontSize: size, fontWeight: FontWeight.w800, height: 1);
    final tp = make(base.copyWith(color: color));
    final at = center - Offset(tp.width / 2, tp.height / 2);
    if (halo) {
      make(base.copyWith(
        foreground: Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = size * 0.3
          ..strokeJoin = StrokeJoin.round
          ..color = Palette.white,
      )).paint(canvas, at);
    }
    tp.paint(canvas, at);
  }

  /// 선을 점선으로
  Path _dashed(Path src, double on, double off) {
    final out = Path();
    for (final m in src.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += on + off) {
        out.addPath(m.extractPath(d, math.min(d + on, m.length)), Offset.zero);
      }
    }
    return out;
  }

  @override
  bool shouldRepaint(RingPainter old) => true;
}
