// 차트 그림 위에 격자 선이나 지금 단 띠를 겹쳐 그린다
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../logic/detect.dart';
import '../logic/gridfind.dart';
import '../theme.dart';

class ChartPainter extends CustomPainter {
  ChartPainter({
    required this.crop,
    required this.view,
    required this.blocks,
    this.showLines = false,
    this.band,
    this.bandX,
    this.dim = const [],
    this.zoom = 1,
  });

  /// 흐리게 덮을 자리 (따로 뜰 때 다른 조각들, 쪽 기준)
  final List<Rect> dim;

  /// 지금 단 띠를 칠할 가로 범위들 (뜨는 칸 조각마다, 쪽 기준). null이면 화면 너비 전체
  final List<(double, double)>? bandX;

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
    for (final d in dim) {
      canvas.drawRect(Rect.fromLTRB(x(d.left), y(d.top), x(d.right), y(d.bottom)), Paint()..color = Palette.ground.withValues(alpha: 0.72));
    }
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
      // 단마다 코 수가 다른 차트는 뜨는 칸에만 칠한다 (조각 사이·차트 바깥 빈 칸은 연한 회색)
      final bx = bandX;
      final spans = bx == null || bx.isEmpty ? [(0.0, size.width)] : [for (final (a, b) in bx) (x(a), x(b))];
      if (bx != null && bx.isNotEmpty && blocks.isNotEmpty) {
        final out = Paint()..color = Palette.track.withValues(alpha: 0.6);
        var from = x(blocks.map((b) => b.xs.first).reduce((a, b) => a < b ? a : b));
        final br = x(blocks.map((b) => b.xs.last).reduce((a, b) => a > b ? a : b));
        for (final (l, rr) in spans) {
          if (l > from) canvas.drawRect(Rect.fromLTRB(from, top, l, bot), out);
          from = rr;
        }
        if (from < br) canvas.drawRect(Rect.fromLTRB(from, top, br, bot), out);
      }
      final fill = Paint()..color = Palette.highlight.withValues(alpha: 0.35);
      final line = Paint()
        ..color = Palette.highlightLine
        ..strokeWidth = 2 / zoom;
      for (final (l, rr) in spans) {
        canvas.drawRect(Rect.fromLTRB(l, top, rr, bot), fill);
        canvas.drawLine(Offset(l, top), Offset(rr, top), line);
        canvas.drawLine(Offset(l, bot), Offset(rr, bot), line);
      }
    }
    canvas.restore();
  }

  @override
  // 파트의 진행·메모·핀이 그 자리에서 바뀌므로 늘 다시 그린다 (그리는 양이 적다)
  bool shouldRepaint(ChartPainter old) => true;
}


/// 차트 위 표시들(칸 표시·꼬리표, 반복 꺾쇠, 메모 표시, 핀)을 화면 좌표로 그린다.
/// 확대된 그림 안에 그리면 글자가 아주 작게 그려졌다 커지면서 크기·모양이 확대할 때마다 달라지므로,
/// 확대 바깥(화면)에 늘 같은 크기로 그린다
class ChartMarksPainter extends CustomPainter {
  ChartMarksPainter({
    required this.view,
    required this.aspect,
    required this.matrix,
    this.band,
    this.mark,
    this.markLabel,
    this.repBands = const [],
    this.memoBands = const [],
    this.pins = const [],
    this.rowLabel,
    this.rowArrow = '←',
    this.shapeMarks = const [],
    this.turns = const [],
  });

  /// 늘리거나 줄이는 끝: (선 위치, 오른쪽 끝인지, 줄임인지). 그 끝 바깥에 빨간 삼각형
  final List<(double, bool, bool)> shapeMarks;

  /// 되돌아뜨기에서 뒤집는 곳: (선 위치, 그 오른쪽에 붙이는지). 모카색 '↩ 뒤집기'
  final List<(double, bool)> turns;

  /// 지금 단 꼬리표 글자 ('9단'). null이면 꼬리표를 그리지 않는다
  final String? rowLabel;

  /// 지금 단을 읽는 방향 화살표 (← 또는 →)
  final String rowArrow;

  /// 그림이 보여주는 범위 (쪽 기준 0~1)
  final ui.Rect view;

  /// 그림의 가로/세로 비율 (상자 안에서 가운데에 맞춰 놓인다)
  final double aspect;

  /// 확대·이동 행렬 (TransformationController 값)
  final Matrix4 matrix;

  final (double, double)? band;
  final (double, double)? mark;
  final String? markLabel;
  final List<(double, double)> repBands;
  final List<(double, double)> memoBands;
  final List<(String, double, double)> pins;

  @override
  void paint(Canvas canvas, Size size) {
    // 확대 전 그림의 자리: 상자 가운데에 비율을 지켜 놓인다
    var cw = size.width, ch = size.width / aspect;
    if (ch > size.height) {
      ch = size.height;
      cw = ch * aspect;
    }
    final ox = (size.width - cw) / 2, oy = (size.height - ch) / 2;
    final s = matrix.getMaxScaleOnAxis();
    final tx = matrix.storage[12], ty = matrix.storage[13];
    // 쪽 기준 → 화면
    double x(double v) => (ox + (v - view.left) / view.width * cw) * s + tx;
    double y(double v) => (oy + (v - view.top) / view.height * ch) * s + ty;
    final left = x(view.left), right = x(view.right);
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // 표시한 칸: 빨간 테두리와 위에 번호 꼬리표
    final r = band, mk = mark;
    if (r != null && mk != null) {
      final rect = Rect.fromLTRB(x(mk.$1), y(r.$1), x(mk.$2), y(r.$2));
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(4)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Palette.mark,
      );
      if (markLabel != null) {
        final tp = TextPainter(
          text: TextSpan(text: markLabel, style: const TextStyle(fontFamily: 'Pretendard', fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white, height: 1.2)),
          textDirection: TextDirection.ltr,
        )..layout();
        final h = tp.height + 6;
        var tag = Rect.fromCenter(center: Offset(rect.center.dx, rect.top - 4 - h / 2), width: tp.width + 14, height: h);
        // 핀과 겹치면 꼬리표를 칸 아래로 내린다
        final pinBoxes = [
          for (final (_, px, py) in pins) Rect.fromLTRB(x(px) - 14, y(py) - 36, x(px) + 14, y(py)),
        ];
        if (pinBoxes.any((b) => b.overlaps(tag))) {
          tag = Rect.fromCenter(center: Offset(rect.center.dx, rect.bottom + 4 + h / 2), width: tag.width, height: h);
        }
        canvas.drawRRect(RRect.fromRectAndRadius(tag, const Radius.circular(6)), Paint()..color = Palette.mark);
        tp.paint(canvas, tag.center - Offset(tp.width / 2, tp.height / 2));
      }
    }
    // 구간 반복: 차트 왼쪽 가장자리에 꺾쇠
    for (final (t, b) in repBands) {
      final lx = left + 1;
      canvas.drawPath(
        Path()
          ..moveTo(lx + 6, y(t))
          ..lineTo(lx, y(t))
          ..lineTo(lx, y(b))
          ..lineTo(lx + 6, y(b)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Palette.mocha,
      );
    }
    // 메모가 있는 단: 차트 양 끝에 빨간 연필 표시
    for (final (t, b) in memoBands) {
      final cy = (y(t) + y(b)) / 2;
      const rad = 11.0;
      for (final cx in [left + 4 + rad, right - 4 - rad]) {
        canvas.drawCircle(Offset(cx, cy), rad, Paint()..color = Palette.mark);
        final pen = Paint()
          ..color = Colors.white
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(cx - 3.5, cy + 3.5), Offset(cx + 3.5, cy - 3.5), pen);
        canvas.drawLine(Offset(cx - 5, cy + 5.5), Offset(cx - 1, cy + 5.5), pen..strokeWidth = 1.4);
      }
    }
    // 핀: 뾰족한 끝이 꽂은 자리를 가리킨다
    for (final (k, px, py) in pins) {
      final tip = Offset(x(px), y(py));
      final c = tip + const Offset(0, -21);
      const rr = 13.0;
      Path drop(double rad) => Path()
        ..addOval(Rect.fromCircle(center: c, radius: rad))
        ..moveTo(c.dx - rad * 0.7, c.dy + rad * 0.7)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(c.dx + rad * 0.7, c.dy + rad * 0.7)
        ..close();
      canvas.drawShadow(drop(rr), Colors.black, 2, false);
      canvas.drawPath(drop(rr), Paint()..color = Colors.white);
      canvas.drawPath(drop(rr - 2), Paint()..color = pinColor(k));
      final tp = TextPainter(
        text: TextSpan(text: k, style: TextStyle(fontFamily: 'Pretendard', fontSize: k.length > 1 ? 10 : 13, fontWeight: FontWeight.w800, color: Colors.white)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    }
    // 늘림·줄임 끝: 칸 바깥에 빨간 삼각형 (줄이면 안쪽, 늘리면 바깥쪽을 가리킨다)
    final sb = band;
    if (sb != null) {
      final top = y(sb.$1), bot = y(sb.$2);
      final cy = (top + bot) / 2;
      final h = ((bot - top) * 0.7).clamp(8.0, 14.0);
      final w = h * 0.8;
      for (final (lx, right, inward) in shapeMarks) {
        final ex = x(lx);
        // 삼각형이 놓이는 칸 바깥 자리 (끝 선에서 2px 떨어진 곳)
        final near = right ? ex + 2 : ex - 2, far = right ? ex + 2 + w : ex - 2 - w;
        // 줄임은 끝 선 쪽(안쪽)을, 늘림은 바깥쪽을 뾰족하게
        final tipX = inward ? near : far, baseX = inward ? far : near;
        canvas.drawPath(
          Path()
            ..moveTo(baseX, cy - h / 2)
            ..lineTo(tipX, cy)
            ..lineTo(baseX, cy + h / 2)
            ..close(),
          Paint()..color = Palette.mark,
        );
      }
    }
    // 지금 단 꼬리표: 화면 왼쪽 끝에 붙어 지금 단 높이를 따라간다. 화면 밖이면 위·아래 끝에 ↑/↓
    final rb = band, label = rowLabel;
    if (rb != null && label != null) {
      final t = rowTag(size, y(rb.$1), y(rb.$2), label, rowArrow);
      final path = Path()
        ..moveTo(t.rect.left + 6, t.rect.top)
        ..lineTo(t.rect.right - 9, t.rect.top)
        ..lineTo(t.rect.right, t.rect.center.dy)
        ..lineTo(t.rect.right - 9, t.rect.bottom)
        ..lineTo(t.rect.left + 6, t.rect.bottom)
        ..arcToPoint(Offset(t.rect.left, t.rect.bottom - 6), radius: const Radius.circular(6))
        ..lineTo(t.rect.left, t.rect.top + 6)
        ..arcToPoint(Offset(t.rect.left + 6, t.rect.top), radius: const Radius.circular(6))
        ..close();
      canvas.drawShadow(path, Colors.black, 2, false);
      canvas.drawPath(path, Paint()..color = Palette.mocha);
      final tp = rowTagText(t.text);
      tp.paint(canvas, Offset(t.rect.left + 8, t.rect.center.dy - tp.height / 2));
    }
    // 되돌아뜨기 뒤집는 곳: 끝 칸 옆에 모카색 알약 (꼬리표와 겹치면 꼬리표 오른쪽으로)
    if (sb != null) {
      final cy = (y(sb.$1) + y(sb.$2)) / 2;
      for (final (lx, right) in turns) {
        final tp = TextPainter(
          text: const TextSpan(text: '↩ 뒤집기', style: TextStyle(fontFamily: 'Pretendard', fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white, height: 1.1)),
          textDirection: TextDirection.ltr,
        )..layout();
        final pw = tp.width + 14, ph = tp.height + 6;
        final ex = x(lx);
        var rect = Rect.fromLTWH(right ? ex + 4 : ex - 4 - pw, cy - ph / 2, pw, ph);
        // 지금 단 꼬리표를 가리면 꼬리표 바로 오른쪽으로 비켜 놓는다
        final tag = rb == null || label == null ? null : rowTag(size, y(rb.$1), y(rb.$2), label, rowArrow).rect;
        if (tag != null && rect.overlaps(tag)) rect = rect.translate(tag.right + 4 - rect.left, 0);
        canvas.drawShadow(Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(ph / 2))), Colors.black, 2, false);
        canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(ph / 2)), Paint()..color = Palette.mocha);
        tp.paint(canvas, rect.center - Offset(tp.width / 2, tp.height / 2));
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ChartMarksPainter old) => true;
}

/// 꼬리표 글자 모양
TextPainter rowTagText(String text) => TextPainter(
      text: TextSpan(text: text, style: const TextStyle(fontFamily: 'Pretendard', fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white, height: 1.1)),
      textDirection: TextDirection.ltr,
    )..layout();

/// 지금 단 꼬리표의 자리와 글자. 단이 화면 안이면 그 단 높이에(단보다 살짝 크게),
/// 화면 위·아래로 벗어났으면 그쪽 끝에 붙이고 화살표를 ↑/↓로 바꾼다. offscreen이면 눌러서 그 단으로 갈 수 있다
({Rect rect, String text, bool offscreen}) rowTag(Size size, double top, double bottom, String label, String arrow) {
  const pad = 4.0;
  final above = bottom < 0, below = top > size.height;
  final text = '$label ${above ? '↑' : below ? '↓' : arrow}';
  final tp = rowTagText(text);
  final h = (bottom - top + 6).clamp(tp.height + 8, 44.0);
  final w = tp.width + 8 + 14;
  var cy = (top + bottom) / 2;
  cy = cy.clamp(h / 2 + pad, size.height - h / 2 - pad);
  return (rect: Rect.fromLTWH(pad, cy - h / 2, w, h), text: text, offscreen: above || below);
}
