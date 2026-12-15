// 단마다 뜨는 칸과 단마다 센 코 번호 (logic/stitch_cells.dart, models/seg.dart)
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:knit_one_row/logic/progress.dart';
import 'package:knit_one_row/logic/chart/stitch_cells.dart';
import 'package:knit_one_row/models/models.dart';

import 'helpers.dart';

/// 흰 바탕에 칸 테두리를 그린 회색 그림. cellsPerRow는 줄마다 그릴 칸 번호들
(Uint8List, int, int) drawn(GridBlock b, List<List<int>> cellsPerRow, {int w = 400, int h = 200}) {
  final g = Uint8List(w * h)..fillRange(0, w * h, 255);
  void hline(double x0, double x1, double y) {
    final py = (y * h).round();
    for (var x = (x0 * w).round(); x <= (x1 * w).round(); x++) {
      g[py * w + x] = 0;
    }
  }

  void vline(double x, double y0, double y1) {
    final px = (x * w).round();
    for (var y = (y0 * h).round(); y <= (y1 * h).round(); y++) {
      g[y * w + px] = 0;
    }
  }

  for (var i = 0; i < b.rows; i++) {
    for (final j in cellsPerRow[i]) {
      hline(b.xs[j], b.xs[j + 1], b.ys[i]);
      hline(b.xs[j], b.xs[j + 1], b.ys[i + 1]);
      vline(b.xs[j], b.ys[i], b.ys[i + 1]);
      vline(b.xs[j + 1], b.ys[i], b.ys[i + 1]);
    }
  }
  // 칸 안의 '|' 기호 (세로선과 헷갈리지 않아야 한다)
  for (var j = 0; j < b.cols; j++) {
    vline((b.xs[j] + b.xs[j + 1]) / 2, b.ys[b.rows - 1] + 0.05, b.ys[b.rows] - 0.05);
  }
  return (g, w, h);
}

void main() {
  group('뜨는 칸 찾기', () {
    final b = GridBlock([for (var k = 0; k <= 8; k++) 0.1 + 0.1 * k], [0.1, 0.3, 0.5]);

    test('위 줄은 가운데 4칸만, 아래 줄은 8칸 모두', () {
      final img = drawn(b, [
        [2, 3, 4, 5],
        [0, 1, 2, 3, 4, 5, 6, 7],
      ]);
      final c = findInsideCells(img.$1, img.$2, img.$3, [b])!;
      expect(c[0], [(2, 5)]);
      expect(c[1], [(0, 7)]);
    });

    test('두 조각 사이에 떠 있는 숫자 칸(감아코 코수 등)은 뜨는 칸이 아니다', () {
      // 3줄 × 8칸. 위·아래 줄은 양 끝 두 조각(0~1, 6~7), 가운데 줄에만 조각과 떨어진 3~4칸에 숫자 칸이 있다
      final b3 = GridBlock([for (var k = 0; k <= 8; k++) 0.1 + 0.1 * k], [0.1, 0.3, 0.5, 0.7]);
      final img = drawn(b3, [
        [0, 1, 6, 7],
        [0, 1, 3, 4, 6, 7],
        [0, 1, 6, 7],
      ], h: 300);
      final c = findInsideCells(img.$1, img.$2, img.$3, [b3])!;
      expect(c[0], [(0, 1), (6, 7)]);
      expect(c[1], [(0, 1), (6, 7)]);
      expect(c[2], [(0, 1), (6, 7)]);
    });

    group("회색 '코 없음' 칸", () {
      // 2줄 × 4칸, 모든 칸에 테두리. filled: 칠할 칸 (줄, 칸, 밝기). symbols: '|' 기호를 그릴 칸
      (Uint8List, Uint8List, int, int) chart(List<(int, int, int)> filled, List<(int, int)> symbols, {int chroma = 0}) {
        const w = 400, h = 200;
        final b = GridBlock([0.1, 0.3, 0.5, 0.7, 0.9], [0.1, 0.5, 0.9]);
        final img = drawn(b, [
          [0, 1, 2, 3],
          [0, 1, 2, 3],
        ]);
        final g = img.$1, ch = Uint8List(w * h);
        for (final (r, c, v) in filled) {
          for (var y = (b.ys[r] * h).round() + 1; y < (b.ys[r + 1] * h).round(); y++) {
            for (var x = (b.xs[c] * w).round() + 1; x < (b.xs[c + 1] * w).round(); x++) {
              g[y * w + x] = v;
              ch[y * w + x] = chroma;
            }
          }
        }
        for (final (r, c) in symbols) {
          final x = ((b.xs[c] + b.xs[c + 1]) / 2 * w).round();
          for (var y = ((b.ys[r] + 0.08) * h).round(); y < ((b.ys[r + 1] - 0.08) * h).round(); y++) {
            g[y * w + x] = 0;
            g[y * w + x + 1] = 0;
          }
        }
        return (g, ch, w, h);
      }

      final b = GridBlock([0.1, 0.3, 0.5, 0.7, 0.9], [0.1, 0.5, 0.9]);
      const allSymbols = [(0, 2), (0, 3), (1, 1), (1, 2), (1, 3)];

      test('기호 차트에서 줄 끝의 회색 빈 칸은 뜨는 칸에서 뺀다', () {
        final img = chart([(0, 0, 189), (0, 1, 189), (1, 0, 189)], allSymbols);
        final c = findInsideCells(img.$1, img.$3, img.$4, [b], chroma: img.$2)!;
        expect(c[0], [(2, 3)]);
        expect(c[1], [(1, 3)]);
      });

      test('색이 있는 칸(배색)은 빼지 않는다', () {
        final img = chart([(0, 0, 150), (0, 1, 150), (1, 0, 150)], allSymbols, chroma: 120);
        final c = findInsideCells(img.$1, img.$3, img.$4, [b], chroma: img.$2)!;
        expect(c[0], [(0, 3)]);
        expect(c[1], [(0, 3)]);
      });

      test('기호가 하나도 없는 차트(회색 실 배색)는 빼지 않는다', () {
        // 아래 줄에 기본으로 그려지는 '|' 기호는 흰색으로 덮어 지운다
        final img = chart([(0, 0, 189), (0, 1, 189), (1, 0, 189), (1, 1, 255), (1, 2, 255), (1, 3, 255)], const []);
        final c = findInsideCells(img.$1, img.$3, img.$4, [b], chroma: img.$2)!;
        expect(c[0], [(0, 3)]);
        expect(c[1], [(0, 3)]);
      });
    });

    test('떠 있는 칸 빼기: 위·아래와 이어진 구간이 있을 때만', () {
      expect(
        dropFloatingRuns([
          [(0, 1), (6, 7)],
          [(0, 1), (3, 4), (6, 7)],
          [(0, 1), (6, 7)],
        ])[1],
        [(0, 1), (6, 7)],
      );
      // 가운데 줄이 통째로 이어진 감아코 줄이면 그대로
      expect(
        dropFloatingRuns([
          [(0, 7)],
          [(0, 7)],
          [(0, 1), (6, 7)],
        ])[1],
        [(0, 7)],
      );
      // 모두 떠 있으면 선을 잘못 읽은 것일 수 있어 그대로
      expect(
        dropFloatingRuns([
          [(0, 0)],
          [(3, 3), (5, 5)],
          [(7, 7)],
        ])[1],
        [(3, 3), (5, 5)],
      );
    });

    test('선을 거의 못 찾으면 믿지 않는다', () {
      final img = drawn(b, [
        [0],
        [7],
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
      expect(s.runsIn(4), [(2, 5)]);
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
      final s = seg()
        ..cellsChecked = true
        ..shortMarks = true;
      final t = Seg.fromJson(s.toJson());
      expect(t.cells, s.cells);
      expect(t.cellsChecked, isTrue);
      expect(t.shortMarks, isTrue);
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
