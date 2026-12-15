// 모티브·원형 차트: 단 고리 계산, 파트 범위·저장, 뜨기 컨트롤러 (models/ring.dart, screens/motif/motif_knit_controller.dart)
import 'package:flutter_test/flutter_test.dart';
import 'package:knit_one_row/logic/chart/pieces.dart';
import 'package:knit_one_row/logic/progress.dart';
import 'package:knit_one_row/models/models.dart';
import 'package:knit_one_row/screens/knit/knit_controller.dart';
import 'package:knit_one_row/screens/motif/motif_knit_controller.dart';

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
}
