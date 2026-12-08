// 단마다 뜨는 칸과 단마다 센 코 번호 (logic/stitch_cells.dart, models/seg.dart)
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:knit_one_row/logic/progress.dart';
import 'package:knit_one_row/logic/stitch_cells.dart';
import 'package:knit_one_row/models/models.dart';

import 'helpers.dart';

/// 흰 바탕에 세로선을 줄마다 원하는 곳에만 그린 회색 그림
(Uint8List, int, int) drawn(GridBlock b, List<List<int>> linesPerRow, {int w = 400, int h = 200}) {
  final g = Uint8List(w * h)..fillRange(0, w * h, 255);
  for (var i = 0; i < b.rows; i++) {
    final y0 = (b.ys[i] * h).round(), y1 = (b.ys[i + 1] * h).round();
    for (final k in linesPerRow[i]) {
      final x = (b.xs[k] * w).round();
      for (var y = y0; y < y1; y++) {
        g[y * w + x] = 0;
      }
    }
    // 가로선
    for (var x = (b.xs.first * w).round(); x <= (b.xs.last * w).round(); x++) {
      g[y0 * w + x] = 0;
    }
  }
  return (g, w, h);
}

void main() {
  group('뜨는 칸 찾기', () {
    final b = GridBlock([for (var k = 0; k <= 8; k++) 0.1 + 0.1 * k], [0.1, 0.3, 0.5]);

    test('위 줄은 가운데 4칸만, 아래 줄은 8칸 모두', () {
      final img = drawn(b, [
        [2, 3, 4, 5, 6],
        [0, 1, 2, 3, 4, 5, 6, 7, 8],
      ]);
      final c = findInsideCells(img.$1, img.$2, img.$3, [b])!;
      expect(c[0], [(2, 5)]);
      expect(c[1], [(0, 7)]);
    });

    test('선을 거의 못 찾으면 믿지 않는다', () {
      final img = drawn(b, [
        [0, 1],
        [7, 8],
      ]);
      expect(findInsideCells(img.$1, img.$2, img.$3, [b]), isNull);
    });
  });

  group('단마다 센 코 번호', () {
    // 4단, 8칸. 맨 위(4단)는 2~5칸, 3단은 1~6칸, 아래 두 단은 전부
    Seg seg() => Seg(1)
      ..blocks = [block(4, cols: 8)]
      ..cells = [
        [(2, 5)],
        [(1, 6)],
        [(0, 7)],
        [(0, 7)],
      ];

    test('코 수와 최대 코 수', () {
      final s = seg();
      expect([for (var r = 1; r <= 4; r++) s.stitchesIn(r)], [8, 8, 6, 4]);
      expect(s.stitchesVary, isTrue);
      expect(s.maxStitches, 8);
    });

    test('겉면(오른쪽부터)과 안면(왼쪽부터) 번호', () {
      final s = seg();
      // 4단 칸 2~5 (x 0.25~0.75). 오른쪽 끝 칸(5)이 1번
      expect(s.stitchAt(4, 0.7, fromRight: true), 1);
      expect(s.stitchAt(4, 0.3, fromRight: true), 4);
      expect(s.stitchAt(4, 0.3, fromRight: false), 1);
      // 뜨지 않는 칸
      expect(s.stitchAt(4, 0.05, fromRight: true), isNull);
      expect(s.stitchSpan(4, 1, fromRight: true), (0.625, 0.75));
      expect(s.insideX(4), (0.25, 0.75));
    });

    test('가운데가 빈 줄은 빈 칸을 건너뛰고 센다', () {
      final s = Seg(1)
        ..blocks = [block(1, cols: 6)]
        ..cells = [
          [(0, 1), (4, 5)],
        ];
      expect(s.stitchesIn(1), 4);
      expect(s.stitchAt(1, 0.95, fromRight: true), 1);
      expect(s.stitchAt(1, 0.05, fromRight: true), 4);
      expect(s.stitchAt(1, 0.45, fromRight: true), isNull);
    });

    test('찾지 못했으면 줄 전체', () {
      final s = Seg(1)..blocks = [block(2, cols: 5)];
      expect(s.stitchesIn(1), 5);
      expect(s.stitchesVary, isFalse);
    });

    test('저장했다 읽어도 그대로', () {
      final s = seg()..cellsChecked = true;
      final t = Seg.fromJson(s.toJson());
      expect(t.cells, s.cells);
      expect(t.cellsChecked, isTrue);
    });
  });

  test('파트: 이 단 코 수와 지난 단보다 줄인 코', () {
    final p = flatPart(rows: 4);
    p.segs[0]
      ..blocks = [block(4, cols: 8)]
      ..cells = [
        [(2, 5)],
        [(1, 6)],
        [(0, 7)],
        [(0, 7)],
      ];
    p.row = 3;
    expect(p.stitchesAt(3), 6);
    expect(p.stitchDiff(3), -2);
    expect(p.stitchDiff(2), 0);
    expect(p.stitchDiff(1), isNull);
  });
}
