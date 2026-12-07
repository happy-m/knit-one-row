// PDF 한 쪽에서 차트 격자를 찾는다: 영역을 크게 그려 선을 찾고, 글자에서 번호를 읽어 붙인다.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:pdfrx/pdfrx.dart';

import 'gridfind.dart';

class Detected {
  Detected({required this.image, required this.grid, required this.numbers});

  /// 격자를 찾을 때 그린 그림 (미리보기와 뜨기 화면에서 그대로 쓴다)
  final ui.Image image;

  /// 선 위치는 image의 px
  final GridResult grid;
  final GridNumbers numbers;

  int get rows => grid.rows;
  int get cols => grid.cols;
}

/// 쪽의 글자에서 숫자만 모은다. 위치는 쪽 기준 0~1 (왼쪽 위가 0,0)
Future<List<NumberLabel>> readNumberLabels(PdfPage page) async {
  final out = <NumberLabel>[];
  try {
    final text = await page.loadStructuredText();
    final s = text.fullText;
    final rects = text.charRects;
    for (final m in RegExp(r'\d{1,3}').allMatches(s)) {
      // 다른 글자에 붙은 숫자("K2tog", "1rp")는 번호가 아니다
      final before = m.start > 0 ? s[m.start - 1] : ' ';
      final after = m.end < s.length ? s[m.end] : ' ';
      if (RegExp(r'[0-9A-Za-z가-힣.,]').hasMatch(before) || RegExp(r'[0-9A-Za-z가-힣]').hasMatch(after)) continue;
      if (m.end > rects.length) continue;
      var l = double.infinity, r = -double.infinity, t = -double.infinity, b = double.infinity;
      for (var i = m.start; i < m.end; i++) {
        final c = rects[i];
        l = math.min(l, c.left);
        r = math.max(r, c.right);
        t = math.max(t, c.top);
        b = math.min(b, c.bottom);
      }
      if (!l.isFinite || !t.isFinite) continue;
      // PDF 좌표는 아래가 0이라 뒤집는다
      out.add(NumberLabel(int.parse(m.group(0)!), (l + r) / 2 / page.width, 1 - (t + b) / 2 / page.height));
    }
  } catch (_) {
    // 글자를 못 읽는 쪽(스캔본 등)은 번호 없이 진행한다
  }
  return out;
}

/// user: 사용자가 잡은 영역 (쪽 기준 0~1). 격자를 못 찾으면 null
Future<Detected?> detectGrid(PdfPage page, ui.Rect user) async {
  // 대충 잡은 영역이 격자를 조금 잘라도 되도록 사방으로 넉넉히 넓혀서 그린다
  final mx = math.max(0.03, user.width * 0.3);
  final my = math.max(0.03, user.height * 0.3);
  final area = ui.Rect.fromLTRB(
    math.max(0.0, user.left - mx),
    math.max(0.0, user.top - my),
    math.min(1.0, user.right + mx),
    math.min(1.0, user.bottom + my),
  );
  final k = math.min(6.0, 2400 / math.max(area.width * page.width, area.height * page.height));
  final fullW = page.width * k;
  final fullH = page.height * k;
  final x = (area.left * fullW).floor();
  final y = (area.top * fullH).floor();
  final w = math.max(1, math.min((area.width * fullW).ceil(), fullW.floor() - x));
  final h = math.max(1, math.min((area.height * fullH).ceil(), fullH.floor() - y));
  final img = await page.render(
    x: x,
    y: y,
    width: w,
    height: h,
    fullWidth: fullW,
    fullHeight: fullH,
    backgroundColor: 0xffffffff,
  );
  if (img == null) return null;
  try {
    final iw = img.width;
    final ih = img.height;
    final px = img.pixels; // BGRA
    final gray = Uint8List(iw * ih);
    for (var i = 0, j = 0; j < gray.length; i += 4, j++) {
      gray[j] = (px[i + 2] * 299 + px[i + 1] * 587 + px[i] * 114) ~/ 1000;
    }
    final g = findGrid(
      gray,
      iw,
      ih,
      Focus(user.left * fullW - x, user.top * fullH - y, user.right * fullW - x, user.bottom * fullH - y),
    );
    if (g == null || g.rows < 2 || g.cols < 2) return null;
    // 번호: 선 위치를 쪽 기준 좌표로 바꿔 글자 위치와 맞춘다
    final xs = g.xs.map((v) => (x + v) / fullW).toList();
    final ys = g.ys.map((v) => (y + v) / fullH).toList();
    final numbers = numberGrid(xs, ys, await readNumberLabels(page));
    // 번호가 1보다 작게 나오는 맨 아래 줄들(번호 없는 코잡기 줄 등)은 빼고 1단부터 센다
    final gy = List<double>.of(g.ys);
    while (numbers.rowStart < 1 && gy.length > 3) {
      gy.removeLast();
      numbers.rowStart++;
    }
    final image = await img.createImage();
    return Detected(image: image, grid: GridResult(g.xs, gy, g.px, g.py), numbers: numbers);
  } finally {
    img.dispose();
  }
}

/// 쪽 전체를 화면에 보여줄 그림으로
Future<ui.Image?> renderPage(PdfPage page, {double longSide = 1600}) async {
  final k = longSide / math.max(page.width, page.height);
  final w = (page.width * k).round();
  final h = (page.height * k).round();
  final img = await page.render(
    x: 0,
    y: 0,
    width: w,
    height: h,
    fullWidth: w.toDouble(),
    fullHeight: h.toDouble(),
    backgroundColor: 0xffffffff,
  );
  if (img == null) return null;
  try {
    return await img.createImage();
  } finally {
    img.dispose();
  }
}
