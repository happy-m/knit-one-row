// 뜨기 화면 컨트롤러: 누른 것에 따라 파트가 어떻게 바뀌고 화면에 무엇을 알리는지 (screens/knit/knit_controller.dart)
import 'package:flutter_test/flutter_test.dart';
import 'package:knit_one_row/logic/chart/pieces.dart';
import 'package:knit_one_row/models/models.dart';
import 'package:knit_one_row/screens/knit/knit_controller.dart';

import 'helpers.dart';

Project proj() => Project(id: 'x', name: '큐브벨', size: '', fileName: '', fileSize: 0, pages: 1, created: 0);

/// 컨트롤러와, 알린 일·저장 횟수를 모으는 곳
class Rig {
  Rig(Part p) : c = KnitController(project: proj(), part: p, onSave: () {}) {
    c.events.listen(events.add);
  }
  final KnitController c;
  final events = <KnitEvent>[];

  List<String> get messages => [for (final e in events) if (e is KnitMessage) e.text];
}

/// rows단 × cols코 격자에서 r단 j번째 칸(왼쪽부터 0) 가운데 (x, y)
(double, double) at(int rows, int cols, int r, int j) => ((j + 0.5) / cols, (rows - r + 0.5) / rows);

Part chart({int rows = 6, int cols = 4}) {
  final p = flatPart(rows: rows);
  p.segs[0].blocks = [block(rows, cols: cols)];
  return p;
}

void main() {
  test('다음 단: 한 단 올라가고 지금 단을 따라간다', () {
    final r = Rig(chart());
    r.c.next();
    expect(r.c.part.row, 2);
    expect(r.c.part.touched, isTrue);
    expect(r.events.whereType<KnitFollow>().length, 1);
    expect(r.messages, isEmpty);
  });

  test('구간 반복이 다시 시작되면 알린다', () {
    final p = chart()..ranges.add(RepRange(id: 'a', from: 1, to: 2, times: 3));
    final r = Rig(p);
    r.c.next();
    r.c.next();
    expect(p.row, 1);
    expect(r.messages, ['1~2단 반복 2/3회차']);
  });

  test('첫 단에서 이전 단', () {
    final r = Rig(chart());
    r.c.prev();
    expect(r.messages, ['첫 단입니다']);
    expect(r.c.part.row, 1);
  });

  test('단 이동: 범위 밖이면 안내만', () {
    final r = Rig(chart());
    r.c.goTo(9);
    expect(r.messages, ['1~6단 사이로 적어주세요']);
    r.c.goTo(4);
    expect(r.c.part.row, 4);
    expect(r.messages.last, '4단으로 이동했습니다');
  });

  test('지금 단 칸을 탭하면 칸 표시, 다시 탭하면 지운다', () {
    final r = Rig(chart());
    final (x, y) = at(6, 4, 1, 3); // 1단 오른쪽 끝 칸 = 1번 (겉면은 오른쪽부터)
    r.c.tap(x, y);
    expect(r.c.part.mark, 1);
    r.c.tap(x, y);
    expect(r.c.part.mark, isNull);
  });

  test('다른 단을 탭하면 길게 누르라고 알린다', () {
    final r = Rig(chart());
    final (x, y) = at(6, 4, 3, 0);
    r.c.tap(x, y);
    expect(r.messages, ['다른 단으로 가려면 그 단을 길게 누르세요']);
    expect(r.c.part.mark, isNull);
  });

  test('뜨지 않는 칸은 표시하지 않는다', () {
    final p = chart();
    p.segs[0].cells = [for (var i = 0; i < 6; i++) [(1, 2)]];
    final r = Rig(p);
    final (x, y) = at(6, 4, 1, 3);
    r.c.tap(x, y);
    expect(r.messages, ['이 단에서는 뜨지 않는 칸이에요']);
  });

  test('길게 누르기: 다른 단이면 그 단으로, 지금 단 칸이면 기호표와 비교', () {
    final r = Rig(chart());
    final (x3, y3) = at(6, 4, 3, 0);
    r.c.longPress(x3, y3);
    expect(r.c.part.row, 3);
    final (x, y) = at(6, 4, 3, 0);
    r.c.longPress(x, y);
    final e = r.events.whereType<KnitCompareCell>().single;
    expect(e.label, '3단 4번 칸');
    expect(e.page, 1);
  });

  test('핀: 꽂을 준비 후 탭한 칸에 꽂는다', () {
    final r = Rig(chart());
    r.c.armPin('S');
    expect(r.c.arming, 'S');
    final (x, y) = at(6, 4, 2, 0);
    r.c.tap(x, y);
    expect(r.c.arming, isNull);
    expect(r.c.part.pins['S']!.label, '2단 1번 칸');
    expect(r.messages.last, 'Start 핀을 꽂았습니다 · 2단 1번 칸');
    r.c.unpin('S');
    expect(r.c.part.pins, isEmpty);
  });

  test('반복 단 고르기: 두 단을 탭하면 작은 단부터 돌려준다', () async {
    final r = Rig(chart());
    final f = r.c.pickRows();
    final (x5, y5) = at(6, 4, 5, 0);
    final (x2, y2) = at(6, 4, 2, 0);
    r.c.tap(x5, y5);
    expect(r.c.pickFrom, 5);
    r.c.tap(x2, y2);
    expect(await f, (2, 5));
    expect(r.c.picking, isNull);
  });

  group('나뉜 조각', () {
    /// 1~4단은 두 조각 (왼쪽 4코, 오른쪽 4코), 5~6단은 이어서 10코
    Part split() {
      final p = flatPart(rows: 6);
      p.segs[0]
        ..blocks = [block(6, cols: 10)]
        ..cells = [
          [(0, 9)],
          [(0, 9)],
          [(0, 3), (6, 9)],
          [(0, 3), (6, 9)],
          [(0, 3), (6, 9)],
          [(0, 3), (6, 9)],
        ];
      return p;
    }

    test('나뉜 단이면 한 번만 묻는다', () {
      final r = Rig(split());
      r.c.maybeAskPieces();
      r.c.maybeAskPieces();
      expect(r.events.whereType<KnitAskPieces>().length, 1);
    });

    test('조각 칩으로 다른 조각으로 바꾼다', () {
      final p = split()..setPieceMode('apart');
      final r = Rig(p);
      expect(r.c.otherPieces, [0]);
      r.c.switchPiece(0);
      expect((p.row, p.piece), (1, 0));
      expect(r.messages.last, '왼쪽 조각 1단으로 바꿨어요');
    });

    test('한 조각을 다 뜨면 다음 조각으로 넘어가며 알린다', () {
      final p = split()..setPieceMode('apart');
      final r = Rig(p);
      for (var i = 0; i < 4; i++) {
        r.c.next();
      }
      expect((p.row, p.piece), (1, 0));
      expect(r.messages.last, '오른쪽 조각을 다 떴어요 · 이제 왼쪽 조각 1단부터 떠요');
    });

    test('정하고 나면 지금 단을 따라가고 저장한다', () {
      var saved = 0;
      final p = split();
      final c = KnitController(project: proj(), part: p, onSave: () => saved++);
      final ev = <KnitEvent>[];
      c.events.listen(ev.add);
      p.setPieceMode('apart');
      c.piecesChosen();
      expect(ev.whereType<KnitFollow>().length, 1);
      expect(saved, 1);
    });
  });

  test('기호 설명 켜고 끄기', () {
    final r = Rig(chart());
    r.c.setLegend(true);
    expect(r.c.legendOn, isTrue);
    r.c.setLegend(false);
    expect(r.c.legendOn, isFalse);
  });
}
