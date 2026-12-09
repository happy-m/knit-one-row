// 뜨기 화면: 나뉜 조각 묻기와 조각 바꾸기
part of '../knit_screen.dart';

mixin _PieceActions on _KnitBase {
  // ---- 나뉜 조각 ----

  bool _askedPieces = false;

  /// 나뉜 단에 처음 왔으면 조각을 어떻게 뜰지 한 번 묻는다
  Future<void> _maybeAskPieces() async {
    final p = _p;
    if (_askedPieces || p.done || p.pieceMode != null) return;
    final z = p.zoneAt(p.row);
    if (z == null) return;
    _askedPieces = true;
    if (await askPieces(context, p, z) && mounted) {
      setState(() {});
      _follow();
      _touch();
    }
  }

  /// 조각 칩: 다른 조각으로 바꿔 뜨기
  Future<void> _switchPiece() async {
    final p = _p;
    final z = p.apartZone;
    if (z == null) return;
    int? to;
    if (z.count == 2) {
      to = 1 - p.piece;
    } else {
      to = await sheet<int>(context, '바꿔 뜰 조각', [
        for (var k = 0; k < z.count; k++)
          if (k != p.piece) SheetItem('${pieceName(k, z.count)} 조각', k),
      ]);
    }
    if (to == null || !mounted) return;
    setState(() => p
      ..switchPiece(to!)
      ..touched = true);
    _settle();
    _touch();
    toast(context, '${p.pieceLabel} ${p.row}단으로 바꿨어요');
  }
}
