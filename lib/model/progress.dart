// 뜨는 진행과 반복 계산: 다음 단·이전 단, 구간 반복, 전체 반복 (웹앱 model/progress.js)
import 'part.dart';

enum StepResult { next, range, repeat, finished }

extension Progress on Part {
  RepRange? rangeAt(int r) {
    for (final g in ranges) {
      if (r >= g.from && r <= g.to) return g;
    }
    return null;
  }

  int iterOf(RepRange g) => (rr[g.id] ?? 1) < 1 ? 1 : (rr[g.id] ?? 1);

  /// 지금 단이 들어 있는 구간 반복과 회차
  (RepRange, int)? get activeRange {
    final g = rangeAt(row);
    return g == null ? null : (g, iterOf(g));
  }

  bool get hasReps => ranges.isNotEmpty || whole != null;

  /// 차트를 한 번 다 뜨는 데 드는 단 수 (횟수 미정 구간은 1번으로 센다)
  int get passLength => lastRow - firstRow + 1 + ranges.fold(0, (n, g) => n + ((g.times ?? 1) - 1) * (g.to - g.from + 1));

  /// 처음부터 센 순번 (0부터). 반복해서 뜬 단도 모두 센다
  int get knitIndex {
    var n = row - firstRow;
    for (final g in ranges) {
      if (g.from > row) continue;
      final it = row > g.to ? [iterOf(g), g.times ?? 1].reduce((a, b) => a > b ? a : b) : iterOf(g);
      n += (it - 1) * (g.to - g.from + 1);
    }
    if (whole != null) n += (rep - 1) * passLength;
    return n;
  }

  /// 전체 진행률 0~1 (횟수 미정이면 차트 한 번 기준)
  double get progressFrac {
    if (done) return 1;
    final w = whole;
    final total = passLength * ((w?.times) ?? 1);
    final save = rep;
    if (w != null && w.times == null) rep = 1;
    final idx = knitIndex;
    rep = save;
    return (idx / total).clamp(0.0, 1.0);
  }

  StepResult nextRow() {
    if (done) return StepResult.finished;
    mark = null;
    final g = rangeAt(row);
    if (g != null && row == g.to) {
      final it = iterOf(g);
      if (g.times == null || it < g.times!) {
        rr[g.id] = it + 1;
        row = g.from;
        return StepResult.range;
      }
    }
    return _stepForward();
  }

  StepResult _stepForward() {
    if (row < lastRow) {
      row += 1;
      return StepResult.next;
    }
    final w = whole;
    if (w != null && (w.times == null || rep < w.times!)) {
      rep += 1;
      row = firstRow;
      rr = {};
      return StepResult.repeat;
    }
    done = true;
    return StepResult.finished;
  }

  /// 이전 단. 더 갈 곳이 없으면 false
  bool prevRow() {
    mark = null;
    if (done) {
      done = false;
      return true;
    }
    final g = rangeAt(row);
    if (g != null && row == g.from && iterOf(g) > 1) {
      rr[g.id] = iterOf(g) - 1;
      row = g.to;
      return true;
    }
    if (row > firstRow) {
      row -= 1;
      // 위쪽 구간으로 되돌아 들어가면 그 구간은 마지막 회차 상태다
      final up = rangeAt(row);
      if (up != null && row == up.to && up.times != null) rr[up.id] = iterOf(up) > up.times! ? iterOf(up) : up.times!;
      return true;
    }
    if (whole != null && rep > 1) {
      rep -= 1;
      row = lastRow;
      for (final x in ranges) {
        rr[x.id] = x.times ?? 1;
      }
      return true;
    }
    return false;
  }

  /// 그 단으로만 옮긴다 (회차는 그대로)
  void jumpTo(int r) {
    row = r.clamp(firstRow, lastRow);
    mark = null;
    done = false;
  }

  /// 구간 반복을 지금 회차에서 끝내고 그다음 단으로 (횟수 미정 반복을 끝낼 때)
  StepResult endRange(RepRange g) {
    mark = null;
    row = g.to;
    return _stepForward();
  }

  /// 구간이 겹치거나 범위를 벗어나면 안내 문구, 괜찮으면 null
  String? rangeProblem(int? from, int? to, String? id) {
    if (from == null || to == null) return '시작 단과 끝 단을 적어주세요.';
    if (from > to) return '시작 단이 끝 단보다 클 수 없습니다.';
    if (from < firstRow || to > lastRow) return '$firstRow단부터 $lastRow단까지의 단만 넣을 수 있습니다.';
    if (from == firstRow && to == lastRow) return "차트 전체를 반복할 때는 '전체 반복'을 쓰세요.";
    for (final x in ranges) {
      if (x.id != id && from <= x.to && to >= x.from) return '${x.from}~${x.to}단 반복과 겹칩니다.';
    }
    return null;
  }

  /// 쪽 기준 y → 가장 가까운 단 번호
  int rowAtY(double y) {
    var best = firstRow;
    var bd = double.infinity;
    var i = 0;
    for (final b in blocks!) {
      for (var k = 0; k < b.rows; k++, i++) {
        final c = (b.ys[k] + b.ys[k + 1]) / 2;
        final d = (c - y).abs();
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

  /// 지금 단의 위·아래 (쪽 기준). 다 떴으면 null
  (double, double)? get currentBand => done ? null : bandOf(rowIndexOf(row));

  /// 이미 뜬 단들이 차지하는 범위 (덩어리마다 위·아래). 차트에서 흐리게 덮는다
  List<(double, double)> get doneBands {
    final from = done ? 0 : rowIndexOf(row) + 1; // 위에서부터 센 줄 번호: 지금 단 바로 아래부터
    final out = <(double, double)>[];
    var i = 0;
    for (final b in blocks!) {
      final start = from - i < 0 ? 0 : from - i;
      if (start < b.rows) out.add((b.ys[start], b.ys[b.rows]));
      i += b.rows;
    }
    return out;
  }

  /// 메모가 있는 단들의 위·아래
  List<(double, double)> get memoBands => [
        for (final m in memos)
          if (m.row >= firstRow && m.row <= lastRow) bandOf(rowIndexOf(m.row)),
      ];

  /// 구간 반복들의 위·아래 (끝 단의 위 ~ 시작 단의 아래)
  List<(double, double)> get repBands => [
        for (final g in ranges)
          if (g.from <= lastRow && g.to >= firstRow)
            (bandOf(rowIndexOf(g.to.clamp(firstRow, lastRow))).$1, bandOf(rowIndexOf(g.from.clamp(firstRow, lastRow))).$2),
      ];

  /// 표시한 칸의 왼쪽·오른쪽
  (double, double)? get markSpan => done || mark == null ? null : colSpan(mark!);

  /// 단 번호 → 그 단 가운데 y (쪽 기준)
  double rowCenter(int r) {
    final (t, b) = bandOf(rowIndexOf(r.clamp(firstRow, lastRow)));
    return (t + b) / 2;
  }
}
