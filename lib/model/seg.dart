// 구간: 파트의 차트 한 장(한 쪽)과 그 격자. 차트가 여러 쪽에 걸친 파트는 구간이 여러 개다 (웹앱의 part.segs)
import 'dart:ui' show Rect;

import 'calib.dart';
import 'detect.dart' show boundsOf;
import 'gridfind.dart';

class Seg {
  Seg(this.page);

  /// 차트가 있는 쪽 (1부터)
  int page;

  /// 사용자가 잡은 차트 영역 (쪽 기준 0~1)
  Rect? area;

  /// 격자 덩어리들, 위에서 아래로 (선 위치는 쪽 기준 0~1). 위아래로 떨어진 차트를 함께 감싸면 여러 개
  List<GridBlock>? blocks;

  /// 직접 맞추기에서 찍은 기준점 (단: 세로, 코: 가로). 자동으로 맞췄으면 null
  Pair? calRows, calCols;

  /// 맨 아래 단 번호, 코 번호가 시작하는 값과 방향
  int rowStart = 1;
  int colStart = 1;
  bool rtl = true;

  bool get hasGrid => blocks != null && blocks!.isNotEmpty;
  int get rows => hasGrid ? blocks!.fold(0, (a, b) => a + b.rows) : 0;
  int get cols => hasGrid ? blocks!.fold(0, (a, b) => b.cols > a ? b.cols : a) : 0;
  int get firstRow => rowStart;
  int get lastRow => rowStart + rows - 1;
  bool contains(int row) => hasGrid && row >= firstRow && row <= lastRow;
  Rect get bounds => boundsOf(blocks!);

  /// 격자를 지운다 (쪽이나 형태가 바뀌었을 때)
  void clearGrid() {
    area = null;
    blocks = null;
    calRows = null;
    calCols = null;
  }

  /// 단 번호 → 그 단의 위·아래 위치 (쪽 기준 0~1). 범위를 벗어나면 가장 가까운 단
  (double, double) bandOf(int row) {
    var i = (rows - 1 - (row - rowStart)).clamp(0, rows - 1); // 위에서부터 센 줄 번호
    for (final b in blocks!) {
      if (i < b.rows) return (b.ys[i], b.ys[i + 1]);
      i -= b.rows;
    }
    final last = blocks!.last;
    return (last.ys[last.rows - 1], last.ys[last.rows]);
  }

  /// 단 번호 → 그 단 가운데 y
  double rowCenter(int row) {
    final (t, b) = bandOf(row);
    return (t + b) / 2;
  }

  /// 쪽 기준 y → 가장 가까운 단 번호
  int rowAtY(double y) {
    var best = firstRow;
    var bd = double.infinity;
    var i = 0;
    for (final b in blocks!) {
      for (var k = 0; k < b.rows; k++, i++) {
        final d = ((b.ys[k] + b.ys[k + 1]) / 2 - y).abs();
        if (d < bd) {
          bd = d;
          best = rowStart + rows - 1 - i;
        }
      }
    }
    return best;
  }

  /// 코 칸들 (가장 넓은 덩어리 기준): 번호와 왼쪽·오른쪽 위치
  List<(int, double, double)> get colCells {
    final bl = blocks!.reduce((a, b) => a.cols >= b.cols ? a : b);
    return [
      for (var j = 0; j < bl.cols; j++) (rtl ? colStart + bl.cols - 1 - j : colStart + j, bl.xs[j], bl.xs[j + 1]),
    ];
  }

  int colAtX(double x) {
    final cs = colCells;
    var best = cs.first;
    for (final c in cs) {
      if (((c.$2 + c.$3) / 2 - x).abs() < ((best.$2 + best.$3) / 2 - x).abs()) best = c;
    }
    return best.$1;
  }

  (double, double)? colSpan(int n) {
    for (final c in colCells) {
      if (c.$1 == n) return (c.$2, c.$3);
    }
    return null;
  }

  Map<String, Object?> toJson() => {
        'page': page,
        if (area != null) 'area': [area!.left, area!.top, area!.right, area!.bottom],
        if (blocks != null) 'blocks': [for (final b in blocks!) {'xs': b.xs, 'ys': b.ys}],
        if (calRows != null) 'calRows': calRows!.toJson(),
        if (calCols != null) 'calCols': calCols!.toJson(),
        'rowStart': rowStart,
        'colStart': colStart,
        'rtl': rtl,
      };

  static Seg fromJson(Map j) {
    List<double> nums(Object? v) => [for (final x in v! as List) (x as num).toDouble()];
    final a = j['area'] == null ? null : nums(j['area']);
    return Seg((j['page'] as num).toInt())
      ..area = a == null ? null : Rect.fromLTRB(a[0], a[1], a[2], a[3])
      ..blocks = j['blocks'] == null ? null : [for (final b in j['blocks'] as List) GridBlock(nums((b as Map)['xs']), nums(b['ys']))]
      ..calRows = j['calRows'] == null ? null : Pair.fromJson(j['calRows'] as Map)
      ..calCols = j['calCols'] == null ? null : Pair.fromJson(j['calCols'] as Map)
      ..rowStart = (j['rowStart'] as num?)?.toInt() ?? 1
      ..colStart = (j['colStart'] as num?)?.toInt() ?? 1
      ..rtl = j['rtl'] as bool? ?? true;
  }
}
