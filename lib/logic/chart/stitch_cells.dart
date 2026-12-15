// 단마다 실제로 뜨는 칸 찾기: 옆선에서 늘리고 줄이는 차트는 단마다 코 수가 다르다.
// 격자는 가장 넓은 단 기준으로 잡히므로, 칸의 위·아래 가로선이 둘 다 그려진 칸만 '뜨는 칸'으로 본다.
// (세로선은 칸 안의 '|' 같은 기호와 붙어 헷갈려 쓰지 않는다)
// 기호 차트에서 줄 양 끝에 있는, 기호 없이 회색으로만 칠한 칸은 '코 없음' 칸이라 뺀다 (배색 차트의 색 칸은 그대로 둔다)
import 'dart:typed_data';
import 'dart:ui' show Offset, Rect;

import 'package:pdfrx/pdfrx.dart';

import '../../models/models.dart';
import '../detect.dart';

/// 줄마다(위에서부터, 모든 덩어리를 이어서) 뜨는 칸 구간 목록 [(왼쪽 칸, 오른쪽 칸)]. 칸 번호는 그 덩어리의 왼쪽부터 0.
/// 선을 거의 못 찾으면(선이 아주 흐린 도안 등) 믿을 수 없어 null
/// chroma: 픽셀마다 색의 진하기(RGB 최댓값 - 최솟값). 회색 칸과 색칠한 칸을 가른다. 없으면 모두 무채색으로 본다
List<List<(int, int)>>? findInsideCells(Uint8List gray, int w, int h, List<GridBlock> blocks, {Uint8List? chroma}) {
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

  // 칸 안쪽을 가로세로 9곳씩 찍어 본다: 바탕 밝기(가운뎃값), 기호가 있는지(바탕과 다른 점이 둘 이상), 무채색인지
  ({int fill, bool symbol, bool neutral}) look(double x0, double x1, double y0, double y1) {
    const n = 9;
    final vs = <int>[], cs = <int>[];
    for (var a = 0; a < n; a++) {
      for (var c = 0; c < n; c++) {
        final x = x0 + (x1 - x0) * (0.2 + 0.6 * a / (n - 1)), y = y0 + (y1 - y0) * (0.2 + 0.6 * c / (n - 1));
        vs.add(at(x, y));
        if (chroma != null) {
          final px = (x * w).round().clamp(0, w - 1), py = (y * h).round().clamp(0, h - 1);
          cs.add(chroma[py * w + px]);
        }
      }
    }
    final fill = ([...vs]..sort())[vs.length ~/ 2];
    return (
      fill: fill,
      symbol: vs.where((v) => (v - fill).abs() > 40).length >= 2,
      neutral: cs.isEmpty || (cs..sort())[cs.length ~/ 2] < 16,
    );
  }

  final out = <List<(int, int)>>[];
  var found = 0, total = 0;
  for (final b in blocks) {
    var lines = <List<(int, int)>>[];
    // 뜨는 칸마다: 기호가 있는지, '코 없음'처럼 보이는지 (기호 없이 회색으로만 칠한 칸)
    final symbolAt = <(int, int)>{}, blankGray = <(int, int)>{};
    var insideHere = 0;
    for (var i = 0; i < b.rows; i++) {
      final y0 = b.ys[i], y1 = b.ys[i + 1];
      final runs = <(int, int)>[];
      int? start;
      for (var j = 0; j < b.cols; j++) {
        final inside = edge(b.xs[j], b.xs[j + 1], y0) && edge(b.xs[j], b.xs[j + 1], y1);
        if (inside) {
          start ??= j;
          found++;
          insideHere++;
          final c = look(b.xs[j], b.xs[j + 1], y0, y1);
          if (c.symbol) {
            symbolAt.add((i, j));
          } else if (c.neutral && c.fill >= 110 && c.fill <= 228) {
            blankGray.add((i, j));
          }
        } else if (start != null) {
          runs.add((start, j - 1));
          start = null;
        }
      }
      if (start != null) runs.add((start, b.cols - 1));
      total += b.cols;
      lines.add(runs);
    }
    // 기호 차트(뜨는 칸 다섯에 하나 이상 기호가 있음)에서만 줄 양 끝의 '코 없음' 칸을 깎는다.
    // 가운데 것은 두면 조각이 나뉜 것처럼 보이므로 건드리지 않는다
    if (blankGray.isNotEmpty && symbolAt.length * 5 >= insideHere) {
      lines = [
        for (final (i, runs) in lines.indexed)
          () {
            final kept = <(int, int)>[];
            for (var (l, r) in runs) {
              while (l <= r && blankGray.contains((i, l))) {
                l++;
              }
              while (r >= l && blankGray.contains((i, r))) {
                r--;
              }
              if (l <= r) kept.add((l, r));
            }
            return kept.isEmpty ? runs : kept;
          }(),
      ];
    }
    for (final runs in dropFloatingRuns(lines)) {
      out.add(runs.isEmpty ? [(0, b.cols - 1)] : runs);
    }
  }
  // 뜨는 칸이 전체의 3분의 1도 안 되면 선을 제대로 못 읽은 것
  if (total == 0 || found * 3 < total) return null;
  return out;
}

/// 위·아래 줄 어디에도 닿지 않는 칸 구간을 뺀다. 한 덩어리의 줄들(위에서부터)을 받는다.
/// 두 조각 사이에 인쇄된 '감아코 코수 1~40' 같은 숫자 칸은 테두리가 있어 뜨는 칸처럼 보이지만,
/// 위·아래 단과 이어지지 않는다. 그 줄에 위·아래와 이어진 구간이 하나라도 있을 때만 뺀다
/// (줄 전체가 떠 있으면 선을 잘못 읽은 것일 수 있어 그대로 둔다)
List<List<(int, int)>> dropFloatingRuns(List<List<(int, int)>> lines) {
  if (lines.length < 2) return lines;
  bool touches((int, int) a, List<(int, int)> other) => other.any((o) => a.$1 <= o.$2 && o.$1 <= a.$2);
  final out = <List<(int, int)>>[];
  for (var i = 0; i < lines.length; i++) {
    final runs = lines[i];
    if (runs.length < 2) {
      out.add(runs);
      continue;
    }
    final kept = [
      for (final a in runs)
        if ((i > 0 && touches(a, lines[i - 1])) || (i < lines.length - 1 && touches(a, lines[i + 1]))) a,
    ];
    out.add(kept.isEmpty ? runs : kept);
  }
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
  final g = await renderGrayChroma(page, longSide: 2000);
  if (g == null) return;
  sg
    ..cells = findInsideCells(g.$1, g.$3, g.$4, blocks, chroma: g.$2)
    ..shortMarks = await hasShortRowMarks(page, boundsOf(blocks))
    ..cellsChecked = true;
}
