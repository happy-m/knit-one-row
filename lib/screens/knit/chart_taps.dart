// 뜨기 화면: 도안을 탭·길게 눌러 하는 일 (칸 표시, 반복 단 고르기, 핀 꽂기, 칸 비교)
part of '../knit_screen.dart';

mixin _ChartTaps on _KnitBase {
  // ---- 도안을 탭해서 하는 일: 칸 표시, 반복 단 고르기, 핀 꽂기 ----

  /// 반복 시작·끝 단을 고르는 중이면 (첫 단, 끝날 때 알릴 곳)
  int? _pickFrom;
  Completer<(int, int)?>? _picking;

  /// 다음 탭에 꽂을 핀 종류
  String? _arming;

  Future<(int, int)?> _pickRows() {
    _picking?.complete(null);
    final c = Completer<(int, int)?>();
    setState(() {
      _picking = c;
      _pickFrom = null;
    });
    return c.future;
  }

  void _endPick((int, int)? v) {
    final c = _picking;
    setState(() {
      _picking = null;
      _pickFrom = null;
    });
    c?.complete(v);
  }

  void _chartTap(double x, double y) {
    final p = _p;
    final sg = _s;
    final r = sg.rowAtY(y);
    if (_picking != null) {
      final f = _pickFrom;
      if (f == null) {
        setState(() => _pickFrom = r);
      } else {
        _endPick((f < r ? f : r, f < r ? r : f));
      }
      return;
    }
    final k = _arming;
    if (k != null) {
      // 칸 한가운데에 맞춰 꽂는다. 코 번호는 그 단에서 뜨기 시작하는 쪽 끝부터 센다
      final fr = p.readsFromRight(r);
      final c = sg.stitchAt(r, x, fromRight: fr, runs: p.runsAt(sg, r));
      final span = c == null ? null : sg.stitchSpan(r, c, fromRight: fr, runs: p.runsAt(sg, r));
      final where = c == null ? '$r단' : '$r단 $c번 칸';
      setState(() {
        _arming = null;
        p.pins[k] = KnitPin(x: span == null ? x : (span.$1 + span.$2) / 2, y: sg.rowCenter(r), label: where, at: DateTime.now().millisecondsSinceEpoch, seg: _seg);
      });
      _touch();
      toast(context, '${pinKinds[k]} 핀을 꽂았습니다 · $where');
      return;
    }
    if (p.done) return;
    if (r != p.row) {
      toast(context, '다른 단으로 가려면 그 단을 길게 누르세요');
      return;
    }
    final c = sg.stitchAt(r, x, fromRight: p.readsFromRight(r), runs: p.runsAt(sg, r));
    if (c == null) {
      toast(context, '이 단에서는 뜨지 않는 칸이에요');
      return;
    }
    setState(() {
      p
        ..mark = p.mark == c ? null : c
        ..touched = true;
    });
    _touch();
  }

  void _chartLongPress(double x, double y) {
    if (_picking != null || _arming != null) return _chartTap(x, y);
    final p = _p, sg = _s;
    final r = sg.rowAtY(y);
    if (r != p.row || p.done) return _goTo(r);
    // 지금 단의 칸을 길게 누르면 그 칸을 크게 잘라 기호표와 견줘 본다
    final fr = p.readsFromRight(r);
    final c = sg.stitchAt(r, x, fromRight: fr, runs: p.runsAt(sg, r));
    final span = c == null ? null : sg.stitchSpan(r, c, fromRight: fr, runs: p.runsAt(sg, r));
    if (c == null || span == null) return toast(context, '이 단에서는 뜨지 않는 칸이에요');
    final (t, b) = sg.bandOf(r);
    showCellCompare(context, widget.project, page: sg.page, cell: Rect.fromLTRB(span.$1, t, span.$2, b), label: '$r단 $c번 칸');
  }

  /// 핀 꽂기 시작 (다음 탭에 꽂힌다) / 핀 빼기
  void _armPin(String k) {
    setState(() => _arming = k);
    toast(context, '${pinKinds[k]} 핀을 꽂을 자리를 도안에서 탭하세요', duration: const Duration(seconds: 5));
  }

  void _unpin(String k) {
    setState(() => _p.pins.remove(k));
    _touch();
    toast(context, '${pinKinds[k]} 핀을 뺐습니다');
  }
}
