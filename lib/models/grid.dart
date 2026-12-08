// 격자 자료: 격자 덩어리, PDF에서 읽은 번호 글자, 직접 맞추기의 기준점. 계산은 logic/에 있다
import 'dart:ui' show Rect;

/// 이어진 격자 한 덩어리. 선 위치는 위→아래, 왼→오른쪽 순서
class GridBlock {
  GridBlock(this.xs, this.ys);

  /// 세로 선의 x 위치들, 가로 선의 y 위치들
  final List<double> xs;
  final List<double> ys;

  int get cols => xs.length - 1;
  int get rows => ys.length - 1;
}

/// PDF 글자에서 읽은 숫자 하나 (격자와 같은 좌표계)
class NumberLabel {
  const NumberLabel(this.n, this.cx, this.cy, [this.hw = 0.004, this.hh = 0.004]);
  final int n;
  final double cx, cy;

  /// 글자 상자의 반폭·반높이 (쪽 기준 0~1)
  final double hw, hh;
}

/// 격자 덩어리들을 모두 감싸는 범위 (쪽 기준 0~1)
Rect boundsOf(List<GridBlock> blocks) {
  var r = Rect.fromLTRB(blocks.first.xs.first, blocks.first.ys.first, blocks.first.xs.last, blocks.first.ys.last);
  for (final b in blocks) {
    r = r.expandToInclude(Rect.fromLTRB(b.xs.first, b.ys.first, b.xs.last, b.ys.last));
  }
  return r;
}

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

