// 모티브·원형 차트: 단 고리 계산, 파트 범위·저장, 뜨기 컨트롤러 (models/ring.dart, screens/motif/motif_knit_controller.dart)
import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:knit_one_row/logic/chart/pieces.dart';
import 'package:knit_one_row/logic/progress.dart';
import 'package:knit_one_row/models/models.dart';
import 'package:knit_one_row/screens/knit/knit_controller.dart';
import 'package:knit_one_row/screens/motif/motif_knit_controller.dart';
import 'package:knit_one_row/screens/motif/motif_setup_controller.dart';

Project proj(Part p) => Project(id: 'x', name: '블랭킷', size: '', fileName: '', fileSize: 0, pages: 2, created: 0)..parts.add(p);

Part motif(Ring r) {
  final p = Part(id: 'm', name: '모티브', kind: PartKind.circ, pages: [1]);
  p.segs.first.ring = r;
  return p;
}

void main() {
  group('단 고리', () {
    test('원: 가운데에서 잰 거리로 단을 찾는다. 세로는 쪽 비율로 가로 단위로 바꾼다', () {
      final r = Ring(cx: 0.5, cy: 0.5, aspect: 0.5, radii: [0.1, 0.2, 0.3]);
      expect(r.rowAt(0.55, 0.5), 1);
      expect(r.rowAt(0.65, 0.5), 2);
      // 세로 0.05는 가로 단위로 0.1
      expect(r.dist(0.5, 0.55), closeTo(0.1, 1e-9));
      expect(r.rowAt(0.5, 0.56), 2);
      expect(r.rowAt(0.9, 0.5), isNull);
      expect(r.bandOf(1), (0, 0.1));
      expect(r.bandOf(3), (0.2, 0.3));
    });

    test('사각: 가로·세로 중 먼 쪽이 거리', () {
      final r = Ring(cx: 0.5, cy: 0.5, aspect: 1, square: true, radii: [0.1, 0.2]);
      expect(r.rowAt(0.59, 0.59), 1);
      expect(r.rowAt(0.52, 0.65), 2);
      final c = Ring(cx: 0.5, cy: 0.5, aspect: 1, radii: [0.1, 0.2]);
      expect(c.rowAt(0.59, 0.59), 2);
    });

    test('찍은 순서와 상관없이 안쪽부터, 옮길 때는 이웃을 넘지 않는다', () {
      final r = Ring(cx: 0, cy: 0, aspect: 1)
        ..add(0.3)
        ..add(0.1)
        ..add(0.2);
      expect(r.radii, [0.1, 0.2, 0.3]);
      r.move(1, 0.5);
      expect(r.radii[1], closeTo(0.298, 1e-9));
      r.move(0, 0);
      expect(r.radii[0], closeTo(0.002, 1e-9));
    });

    test('같은 간격으로 채우기', () {
      final r = Ring(cx: 0, cy: 0, aspect: 1, radii: [0.1, 0.5])..fillEven(5);
      expect(r.n, 5);
      expect(r.radii[2], closeTo(0.3, 1e-9));
    });

    test('경계를 안 찍으면 적어 둔 단 수', () {
      final r = Ring(cx: 0, cy: 0, aspect: 1, plain: 12);
      expect((r.n, r.hasRings), (12, false));
    });
  });

  group('모티브 파트', () {
    test('단 범위는 1단부터 고리 수까지, 뜨는 방식 없이 바로 뜬다', () {
      final p = Part(id: 'm', name: '모티브', kind: PartKind.circ, pages: [1]);
      expect(p.ready, isFalse);
      p.segs.first.ring = Ring(cx: 0.5, cy: 0.5, aspect: 0.7, square: true, radii: [0.1, 0.2, 0.3]);
      expect((p.ready, p.firstRow, p.lastRow, p.totalRows), (true, 1, 3, 3));
      expect(p.splitZones, isEmpty);
      expect(p.stitchesAt(1), isNull);
    });

    test('저장했다 읽어도 고리가 남는다', () {
      final q = Part.fromJson(motif(Ring(cx: 0.4, cy: 0.6, aspect: 0.7, square: true, radii: [0.1, 0.25])).toJson());
      final r = q.segs.first.ring!;
      expect((q.kind, r.cx, r.cy, r.aspect, r.square), (PartKind.circ, 0.4, 0.6, 0.7, true));
      expect(r.radii, [0.1, 0.25]);
    });

    test('마지막 단을 넘기면 완료', () {
      final p = motif(Ring(cx: 0, cy: 0, aspect: 1, radii: [0.1, 0.2]));
      p.nextRow();
      expect(p.row, 2);
      p.nextRow();
      expect(p.done, isTrue);
    });
  });

  group('모티브 뜨기 컨트롤러', () {
    MotifKnitController rig(Part p, List<KnitEvent> ev) {
      final c = MotifKnitController(project: proj(p), part: p, onSave: () {})..open();
      c.events.listen(ev.add);
      return c;
    }

    test('다음 단, 마지막 단까지 뜨면 알린다', () {
      final ev = <KnitEvent>[];
      final c = rig(motif(Ring(cx: 0.5, cy: 0.5, aspect: 1, radii: [0.1, 0.2])), ev);
      c.next();
      expect(c.part.row, 2);
      c.next();
      expect(c.part.done, isTrue);
      expect([for (final e in ev) if (e is KnitMessage) e.text], contains('마지막 단까지 떴습니다.'));
    });

    test('반복 단 고르기: 고리를 탭한다', () async {
      final c = rig(motif(Ring(cx: 0.5, cy: 0.5, aspect: 1, radii: [0.1, 0.2, 0.3])), []);
      final f = c.pickRows();
      c.tap(0.75, 0.5);
      c.tap(0.65, 0.5);
      expect(await f, (2, 3));
    });

    test('핀은 탭한 단 이름으로 꽂힌다', () {
      final c = rig(motif(Ring(cx: 0.5, cy: 0.5, aspect: 1, radii: [0.1, 0.2])), []);
      c.armPin('S');
      c.tap(0.65, 0.5);
      expect(c.part.pins['S']!.label, '2단');
    });
  });

  group('모티브 맞추기 컨트롤러', () {
    MotifSetupController rig({Ring? ring}) {
      final p = Part(id: 'm', name: '모티브', kind: PartKind.circ, pages: [1]);
      p.segs.first.ring = ring;
      return MotifSetupController(p, onSave: () {})..placeRing(const Rect.fromLTWH(0, 0, 1, 1), 1);
    }

    test('처음에는 그림 한가운데에 가운데를 둔다. 가운데·모양 단계의 탭은 가운데를 옮긴다', () {
      final c = rig()..toStep(1);
      expect((c.ring!.cx, c.ring!.cy), (0.5, 0.5));
      c
        ..down(0.3, 0.4, 0.02)
        ..tap(0.3, 0.4);
      expect((c.ring!.cx, c.ring!.cy, c.count), (0.3, 0.4, 0));
    });

    test('단 경계 단계의 탭은 경계를 찍는다. 하나 지우기, 전체 지우기, 같은 간격으로 채우기', () {
      final c = rig()..toStep(2);
      for (final x in [0.6, 0.8, 0.7]) {
        c
          ..down(x, 0.5, 0.02)
          ..tap(x, 0.5);
      }
      expect(c.count, 3);
      expect(c.ring!.radii[1], closeTo(0.2, 1e-9));
      c.undoLast();
      expect((c.count, c.canFillEven), (2, true));
      c.fillEven(5);
      expect(c.count, 5);
      c.clear();
      expect((c.count, c.needsPlain, c.canFillEven), (0, true, false));
    });

    test('경계 점을 끌면 그 단의 크기가, 가운데 표시를 끌면 위치가 바뀐다. 끈 뒤의 탭은 찍지 않는다', () {
      final c = rig(ring: Ring(cx: 0.5, cy: 0.5, aspect: 1, radii: [0.1, 0.2]))..toStep(2);
      c.down(0.7, 0.5, 0.02);
      expect(c.drag, 1);
      c
        ..moveTo(0.75, 0.5)
        ..up()
        ..tap(0.75, 0.5);
      expect(c.count, 2);
      expect(c.ring!.radii[1], closeTo(0.25, 1e-9));
      c.down(0.5, 0.5, 0.02);
      expect(c.drag, -1);
      c
        ..moveTo(0.4, 0.45)
        ..up();
      expect((c.ring!.cx, c.ring!.cy, c.drag), (0.4, 0.45, null));
    });

    test('끝내면 파트에 넣는다. 고치다 그만두면 원래 고리는 그대로', () {
      final p = Part(id: 'm', name: '모티브', kind: PartKind.circ, pages: [1])..row = 5;
      p.segs.first.ring = Ring(cx: 0.5, cy: 0.5, aspect: 1, radii: [0.1, 0.2, 0.3, 0.4, 0.45]);
      var saved = 0;
      final c = MotifSetupController(p, onSave: () => saved++)
        ..placeRing(const Rect.fromLTWH(0, 0, 1, 1), 1)
        ..undoLast()
        ..undoLast();
      expect(p.segs.first.ring!.n, 5);
      c.apply();
      expect((p.segs.first.ring!.n, p.row, saved), (3, 3, 1));
    });

    test('경계를 안 찍고 끝내면 적은 단 수로', () {
      final c = rig();
      expect((c.needsPlain, c.plainDefault), (true, 10));
      c.apply(plain: 12);
      expect((c.part.lastRow, c.part.segs.first.ring!.hasRings), (12, false));
    });

    test('점 가까이를 탭하면(움직이지 않고 떼면) 끌기가 아니라 새 단이 찍힌다. 거의 겹치면 안 찍는다', () {
      final c = rig(ring: Ring(cx: 0.5, cy: 0.5, aspect: 1, radii: [0.2]))..toStep(2);
      c
        ..down(0.69, 0.5, 0.02, slop: 0.008)
        ..moveTo(0.692, 0.5)
        ..up();
      expect(c.ring!.radii, [0.2]);
      expect(c.tap(0.69, 0.5, minGap: 0.005), MotifTap.done);
      expect(c.count, 2);
      expect(c.tap(0.702, 0.5, minGap: 0.005), MotifTap.tooClose);
      expect(c.count, 2);
    });

    test('방금 찍은 단 지우기는 맨 바깥이 아니라 마지막에 찍은 단을 지운다 (끌어 옮긴 뒤에도)', () {
      final c = rig()..toStep(2);
      for (final x in [0.6, 0.9, 0.7]) {
        c
          ..down(x, 0.3, 0)
          ..tap(x, 0.3);
      }
      final mid = c.ring!.radii[1];
      c
        ..down(0.5 + mid, 0.5, 0.02)
        ..moveTo(0.5 + mid + 0.03, 0.5)
        ..up()
        ..undoLast();
      expect(c.count, 2);
      expect(c.ring!.radii.last, closeTo(c.ring!.dist(0.9, 0.3), 1e-9));
      c.undoLast();
      expect(c.ring!.radii.single, closeTo(c.ring!.dist(0.6, 0.3), 1e-9));
    });

    test('시작 고리: 새 차트에는 작게 들어가고, 손잡이를 끌어 크기를 바꾸고, 빼거나 다시 넣는다. 1단 띠는 시작 고리 밖부터', () {
      final c = rig()..toStep(2);
      final s = c.ring!.start;
      expect(s, greaterThan(0));
      expect(c.tap(0.5 + s / 2, 0.5), MotifTap.inStart);
      c
        ..down(0.5 - s - 0.03, 0.5, 0.02, grip: 0.03)
        ..moveTo(0.5 - s - 0.05, 0.5)
        ..up();
      expect(c.drag, null);
      expect(c.ring!.start, closeTo(s + 0.02, 1e-9));
      c
        ..down(0.8, 0.5, 0)
        ..tap(0.8, 0.5);
      expect(c.ring!.bandOf(1).$1, closeTo(s + 0.02, 1e-9));
      c.toggleStart();
      expect((c.hasStart, c.ring!.bandOf(1).$1), (false, 0.0));
      c.toggleStart();
      expect(c.hasStart, true);
      final back = Ring.fromJson(c.ring!.toJson())!;
      expect(back.start, c.ring!.start);
    });

    test('전에 저장한 차트는 시작 고리 없이 그대로 열린다', () {
      final c = rig(ring: Ring.fromJson({'cx': 0.5, 'cy': 0.5, 'aspect': 1, 'radii': [0.1, 0.2]}));
      expect((c.hasStart, c.ring!.bandOf(1)), (false, (0.0, 0.1)));
    });
  });
}
