// 그림에서 격자 선 찾기: 차트 영역을 회색조 그림으로 받아 가로·세로 선의 위치와 칸 수를 센다.
// 웹앱(knit-app)의 js/model/gridfind.js를 그대로 옮긴 것. 화면·PDF와 무관한 순수 계산.
import 'dart:math' as math;
import 'dart:typed_data';

import '../models/grid.dart';

export '../models/grid.dart';

class GridResult {
  GridResult(this.blocks, this.px, this.py);

  /// 찾은 격자 덩어리들 (위에서 아래로). 위아래로 떨어진 차트를 한꺼번에 감싸면 여러 개가 된다
  final List<GridBlock> blocks;

  /// 칸 크기 (px)
  final double px;
  final double py;

  /// 단 수는 모든 덩어리의 합, 코 수는 가장 넓은 덩어리 기준
  int get rows => blocks.fold(0, (a, b) => a + b.rows);
  int get cols => blocks.fold(0, (a, b) => b.cols > a ? b.cols : a);
}

/// 사용자가 잡은 범위 (그림 px)
class Focus {
  const Focus(this.x0, this.y0, this.x1, this.y1);
  final double x0, y0, x1, y1;
}

class _Peak {
  _Peak(this.at, this.w);
  final double at;
  final double w;
}

class _Lattice {
  _Lattice(this.lines, this.pitch);
  final List<double> lines;
  final double pitch;
}

class _Link {
  _Link(this.at, this.k);
  final double at;
  final int k;
}

typedef _Get = int Function(int i, int j);

// 한 방향의 선 찾기. get(i, j): 선을 따라가는 방향 i(0..len-1), 선에 수직인 방향 j(0..n-1)의 밝기
// minRun: 이 길이(px) 이상 이어진 어두운 줄만 선으로 친다 (칸 안의 기호·글자를 걸러낸다)
// reach: 선은 가늘어야 한다. 어두운 점이라도 선에 수직으로 reach px 떨어진 양옆이 모두 비슷하게 어두우면
// 칠해진 칸(회색 '코 없음' 칸, 배색 차트의 색 칸)의 속이라 선으로 치지 않는다. 선이 엇갈리는 곳에서 끊기지 않게
// 선을 따라 reach px 앞뒤의 양옆도 같이 본다. 0이면 이 검사를 하지 않는다
Float32List _profile(_Get get, int len, int n, int dark, double minRun, [int from = 0, int? end, int reach = 0]) {
  final to = end ?? len;
  final p = Float32List(n);
  bool line(int i, int j) {
    final v = get(i, j);
    if (v >= dark) return false;
    if (reach <= 0) return true;
    for (final di in [0, -reach, reach]) {
      final ii = i + di;
      if (ii < 0 || ii >= len) continue;
      if ((j - reach < 0 ? 255 : get(ii, j - reach)) > v + 20 || (j + reach >= n ? 255 : get(ii, j + reach)) > v + 20) return true;
    }
    return false;
  }

  for (var j = 0; j < n; j++) {
    var run = 0;
    var gap = 0;
    var sum = 0;
    for (var i = from; i <= to; i++) {
      // 선 굵기가 1px 안팎이라 흐리게 그려져도 놓치지 않게 양옆 줄도 같이 본다
      final d = i < to && (line(i, j) || (j > 0 && j + 1 < n && line(i, j - 1) && line(i, j + 1)));
      if (d) {
        run += 1 + gap;
        gap = 0;
      } else if (run > 0 && gap < 1 && i < to) {
        gap++;
      } else {
        if (run >= minRun) sum += run;
        run = 0;
        gap = 0;
      }
    }
    p[j] = sum.toDouble();
  }
  return p;
}

// 프로필에서 선 위치(봉우리)를 뽑는다: 이어진 줄들을 하나로 묶어 무게중심을 위치로
List<_Peak> _peaks(Float32List p) {
  final out = <_Peak>[];
  var j = 0;
  while (j < p.length) {
    if (p[j] <= 0) {
      j++;
      continue;
    }
    var s = 0.0;
    var m = 0.0;
    var top = 0.0;
    final j0 = j;
    while (j < p.length && p[j] > 0) {
      s += p[j];
      m += p[j] * j;
      top = math.max(top, p[j]);
      j++;
    }
    // 굵은 테두리나 붙어 있는 두 선(6px 넘게 이어짐)은 가장 센 줄을 위치로 쓴다
    if (j - j0 > 6) {
      var b = j0;
      for (var k = j0; k < j; k++) {
        if (p[k] > p[b]) b = k;
      }
      out.add(_Peak(b.toDouble(), top));
    } else {
      out.add(_Peak(m / s, top));
    }
  }
  return out;
}

// 선 사이 간격 중 가장 흔한 값(칸 크기)
double _pitchOf(List<_Peak> pk) {
  final d = <double>[];
  for (var i = 1; i < pk.length; i++) {
    d.add(pk[i].at - pk[i - 1].at);
  }
  if (d.length < 2) return 0;
  var best = 0.0;
  var bc = 0;
  for (final v in d) {
    if (v < 4) continue;
    final c = d.where((u) => (u - v).abs() <= math.max(1.0, v * 0.12)).length;
    if (c > bc || (c == bc && v < best)) {
      bc = c;
      best = v;
    }
  }
  if (bc < 2) return 0;
  final near = d.where((u) => (u - best).abs() <= math.max(1.0, best * 0.12)).toList();
  return near.reduce((a, b) => a + b) / near.length;
}

// 선들이 놓인 바둑판 눈금을 찾는다. 위아래(또는 좌우)로 떨어진 차트가 있으면 눈금이 여러 개 나온다.
// 1) 길게 뻗은 센 선들로 칸 크기와 기준 위치를 정하고 2) 약한 선(계단 모양 차트의 짧은 선)은 눈금 위에 있을 때만 받아들인다.
// 사용자가 잡은 범위 f0~f1에 걸친 눈금만 돌려준다 (걸친 것이 없으면 가장 긴 것 하나)
List<_Lattice> _lattices(List<_Peak> pk, double f0, double f1) {
  if (pk.length < 3) return [];
  final ws = pk.map((q) => q.w).toList()..sort();
  final top = ws[(ws.length * 0.9).floor()];
  final strong = pk.where((q) => q.w >= top * 0.5).toList();
  final pitch0 = _pitchOf(strong);
  if (pitch0 == 0) return [];
  // 센 선 가운데 같은 간격으로 이어진 묶음들
  final chains = <List<_Link>>[];
  var cur = <_Link>[];
  for (final q in strong) {
    final last = cur.isEmpty ? null : cur.last;
    final k = last == null ? 0 : ((q.at - last.at) / pitch0).round();
    if (last != null && k >= 1 && k <= 4 && (q.at - last.at - k * pitch0).abs() <= math.max(1.5, pitch0 * 0.15)) {
      cur.add(_Link(q.at, last.k + k));
    } else {
      if (cur.length >= 3) chains.add(cur);
      cur = [_Link(q.at, 0)];
    }
  }
  if (cur.length >= 3) chains.add(cur);
  if (chains.isEmpty) return [];
  int inFocus(List<_Link> c) => c.where((q) => q.at >= f0 && q.at <= f1).length;
  var picked = chains.where((c) => inFocus(c) >= 2).toList();
  if (picked.isEmpty) {
    chains.sort((a, b) => b.length - a.length);
    picked = [chains.first];
  }
  final out = <_Lattice>[];
  for (final best in picked) {
    final l = _walk(pk, best, f0, f1);
    if (l != null) out.add(l);
  }
  // 넓혀 가다 서로 겹친 눈금은 긴 쪽만 남긴다
  out.sort((a, b) => a.lines.first.compareTo(b.lines.first));
  final kept = <_Lattice>[];
  for (final l in out) {
    if (kept.isNotEmpty && l.lines.first < kept.last.lines.last - l.pitch * 0.5) {
      if (l.lines.length > kept.last.lines.length) kept[kept.length - 1] = l;
      continue;
    }
    kept.add(l);
  }
  return kept;
}

/// 여러 눈금 가운데 선이 가장 많은 것
_Lattice? _longest(List<_Lattice> ls) {
  _Lattice? b;
  for (final l in ls) {
    if (b == null || l.lines.length > b.lines.length) b = l;
  }
  return b;
}

// 센 선 묶음 하나에서 시작해, 바로 앞 선에서 한 칸씩 따라가며 눈금을 넓힌다.
// (줄 간격이 차트 위아래에서 조금 다른 도안이 있어 전체에 한 눈금을 씌우지 않는다)
_Lattice? _walk(List<_Peak> pk, List<_Link> best, double f0, double f1) {
  final pitch = (best.last.at - best.first.at) / best.last.k;
  final tol = math.max(1.5, pitch * 0.15);
  _Peak? near(double v) {
    _Peak? b;
    for (final q in pk) {
      final dq = (q.at - v).abs();
      if (dq <= tol && (b == null || dq < (b.at - v).abs())) b = q;
    }
    return b;
  }

  final lines = <double>[best.first.at];
  for (var i = 1; i < best.length; i++) {
    final a = best[i - 1];
    final b = best[i];
    final k = b.k - a.k;
    for (var s = 1; s < k; s++) {
      final v = a.at + (b.at - a.at) * s / k;
      lines.add(near(v)?.at ?? v);
    }
    lines.add(b.at);
  }
  void walk(int dir) {
    for (;;) {
      final last = dir > 0 ? lines.last : lines.first;
      _Peak? found;
      var steps = 0;
      for (var k = 1; k <= 3 && found == null; k++) {
        found = near(last + dir * k * pitch);
        steps = k;
      }
      if (found == null) return;
      for (var s = 1; s <= steps; s++) {
        final v = last + (found.at - last) * s / steps;
        if (dir > 0) {
          lines.add(v);
        } else {
          lines.insert(0, v);
        }
      }
    }
  }

  walk(1);
  walk(-1);
  // 사용자가 잡은 범위에서 3칸 넘게 벗어난 선은 버린다
  final kept = lines.where((v) => v >= f0 - pitch * 3.3 && v <= f1 + pitch * 3.3).toList();
  return kept.length >= 3 ? _Lattice(kept, pitch) : null;
}

// 칸 띠(선 a~b 사이)마다 가로지르는 선이 있는지 본다. 이웃한 두 선이 연달아 지나가야 칸으로 친다.
// '칸이 있는 띠'가 이어진 구간들을 [첫 선 번호, 끝 선 번호]로 돌려준다
List<List<int>> _occupiedRuns(_Get get, int dark, List<double> along, List<double> across) {
  final ok = <bool>[];
  for (var c = 0; c + 1 < along.length; c++) {
    final a = along[c].round() + 2;
    final b = along[c + 1].round() - 2;
    var prev = false;
    var cell = false;
    for (final y in across) {
      final j = y.round();
      var d = 0;
      for (var i = a; i <= b; i++) {
        if (get(i, j) < dark || get(i, j - 1) < dark || get(i, j + 1) < dark) d++;
      }
      final hit = b > a && d >= (b - a + 1) * 0.8;
      if (hit && prev) cell = true;
      prev = hit;
    }
    ok.add(cell);
  }
  final runs = <List<int>>[];
  var s = -1;
  for (var c = 0; c <= ok.length; c++) {
    if (c < ok.length && ok[c]) {
      if (s < 0) s = c;
      continue;
    }
    if (s >= 0) runs.add([s, c]);
    s = -1;
  }
  return runs;
}

// 구간이 사용자가 잡은 범위 f0~f1 안에 절반 넘게 들어 있는지
bool _mostlyIn(double a, double b, double f0, double f1) =>
    math.max(0.0, math.min(b, f1) - math.max(a, f0)) >= (b - a) * 0.5;

/// gray: 밝기 배열(w*h). focus: 그림 안에서 사용자가 잡은 범위 (없으면 그림 전체). 못 찾으면 null.
/// scale: 그림이 쪽의 몇 배로 그려졌는지 (px/pt). 선 굵기를 가늠하는 데 쓴다
GridResult? findGrid(Uint8List gray, int w, int h, [Focus? focus, double scale = 2.85]) {
  final reach = math.max(3, (scale * 1.75).round());
  final f = focus ?? Focus(0, 0, w.toDouble(), h.toDouble());
  // 바탕 밝기에서 충분히 어두운 것만 선으로 본다
  final hist = Uint32List(256);
  for (var i = 0; i < gray.length; i += 7) {
    hist[gray[i]]++;
  }
  var bg = 255;
  var m = 0;
  for (var v = 0; v < 256; v++) {
    if (hist[v] > m) {
      m = hist[v];
      bg = v;
    }
  }
  final dark = math.max(60, bg - 38);
  int hGet(int i, int j) => gray[j * w + i]; // 가로 선: i는 x, j는 y
  int vGet(int i, int j) => gray[i * w + j]; // 세로 선: i는 y, j는 x

  List<_Peak> hPeaks(double minRun) => _peaks(_profile(hGet, w, h, dark, minRun, 0, null, reach));
  List<_Peak> vPeaks(double minRun, [int from = 0, int? to]) => _peaks(_profile(vGet, h, w, dark, minRun, from, to, reach));

  // 1차: 대강의 칸 크기. 칸 안의 기호가 선으로 잡히지 않게 '다른 방향 칸 크기보다 긴 줄만 선'으로 두어 번 다시 잰다
  var ys = _longest(_lattices(hPeaks(14), f.y0, f.y1));
  var xs = _longest(_lattices(vPeaks(14), f.x0, f.x1));
  if (ys == null || xs == null) return null;
  for (var pass = 0; pass < 2; pass++) {
    final ny = _longest(_lattices(hPeaks(math.max(10.0, xs!.pitch * 1.4)), f.y0, f.y1));
    final nx = _longest(_lattices(vPeaks(math.max(10.0, ys!.pitch * 1.4)), f.x0, f.x1));
    if (ny == null || nx == null) break;
    ys = ny;
    xs = nx;
  }
  final px = xs!.pitch;
  final py = ys!.pitch;
  int g(int x, int y) => (x >= 0 && y >= 0 && x < w && y < h) ? gray[y * w + x] : 255;
  int gT(int i, int j) => g(j, i);

  // 2차: 가로 눈금마다(위아래로 떨어진 차트마다) 세로 눈금을 따로 찾고, 실제로 칸이 그려진 범위만 덩어리로 남긴다.
  // 한두 줄짜리(번호 칸 줄)와 사용자가 잡은 범위 밖의 것은 뺀다.
  final blocks = <GridBlock>[];
  for (final rowL in _lattices(hPeaks(math.max(10.0, px * 1.4)), f.y0, f.y1)) {
    final y0 = math.max(0, rowL.lines.first.floor() - 2);
    final y1 = math.min(h, rowL.lines.last.ceil() + 3);
    final colL = _longest(_lattices(vPeaks(math.max(10.0, rowL.pitch * 1.4), y0, y1), f.x0, f.x1));
    if (colL == null) continue;
    List<double>? colsFor(List<double> lx, List<double> across) {
      final runs = _occupiedRuns(g, dark, lx, across)
          .where((r) => r[1] - r[0] >= 3 && _mostlyIn(lx[r[0]], lx[r[1]], f.x0, f.x1))
          .toList();
      if (runs.isEmpty) return null;
      return lx.sublist(runs.first[0], runs.last[1] + 1);
    }

    final gx = colsFor(colL.lines, rowL.lines);
    if (gx == null) continue;
    for (final r in _occupiedRuns(gT, dark, rowL.lines, gx)) {
      if (r[1] - r[0] < 3 || !_mostlyIn(rowL.lines[r[0]], rowL.lines[r[1]], f.y0, f.y1)) continue;
      final by = rowL.lines.sublist(r[0], r[1] + 1);
      // 이 덩어리의 줄만 놓고 좌우 범위를 다시 좁힌다
      final bx = colsFor(colL.lines, by) ?? gx;
      blocks.add(GridBlock(bx, by));
    }
  }
  if (blocks.isEmpty) return null;
  blocks.sort((a, b) => a.ys.first.compareTo(b.ys.first));
  return GridResult(blocks, px, py);
}

class GridNumbers {
  GridNumbers(this.rowStart, this.colStart, this.rtl, this.read);

  /// 맨 아래 단 번호
  int rowStart;

  /// 코 1번 쪽 끝의 번호
  final int colStart;

  /// 코 번호가 오른쪽에서 시작하는지
  final bool rtl;

  /// 단 번호를 글자에서 읽었는지
  final bool read;
}

/// 격자 바깥(옆·위아래)의 번호 칸이 가리키는 값이 둘 이상 일치하면 그 번호를 쓰고, 아니면 아래에서 1단·오른쪽에서 1코.
/// 단 번호는 모든 덩어리를 아래에서부터 이어서 센다. 코 번호는 가장 넓은 덩어리 기준
GridNumbers numberGrid(List<GridBlock> blocks, List<NumberLabel> labels) {
  final total = blocks.fold(0, (a, b) => a + b.rows);
  var wide = blocks.first;
  for (final b in blocks) {
    if (b.cols > wide.cols) wide = b;
  }
  int band(List<double> lines, double v) {
    for (var i = 0; i + 1 < lines.length; i++) {
      if (v >= lines[i] && v <= lines[i + 1]) return i;
    }
    return -1;
  }

  final rv = <int, int>{};
  final cr = <int, int>{};
  final cl = <int, int>{};
  void vote(Map<int, int> mp, int k) => mp[k] = (mp[k] ?? 0) + 1;
  MapEntry<int, int>? topOf(Map<int, int> mp) {
    MapEntry<int, int>? b;
    for (final e in mp.entries) {
      if (b == null || e.value > b.value) b = e;
    }
    return b;
  }

  final rowH = (wide.ys.last - wide.ys.first) / wide.rows;
  for (final l in labels) {
    // 단 번호: 덩어리 옆(좌우 바깥)에 있고 어느 줄 높이에 걸친 숫자
    var above = 0; // 이 덩어리보다 위에 있는 줄 수
    var inAnyY = false;
    for (final b in blocks) {
      final r = band(b.ys, l.cy);
      if (r >= 0) {
        inAnyY = true;
        if (l.cx < b.xs.first || l.cx > b.xs.last) vote(rv, l.n - (total - 1 - (above + r)));
      }
      above += b.rows;
    }
    // 코 번호: 가장 넓은 덩어리 바로 위나 아래에 있는 숫자
    if (!inAnyY && l.cx > wide.xs.first && l.cx < wide.xs.last) {
      final near = (l.cy < wide.ys.first && l.cy > wide.ys.first - rowH * 4) || (l.cy > wide.ys.last && l.cy < wide.ys.last + rowH * 4);
      final c = band(wide.xs, l.cx);
      if (near && c >= 0) {
        vote(cr, l.n - (wide.cols - 1 - c));
        vote(cl, l.n - c);
      }
    }
  }
  final r = topOf(rv);
  final a = topOf(cr);
  final b = topOf(cl);
  final av = a?.value ?? 0;
  final bv = b?.value ?? 0;
  final rtl = av >= bv;
  final colStart = math.max(av, bv) >= 2 ? (rtl ? a!.key : b!.key) : 1;
  final read = r != null && r.value >= 2;
  return GridNumbers(read ? r.key : 1, colStart, rtl, read);
}
