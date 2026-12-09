// 뜨기 화면의 차트: 확대·이동, 지금 단 띠·조각 흐림, 표시들(칸·핀·메모·꼬리표·늘림줄임·뒤집기), 탭과 길게 누르기
import 'package:material_ui/material_ui.dart';

import '../../logic/chart/pieces.dart';
import '../../logic/chart/row_guide.dart';
import '../../logic/detect.dart';
import '../../logic/progress.dart';
import '../../models/models.dart';
import '../../widgets/chart_painter.dart';
import '../../widgets/zoom.dart';

/// 단(쪽 기준 위·아래)의 화면 y 위치. ChartMarksPainter와 같은 계산
(double, double) screenYs(Crop crop, Size size, (double, double) band, Matrix4 m) {
  final aspect = crop.image.width / crop.image.height;
  var ch = size.width / aspect;
  if (ch > size.height) ch = size.height;
  final oy = (size.height - ch) / 2;
  final s = m.getMaxScaleOnAxis();
  final ty = m.storage[13];
  double y(double v) => (oy + (v - crop.rect.top) / crop.rect.height * ch) * s + ty;
  return (y(band.$1), y(band.$2));
}

class KnitChartView extends StatelessWidget {
  const KnitChartView({
    super.key,
    required this.crop,
    required this.part,
    required this.seg,
    required this.segIndex,
    required this.view,
    required this.onLayout,
    required this.onTap,
    required this.onLongPress,
    required this.onFollow,
  });

  final Crop crop;
  final Part part;

  /// 보고 있는 구간과 그 번호
  final Seg seg;
  final int segIndex;
  final TransformationController view;

  /// 차트 창 크기가 정해질 때마다 (테두리와 바깥 여백을 뺀 크기)
  final ValueChanged<Size> onLayout;

  /// 쪽 기준 위치로 알린다
  final void Function(double x, double y) onTap, onLongPress;

  /// 화면 밖 꼬리표를 눌렀을 때 (지금 단으로 가기)
  final VoidCallback onFollow;

  @override
  Widget build(BuildContext context) {
    final p = part, sg = seg;
    return LayoutBuilder(
      builder: (context, box) {
        // 테두리 1px과 바깥 여백(좌우 12)을 뺀 창 크기
        onLayout(Size(box.maxWidth - 24 - 2, box.maxHeight - 12 - 2));
        return ZoomBox(
          aspect: crop.image.width / crop.image.height,
          controller: view,
          maxScale: 14,
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          // 칸 표시·핀·메모 표시는 확대 바깥에서 늘 같은 크기로 그린다
          overlay: [
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: view,
                  builder: (context, _) => CustomPaint(
                    painter: ChartMarksPainter(
                      view: crop.rect,
                      aspect: crop.image.width / crop.image.height,
                      matrix: view.value,
                      band: p.bandIn(sg),
                      mark: p.markSpanIn(sg),
                      markLabel: p.mark == null ? null : '${p.mark}번 칸',
                      repBands: p.repBandsIn(sg),
                      memoBands: p.memoBandsIn(sg),
                      pins: [
                        for (final e in p.pins.entries)
                          if (e.value.seg == segIndex) (e.key, e.value.x, e.value.y),
                      ],
                      rowLabel: p.done ? null : '${p.row}단',
                      rowArrow: (p.round ?? false) || p.rightSideNow ? '←' : '→',
                      shapeMarks: p.shapeMarksIn(sg),
                      turns: p.turnsIn(sg),
                    ),
                  ),
                ),
              ),
            ),
            // 지금 단이 화면 밖이면 위·아래 끝의 꼬리표를 눌러 그 단으로 간다
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, box) => AnimatedBuilder(
                  animation: view,
                  builder: (context, _) {
                    final b = p.bandIn(sg);
                    if (b == null || p.done) return const SizedBox.shrink();
                    final ys = screenYs(crop, box.biggest, b, view.value);
                    final t = rowTag(box.biggest, ys.$1, ys.$2, '${p.row}단', '←');
                    if (!t.offscreen) return const SizedBox.shrink();
                    return Stack(children: [
                      Positioned.fromRect(
                        rect: t.rect.inflate(6),
                        child: Semantics(
                          button: true,
                          label: '지금 단으로 가기',
                          child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onFollow),
                        ),
                      ),
                    ]);
                  },
                ),
              ),
            ),
          ],
          child: LayoutBuilder(
            builder: (context, cb) {
              // 화면 위치 → 쪽 기준 위치
              Offset norm(Offset o) => Offset(
                    crop.rect.left + o.dx / cb.maxWidth * crop.rect.width,
                    crop.rect.top + o.dy / cb.maxHeight * crop.rect.height,
                  );
              return GestureDetector(
                onTapUp: (d) {
                  final n = norm(d.localPosition);
                  onTap(n.dx, n.dy);
                },
                onLongPressStart: (d) {
                  final n = norm(d.localPosition);
                  onLongPress(n.dx, n.dy);
                },
                child: AnimatedBuilder(
                  animation: view,
                  builder: (context, _) => CustomPaint(
                    size: cb.biggest,
                    painter: ChartPainter(
                      crop: crop,
                      view: crop.rect,
                      blocks: sg.blocks!,
                      band: p.bandIn(sg),
                      bandX: p.bandXIn(sg),
                      dim: p.dimIn(sg),
                      zoom: view.value.getMaxScaleOnAxis(),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
