// 단마다 실제로 뜨는 칸 찾기: 옆선에서 늘리고 줄이는 차트는 단마다 코 수가 다르다.
// 격자는 가장 넓은 단 기준으로 잡히므로, 단마다 양옆 세로선이 실제로 그려진 칸만 '뜨는 칸'으로 본다.
// 선은 있지만 고르게 회색으로 칠해진 빈 칸(코 없음 칸)도 뜨지 않는 칸으로 본다
import 'dart:typed_data';

import 'package:pdfrx/pdfrx.dart';

import '../models/models.dart';
import 'detect.dart';

/// 줄마다(위에서부터, 모든 덩어리를 이어서) 뜨는 칸 구간 목록 [(왼쪽 칸, 오른쪽 칸)]. 칸 번호는 그 덩어리의 왼쪽부터 0.
/// 선을 거의 못 찾으면(선이 아주 흐린 도안 등) 믿을 수 없어 null
List<List<(int, int)>>? findInsideCells(Uint8List gray, int w, int h, List<GridBlock> blocks) {
  int at(double x, double y) {
    final px = (x * w).round().clamp(0, w - 1), py = (y * h).round().clamp(0, h - 1);
    return gray[py * w + px];
  }

  // 세로선 하나가 이 줄 높이에서 그려져 있는지: 선 자리가 바로 옆보다 뚜렷이 어두운 곳이 절반 이상
  bool lineOn(double x, double y0, double y1) {
    final dx = 1 / w;
    var on = 0;
    const n = 7;
    for (var k = 0; k < n; k++) {
      final y = y0 + (y1 - y0) * (0.2 + 0.6 * k / (n - 1));
      var line = 255;
      for (var d = -1; d <= 1; d++) {
        final v = at(x + d * dx, y);
        if (v < line) line = v;
      }
      final side = (at(x - 3 * dx, y) + at(x + 3 * dx, y)) ~/ 2;
      if (line < 200 && line < side - 35) on++;
    }
    return on * 2 >= n;
  }

  // 고르게 회색으로 칠해진 칸 (코 없음 칸)
  bool grayCell(double x0, double x1, double y0, double y1) {
    var lo = 255, hi = 0;
    for (var a = 1; a <= 5; a++) {
      for (var b = 1; b <= 5; b++) {
        final v = at(x0 + (x1 - x0) * a / 6, y0 + (y1 - y0) * b / 6);
        if (v < lo) lo = v;
        if (v > hi) hi = v;
      }
    }
    return lo > 140 && hi < 240 && hi - lo < 40;
  }

  final out = <List<(int, int)>>[];
  var found = 0, total = 0;
  for (final b in blocks) {
    for (var i = 0; i < b.rows; i++) {
      final y0 = b.ys[i], y1 = b.ys[i + 1];
      final on = [for (final x in b.xs) lineOn(x, y0, y1)];
      final runs = <(int, int)>[];
      int? start;
      for (var j = 0; j < b.cols; j++) {
        final inside = on[j] && on[j + 1] && !grayCell(b.xs[j], b.xs[j + 1], y0, y1);
        if (inside) {
          start ??= j;
          found++;
        } else if (start != null) {
          runs.add((start, j - 1));
          start = null;
        }
      }
      if (start != null) runs.add((start, b.cols - 1));
      total += b.cols;
      out.add(runs.isEmpty ? [(0, b.cols - 1)] : runs);
    }
  }
  // 뜨는 칸이 전체의 3분의 1도 안 되면 선을 제대로 못 읽은 것
  if (total == 0 || found * 3 < total) return null;
  return out;
}

/// 구간의 쪽을 그려 뜨는 칸을 찾아 넣는다 (격자를 잡은 뒤, 또는 예전 파트를 처음 열 때)
Future<void> fillInsideCells(PdfDocument doc, Seg sg) async {
  final blocks = sg.blocks;
  if (blocks == null || blocks.isEmpty) return;
  final g = await renderGray(doc.pages[sg.page - 1], longSide: 2000);
  if (g == null) return;
  sg
    ..cells = findInsideCells(g.$1, g.$2, g.$3, blocks)
    ..cellsChecked = true;
}
