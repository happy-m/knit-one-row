// 글 설명 도안: PDF 글자에서 줄을 모으고, 단이 바뀔 때 읽을 줄을 고른다 (웹앱 model/labels.js의 readTextLines, views/knit/text.js의 lineFor)
import 'dart:ui' show Rect;

import 'package:pdfrx/pdfrx.dart';

import '../models/models.dart';

/// 글 한 줄의 자리 (쪽 기준 0~1)와, 줄 맨 앞의 단 번호 ('5단: …'이면 5, '2-3단(겉면): …'이면 2~3)
class TextLineBox {
  TextLineBox({required this.top, required this.bot, required this.left, required this.right, this.row, this.rowTo});

  double top, bot, left, right;
  int? row, rowTo;

  double get center => (top + bot) / 2;
}

/// 글자 하나 (쪽 기준 0~1)
typedef TextChar = ({Rect box, String ch});

/// 글자들을 줄로 묶는다. 영역 밖 글자는 뺀다 (가로는 글자 왼쪽 끝으로, 세로는 조금이라도 걸치면 넣는다)
List<TextLineBox> groupTextLines(List<TextChar> chars, Rect area) {
  final boxes = <(Rect, String)>[
    for (final c in chars)
      if (c.ch.trim().isNotEmpty &&
          c.box.left >= area.left &&
          c.box.left <= area.right &&
          c.box.bottom >= area.top &&
          c.box.top <= area.bottom)
        (c.box, c.ch),
  ]..sort((a, b) => a.$1.center.dy.compareTo(b.$1.center.dy));
  final lines = <TextLineBox>[];
  final bits = <List<(double, String)>>[];
  final centers = <double>[];
  for (final (b, ch) in boxes) {
    final l = lines.isEmpty ? null : lines.last;
    // 같은 높이(첫 글자 가운데에서 줄 높이 절반 안)면 같은 줄
    if (l != null && (b.center.dy - centers.last).abs() < (l.bot - l.top) * 0.5) {
      l
        ..top = l.top < b.top ? l.top : b.top
        ..bot = l.bot > b.bottom ? l.bot : b.bottom
        ..left = l.left < b.left ? l.left : b.left
        ..right = l.right > b.right ? l.right : b.right;
      bits.last.add((b.left, ch));
    } else {
      lines.add(TextLineBox(top: b.top, bot: b.bottom, left: b.left, right: b.right < area.right ? b.right : area.right));
      bits.add([(b.left, ch)]);
      centers.add(b.center.dy);
    }
  }
  // 줄 맨 앞이 "5단…"이면 그 단 번호를 붙여 둔다. "2-3단(겉면): …"처럼 여러 단을 묶은 줄은 rowTo까지.
  // "4-5단을 6번 반복" 같은 설명 줄은 묶음으로 치지 않는다
  final group = RegExp(r'^\s*(\d{1,4})\s*[-~∼–]\s*(\d{1,4})\s*단\s*[(:：]');
  final one = RegExp(r'^\s*(\d{1,4})\s*단');
  for (final (i, l) in lines.indexed) {
    final t = (bits[i]..sort((a, b) => a.$1.compareTo(b.$1))).map((e) => e.$2).join();
    final g = group.firstMatch(t);
    final m = one.firstMatch(t);
    final from = g != null ? int.parse(g[1]!) : (m != null ? int.parse(m[1]!) : null);
    final to = g != null ? int.parse(g[2]!) : null;
    l
      ..row = from
      ..rowTo = to != null && from != null && to > from ? to : from;
  }
  return lines;
}

/// 쪽의 글자 층에서 영역 안의 줄들을 읽는다. 글자가 없는 쪽(스캔본)이면 빈 목록
Future<List<TextLineBox>> readTextLines(PdfPage page, Rect area) async {
  try {
    final t = await page.loadStructuredText();
    final s = t.fullText;
    final rects = t.charRects;
    final w = page.width, h = page.height;
    final chars = <TextChar>[
      for (var i = 0; i < s.length && i < rects.length; i++)
        // PDF 좌표는 아래가 0이라 뒤집는다
        (box: Rect.fromLTRB(rects[i].left / w, 1 - rects[i].top / h, rects[i].right / w, 1 - rects[i].bottom / h), ch: s[i]),
    ];
    return groupTextLines(chars, area);
  } catch (_) {
    return const [];
  }
}

/// 탭한 높이 y에서 가장 가까운 줄 (줄 사이 0.03 넘게 떨어져 있으면 null)
TextLineBox? lineNear(List<TextLineBox> lines, double y) {
  TextLineBox? best;
  var bd = double.infinity;
  for (final l in lines) {
    final d = y < l.top ? l.top - y : (y > l.bot ? y - l.bot : 0.0);
    if (d < bd) {
      bd = d;
      best = l;
    }
  }
  return bd > 0.03 ? null : best;
}

/// 탭한 줄이 '5단: …'처럼 단 번호로 시작하면 그 번호
int? rowAtLine(List<TextLineBox> lines, double y) {
  for (final l in lines) {
    if (y >= l.top - 0.004 && y <= l.bot + 0.004 && l.row != null) return l.row;
  }
  return null;
}

/// 단이 바뀌었을 때 비출 줄.
///   1) 그 단에서 직접 골라 둔 줄 (반복으로 같은 단에 돌아왔을 때 같은 줄을 비춘다)
///   2) '5단: …'처럼 그 단 번호로 시작하는 줄. 같은 번호가 여러 군데면, 단 번호가 줄었으면(back) 지금 줄보다 위쪽,
///      늘었으면 아래쪽에서 가장 가까운 것. 여러 단을 묶은 줄보다 한 단짜리 줄을 먼저
///   3) 둘 다 없으면 null (지금 줄 그대로)
TextLine? lineForRow(Part part, int row, List<List<TextLineBox>> all, {required bool back}) {
  final mine = part.lineAt[row];
  if (mine != null) return mine;
  final cur = part.line;
  double at(int seg, double top) => seg * 10 + top;
  final ck = cur != null ? at(cur.seg, cur.top) : (back ? double.infinity : -1.0);
  TextLine? best;
  var bd = double.infinity;
  for (final (i, ls) in all.indexed) {
    for (final l in ls) {
      final from = l.row, to = l.rowTo;
      if (from == null || to == null || row < from || row > to) continue;
      final k = at(i, l.top);
      final wrongSide = back ? k > ck + 0.001 : k < ck - 0.001;
      final d = (to - from) * 1000 + (wrongSide ? 100 : 0) + (k - ck).abs();
      if (d < bd) {
        bd = d;
        best = TextLine(seg: i, top: l.top, bot: l.bot);
      }
    }
  }
  return best;
}

/// 처음 열 때 글자가 읽힐 만큼 확대하려고 쓰는 보통 줄 높이 (쪽 기준). 줄이 없으면 null
double? typicalLineHeight(List<TextLineBox> lines) {
  if (lines.isEmpty) return null;
  final hs = [for (final l in lines) l.bot - l.top]..sort();
  final h = hs[hs.length ~/ 2];
  return h > 0 ? h : null;
}
