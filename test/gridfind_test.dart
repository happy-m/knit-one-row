// 격자 선 찾기: 칠해진 칸(회색 '코 없음' 칸, 배색 차트의 색 칸)이 있어도 선을 찾는다 (logic/gridfind.dart)
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:knit_one_row/logic/gridfind.dart';

void main() {
  test('칠해진 칸이 섞인 7×7 격자: 칸 속을 선으로 잘못 보지 않는다', () {
    const w = 460, h = 460, n = 7, x0 = 60, step = 48;
    final g = Uint8List(w * h)..fillRange(0, w * h, 255);
    void fill(int left, int top, int right, int bottom, int v) {
      for (var y = top; y < bottom; y++) {
        g.fillRange(y * w + left, y * w + right, v);
      }
    }

    // 왼쪽 위 삼각형은 회색(189), 가운데 십자는 진한 색(60)
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        final v = r == 3 || c == 3 ? 60 : (c < n - 1 - r ? 189 : null);
        if (v != null) fill(x0 + c * step, x0 + r * step, x0 + (c + 1) * step, x0 + (r + 1) * step, v);
      }
    }
    // 격자 선 (2px, 중간 밝기)
    for (var k = 0; k <= n; k++) {
      final p = x0 + k * step;
      fill(x0, p - 1, x0 + n * step + 1, p + 1, 130);
      fill(p - 1, x0, p + 1, x0 + n * step + 1, 130);
    }
    final r = findGrid(g, w, h);
    expect(r, isNotNull);
    expect((r!.blocks.length, r.cols, r.rows), (1, 7, 7));
    expect(r.blocks.single.xs.first, closeTo(60, 2));
    expect(r.blocks.single.ys.last, closeTo(396, 2));
  });
}
