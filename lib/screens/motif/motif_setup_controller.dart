// 모티브·원형 차트 맞추기의 컨트롤러: 영역·가운데·모양·단 경계를 고치고, 끝나면 파트에 넣는다.
// 자리는 모두 쪽 기준 0~1로 받는다. 화면(위젯)을 모른다
import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';

import '../../data/store.dart';
import '../../models/models.dart';

class MotifSetupController extends ChangeNotifier {
  MotifSetupController(this.part, {void Function()? onSave}) : _onSave = onSave ?? Store.touch {
    area = seg.area ?? const Rect.fromLTWH(0.05, 0.05, 0.9, 0.9);
    final r = seg.ring;
    // 고치는 중에 취소해도 원래 것이 바뀌지 않게 베껴서 쓴다
    ring = r == null ? null : Ring.fromJson(r.toJson());
  }

  final Part part;
  final void Function() _onSave;

  /// 모티브는 첫 구간(한 쪽)만 쓴다
  Seg get seg => part.segs.first;

  /// 0: 영역, 1: 가운데와 모양, 2: 단 경계
  int step = 0;
  late Rect area;

  /// 고치고 있는 고리. 차트 그림을 그리기 전에는 없을 수 있다
  Ring? ring;

  /// 끌고 있는 경계 점 번호, 가운데 표시면 -1 (없으면 null)
  int? drag;

  /// 점이나 가운데 표시를 누른 손가락을 뗄 때 새로 찍히지 않게
  bool _onMark = false;

  int get count => ring?.radii.length ?? 0;

  void setArea(Rect a) {
    area = a;
    notifyListeners();
  }

  void toStep(int s) {
    step = s;
    notifyListeners();
  }

  /// 차트 그림을 그린 뒤: 고리가 없거나 가운데가 그림 밖이면 그림 한가운데에 새로 둔다.
  /// shown: 그림이 차지한 범위 (쪽 기준), aspect: 쪽의 가로/세로 비율
  void placeRing(Rect shown, double aspect) {
    final old = ring;
    final inside = old != null && shown.contains(Offset(old.cx, old.cy));
    ring = old != null && inside ? (old..aspect = aspect) : Ring(cx: shown.center.dx, cy: shown.center.dy, aspect: aspect, square: old?.square ?? false);
    notifyListeners();
  }

  void setSquare(bool v) {
    ring!.square = v;
    notifyListeners();
  }

  // ---- 그림 위 손가락 (reach: 손가락이 닿은 것으로 칠 거리, 쪽 가로 단위) ----

  double _gap(double x, double y, double tx, double ty) {
    final dx = x - tx, dy = (y - ty) / ring!.aspect;
    return math.sqrt(dx * dx + dy * dy);
  }

  /// 그 자리에 있는 경계 점 번호 (없으면 null). 점은 가운데의 오른쪽에 있다
  int? _dotAt(double x, double y, double reach) {
    final r = ring!;
    for (final (i, d) in r.radii.indexed) {
      if (_gap(x, y, r.cx + d, r.cy) <= reach) return i;
    }
    return null;
  }

  /// 손가락이 닿았을 때: 경계 점이 먼저, 그다음 가운데 표시 (가운데를 끌면 고리 전체가 같이 움직인다)
  void down(double x, double y, double reach) {
    final r = ring;
    if (r == null) return;
    final i = (step == 2 ? _dotAt(x, y, reach) : null) ?? (_gap(x, y, r.cx, r.cy) <= reach ? -1 : null);
    _onMark = i != null;
    if (i != null) {
      drag = i;
      notifyListeners();
    }
  }

  void moveTo(double x, double y) {
    final i = drag, r = ring;
    if (i == null || r == null) return;
    if (i < 0) {
      r
        ..cx = x
        ..cy = y;
    } else {
      r.move(i, r.dist(x, y));
    }
    notifyListeners();
  }

  void up() {
    if (drag == null) return;
    drag = null;
    notifyListeners();
  }

  /// 탭: 가운데·모양 단계에서는 가운데를 옮기고, 단 경계 단계에서는 경계를 하나 찍는다
  void tap(double x, double y) {
    final r = ring;
    if (_onMark || r == null) return;
    if (step == 1) {
      r
        ..cx = x
        ..cy = y;
    } else {
      final d = r.dist(x, y);
      if (d > 0.002) {
        r
          ..add(d)
          ..plain = 0;
      }
    }
    notifyListeners();
  }

  void removeLast() {
    if (count == 0) return;
    ring!.radii.removeLast();
    notifyListeners();
  }

  void clear() {
    ring?.radii.clear();
    notifyListeners();
  }

  /// 같은 간격으로 채우려면 첫 단과 마지막 단을 찍어 두어야 한다
  bool get canFillEven => count >= 2;

  void fillEven(int n) {
    ring!.fillEven(n);
    notifyListeners();
  }

  /// 경계를 찍지 않았으면 단 수를 물어야 한다. 물을 때 처음 보일 값
  bool get needsPlain => !(ring?.hasRings ?? false);
  int get plainDefault => (ring?.plain ?? 0) > 0 ? ring!.plain : 10;

  /// 파트에 넣는다. plain: 경계를 찍지 않았을 때의 전체 단 수
  void apply({int? plain}) {
    final r = ring!;
    if (plain != null) r.plain = plain;
    seg
      ..area = area
      ..ring = r;
    // 단 수가 줄었으면 지금 단이 그 안에 들게
    if (part.row > part.lastRow) {
      part
        ..row = part.lastRow
        ..done = false;
    }
    _onSave();
  }
}
