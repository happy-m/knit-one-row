// 모티브·원형 차트의 단 고리: 가운데에서 바깥으로 한 바퀴가 한 단. 단이 끝나는 자리(반지름)를 사용자가 하나씩 찍는다
import 'dart:math' as math;

class Ring {
  Ring({required this.cx, required this.cy, required this.aspect, this.square = false, List<double>? radii, this.plain = 0, this.start = 0}) : radii = radii ?? [];

  /// 가운데 (쪽 기준 0~1)
  double cx, cy;

  /// 쪽의 가로/세로 비율 (세로 거리를 가로 단위로 바꾸는 데 쓴다)
  double aspect;

  /// 단이 도는 모양: 사각이면 true, 원이면 false
  bool square;

  /// 단이 끝나는 자리들: 가운데에서 잰 거리 (쪽 가로를 1로), 안쪽 단부터
  List<double> radii;

  /// 시작 고리(가운데 코잡기 부분)의 크기. 1단은 여기서부터다. 0이면 없음 (가운데 점부터)
  double start;

  /// 단 경계를 찍지 않고 단 수만 셀 때의 전체 단 수
  int plain;

  /// 전체 단 수
  int get n => radii.isNotEmpty ? radii.length : plain;

  /// 띠를 그릴 수 있는지 (단 경계를 찍었는지)
  bool get hasRings => radii.isNotEmpty;

  /// 가운데에서 그 자리까지의 거리 (쪽 가로 단위). 사각은 가로·세로 중 먼 쪽
  double dist(double x, double y) {
    final dx = (x - cx).abs(), dy = (y - cy).abs() / aspect;
    return square ? math.max(dx, dy) : math.sqrt(dx * dx + dy * dy);
  }

  /// 그 자리가 몇 단인지. 가장 바깥 단보다 밖이면 null
  int? rowAt(double x, double y) {
    final d = dist(x, y);
    for (final (i, r) in radii.indexed) {
      if (d <= r) return i + 1;
    }
    return null;
  }

  /// 그 단의 안쪽·바깥쪽 거리
  (double, double) bandOf(int row) {
    final i = (row - 1).clamp(0, radii.length - 1);
    return (i > 0 ? radii[i - 1] : start, radii[i]);
  }

  /// 단 경계를 하나 더한다 (안쪽부터 차례가 되게 끼운다)
  void add(double r) {
    radii
      ..add(r)
      ..sort();
  }

  /// i번째 경계를 옮긴다. 이웃 경계를 넘지 않는다
  void move(int i, double r) {
    final lo = (i > 0 ? radii[i - 1] : start) + 0.002;
    final hi = i + 1 < radii.length ? radii[i + 1] - 0.002 : double.infinity;
    radii[i] = r.clamp(lo, hi < lo ? lo : hi);
  }

  /// 시작 고리의 크기를 바꾼다. 1단 경계를 넘지 않는다
  void moveStart(double r) {
    final hi = radii.isEmpty ? double.infinity : radii.first - 0.002;
    start = r.clamp(0.002, hi < 0.002 ? 0.002 : hi);
  }

  /// 가장 안쪽과 가장 바깥쪽 경계 사이를 같은 간격으로 나눠 count단으로 만든다
  void fillEven(int count) {
    if (radii.length < 2 || count < 2) return;
    final a = radii.first, b = radii.last;
    radii = [for (var i = 0; i < count; i++) a + (b - a) * i / (count - 1)];
  }

  Map<String, Object?> toJson() => {'cx': cx, 'cy': cy, 'aspect': aspect, 'square': square, 'radii': radii, if (plain > 0) 'plain': plain, if (start > 0) 'start': start};

  static Ring? fromJson(Object? j) => j is! Map
      ? null
      : Ring(
          cx: (j['cx'] as num).toDouble(),
          cy: (j['cy'] as num).toDouble(),
          aspect: (j['aspect'] as num).toDouble(),
          square: j['square'] == true,
          radii: [for (final x in (j['radii'] as List?) ?? const []) (x as num).toDouble()],
          plain: (j['plain'] as num?)?.toInt() ?? 0,
          start: (j['start'] as num?)?.toDouble() ?? 0,
        );
}
