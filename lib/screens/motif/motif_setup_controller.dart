// 모티브·원형 차트 맞추기의 컨트롤러: 영역·가운데·모양·단 경계를 고치고, 끝나면 파트에 넣는다.
// 자리는 모두 쪽 기준 0~1로 받는다. 화면(위젯)을 모른다
import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';

import '../../data/store.dart';
import '../../models/models.dart';

/// 탭의 결과: 찍었음, 시작 고리 안쪽이라 못 찍음, 이미 찍은 단과 너무 가까워 못 찍음, 아무 일 없음
enum MotifTap { done, inStart, tooClose, none }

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

  /// 끌고 있는 것: 경계 점 번호, 가운데 표시면 dragCenter, 시작 고리면 dragStart (없으면 null)
  int? drag;
  static const dragCenter = -1, dragStart = -2;

  /// 손가락이 닿은 자리와, 거기서 끌기로 칠 만큼 움직였는지 (그냥 떼면 탭이다)
  double _px = 0, _py = 0, _slop = 0;
  bool _moved = false;

  /// 시작 고리를 잡은 자리와 고리 사이의 거리 (끌 때 고리가 손가락으로 튀지 않게)
  double _startOff = 0;

  /// 찍은 차례 (방금 찍은 단을 지우는 데 쓴다)
  final List<double> _added = [];

  int get count => ring?.radii.length ?? 0;
  bool get hasStart => (ring?.start ?? 0) > 0;

  void setArea(Rect a) {
    area = a;
    notifyListeners();
  }

  void toStep(int s) {
    step = s;
    notifyListeners();
  }

  /// 차트 그림을 그린 뒤: 고리가 없거나 가운데가 그림 밖이면 그림 한가운데에 새로 둔다 (시작 고리도 작게 넣어 둔다).
  /// shown: 그림이 차지한 범위 (쪽 기준), aspect: 쪽의 가로/세로 비율
  void placeRing(Rect shown, double aspect) {
    final old = ring;
    final inside = old != null && shown.contains(Offset(old.cx, old.cy));
    ring = old != null && inside
        ? (old..aspect = aspect)
        : Ring(cx: shown.center.dx, cy: shown.center.dy, aspect: aspect, square: old?.square ?? false, start: _startSize(shown.width));
    notifyListeners();
  }

  double _startSize(double width) => width * 0.04;

  void setSquare(bool v) {
    ring!.square = v;
    notifyListeners();
  }

  /// 시작 고리를 넣거나 뺀다
  void toggleStart() {
    final r = ring!;
    if (r.start > 0) {
      r.start = 0;
    } else {
      r.start = _startSize(area.width);
      if (r.radii.isNotEmpty && r.start > r.radii.first / 2) r.start = r.radii.first / 2;
    }
    notifyListeners();
  }

  // ---- 그림 위 손가락 (거리는 모두 쪽 가로 단위) ----

  double _gap(double x, double y, double tx, double ty) {
    final dx = x - tx, dy = (y - ty) / ring!.aspect;
    return math.sqrt(dx * dx + dy * dy);
  }

  /// 손가락이 닿았을 때: reach 안에서 가장 가까운 것을 잡는다 (경계 점은 가운데의 오른쪽, 시작 고리 손잡이는 왼쪽으로 grip만큼 떨어진 곳).
  /// slop보다 적게 움직이고 떼면 끌기가 아니라 탭이다
  void down(double x, double y, double reach, {double slop = 0, double grip = 0}) {
    final r = ring;
    if (r == null) return;
    int? hit;
    var best = reach;
    void test(int id, double tx) {
      final g = _gap(x, y, tx, r.cy);
      if (g <= best) {
        best = g;
        hit = id;
      }
    }

    test(dragCenter, r.cx);
    if (step == 2) {
      if (r.start > 0) test(dragStart, r.cx - r.start - grip);
      for (final (i, d) in r.radii.indexed) {
        test(i, r.cx + d);
      }
    }
    _px = x;
    _py = y;
    _slop = slop;
    _moved = false;
    _startOff = r.dist(x, y) - r.start;
    if (hit != drag) {
      drag = hit;
      notifyListeners();
    }
  }

  void moveTo(double x, double y) {
    final i = drag, r = ring;
    if (i == null || r == null) return;
    if (!_moved && _gap(x, y, _px, _py) < _slop) return;
    _moved = true;
    if (i == dragCenter) {
      r
        ..cx = x
        ..cy = y;
    } else if (i == dragStart) {
      r.moveStart(r.dist(x, y) - _startOff);
    } else {
      final before = r.radii[i];
      r.move(i, r.dist(x, y));
      final k = _added.indexOf(before);
      if (k >= 0) _added[k] = r.radii[i];
    }
    notifyListeners();
  }

  void up() {
    if (drag == null) return;
    drag = null;
    notifyListeners();
  }

  /// 탭: 가운데·모양 단계에서는 가운데를 옮기고, 단 경계 단계에서는 경계를 하나 찍는다.
  /// 끌고 난 뒤의 탭은 세지 않는다. 이미 찍은 경계에서 minGap 안이면 찍지 않는다
  MotifTap tap(double x, double y, {double minGap = 0}) {
    final r = ring;
    if (_moved || r == null) return MotifTap.none;
    if (step == 1) {
      r
        ..cx = x
        ..cy = y;
      notifyListeners();
      return MotifTap.done;
    }
    final d = r.dist(x, y);
    if (d <= r.start + 0.002) return r.start > 0 ? MotifTap.inStart : MotifTap.none;
    if (r.radii.any((e) => (e - d).abs() < math.max(minGap, 0.0005))) return MotifTap.tooClose;
    r
      ..add(d)
      ..plain = 0;
    _added.add(d);
    notifyListeners();
    return MotifTap.done;
  }

  /// 방금 찍은 단을 지운다. 찍은 차례를 모르면(전에 저장한 것, 같은 간격으로 채운 것) 맨 바깥 단
  void undoLast() {
    final r = ring;
    if (r == null || r.radii.isEmpty) return;
    while (_added.isNotEmpty) {
      if (r.radii.remove(_added.removeLast())) return notifyListeners();
    }
    r.radii.removeLast();
    notifyListeners();
  }

  void clear() {
    ring?.radii.clear();
    _added.clear();
    notifyListeners();
  }

  /// 같은 간격으로 채우려면 첫 단과 마지막 단을 찍어 두어야 한다
  bool get canFillEven => count >= 2;

  void fillEven(int n) {
    ring!.fillEven(n);
    _added.clear();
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
