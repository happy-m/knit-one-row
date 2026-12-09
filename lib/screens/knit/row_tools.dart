// 뜨기 화면: 단 카드 메뉴(단 이동·메모·반복·핀·나뉜 조각), 파트 바꾸기, 기호 설명
part of '../knit_screen.dart';

mixin _RowTools on _ChartTaps {
  // ---- 단 카드 메뉴와 그 안의 도구들 ----

  Future<void> _rowMenu() async {
    final p = _p;
    final a = await rowMenu(context, p, p.row);
    if (!mounted || a == null) return;
    switch (a.act) {
      case RowAct.jump:
        final r = await keypad(context, lo: p.firstRow, hi: p.lastRow, current: p.row);
        if (r != null && mounted) _goTo(r);
      case RowAct.memo:
        await _memo();
      case RowAct.reps:
        await _reps();
      case RowAct.memoList:
        final r = await memoList(context, p, canJump: true, curRow: p.row);
        if (!mounted) return;
        if (r != null) {
          _goTo(r);
        } else {
          setState(() {});
        }
      case RowAct.pin:
        _armPin(a.kind!);
      case RowAct.unpin:
        _unpin(a.kind!);
      case RowAct.pieces:
        final z = p.zoneAt(p.row) ?? p.splitZones.first;
        if (await askPieces(context, p, z) && mounted) {
          setState(() {});
          _settle();
          _touch();
        }
    }
  }

  Future<void> _memo() async {
    if (await editMemo(context, _p, _p.row) && mounted) setState(() {});
  }

  Future<void> _reps() async {
    if (await repeatSheet(context, _p, _pickRows)) {
      if (mounted) setState(() {});
      _settle();
    }
  }

  // ---- 위쪽 줄: 파트 바꾸기, 기호 설명 ----

  Future<void> _switch() async {
    final proj = widget.project;
    final pick = await pickPart(context, proj, _p);
    if (pick == null || pick.id == _p.id || !mounted) return;
    await replaceWith(context, partScreen(proj, pick));
  }

  /// 기호 설명을 띄우는지
  bool _legend = false;

  Future<void> _toggleLegend() async {
    if (_legend) return setState(() => _legend = false);
    if (widget.project.legends.isEmpty && !await setupLegend(context, widget.project)) return;
    if (mounted && widget.project.legends.isNotEmpty) setState(() => _legend = true);
  }
}
