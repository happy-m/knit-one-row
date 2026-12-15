// PDF 한 쪽에서 차트 격자를 찾는다: 영역을 크게 그려 선을 찾고, 글자에서 번호를 읽어 붙인다.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:pdfrx/pdfrx.dart';

import '../models/grid.dart';
import 'gridfind.dart';

export '../models/grid.dart';

/// 쪽의 일부를 그린 그림과, 그 그림이 쪽의 어디인지
class Crop {
  Crop(this.image, this.rect);
  final ui.Image image;

  /// 쪽 기준 0~1
  final ui.Rect rect;
}

class Detected {
  Detected({required this.crop, required this.blocks, required this.numbers});

  /// 격자를 찾을 때 그린 그림 (미리보기에 그대로 쓴다)
  final Crop crop;

  /// 찾은 격자 덩어리들, 위에서 아래로 (선 위치는 쪽 기준 0~1)
  final List<GridBlock> blocks;
  final GridNumbers numbers;

  int get rows => blocks.fold(0, (a, b) => a + b.rows);
  int get cols => blocks.fold(0, (a, b) => b.cols > a ? b.cols : a);

  /// 격자를 모두 감싸는 범위 (쪽 기준 0~1)
  ui.Rect get bounds => boundsOf(blocks);
}

/// 쪽의 글자에서 숫자만 모은다. 위치는 쪽 기준 0~1 (왼쪽 위가 0,0)
Future<List<NumberLabel>> readNumberLabels(PdfPage page) async {
  final out = <NumberLabel>[];
  try {
    final text = await page.loadStructuredText();
    final s = text.fullText;
    final rects = text.charRects;
    final glued = RegExp(r'[0-9A-Za-z가-힣]');
    for (final m in RegExp(r'\d{1,3}').allMatches(s)) {
      // 다른 글자에 붙은 숫자("K2tog", "1rp")는 번호가 아니다
      final before = m.start > 0 ? s[m.start - 1] : ' ';
      final after = m.end < s.length ? s[m.end] : ' ';
      if (glued.hasMatch(before) || before == '.' || before == ',' || glued.hasMatch(after)) continue;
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
      out.add(NumberLabel(
        int.parse(m.group(0)!),
        (l + r) / 2 / page.width,
        1 - (t + b) / 2 / page.height,
        (r - l) / 2 / page.width,
        (t - b).abs() / 2 / page.height,
      ));
    }
  } catch (_) {
    // 글자를 못 읽는 쪽(스캔본 등)은 번호 없이 진행한다
  }
  return out;
}

class _Raw {
  _Raw(this.img, this.rect, this.fullW, this.fullH, this.x, this.y);
  final PdfImage img;
  final ui.Rect rect;
  final double fullW, fullH;
  final int x, y;
}

/// 쪽의 일부(norm: 0~1)를 긴 쪽이 longSide px쯤 되게 그린다
Future<_Raw?> _renderRaw(PdfPage page, ui.Rect norm, double longSide) async {
  final k = math.min(6.0, longSide / math.max(norm.width * page.width, norm.height * page.height));
  final fullW = page.width * k;
  final fullH = page.height * k;
  final x = (norm.left * fullW).floor();
  final y = (norm.top * fullH).floor();
  final w = math.max(1, math.min((norm.width * fullW).ceil(), fullW.floor() - x));
  final h = math.max(1, math.min((norm.height * fullH).ceil(), fullH.floor() - y));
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
  final rect = ui.Rect.fromLTWH(x / fullW, y / fullH, img.width / fullW, img.height / fullH);
  return _Raw(img, rect, fullW, fullH, x, y);
}

/// 쪽의 일부를 화면에 보여줄 그림으로
Future<Crop?> renderCrop(PdfPage page, ui.Rect norm, {double longSide = 2400}) async {
  final clamped = ui.Rect.fromLTRB(
    norm.left.clamp(0.0, 1.0),
    norm.top.clamp(0.0, 1.0),
    norm.right.clamp(0.0, 1.0),
    norm.bottom.clamp(0.0, 1.0),
  );
  final raw = await _renderRaw(page, clamped, longSide);
  if (raw == null) return null;
  try {
    return Crop(await raw.img.createImage(), raw.rect);
  } finally {
    raw.img.dispose();
  }
}

/// 쪽 전체를 화면에 보여줄 그림으로
Future<ui.Image?> renderPage(PdfPage page, {double longSide = 1600}) async {
  final c = await renderCrop(page, const ui.Rect.fromLTWH(0, 0, 1, 1), longSide: longSide);
  return c?.image;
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
  final raw = await _renderRaw(page, area, 2400);
  if (raw == null) return null;
  final img = raw.img;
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
      Focus(
        user.left * raw.fullW - raw.x,
        user.top * raw.fullH - raw.y,
        user.right * raw.fullW - raw.x,
        user.bottom * raw.fullH - raw.y,
      ),
      raw.fullW / page.width,
    );
    if (g == null || g.rows < 2 || g.cols < 2) return null;
    // 선 위치를 쪽 기준 좌표로 바꿔 글자 위치와 맞춘다
    final blocks = [
      for (final b in g.blocks)
        GridBlock(
          b.xs.map((v) => (raw.x + v) / raw.fullW).toList(),
          b.ys.map((v) => (raw.y + v) / raw.fullH).toList(),
        ),
    ];
    final numbers = numberGrid(blocks, await readNumberLabels(page));
    // 번호가 1보다 작게 나오는 맨 아래 줄들(번호 없는 코잡기 줄 등)은 빼고 1단부터 센다
    while (numbers.rowStart < 1 && blocks.isNotEmpty) {
      final last = blocks.last;
      if (last.rows > 2) {
        last.ys.removeLast();
      } else if (blocks.length > 1) {
        blocks.removeLast();
        numbers.rowStart += last.rows - 1;
      } else {
        break;
      }
      numbers.rowStart++;
    }
    return Detected(crop: Crop(await img.createImage(), raw.rect), blocks: blocks, numbers: numbers);
  } finally {
    img.dispose();
  }
}

/// 쪽 전체를 그려 회색 값과 색의 진하기(RGB 최댓값 - 최솟값)로. 뜨는 칸을 찾을 때 회색 칸과 색칠한 칸을 가르는 데 쓴다
Future<(Uint8List, Uint8List, int, int)?> renderGrayChroma(PdfPage page, {double longSide = 2000}) async {
  final raw = await _renderRaw(page, const ui.Rect.fromLTWH(0, 0, 1, 1), longSide);
  if (raw == null) return null;
  try {
    final img = raw.img;
    final px = img.pixels; // BGRA
    final n = img.width * img.height;
    final gray = Uint8List(n), chroma = Uint8List(n);
    for (var i = 0, j = 0; j < n; i += 4, j++) {
      final b = px[i], g = px[i + 1], r = px[i + 2];
      gray[j] = (r * 299 + g * 587 + b * 114) ~/ 1000;
      chroma[j] = math.max(r, math.max(g, b)) - math.min(r, math.min(g, b));
    }
    return (gray, chroma, img.width, img.height);
  } finally {
    raw.img.dispose();
  }
}

/// 쪽 전체를 긴 쪽이 longSide px쯤 되게 그려 회색 값으로 (QR 코드 읽기용)
Future<(Uint8List, int, int)?> renderGray(PdfPage page, {double longSide = 1700}) async {
  final raw = await _renderRaw(page, const ui.Rect.fromLTWH(0, 0, 1, 1), longSide);
  if (raw == null) return null;
  try {
    final img = raw.img;
    final px = img.pixels; // BGRA
    final gray = Uint8List(img.width * img.height);
    for (var i = 0, j = 0; j < gray.length; i += 4, j++) {
      gray[j] = (px[i + 2] * 299 + px[i + 1] * 587 + px[i] * 114) ~/ 1000;
    }
    return (gray, img.width, img.height);
  } finally {
    raw.img.dispose();
  }
}
