// 그림에서 격자 선 찾기: 차트 영역을 회색조 그림으로 받아 가로·세로 선의 위치와 칸 수를 센다.
// 웹앱(knit-app)의 js/model/gridfind.js를 그대로 옮긴 것. 화면·PDF와 무관한 순수 계산.
import 'dart:math' as math;
import 'dart:typed_data';

class GridResult {
  GridResult(this.xs, this.ys, this.px, this.py);

  /// 세로 선의 x 위치들, 가로 선의 y 위치들 (그림 px)
  final List<double> xs;
  final List<double> ys;

  /// 칸 크기 (px)
  final double px;
  final double py;

  int get cols => xs.length - 1;
  int get rows => ys.length - 1;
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
Float32List _profile(_Get get, int len, int n, int dark, double minRun) {
  final p = Float32List(n);
  for (var j = 0; j < n; j++) {
    var run = 0;
    var gap = 0;
    var sum = 0;
    for (var i = 0; i <= len; i++) {
      // 선 굵기가 1px 안팎이라 흐리게 그려져도 놓치지 않게 양옆 줄도 같이 본다
      final d = i < len &&
          (get(i, j) < dark || (j > 0 && j + 1 < n && get(i, j - 1) < dark && get(i, j + 1) < dark));
      if (d) {
        run += 1 + gap;
        gap = 0;
      } else if (run > 0 && gap < 1 && i < len) {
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

// 선들이 놓인 바둑판 눈금을 찾는다.
// 1) 길게 뻗은 센 선들로 칸 크기와 기준 위치를 정하고 2) 약한 선(계단 모양 차트의 짧은 선)은 눈금 위에 있을 때만 받아들인다.
_Lattice? _lattice(List<_Peak> pk, double f0, double f1) {
  if (pk.length < 3) return null;
  final ws = pk.map((q) => q.w).toList()..sort();
  final top = ws[(ws.length * 0.9).floor()];
  final strong = pk.where((q) => q.w >= top * 0.5).toList();
  var pitch = _pitchOf(strong);
  if (pitch == 0) return null;
  // 센 선 가운데 같은 간격으로 가장 길게 이어진 묶음 (여럿이면 사용자가 잡은 범위 안에 선이 가장 많은 것)
  var best = <_Link>[];
  var bs = -1;
  var cur = <_Link>[];
  void keep() {
    final sc = cur.where((q) => q.at >= f0 && q.at <= f1).length;
    if (cur.length >= 3 && (sc > bs || (sc == bs && cur.length > best.length))) {
      best = cur;
      bs = sc;
    }
  }

  for (final q in strong) {
    final last = cur.isEmpty ? null : cur.last;
    final k = last == null ? 0 : ((q.at - last.at) / pitch).round();
    if (last != null && k >= 1 && k <= 4 && (q.at - last.at - k * pitch).abs() <= math.max(1.5, pitch * 0.15)) {
      cur.add(_Link(q.at, last.k + k));
    } else {
      keep();
      cur = [_Link(q.at, 0)];
    }
  }
  keep();
  if (best.length < 3) return null;
  pitch = (best.last.at - best.first.at) / best.last.k;
  // 줄 간격이 차트 위아래에서 조금 다른 도안이 있어, 바로 앞 선에서 한 칸씩 따라간다.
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
// 가장 길게 이어진(사용자 범위와 가장 많이 겹치는) '칸이 있는 띠'의 [첫 선 번호, 끝 선 번호]
List<int> _occupied(_Get get, int dark, List<double> along, List<double> across, double f0, double f1) {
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
  var best = [0, 0];
  var bs = -1.0;
  var s = -1;
  for (var c = 0; c <= ok.length; c++) {
    if (c < ok.length && ok[c]) {
      if (s < 0) s = c;
      continue;
    }
    if (s < 0) continue;
    final sc = math.max(0.0, math.min(along[c], f1) - math.max(along[s], f0));
    if (sc > bs || (sc == bs && c - s > best[1] - best[0])) {
      best = [s, c];
      bs = sc;
    }
    s = -1;
  }
  return best;
}

/// gray: 밝기 배열(w*h). focus: 그림 안에서 사용자가 잡은 범위 (없으면 그림 전체). 못 찾으면 null
GridResult? findGrid(Uint8List gray, int w, int h, [Focus? focus]) {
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

  _Lattice? oneH(double minRun) => _lattice(_peaks(_profile(hGet, w, h, dark, minRun)), f.y0, f.y1);
  _Lattice? oneV(double minRun) => _lattice(_peaks(_profile(vGet, h, w, dark, minRun)), f.x0, f.x1);

  // 1차: 대강의 칸 크기. 칸 안의 기호가 선으로 잡히지 않게 '다른 방향 칸 크기보다 긴 줄만 선'으로 두어 번 다시 잰다
  var ys = oneH(14);
  var xs = oneV(14);
  if (ys == null || xs == null) return null;
  for (var pass = 0; pass < 2; pass++) {
    final ny = oneH(math.max(10.0, xs!.pitch * 1.4));
    final nx = oneV(math.max(10.0, ys!.pitch * 1.4));
    if (ny == null || nx == null) break;
    ys = ny;
    xs = nx;
  }
  // 2차: 눈금 가운데 실제로 칸이 그려진 범위만 남긴다 (틈으로 떨어진 번호 칸 줄, 빈 여백 제외)
  int g(int x, int y) => (x >= 0 && y >= 0 && x < w && y < h) ? gray[y * w + x] : 255;
  var gx = xs!.lines;
  var gy = ys!.lines;
  for (var pass = 0; pass < 2; pass++) {
    final c = _occupied((i, j) => g(i, j), dark, gx, gy, f.x0, f.x1);
    if (c[1] - c[0] < 2) return null;
    gx = gx.sublist(c[0], c[1] + 1);
    final r = _occupied((i, j) => g(j, i), dark, gy, gx, f.y0, f.y1);
    if (r[1] - r[0] < 2) return null;
    gy = gy.sublist(r[0], r[1] + 1);
  }
  return GridResult(gx, gy, xs.pitch, ys.pitch);
}

/// PDF 글자에서 읽은 숫자 하나 (격자와 같은 좌표계)
class NumberLabel {
  const NumberLabel(this.n, this.cx, this.cy);
  final int n;
  final double cx, cy;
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

/// 격자 바깥(옆·위아래)의 번호 칸이 가리키는 값이 둘 이상 일치하면 그 번호를 쓰고, 아니면 아래에서 1단·오른쪽에서 1코
GridNumbers numberGrid(List<double> xs, List<double> ys, List<NumberLabel> labels) {
  final rows = ys.length - 1;
  final cols = xs.length - 1;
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

  for (final l in labels) {
    final inX = l.cx > xs.first && l.cx < xs.last;
    final inY = l.cy > ys.first && l.cy < ys.last;
    if (!inX && inY) {
      final r = band(ys, l.cy);
      if (r >= 0) vote(rv, l.n - (rows - 1 - r));
    }
    if (inX && !inY) {
      final c = band(xs, l.cx);
      if (c >= 0) {
        vote(cr, l.n - (cols - 1 - c));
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
