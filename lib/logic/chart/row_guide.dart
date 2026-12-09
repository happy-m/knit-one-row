// 단마다 코 수가 다른 차트의 안내: 되돌아뜨기 구간, 늘림·줄임 위치, 조각별 코 수, 다음 단 예고
import '../../models/models.dart';
import '../progress.dart';
import 'pieces.dart';

/// now: 이번 단에서 할 일 (빨강), info: 참고 (회색)
enum GuideKind { now, info }

class RowGuide {
  const RowGuide(this.text, this.kind);
  final String text;
  final GuideKind kind;
}

final _shortRows = ChartMemo<Map<int, int>>();

extension RowGuides on Part {
  /// 되돌아뜨기 구간의 단 → 그 구간이 끝나고 다시 다 뜨는 단.
  /// 코 수가 6코 넘게 확 줄었다가 20단 안에 줄기 전만큼 돌아오는 곳을 되돌아뜨기로 본다
  /// (옆선 줄임·코 막음처럼 줄어든 채 이어지는 곳은 아니다)
  Map<int, int> get shortRows => _shortRows.of(this, [...cellsKey(this), pieceMode, piece], _findShortRows);

  Map<int, int> _findShortRows() {
    final out = <int, int>{};
    var r = firstRow + 1;
    while (r <= lastRow) {
      final a = stitchesAt(r - 1), b = stitchesAt(r);
      if (a != null && b != null && a - b > 6) {
        int? end;
        for (var k = r + 1; k <= lastRow && k < r + 20; k++) {
          final c = stitchesAt(k);
          if (c == null) break;
          if (c >= a) {
            end = k;
            break;
          }
        }
        if (end != null) {
          for (var k = r; k < end; k++) {
            out[k] = end;
          }
          r = end + 1;
          continue;
        }
      }
      r++;
    }
    return out;
  }

  /// from 단에서 to 단으로 오며 왼쪽 끝·오른쪽 끝에서 몇 코 늘었는지 (줄면 음수). 견줄 수 없으면 null
  (int, int)? edgeChange(int from, int to) {
    if (from < firstRow || to < firstRow || from > lastRow || to > lastRow) return null;
    final sg = segs[segIndexFor(from)];
    if (!identical(sg, segs[segIndexFor(to)]) || sg.cells == null || !sg.contains(from) || !sg.contains(to) || !sg.sameBlock(from, to)) return null;
    final a = runsAt(sg, from), b = runsAt(sg, to);
    return (a.first.$1 - b.first.$1, b.last.$2 - a.last.$2);
  }

  /// from 단 → to 단의 코 변화를 뜨개 말로 ('양끝 1코씩 줄임', '오른쪽 끝 2코 늘림').
  /// 끝에서만 바뀐 게 아니면 null
  String? _edgeWords(int from, int to, int d) {
    final e = edgeChange(from, to);
    if (e == null) return null;
    final (l, r) = e;
    if (l + r != d) return null;
    final verb = d < 0 ? '줄임' : '늘림';
    if (l != 0 && r != 0) {
      if ((l < 0) != (r < 0)) return null;
      return l == r ? '양끝 ${l.abs()}코씩 $verb' : '왼쪽 ${l.abs()}코 · 오른쪽 ${r.abs()}코 $verb';
    }
    if (l != 0) return '왼쪽 끝 ${l.abs()}코 $verb';
    return '오른쪽 끝 ${r.abs()}코 $verb';
  }

  String _verb(int d) => '${d.abs()}코 ${d < 0 ? '줄임' : '늘림'}';

  /// 한 단이 여러 조각이면 조각별 코 수, 그 단을 뜨는 순서대로 ('오른쪽 36코 · 왼쪽 36코'). 한 조각이면 null
  String? piecesText(int r) {
    if (r < firstRow || r > lastRow) return null;
    final sg = segs[segIndexFor(r)];
    if (sg.cells == null || !sg.contains(r)) return null;
    final runs = runsAt(sg, r);
    if (runs.length < 2) return null;
    final fr = readsFromRight(r);
    final n = [for (final (a, b) in runs) b - a + 1];
    final ordered = fr ? n.reversed.toList() : n;
    if (runs.length == 2) {
      final names = fr ? const ['오른쪽', '왼쪽'] : const ['왼쪽', '오른쪽'];
      return '${names[0]} ${ordered[0]}코 · ${names[1]} ${ordered[1]}코';
    }
    return ordered.map((x) => '$x코').join(' · ');
  }

  /// 다음에 뜰 단 (구간 반복 끝이면 그 처음 단). 더 없으면 null
  int? get nextRowNo {
    if (done) return null;
    // 따로 뜨는 조각의 맨 위 단이면 다음은 다른 조각 (rowGuide가 따로 알린다)
    final z = apartZone;
    if (z != null && row == z.to && piecesDone.length < z.count - 1) return null;
    final g = rangeAt(row);
    if (g != null && row == g.to && (g.times == null || iterOf(g) < g.times!)) return g.from;
    if (row < lastRow) return row + 1;
    final w = whole;
    if (w != null && (w.times == null || rep < w.times!)) return firstRow;
    return null;
  }

  /// 단 카드의 코 안내 한 줄. 이번 단 할 일 → 다음 단 예고 → 조각별 코 수 순으로 하나만
  RowGuide? get rowGuide {
    if (done) return null;
    final r = row;
    final st = stitchesAt(r);
    if (st == null) return null;
    // 따로 뜬 조각들을 잇는 단
    final below = apart ? zoneAt(r - 1) : null;
    if (below != null && below.to == r - 1 && zoneAt(r) == null) return RowGuide('${below.count == 2 ? '두 조각' : '조각들'}을 이어서 떠요', GuideKind.now);
    final z = apartZone;
    if (z != null && r == z.from && r > firstRow && zoneAt(r - 1) == null) return RowGuide('여기서부터 ${pieceLabel ?? '조각'}만 떠요', GuideKind.now);
    final short = shortRows;
    if (short.containsKey(r)) return RowGuide('이 단은 $st코만 떠요', GuideKind.now);
    // 이 단에서 늘리거나 줄이는 코
    final sh = _shapingAt(r);
    if (sh != null) {
      final (a, b, d) = sh;
      return RowGuide(_edgeWords(a, b, d) ?? '이 단에서 ${_verb(d)}', GuideKind.now);
    }
    if (z != null && r == z.to) {
      final left = z.count - 1 - piecesDone.where((k) => k != piece).length;
      return RowGuide(left > 0 ? '이 조각 마지막 단 · 다음은 다른 조각' : '다음 단에서 ${z.count == 2 ? '두 조각' : '조각들'}을 이어요', GuideKind.info);
    }
    final n = nextRowNo;
    final ns = n == null ? null : stitchesAt(n);
    if (n != null && ns != null) {
      if (short.containsKey(n)) return RowGuide('다음 단은 $ns코만 떠요', GuideKind.info);
      final nsh = _shapingAt(n);
      if (nsh != null) {
        final (a, b, d) = nsh;
        return RowGuide('다음 단 ${_edgeWords(a, b, d) ?? _verb(d)}', GuideKind.info);
      }
    }
    final pc = piecesText(r);
    return pc == null ? null : RowGuide(pc, GuideKind.info);
  }

  /// r단에서 일어나는 코 변화: (견줄 아래 단, 위 단, 바뀐 코 수). 없으면 null.
  /// 차트는 줄이는 기호(K2tog 등)가 있는 단의 다음 단부터 좁아지므로, 다음 단이 좁으면 이 단에서 줄인다.
  /// 늘리는 코는 그 단에 칸이 생기므로, 이 단이 지난 단보다 넓으면 이 단에서 늘린다
  (int, int, int)? _shapingAt(int r) {
    final short = shortRows;
    if (short.containsKey(r)) return null;
    final st = stitchesAt(r);
    if (st == null) return null;
    final nx = stitchesAt(r + 1);
    if (nx != null && nx < st && !short.containsKey(r + 1) && _sameZone(r, r + 1)) return (r, r + 1, nx - st);
    final pv = stitchesAt(r - 1);
    if (pv != null && st > pv && !short.containsKey(r - 1) && _sameZone(r - 1, r)) return (r - 1, r, st - pv);
    return null;
  }

  /// 따로 뜨는 조각 구간의 안과 밖을 견주지 않는다 (조각과 이어 뜬 단은 코 수가 원래 다르다)
  bool _sameZone(int a, int b) => !apart || identical(zoneAt(a), zoneAt(b));

  /// 지금 단에서 늘리거나 줄이는 끝: (선 위치, 오른쪽 끝인지, 줄임인지)
  List<(double, bool, bool)> shapeMarksIn(Seg sg) {
    if (done || sg.cells == null || !sg.contains(row)) return const [];
    final sh = _shapingAt(row);
    if (sh == null) return const [];
    final e = edgeChange(sh.$1, sh.$2);
    if (e == null) return const [];
    final runs = runsAt(sg, row);
    return [
      if (e.$1 != 0) (sg.lineX(row, runs.first.$1), false, e.$1 < 0),
      if (e.$2 != 0) (sg.lineX(row, runs.last.$2 + 1), true, e.$2 < 0),
    ];
  }

  /// 되돌아뜨기 단에서 뒤집는 곳: (선 위치, 그 오른쪽에 표시하는지).
  /// 조각마다 뜨는 방향의 끝 칸 너머가 구간이 끝난 단에서는 뜨는 칸이면 거기서 뒤집는다
  List<(double, bool)> turnsIn(Seg sg) {
    if (done || sg.cells == null || !sg.contains(row)) return const [];
    final end = shortRows[row];
    if (end == null || !sg.contains(end) || !sg.sameBlock(row, end)) return const [];
    final fr = readsFromRight(row);
    return [
      for (final (a, b) in runsAt(sg, row))
        if (fr ? sg.knitsCell(end, a - 1) : sg.knitsCell(end, b + 1)) fr ? (sg.lineX(row, a), false) : (sg.lineX(row, b + 1), true),
    ];
  }
}
