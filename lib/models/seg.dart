// 구간: 파트의 차트 한 장(한 쪽)과 그 격자. 차트가 여러 쪽에 걸친 파트는 구간이 여러 개다 (웹앱의 part.segs)
import 'dart:ui' show Rect;

import 'grid.dart';
import 'ring.dart';

class Seg {
  Seg(this.page);

  /// 차트가 있는 쪽 (1부터)
  int page;

  /// 사용자가 잡은 차트 영역 (쪽 기준 0~1)
  Rect? area;

  /// 격자 덩어리들, 위에서 아래로 (선 위치는 쪽 기준 0~1). 위아래로 떨어진 차트를 함께 감싸면 여러 개
  List<GridBlock>? blocks;

  /// 모티브·원형 차트의 단 고리 (그 밖의 도안은 null)
  Ring? ring;

  /// 직접 맞추기에서 찍은 기준점 (단: 세로, 코: 가로). 자동으로 맞췄으면 null
  Pair? calRows, calCols;

  /// 단마다 실제로 뜨는 칸 (위에서부터 센 줄 순서, 그 줄 덩어리의 왼쪽부터 센 칸 구간들).
  /// null이면 줄 전체가 뜨는 칸 (못 찾았거나 아직 안 찾음)
  List<List<(int, int)>>? cells;

  /// 뜨는 칸 찾는 방법의 판 (2: 칸 위·아래 가로선으로 판단, 3: 되돌아뜨기 기호 글자도 찾음,
  /// 4: 위·아래 단과 이어지지 않는 숫자 칸 등을 뺌,
  /// 5: 줄 끝의 회색 '코 없음' 칸을 뺌)
  static const cellsVersion = 5;

  /// 차트 안에 되돌아뜨기 기호 글자(ds, w&t, 경사뜨기 등)가 있는지. 있을 때만 '뒤집기' 표시를 한다
  bool shortMarks = false;

  /// 뜨는 칸을 찾아 봤는지 (못 찾아서 cells가 null인 것과 아직 안 찾은 것을 가른다)
  bool cellsChecked = false;

  /// 맨 아래 단 번호, 코 번호가 시작하는 값과 방향 (도안에 인쇄된 번호. 화면의 코 번호는 단마다 따로 센다)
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
    ring = null;
    blocks = null;
    cells = null;
    cellsChecked = false;
    shortMarks = false;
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

  // ---- 단마다 센 코 번호 ----

  /// 그 단이 있는 덩어리와, 위에서부터 센 줄 번호
  (GridBlock, int) _lineOf(int row) {
    final i = (rows - 1 - (row - rowStart)).clamp(0, rows - 1);
    var k = i;
    for (final b in blocks!) {
      if (k < b.rows) return (b, i);
      k -= b.rows;
    }
    return (blocks!.last, i);
  }

  /// 그 단에서 뜨는 칸들 (덩어리 왼쪽부터 센 칸 번호, 왼쪽부터 차례로)
  List<int> insideCells(int row, {List<(int, int)>? runs}) {
    final (b, i) = _lineOf(row);
    final c = runs ?? (cells == null || i >= cells!.length ? null : cells![i]);
    if (c == null) return [for (var j = 0; j < b.cols; j++) j];
    return [
      for (final (l, r) in c)
        for (var j = l; j <= r && j < b.cols; j++) j,
    ];
  }

  /// 그 단에서 뜨는 칸 구간들 (왼쪽부터). 칸을 모르면 줄 전체 한 구간
  List<(int, int)> runsIn(int row) {
    final (b, i) = _lineOf(row);
    final c = cells;
    if (c == null || i >= c.length) return [(0, b.cols - 1)];
    return [
      for (final (l, r) in c[i])
        if (l < b.cols) (l, r < b.cols ? r : b.cols - 1),
    ];
  }

  /// 그 단 칸 j의 왼쪽 선 위치 (j = cols면 마지막 오른쪽 선)
  double lineX(int row, int j) {
    final (b, _) = _lineOf(row);
    return b.xs[j.clamp(0, b.cols)];
  }

  /// 그 단에서 칸 j를 뜨는지
  bool knitsCell(int row, int j) => runsIn(row).any((r) => j >= r.$1 && j <= r.$2);

  /// 그 단이 같은 덩어리에 있는지 (칸 번호를 견줄 수 있는지)
  bool sameBlock(int a, int b) => identical(_lineOf(a).$1, _lineOf(b).$1);

  /// 그 단의 코 수
  int stitchesIn(int row) => insideCells(row).length;

  /// 단마다 코 수가 다른 차트인지
  bool get stitchesVary {
    if (cells == null || !hasGrid) return false;
    final n = {for (var r = firstRow; r <= lastRow; r++) stitchesIn(r)};
    return n.length > 1;
  }

  /// 가장 많은 단의 코 수
  int get maxStitches {
    if (!hasGrid) return 0;
    var m = 0;
    for (var r = firstRow; r <= lastRow; r++) {
      final n = stitchesIn(r);
      if (n > m) m = n;
    }
    return m;
  }

  /// 칸 위치 → 그 단의 코 번호. 뜨기 시작하는 쪽 끝이 1번 (fromRight면 오른쪽 끝). 뜨지 않는 칸이면 null
  int? stitchAt(int row, double x, {required bool fromRight, List<(int, int)>? runs}) {
    final (b, _) = _lineOf(row);
    var j = 0;
    var bd = double.infinity;
    for (var k = 0; k < b.cols; k++) {
      final d = ((b.xs[k] + b.xs[k + 1]) / 2 - x).abs();
      if (d < bd) {
        bd = d;
        j = k;
      }
    }
    final inside = insideCells(row, runs: runs);
    final at = inside.indexOf(j);
    if (at < 0) return null;
    return fromRight ? inside.length - at : at + 1;
  }

  /// 그 단의 n번 코 칸의 왼쪽·오른쪽 위치
  (double, double)? stitchSpan(int row, int n, {required bool fromRight, List<(int, int)>? runs}) {
    final inside = insideCells(row, runs: runs);
    if (n < 1 || n > inside.length) return null;
    final j = inside[fromRight ? inside.length - n : n - 1];
    final (b, _) = _lineOf(row);
    return (b.xs[j], b.xs[j + 1]);
  }

  /// 코 칸들 (가장 넓은 덩어리 기준): 도안에 인쇄된 번호와 왼쪽·오른쪽 위치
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
        if (ring != null) 'ring': ring!.toJson(),
        if (blocks != null) 'blocks': [for (final b in blocks!) {'xs': b.xs, 'ys': b.ys}],
        if (calRows != null) 'calRows': calRows!.toJson(),
        if (calCols != null) 'calCols': calCols!.toJson(),
        'rowStart': rowStart,
        'colStart': colStart,
        'rtl': rtl,
        if (cells != null) 'cells': [for (final line in cells!) [for (final (l, r) in line) ...[l, r]]],
        // 찾는 방법을 바꾸면 숫자를 올려 예전 결과를 다시 찾게 한다
        if (cellsChecked) 'cellsChecked': cellsVersion,
        if (shortMarks) 'shortMarks': true,
      };

  static Seg fromJson(Map j) {
    List<double> nums(Object? v) => [for (final x in v! as List) (x as num).toDouble()];
    final a = j['area'] == null ? null : nums(j['area']);
    return Seg((j['page'] as num).toInt())
      ..area = a == null ? null : Rect.fromLTRB(a[0], a[1], a[2], a[3])
      ..ring = Ring.fromJson(j['ring'])
      ..blocks = j['blocks'] == null ? null : [for (final b in j['blocks'] as List) GridBlock(nums((b as Map)['xs']), nums(b['ys']))]
      ..calRows = j['calRows'] == null ? null : Pair.fromJson(j['calRows'] as Map)
      ..calCols = j['calCols'] == null ? null : Pair.fromJson(j['calCols'] as Map)
      ..rowStart = (j['rowStart'] as num?)?.toInt() ?? 1
      ..colStart = (j['colStart'] as num?)?.toInt() ?? 1
      ..rtl = j['rtl'] as bool? ?? true
      ..cells = j['cells'] == null || j['cellsChecked'] != cellsVersion
          ? null
          : [
              for (final line in j['cells'] as List)
                [
                  for (var k = 0; k + 1 < (line as List).length; k += 2) ((line[k] as num).toInt(), (line[k + 1] as num).toInt()),
                ],
            ]
      ..cellsChecked = j['cellsChecked'] == cellsVersion
      ..shortMarks = j['cellsChecked'] == cellsVersion && j['shortMarks'] == true;
  }
}
