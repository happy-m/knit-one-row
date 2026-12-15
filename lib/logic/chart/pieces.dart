// 두 조각 이상으로 나뉜 단 (예: 뒷판 아래쪽 트임): 한 조각씩 따로 뜨거나 한 바늘에 같이 뜬다.
// 따로 뜨면 지금 조각만 보고 세며, 나뉜 구간 맨 위 단을 뜨면 다음 조각의 첫 단으로 넘어간다
import 'dart:ui' show Rect;

import '../../models/models.dart';

/// 나뉜 구간: from~to단이 count조각
class SplitZone {
  const SplitZone(this.from, this.to, this.count);
  final int from, to, count;
  int get length => to - from + 1;
  bool contains(int r) => r >= from && r <= to;
}

/// 조각을 뜨는 차례로 부르는 말 (차트의 오른쪽·왼쪽은 입었을 때와 반대일 수 있어 쓰지 않는다)
const _ordinals = ['첫째', '둘째', '셋째', '넷째', '다섯째', '여섯째'];

/// 차트에서 계산한 값을 화면을 그릴 때마다 다시 세지 않게 둔다. key의 값이 하나라도 바뀌면 다시 센다
/// (칸 목록은 새로 찾을 때 통째로 바뀌므로 같은 객체인지로 견준다)
class ChartMemo<T> {
  final _memo = Expando<(List<Object?>, T)>();

  T of(Part p, List<Object?> key, T Function() compute) {
    final hit = _memo[p];
    if (hit != null && _same(hit.$1, key)) return hit.$2;
    final v = compute();
    _memo[p] = (key, v);
    return v;
  }

  static bool _same(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i]) && a[i] != b[i]) return false;
    }
    return true;
  }
}

/// 칸 목록이 바뀌었는지 가리는 key (단 범위 + 구간마다 칸 목록 객체)
List<Object?> cellsKey(Part p) => [p.firstRow, p.lastRow, for (final s in p.segs) s.cells];

final _zones = ChartMemo<List<SplitZone>>();

extension Pieces on Part {
  /// 한 단이 여러 조각(뜨는 칸 구간)으로 나뉜 곳들. 3단 넘게 이어질 때만 (칸 하나를 잘못 읽은 곳은 빼려고)
  List<SplitZone> get splitZones => _zones.of(this, cellsKey(this), _findZones);

  List<SplitZone> _findZones() {
    final out = <SplitZone>[];
    // 글 설명 도안에는 칸이 없다
    if (isText || isCirc) return out;
    int? from;
    var n = 0;
    for (var r = firstRow; r <= lastRow + 1; r++) {
      var c = 1;
      if (r <= lastRow) {
        final sg = segs[segIndexFor(r)];
        if (sg.cells != null && sg.contains(r)) c = sg.runsIn(r).length;
      }
      final f = from;
      if (f != null && c != n) {
        if (r - f >= 3) out.add(SplitZone(f, r - 1, n));
        from = null;
      }
      if (from == null && c >= 2) {
        from = r;
        n = c;
      }
    }
    return out;
  }

  SplitZone? zoneAt(int r) {
    for (final z in splitZones) {
      if (z.contains(r)) return z;
    }
    return null;
  }

  bool get apart => pieceMode == 'apart';

  /// 따로 뜰 때 처음 뜨는 조각
  int firstPiece(SplitZone z) => pieceFirstRight ? z.count - 1 : 0;

  /// 따로 뜰 때 조각을 뜨는 차례 (조각 번호들, 먼저 뜨는 것부터)
  List<int> pieceOrder(SplitZone z) => [
        for (var k = 0; k < z.count; k++) (firstPiece(z) + (pieceFirstRight ? -k : k)) % z.count,
      ];

  /// 조각 이름: 뜨는 차례로 ('첫째', '둘째')
  String pieceName(int i, SplitZone z) {
    final k = pieceOrder(z).indexOf(i);
    return k >= 0 && k < _ordinals.length ? _ordinals[k] : '${k + 1}번째';
  }

  /// 지금 단이 다른 나뉜 구간에 들어섰으면 조각 상태를 새로 시작한다
  void syncPieces() {
    final z = zoneAt(row);
    if (z == null || pieceZone == z.from) return;
    pieceZone = z.from;
    piece = firstPiece(z);
    pieceRows = {};
    piecesDone = [];
  }

  /// 나뉜 단을 뜨는 방식 정하기
  void setPieceMode(String mode, {bool firstRight = true}) {
    pieceMode = mode;
    pieceFirstRight = firstRight;
    pieceZone = null;
    syncPieces();
  }

  /// 따로 뜨는 중인 나뉜 구간 (지금 단이 그 안일 때)
  SplitZone? get apartZone => apart && !done ? zoneAt(row) : null;

  /// 지금 조각 이름 ('오른쪽 조각'). 따로 뜨는 중이 아니면 null
  String? get pieceLabel {
    final z = apartZone;
    return z == null ? null : '${pieceName(piece.clamp(0, z.count - 1), z)} 조각';
  }

  /// 그 단에서 볼 뜨는 칸 구간들: 따로 뜨는 중이면 지금 조각만
  List<(int, int)> runsAt(Seg sg, int r) {
    final runs = sg.runsIn(r);
    if (!apart) return runs;
    final z = zoneAt(r);
    if (z == null || runs.length != z.count) return runs;
    return [runs[piece.clamp(0, runs.length - 1)]];
  }

  /// 다른 조각으로 바꿔 뜨기 (조각마다 멈춘 단을 기억한다)
  void switchPiece(int i) {
    final z = apartZone;
    if (z == null || i == piece) return;
    pieceRows[piece] = row;
    piecesDone.remove(piece);
    piece = i;
    mark = null;
    final back = pieceRows.remove(i);
    row = back ?? (piecesDone.remove(i) ? z.to : z.from);
  }

  /// 나뉜 구간 맨 위 단을 뜬 뒤 다음 조각으로. 넘어갔으면 true
  bool nextPiece() {
    final z = apart && !done ? zoneAt(row) : null;
    if (z == null || row != z.to) return false;
    syncPieces();
    if (!piecesDone.contains(piece)) piecesDone.add(piece);
    pieceRows.remove(piece);
    final rest = [
      for (final k in pieceOrder(z))
        if (!piecesDone.contains(k)) k,
    ];
    if (rest.isEmpty) return false;
    piece = rest.first;
    row = pieceRows.remove(piece) ?? z.from;
    mark = null;
    return true;
  }

  /// 나뉜 구간 첫 단에서 이전 단: 앞서 다 뜬 조각의 맨 위 단으로. 돌아갔으면 true
  bool prevPiece() {
    final z = apart && !done ? zoneAt(row) : null;
    if (z == null || row != z.from || piecesDone.isEmpty) return false;
    pieceRows[piece] = row;
    piece = piecesDone.removeLast();
    row = z.to;
    mark = null;
    return true;
  }

  /// 따로 뜨면서 더 뜬 단 수 (진행률에 넣는다): 지나온 구간의 다른 조각들과 지금 구간에서 뜬 다른 조각들
  int get pieceExtra {
    if (!apart) return 0;
    var n = 0;
    for (final z in splitZones) {
      if (done || row > z.to) {
        n += (z.count - 1) * z.length;
      } else if (z.contains(row)) {
        for (var k = 0; k < z.count; k++) {
          if (k == piece) continue;
          n += piecesDone.contains(k) ? z.length : (pieceRows[k] ?? z.from) - z.from;
        }
      }
    }
    return n;
  }

  /// 따로 뜰 때 더 떠야 하는 단 수 (진행률 전체에 넣는다)
  int get pieceTotalExtra => apart ? splitZones.fold(0, (n, z) => n + (z.count - 1) * z.length) : 0;

  /// 따로 뜨는 중이면 다른 조각들이 있는 자리 (흐리게 덮는다, 쪽 기준)
  List<Rect> dimIn(Seg sg) {
    final z = apartZone;
    if (z == null || sg.cells == null || !sg.contains(row)) return const [];
    final out = <Rect>[];
    for (var k = 0; k < z.count; k++) {
      if (k == piece) continue;
      double? l, r;
      double? top, bot;
      for (var q = z.from; q <= z.to; q++) {
        if (!sg.contains(q)) continue;
        final runs = sg.runsIn(q);
        if (runs.length != z.count) continue;
        final (a, b) = runs[k];
        final x0 = sg.lineX(q, a), x1 = sg.lineX(q, b + 1);
        l = l == null || x0 < l ? x0 : l;
        r = r == null || x1 > r ? x1 : r;
        final (t, bt) = sg.bandOf(q);
        top = top == null || t < top ? t : top;
        bot = bot == null || bt > bot ? bt : bot;
      }
      if (l != null && r != null && top != null && bot != null) out.add(Rect.fromLTRB(l, top, r, bot));
    }
    return out;
  }
}
