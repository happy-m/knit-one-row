// 직접 맞추기 화면의 차트 그림: 찍은 두 기준점(A·B)과 그 사이를 나눈 격자선
import 'package:material_ui/material_ui.dart';

import '../../logic/calib.dart';
import '../../logic/detect.dart';
import '../../models/models.dart';
import '../../theme.dart';

const _gl = Color(0xB3D7263D);
const _weak = Color(0x597A6252);
const _guide = Color(0x73D7263D);

class CalPainter extends CustomPainter {
  CalPainter({required this.crop, required this.pair, required this.key2, required this.rows, required this.grid, required this.active, required this.zoom});

  final Crop crop;
  final Pair pair;
  final String key2;

  /// 코 번호 단계에서 흐리게 같이 그릴 단 격자
  final Pair? rows;
  final bool grid;
  final String? active;
  final double zoom;

  @override
  void paint(Canvas canvas, Size size) {
    final r = crop.rect;
    canvas.drawImageRect(
      crop.image,
      Rect.fromLTWH(0, 0, crop.image.width.toDouble(), crop.image.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
    double px(double x) => (x - r.left) / r.width * size.width;
    double py(double y) => (y - r.top) / r.height * size.height;
    final w = 1 / zoom;
    void lines(Pair p, String k, Color c) {
      if (!validPair(p, k)) return;
      final ax = axis(p, k);
      if (ax.count > 600) return;
      final paint = Paint()
        ..color = c
        ..strokeWidth = w;
      for (final g in axisGroups(ax)) {
        for (final v in g) {
          if (k == 'y') {
            canvas.drawLine(Offset(0, py(v)), Offset(size.width, py(v)), paint);
          } else {
            canvas.drawLine(Offset(px(v), 0), Offset(px(v), size.height), paint);
          }
        }
      }
    }

    if (grid) {
      if (rows != null) lines(rows!, 'y', _weak);
      lines(pair, key2, _gl);
    }
    for (final k in ['a', 'b']) {
      final p = k == 'a' ? pair.a : pair.b;
      final v = p.at(key2);
      if (v == null) continue;
      final c = Offset(px(p.x ?? r.left), py(p.y ?? r.top));
      final ghost = active == k;
      final alpha = ghost ? 0.25 : 1.0;
      if (!ghost) {
        final g = Paint()
          ..color = _guide
          ..strokeWidth = 2 * w;
        if (key2 == 'y') {
          canvas.drawLine(Offset(0, c.dy), Offset(size.width, c.dy), g);
        } else {
          canvas.drawLine(Offset(c.dx, 0), Offset(c.dx, size.height), g);
        }
      }
      // 찍은 자리는 가운데가 빈 고리, 글자 표시는 비켜서 그려 번호 칸을 가리지 않는다
      canvas.drawCircle(
        c,
        7 * w,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * w
          ..color = Palette.mark.withValues(alpha: alpha),
      );
      final tag = c + Offset(21 * w, -21 * w);
      canvas.drawCircle(tag, 11 * w, Paint()..color = Palette.mark.withValues(alpha: alpha));
      final tp = TextPainter(
        text: TextSpan(text: k.toUpperCase(), style: TextStyle(fontFamily: 'Mono', fontSize: 12 * w, fontWeight: FontWeight.w700, color: Colors.white.withValues(alpha: alpha))),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, tag - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(CalPainter old) => true;
}

