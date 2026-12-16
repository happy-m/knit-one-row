// 뜨는 진행과 반복 계산: 다음 단·이전 단, 구간 반복, 전체 반복 (웹앱 model/progress.js)
import '../models/models.dart';
import 'chart/pieces.dart';

/// piece: 한 조각을 다 떠서 다음 조각 첫 단으로 넘어감
enum StepResult { next, range, repeat, piece, finished }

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

  /// 지금 단이 겉면인지 (원통은 늘 겉면). 반복으로 실제로 뜬 순서를 따른다
  bool get rightSideNow {
    if (round ?? false) return true;
    return (knitIndex % 2 == 0) == firstRightSide;
  }

  /// 그 단을 오른쪽 끝부터 뜨는지 (원통이나 겉면 단). 코 번호 1번이 그쪽 끝이다
  bool readsFromRight(int r) => (round ?? false) || (r == row ? rightSideNow : isRightSide(r));

  /// 그 단의 코 수 (단마다 뜨는 칸을 알 때만)
  int? stitchesAt(int r) {
    if (r < firstRow || r > lastRow) return null;
    final sg = segs[segIndexFor(r)];
    if (sg.cells == null || !sg.contains(r)) return null;
    return runsAt(sg, r).fold<int>(0, (n, e) => n + e.$2 - e.$1 + 1);
  }

  /// 지난 단(한 단 아래)보다 몇 코 늘었는지 (줄었으면 음수). 모르면 null
  int? stitchDiff(int r) {
    final a = stitchesAt(r), b = stitchesAt(r - 1);
    return a == null || b == null ? null : a - b;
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

  /// 글 도안의 지금 면: 원통·겉면·안면. 뜨는 방식을 안 정했으면 null
  String? get textFace {
    final r = round;
    if (!isText || r == null) return null;
    return r ? '원통' : (rightSideNow ? '겉면' : '안면');
  }

  /// 단 카드·작품 카드·위젯에 보일 지금 단: 글 도안은 처음부터 센 실제 단 수, 기호 차트는 도안 단 번호
  int get shownRow => isText ? knitIndex + 1 : row;

  /// 지금 단의 메모. 메모의 단 번호는 단 카드에 보이는 번호(shownRow)다:
  /// 글 도안은 처음부터 센 단 수라서, 반복하는 단에 단 메모가 반복마다 뜨지 않는다
  RowMemo? get memoHere => done ? null : memoAt(shownRow);

  /// 다음으로 메모가 있는 단
  RowMemo? get memoAhead => done ? null : nextMemo(shownRow);

  /// 처음부터 n번째 단(반복 포함)으로 옮긴다. 글 도안의 단 이동에 쓴다
  void seekKnit(int n) {
    row = firstRow;
    rr = {};
    rep = 1;
    done = false;
    mark = null;
    for (var i = 1; i < n && !done; i++) {
      nextRow();
    }
  }

  /// 전체 진행률 0~1 (횟수 미정이면 차트 한 번 기준)
  double get progressFrac {
    if (done) return 1;
    final w = whole;
    final total = passLength * ((w?.times) ?? 1) + pieceTotalExtra;
    final save = rep;
    if (w != null && w.times == null) rep = 1;
    final idx = knitIndex + pieceExtra;
    rep = save;
    return (idx / total).clamp(0.0, 1.0);
  }

  StepResult nextRow() {
    if (done) return StepResult.finished;
    mark = null;
    if (nextPiece()) return StepResult.piece;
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
      syncPieces();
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
    if (prevPiece()) return true;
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
      // 나뉜 구간 맨 위로 되돌아 들어가면 마지막에 뜬 조각을 다시 뜨는 중이다
      final z = apart ? zoneAt(row) : null;
      if (z != null && row == z.to) piecesDone.remove(piece);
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
    syncPieces();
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

  // ---- 차트 위에 그릴 것들: 구간 하나(sg) 안에서의 위치 (쪽 기준) ----

  /// 지금 단의 위·아래. 다 떴거나 지금 단이 이 구간에 없으면 null
  (double, double)? bandIn(Seg sg) => done || !sg.contains(row) ? null : sg.bandOf(row);

  /// 메모가 있는 단들의 위·아래
  List<(double, double)> memoBandsIn(Seg sg) => [
        for (final m in memos)
          if (sg.contains(m.row)) sg.bandOf(m.row),
      ];

  /// 구간 반복들의 위·아래 (끝 단의 위 ~ 시작 단의 아래)
  List<(double, double)> repBandsIn(Seg sg) => [
        for (final g in ranges)
          if (g.from <= sg.lastRow && g.to >= sg.firstRow) (sg.bandOf(g.to.clamp(sg.firstRow, sg.lastRow)).$1, sg.bandOf(g.from.clamp(sg.firstRow, sg.lastRow)).$2),
      ];

  /// 표시한 칸의 왼쪽·오른쪽
  (double, double)? markSpanIn(Seg sg) => done || mark == null || !sg.contains(row) ? null : sg.stitchSpan(row, mark!, fromRight: readsFromRight(row), runs: runsAt(sg, row));

  /// 지금 단 띠를 칠할 가로 범위들 (뜨는 칸 조각마다). 단이 이 구간에 없으면 null
  List<(double, double)>? bandXIn(Seg sg) =>
      done || !sg.contains(row) || sg.cells == null ? null : [for (final (a, b) in runsAt(sg, row)) (sg.lineX(row, a), sg.lineX(row, b + 1))];
}
