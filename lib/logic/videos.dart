// 도안 속 참고 영상 찾기: 페이지의 링크와 QR 코드를 읽어 주소 목록을 만든다 (웹앱 model/videos.js)
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart' show compute;
import 'package:pdfrx/pdfrx.dart';
import 'package:zxing2/qrcode.dart';

import '../models/models.dart';
import 'detect.dart';

bool _isUrl(String s) => RegExp(r'^https?://', caseSensitive: false).hasMatch(s);

/// 글자 하나와 그 가운데 위치 (쪽 기준 0~1, 왼쪽 위가 0,0)
typedef _Ch = ({String c, double x, double y});

Future<List<_Ch>> _chars(PdfPage page) async {
  try {
    final t = await page.loadStructuredText();
    final s = t.fullText;
    final rects = t.charRects;
    return [
      for (var i = 0; i < s.length && i < rects.length; i++)
        (c: s[i], x: (rects[i].left + rects[i].right) / 2 / page.width, y: 1 - (rects[i].top + rects[i].bottom) / 2 / page.height),
    ];
  } catch (_) {
    return const [];
  }
}

/// 글자들을 한 줄에서 붙어 있는 덩어리(낱말·글귀)로 묶는다. 웹앱의 텍스트 조각처럼 쓴다
List<({String s, double x, double y})> _runs(List<_Ch> chars) {
  final out = <({String s, double x, double y})>[];
  var buf = StringBuffer();
  double? x0, x1, y0;
  void flush() {
    final t = buf.toString().trim();
    if (t.isNotEmpty) out.add((s: t, x: (x0! + x1!) / 2, y: y0!));
    buf = StringBuffer();
    x0 = x1 = y0 = null;
  }

  for (final ch in chars) {
    if (ch.c == '\n' || ch.c == '\r') {
      flush();
      continue;
    }
    final same = y0 != null && (ch.y - y0!).abs() < 0.004 && (ch.x - x1!) < 0.012 && ch.x >= x0! - 0.002;
    if (!same) flush();
    buf.write(ch.c);
    x0 ??= ch.x;
    y0 ??= ch.y;
    x1 = ch.x;
  }
  flush();
  return out;
}

/// QR이나 링크 바로 아래(없으면 위)에 붙은 설명 글자를 제목으로 쓴다
String _captionNear(List<_Ch> chars, Rect box) {
  final runs = _runs(chars);
  String pick(bool below) {
    final got = [
      for (final r in runs)
        if (r.x > box.left - box.width * 0.4 && r.x < box.right + box.width * 0.4)
          if ((below ? r.y - box.bottom : box.top - r.y) case final dy when dy > -0.004 && dy < 0.05) r,
    ]..sort((a, b) => (a.y - b.y).abs() > 0.004 ? a.y.compareTo(b.y) : a.x.compareTo(b.x));
    return got.map((g) => g.s).join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  final below = pick(true);
  final s = below.isNotEmpty ? below : pick(false);
  return s.length > 40 ? s.substring(0, 40) : s;
}

/// 회색 그림에서 QR 코드를 모두 읽는다: 하나 읽으면 그 자리를 하얗게 지우고 다시 찾는다
List<(String, Rect)> _readQrsArgs((Uint8List, int, int) a) => _readQrs(a.$1, a.$2, a.$3);

List<(String, Rect)> _readQrs(Uint8List gray, int w, int h) {
  final out = <(String, Rect)>[];
  final argb = Int32List(w * h);
  for (var k = 0; k < 12; k++) {
    for (var i = 0; i < gray.length; i++) {
      final g = gray[i];
      argb[i] = (0xff << 24) | (g << 16) | (g << 8) | g;
    }
    Result r;
    try {
      r = QRCodeReader().decode(BinaryBitmap(HybridBinarizer(RGBLuminanceSource(w, h, argb))));
    } catch (_) {
      break;
    }
    final pts = r.resultPoints.whereType<ResultPoint>().toList();
    if (pts.isEmpty) break;
    final xs = pts.map((p) => p.x), ys = pts.map((p) => p.y);
    var x0 = xs.reduce(math.min), x1 = xs.reduce(math.max), y0 = ys.reduce(math.min), y1 = ys.reduce(math.max);
    // 찾은 점은 모서리 무늬의 가운데라 바깥으로 넉넉히 넓힌다
    final pad = math.max(x1 - x0, y1 - y0) * 0.35 + 4;
    x0 = math.max(0, x0 - pad);
    y0 = math.max(0, y0 - pad);
    x1 = math.min(w.toDouble(), x1 + pad);
    y1 = math.min(h.toDouble(), y1 + pad);
    for (var y = y0.floor(); y < y1.ceil(); y++) {
      gray.fillRange(y * w + x0.floor(), y * w + x1.ceil(), 255);
    }
    out.add((r.text, Rect.fromLTRB(x0 / w, y0 / h, x1 / w, y1 / h)));
  }
  return out;
}

/// 도안 전체를 훑어 영상·링크 목록을 만든다. onProgress(지금 쪽, 전체)
Future<List<Video>> scanVideos(PdfDocument doc, void Function(int, int)? onProgress) async {
  final found = <Video>[];
  final seen = <String>{};
  void add(String url, String title, int page, String src) {
    url = url.trim();
    if (!_isUrl(url) || !seen.add(url)) return;
    found.add(Video(url: url, title: title, page: page, src: src));
  }

  for (var pn = 1; pn <= doc.pages.length; pn++) {
    onProgress?.call(pn, doc.pages.length);
    // 화면이 멈추지 않게 한 쪽마다 잠깐 쉰다
    await Future<void>.delayed(const Duration(milliseconds: 16));
    final page = doc.pages[pn - 1];
    final chars = await _chars(page);
    // 1) PDF 안의 링크
    try {
      for (final l in await page.loadLinks(enableAutoLinkDetection: false)) {
        final u = l.url;
        if (u == null || l.rects.isEmpty) continue;
        final r = l.rects.first;
        final box = Rect.fromLTRB(r.left / page.width, 1 - r.top / page.height, r.right / page.width, 1 - r.bottom / page.height);
        add(u.toString(), _captionNear(chars, box), pn, 'link');
      }
    } catch (_) {}
    // 2) QR 코드
    try {
      final g = await renderGray(page, longSide: 1700);
      if (g != null) {
        // QR 읽기는 오래 걸려서 앱에서는 따로 돌린다 (웹은 그 자리에서)
        for (final (text, box) in await compute(_readQrsArgs, (g.$1, g.$2, g.$3))) {
          add(text, _captionNear(chars, box), pn, 'qr');
        }
      }
    } catch (_) {}
  }
  return found;
}

/// 다시 찾았을 때: 직접 넣은 링크는 남기고, 이름을 바꿔 둔 영상은 그 이름을 유지한다
List<Video> mergeVideos(List<Video> old, List<Video> found) {
  final merged = [
    for (final f in found)
      () {
        final o = old.where((o) => o.url == f.url && o.renamed).firstOrNull;
        return o == null ? f : (f..title = o.title..renamed = true);
      }(),
  ];
  for (final o in old) {
    if (o.src == 'manual' && !merged.any((m) => m.url == o.url)) merged.add(o);
  }
  return merged;
}
