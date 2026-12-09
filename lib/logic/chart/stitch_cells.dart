// 단마다 실제로 뜨는 칸 찾기: 옆선에서 늘리고 줄이는 차트는 단마다 코 수가 다르다.
// 격자는 가장 넓은 단 기준으로 잡히므로, 칸의 위·아래 가로선이 둘 다 그려진 칸만 '뜨는 칸'으로 본다.
// (세로선은 칸 안의 '|' 같은 기호와 붙어 헷갈리고, 회색으로 칠한 칸도 실제로 뜨는 칸일 수 있어 쓰지 않는다)
import 'dart:typed_data';
import 'dart:ui' show Offset, Rect;

import 'package:pdfrx/pdfrx.dart';

import '../../models/models.dart';
import '../detect.dart';

/// 줄마다(위에서부터, 모든 덩어리를 이어서) 뜨는 칸 구간 목록 [(왼쪽 칸, 오른쪽 칸)]. 칸 번호는 그 덩어리의 왼쪽부터 0.
/// 선을 거의 못 찾으면(선이 아주 흐린 도안 등) 믿을 수 없어 null
List<List<(int, int)>>? findInsideCells(Uint8List gray, int w, int h, List<GridBlock> blocks) {
  int at(double x, double y) {
    final px = (x * w).round().clamp(0, w - 1), py = (y * h).round().clamp(0, h - 1);
    return gray[py * w + px];
  }

  // 칸 위나 아래의 가로선이 그 칸 폭에 걸쳐 그려져 있는지 (칸 가운데쯤 다섯 곳 중 세 곳 이상)
  bool edge(double x0, double x1, double y) {
    final dy = 1 / h;
    var on = 0;
    const n = 5;
    for (var k = 0; k < n; k++) {
      final x = x0 + (x1 - x0) * (0.2 + 0.6 * k / (n - 1));
      var v = 255;
      for (var d = -1; d <= 1; d++) {
        final g = at(x, y + d * dy);
        if (g < v) v = g;
      }
      if (v < 200) on++;
    }
    return on * 2 > n;
  }

  final out = <List<(int, int)>>[];
  var found = 0, total = 0;
  for (final b in blocks) {
    for (var i = 0; i < b.rows; i++) {
      final y0 = b.ys[i], y1 = b.ys[i + 1];
      final runs = <(int, int)>[];
      int? start;
      for (var j = 0; j < b.cols; j++) {
        final inside = edge(b.xs[j], b.xs[j + 1], y0) && edge(b.xs[j], b.xs[j + 1], y1);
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

/// 차트 영역 안에 되돌아뜨기 기호 글자가 있는지 (ds, w&t, GSR, 되돌아뜨기, 경사뜨기). area: 쪽 기준 0~1
Future<bool> hasShortRowMarks(PdfPage page, Rect area) async {
  try {
    final text = await page.loadStructuredText();
    final s = text.fullText;
    final rects = text.charRects;
    final mark = RegExp(r'(?<![A-Za-z])(?:ds|DS|w&t|W&T|w/t|W/T|GSR|gsr)(?![A-Za-z])|되돌아|경사뜨기');
    final box = area.inflate(0.02);
    for (final m in mark.allMatches(s)) {
      if (m.start >= rects.length) continue;
      final c = rects[m.start];
      // PDF 좌표는 아래가 0이라 뒤집는다
      final p = Offset((c.left + c.right) / 2 / page.width, 1 - (c.top + c.bottom) / 2 / page.height);
      if (box.contains(p)) return true;
    }
  } catch (_) {
    // 글자를 못 읽는 쪽(스캔본 등)은 기호가 없는 것으로 본다
  }
  return false;
}

/// 구간의 쪽을 그려 뜨는 칸을 찾아 넣는다 (격자를 잡은 뒤, 또는 예전 파트를 처음 열 때)
Future<void> fillInsideCells(PdfDocument doc, Seg sg) async {
  final blocks = sg.blocks;
  if (blocks == null || blocks.isEmpty) return;
  final page = doc.pages[sg.page - 1];
  final g = await renderGray(page, longSide: 2000);
  if (g == null) return;
  sg
    ..cells = findInsideCells(g.$1, g.$2, g.$3, blocks)
    ..shortMarks = await hasShortRowMarks(page, boundsOf(blocks))
    ..cellsChecked = true;
}
