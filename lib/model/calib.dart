// 직접 맞추기: 번호 칸 두 곳(A, B)을 기준으로 단·코 격자를 계산한다.
// 웹앱의 model/knitting.js(axis, validPair)와 model/labels.js(buildTable, autoDetect, nearestLabel)를 옮겼다
import 'dart:math' as math;

import 'gridfind.dart';

/// 기준점 하나: 위치(쪽 기준 0~1)와 그 칸의 번호
class Pin {
  double? x, y;
  int? n;

  /// PDF 글자에서 읽은 번호 칸인지, 영역 끝에 맞춰 대략 잡은 것인지
  bool auto = false, est = false;
  double hw = 0, hh = 0;

  double? at(String key) => key == 'y' ? y : x;
  void set(String key, double v) => key == 'y' ? y = v : x = v;

  Map<String, Object?> toJson() => {'x': x, 'y': y, 'n': n, 'auto': auto, 'est': est, 'hw': hw, 'hh': hh};
  static Pin fromJson(Map? j) {
    final p = Pin();
    if (j == null) return p;
    return p
      ..x = (j['x'] as num?)?.toDouble()
      ..y = (j['y'] as num?)?.toDouble()
      ..n = (j['n'] as num?)?.toInt()
      ..auto = j['auto'] == true
      ..est = j['est'] == true
      ..hw = (j['hw'] as num?)?.toDouble() ?? 0
      ..hh = (j['hh'] as num?)?.toDouble() ?? 0;
  }

  static Pin ofLabel(NumberLabel l) => Pin()
    ..x = l.cx
    ..y = l.cy
    ..n = l.n
    ..auto = true
    ..hw = l.hw
    ..hh = l.hh;
}

/// 한 축(단: y, 코: x)의 두 기준점과, 번호 칸을 읽어 만든 번호별 위치표
class Pair {
  Pin a = Pin(), b = Pin();
  List<(int, double)>? table;

  /// 위치표가 자동으로 찾은 격자에서 온 것인지 (번호 칸 글자가 아니라)
  bool fromGrid = false;

  Map<String, Object?> toJson() => {
        'a': a.toJson(),
        'b': b.toJson(),
        if (table != null) 'table': [for (final (n, v) in table!) [n, v]],
        'fromGrid': fromGrid,
      };
  static Pair fromJson(Map? j) {
    final p = Pair();
    if (j == null) return p;
    p
      ..a = Pin.fromJson(j['a'] as Map?)
      ..b = Pin.fromJson(j['b'] as Map?)
      ..fromGrid = j['fromGrid'] == true;
    if (j['table'] is List) {
      p.table = [for (final r in j['table'] as List) (((r as List)[0] as num).toInt(), (r[1] as num).toDouble())];
    }
    return p;
  }
}

bool validPair(Pair p, String key) {
  final a = p.a, b = p.b;
  final av = a.at(key), bv = b.at(key);
  return a.n != null && b.n != null && a.n != b.n && av != null && bv != null && (av - bv).abs() > 0.002;
}

/// 번호 → 칸 가운데 위치. 위치표가 있으면 표를 따라가고, 없으면 두 점을 잇는 직선
class Axis {
  Axis._(this.lo, this.hi, this.pitch, this.at, this.pitchAt);

  final int lo, hi;
  final double pitch;
  final double Function(int n) at;
  final double Function(int n) pitchAt;

  int get count => hi - lo + 1;
}

Axis axis(Pair pair, String key) {
  final a = pair.a, b = pair.b;
  final an = a.n!, bn = b.n!;
  final av = a.at(key)!, bv = b.at(key)!;
  final lo = math.min(an, bn), hi = math.max(an, bn);
  final step = (bv - av) / (bn - an);
  final t = pair.table != null && pair.table!.length >= 3 ? ([...pair.table!]..sort((p, q) => p.$1.compareTo(q.$1))) : null;
  if (t == null) {
    final pitch = step.abs();
    return Axis._(lo, hi, pitch, (n) => av + (n - an) * step, (_) => pitch);
  }
  double seg(int i) => (t[i + 1].$2 - t[i].$2) / (t[i + 1].$1 - t[i].$1);
  double at(int n) {
    if (n <= t.first.$1) return t.first.$2 + (n - t.first.$1) * seg(0);
    final L = t.length - 1;
    if (n >= t[L].$1) return t[L].$2 + (n - t[L].$1) * seg(L - 1);
    var i = 0;
    while (t[i + 1].$1 < n) {
      i++;
    }
    return t[i].$2 + (n - t[i].$1) * seg(i);
  }

  // 한 칸 크기: 양옆 칸과의 거리 중 작은 쪽 (차트 사이 빈 공간 쪽은 무시된다)
  double pitchAt(int n) {
    final l = (at(n) - at(n - 1)).abs(), r = (at(n + 1) - at(n)).abs();
    return math.min(l, r);
  }

  return Axis._(lo, hi, step.abs(), at, pitchAt);
}

/// 찍은 두 번호 칸과 같은 줄(단: 같은 세로줄, 코: 같은 가로줄)에 있는 번호를 모아 번호별 위치표를 만든다
List<(int, double)>? buildTable(List<NumberLabel> labels, Pair pair, String key) {
  final a = pair.a, b = pair.b;
  if (labels.isEmpty || !a.auto || !b.auto || !validPair(pair, key)) return null;
  final crossX = key == 'y';
  final lo = math.min(a.n!, b.n!), hi = math.max(a.n!, b.n!);
  bool near(NumberLabel l) => [a, b].any((an) {
        final tol = 3 * math.max(crossX ? an.hw : an.hh, 0.004);
        return ((crossX ? l.cx : l.cy) - (crossX ? an.x! : an.y!)).abs() < tol;
      });
  double lin(int n) => a.at(key)! + (n - a.n!) * (b.at(key)! - a.at(key)!) / (b.n! - a.n!);
  final byN = <int, List<double>>{};
  for (final l in labels) {
    if (l.n < lo || l.n > hi || !near(l)) continue;
    byN.putIfAbsent(l.n, () => []).add(key == 'y' ? l.cy : l.cx);
  }
  byN[a.n!] = [a.at(key)!];
  byN[b.n!] = [b.at(key)!];
  var rows = byN.entries.map((e) {
    final vs = [...e.value]..sort((p, q) => (p - lin(e.key)).abs().compareTo((q - lin(e.key)).abs()));
    final same = vs.where((v) => (v - vs.first).abs() < 0.004).toList();
    return (e.key, same.reduce((s, v) => s + v) / same.length);
  }).toList()
    ..sort((p, q) => p.$1.compareTo(q.$1));
  // 번호 순서와 위치 순서가 어긋나는 값은 버린다
  final dir = ((b.at(key)! - a.at(key)!) / (b.n! - a.n!)).sign;
  final kept = <(int, double)>[];
  for (final r in rows) {
    if (kept.isEmpty || (r.$2 - kept.last.$2).sign == dir) kept.add(r);
  }
  rows = kept;
  if (rows.length < 3 || rows.first.$1 != lo || rows.last.$1 != hi) return null;
  return rows;
}

/// 번호 칸이 한 줄로 이어진 곳에서 가장 긴 연속 번호의 양 끝 (작은 번호, 큰 번호)
(NumberLabel, NumberLabel)? autoDetect(List<NumberLabel> labels, String key) {
  if (labels.isEmpty) return null;
  double cross(NumberLabel l) => key == 'y' ? l.cx : l.cy;
  double along(NumberLabel l) => key == 'y' ? l.cy : l.cx;
  double size(NumberLabel l) => key == 'y' ? l.hw : l.hh;
  final groups = <({double c, List<NumberLabel> items})>[];
  for (final l in [...labels]..sort((p, q) => cross(p).compareTo(cross(q)))) {
    if (groups.isNotEmpty && (cross(l) - groups.last.c).abs() < math.max(size(l), 0.004) * 1.6) {
      final g = groups.removeLast();
      final items = [...g.items, l];
      groups.add((c: (g.c * g.items.length + cross(l)) / items.length, items: items));
    } else {
      groups.add((c: cross(l), items: [l]));
    }
  }
  final cands = [for (final g in groups) g.items];
  if (key == 'y') {
    // 단 번호가 왼쪽·오른쪽에 번갈아 적힌 차트: 두 세로줄을 합친 것도 후보로 본다
    final big = groups.where((g) => g.items.length >= 2).toList();
    for (var i = 0; i < big.length; i++) {
      for (var j = i + 1; j < big.length; j++) {
        cands.add([...big[i].items, ...big[j].items]);
      }
    }
  }
  ({int len, int span, NumberLabel first, NumberLabel last})? best;
  for (final items in cands) {
    final it = [...items]..sort((p, q) => along(p).compareTo(along(q)));
    var start = 0;
    double? unit;
    var dir = 0;
    for (var i = 1; i <= it.length; i++) {
      var ok = false;
      if (i < it.length) {
        final dn = it[i].n - it[i - 1].n;
        final dp = along(it[i]) - along(it[i - 1]);
        final u = dn != 0 ? (dp / dn).abs() : 0.0;
        final sg = dn.sign;
        final first = i - start < 2;
        final step1 = dn.abs() == 1 && (first || sg == dir);
        final sameUnit = !first && sg == dir && unit != null && (u - unit).abs() < unit * 0.2;
        ok = dn != 0 && dn.abs() <= 10 && u > 0 && (first || step1 || sameUnit);
        if (ok) {
          if (first) {
            unit = u;
            dir = sg;
          } else if (dn.abs() > 1 || unit == null) {
            unit = unit != null ? (unit + u) / 2 : u;
          }
        }
      }
      if (!ok) {
        final len = i - start;
        final span = (it[i - 1].n - it[start].n).abs();
        if (len >= 3 && (best == null || span > best.span || (span == best.span && len > best.len))) {
          best = (len: len, span: span, first: it[start], last: it[i - 1]);
        }
        start = i;
        unit = null;
        dir = 0;
      }
    }
  }
  if (best == null) return null;
  return best.first.n < best.last.n ? (best.first, best.last) : (best.last, best.first);
}

NumberLabel? nearestLabel(List<NumberLabel> labels, double nx, double ny) {
  NumberLabel? best;
  var bd = double.infinity;
  for (final l in labels) {
    final d = math.sqrt(math.pow((nx - l.cx) / math.max(l.hw, 0.004), 2) + math.pow((ny - l.cy) / math.max(l.hh, 0.004), 2));
    if (d < bd) {
      bd = d;
      best = l;
    }
  }
  return bd <= 4 ? best : null;
}

/// 칸 경계선들을 화면 순서(작은 값부터)로, 칸 사이가 크게 벌어진 곳(위아래로 떨어진 차트 사이)에서 끊어 묶는다
List<List<double>> axisGroups(Axis ax) {
  final cells = [for (var n = ax.lo; n <= ax.hi; n++) (ax.at(n), ax.pitchAt(n))]..sort((p, q) => p.$1.compareTo(q.$1));
  final groups = <List<(double, double)>>[];
  for (final c in cells) {
    if (groups.isNotEmpty) {
      final last = groups.last.last;
      if (c.$1 - last.$1 <= 1.5 * math.max(c.$2, last.$2)) {
        groups.last.add(c);
        continue;
      }
    }
    groups.add([c]);
  }
  return [
    for (final g in groups)
      [
        g.first.$1 - g.first.$2 / 2,
        for (var i = 0; i + 1 < g.length; i++) (g[i].$1 + g[i + 1].$1) / 2,
        g.last.$1 + g.last.$2 / 2,
      ],
  ];
}

/// 두 축으로 격자 덩어리를 만든다: 단 사이가 벌어진 곳에서 덩어리를 나눈다 (위에서 아래 순).
/// 단은 아래가 작은 번호, 코는 번호가 커지는 쪽으로 rtl을 정한다
({List<GridBlock> blocks, int rowStart, int colStart, bool rtl}) blocksOf(Pair rows, Pair cols) {
  final ry = axis(rows, 'y'), cx = axis(cols, 'x');
  final xg = axisGroups(cx);
  // 코는 한 줄로 본다 (가로로 떨어진 칸은 양 끝을 잇는다)
  final xs = xg.length == 1 ? xg.first : [for (final g in xg) ...g]..sort();
  final rtl = cx.at(cx.hi) < cx.at(cx.lo);
  return (blocks: [for (final ys in axisGroups(ry)) GridBlock(xs, ys)], rowStart: ry.lo, colStart: cx.lo, rtl: rtl);
}

/// 자동으로 찾은 격자에서 기준점과 칸별 위치표를 만든다 (직접 맞추기를 자동 결과에서 시작할 때)
Pair pairFromBlocks(List<GridBlock> blocks, {required bool isRow, required int rowStart, required int colStart, required bool rtl}) {
  final p = Pair();
  final table = <(int, double)>[];
  if (isRow) {
    final rows = blocks.fold(0, (a, b) => a + b.rows);
    var i = 0;
    for (final b in blocks) {
      for (var k = 0; k < b.rows; k++, i++) {
        table.add((rowStart + rows - 1 - i, (b.ys[k] + b.ys[k + 1]) / 2));
      }
    }
    final x = blocks.map((b) => b.xs.last).reduce(math.max) - 0.004;
    final bot = table.last, top = table.first;
    p
      ..a = (Pin()
        ..x = x
        ..y = bot.$2
        ..n = bot.$1)
      ..b = (Pin()
        ..x = x
        ..y = top.$2
        ..n = top.$1);
  } else {
    final bl = blocks.reduce((a, b) => a.cols >= b.cols ? a : b);
    for (var j = 0; j < bl.cols; j++) {
      table.add((rtl ? colStart + bl.cols - 1 - j : colStart + j, (bl.xs[j] + bl.xs[j + 1]) / 2));
    }
    final y = bl.ys.last - 0.004;
    final first = table.firstWhere((t) => t.$1 == colStart), last = table.firstWhere((t) => t.$1 == colStart + bl.cols - 1);
    p
      ..a = (Pin()
        ..x = first.$2
        ..y = y
        ..n = first.$1)
      ..b = (Pin()
        ..x = last.$2
        ..y = y
        ..n = last.$1);
  }
  p
    ..table = (table..sort((a, b) => a.$1.compareTo(b.$1)))
    ..fromGrid = true;
  return p;
}
