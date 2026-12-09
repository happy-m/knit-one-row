// 나뉜 조각: 한 조각씩 따로 / 한 바늘에 같이 (logic/pieces.dart)
import 'package:flutter_test/flutter_test.dart';
import 'package:knit_one_row/logic/chart/pieces.dart';
import 'package:knit_one_row/logic/progress.dart';
import 'package:knit_one_row/logic/chart/row_guide.dart';
import 'package:knit_one_row/models/models.dart';

import 'helpers.dart';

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

void main() {
  test('나뉜 구간 찾기', () {
    final z = split().splitZones;
    expect(z.length, 1);
    expect((z.single.from, z.single.to, z.single.count), (1, 4, 2));
  });

  test('같이 뜨면 두 조각 코 수를 합친다', () {
    final p = split()..setPieceMode('together');
    expect(p.stitchesAt(1), 8);
    expect(p.pieceLabel, isNull);
  });

  test('따로: 첫째 조각(차트 오른쪽)을 다 뜨면 둘째 조각 1단으로, 다 뜨면 이어서', () {
    final p = split()..setPieceMode('apart');
    expect(p.piece, 1);
    expect(p.pieceLabel, '첫째 조각');
    expect(p.stitchesAt(1), 4);
    for (var i = 0; i < 3; i++) {
      p.nextRow();
    }
    expect(p.row, 4);
    expect(p.nextRow(), StepResult.piece);
    expect((p.row, p.piece), (1, 0));
    expect(p.piecesDone, [1]);
    expect(p.pieceLabel, '둘째 조각');
    for (var i = 0; i < 3; i++) {
      p.nextRow();
    }
    expect(p.nextRow(), StepResult.next);
    expect(p.row, 5);
    expect(p.rowGuide!.text, '두 조각을 이어서 떠요');
    // 거꾸로
    p.prevRow();
    expect((p.row, p.piece), (4, 0));
    expect(p.piecesDone, [1]);
    for (var i = 0; i < 3; i++) {
      p.prevRow();
    }
    expect(p.row, 1);
    p.prevRow();
    expect((p.row, p.piece), (4, 1));
    expect(p.piecesDone, isEmpty);
  });

  test('차트 왼쪽 조각부터 고를 수 있다', () {
    final p = split()..setPieceMode('apart', firstRight: false);
    expect(p.piece, 0);
    expect(p.pieceLabel, '첫째 조각');
  });

  test('조각 바꾸기: 조각마다 멈춘 단을 기억한다', () {
    final p = split()..setPieceMode('apart');
    p.nextRow();
    expect((p.row, p.piece), (2, 1));
    p.switchPiece(0);
    expect((p.row, p.piece), (1, 0));
    p.switchPiece(1);
    expect((p.row, p.piece), (2, 1));
  });

  test('따로 뜨면 진행률에 다른 조각도 센다', () {
    final p = split()..setPieceMode('apart');
    expect(p.pieceTotalExtra, 4);
    for (var i = 0; i < 4; i++) {
      p.nextRow();
    }
    // 오른쪽 4단을 다 뜨고 왼쪽 1단: 뜬 단 4 / 전체 10
    expect(p.progressFrac, closeTo(0.4, 1e-9));
  });

  test('저장했다 불러와도 조각 상태가 그대로', () {
    final p = split()..setPieceMode('apart', firstRight: false);
    p.nextRow();
    p.switchPiece(1);
    final q = Part.fromJson(p.toJson());
    expect((q.pieceMode, q.pieceFirstRight, q.piece, q.pieceZone), ('apart', false, 1, 1));
    expect(q.pieceRows, {0: 2});
  });
}
