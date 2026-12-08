// 테스트용 파트: 격자를 숫자로 바로 만든다 (PDF 없이)
import 'package:knit_one_row/models/models.dart';

/// 칸 높이가 같은 격자 한 덩어리 (위쪽 top ~ 아래쪽 bottom, rows단 × cols코)
GridBlock block(int rows, {int cols = 4, double top = 0, double bottom = 1}) => GridBlock(
      [for (var i = 0; i <= cols; i++) i / cols],
      [for (var i = 0; i <= rows; i++) top + (bottom - top) * i / rows],
    );

/// rows단짜리 평면 파트 (한 쪽)
Part flatPart({int rows = 10, int rowStart = 1, bool firstRightSide = true}) {
  final p = Part(id: 'p1', name: '뒷판', kind: PartKind.chart, pages: [1])
    ..round = false
    ..firstRightSide = firstRightSide;
  p.segs[0]
    ..blocks = [block(rows)]
    ..rowStart = rowStart;
  p.resetProgress();
  return p;
}

/// 단 번호 차례대로 다음 단을 n번 누른 뒤의 단들
List<int> walk(Part p, int n, StepFn next) => [for (var i = 0; i < n; i++) (next(p), p.row).$2];

typedef StepFn = Object? Function(Part p);
