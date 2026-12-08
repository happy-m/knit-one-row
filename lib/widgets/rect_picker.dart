// 쪽 그림 위에서 사각형 하나를 끌어 고르는 칸 (영역 지정과 같은 손놀림)
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class RectPicker extends StatefulWidget {
  const RectPicker({super.key, required this.image, required this.area, required this.onChanged});

  final ui.Image image;

  /// 쪽 기준 0~1
  final Rect? area;
  final ValueChanged<Rect?> onChanged;

  @override
  State<RectPicker> createState() => _RectPickerState();
}

class _RectPickerState extends State<RectPicker> {
  Offset? _anchor;
  Rect? _before;

  @override
  Widget build(BuildContext context) {
    final img = widget.image;
    return Center(
      child: AspectRatio(
        aspectRatio: img.width / img.height,
        child: LayoutBuilder(
          builder: (context, box) {
            final size = box.biggest;
            Offset norm(Offset p) => Offset((p.dx / size.width).clamp(0.0, 1.0), (p.dy / size.height).clamp(0.0, 1.0));
            return GestureDetector(
              onPanStart: (d) {
                final a = widget.area;
                final p = d.localPosition;
                Offset? anchor;
                if (a != null) {
                  // 가장 가까운 모서리 가까이(20px)에서 시작하면 그 모서리를 끌어 크기를 고친다
                  final corners = [a.topLeft, a.topRight, a.bottomLeft, a.bottomRight];
                  final opposite = [a.bottomRight, a.bottomLeft, a.topRight, a.topLeft];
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
                _before = a;
                _anchor = anchor ?? norm(p);
                if (anchor == null) widget.onChanged(null);
              },
              onPanUpdate: (d) {
                final s = _anchor;
                if (s != null) widget.onChanged(Rect.fromPoints(s, norm(d.localPosition)));
              },
              onPanEnd: (_) {
                final a = widget.area;
                // 너무 작게 끌린 것은 실수로 보고 예전 영역으로 되돌린다
                if (a == null || a.width < 0.03 || a.height < 0.02) widget.onChanged(_before);
                _anchor = null;
              },
              child: CustomPaint(painter: _Painter(img, widget.area), size: size),
            );
          },
        ),
      ),
    );
  }
}

class _Painter extends CustomPainter {
  _Painter(this.image, this.area);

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
  bool shouldRepaint(_Painter old) => old.image != image || old.area != area;
}
