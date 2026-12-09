// 뜨기 화면의 바탕: 차트 그림·확대와 지금 단 따라가기, 구간 바꾸기, 다음 단·이전 단·단 이동, 저장
part of '../knit_screen.dart';

mixin _KnitBase on State<KnitScreen> {
  Crop? _crop;
  String? _error;
  final _view = TransformationController();

  /// 차트가 보이는 창의 크기 (지금 단을 따라갈 때 쓴다)
  Size _viewport = Size.zero;
  bool _placed = false;

  /// 한 단이 화면에서 이 정도 높이(px)로 보이게 처음 확대한다 (파트마다 마지막으로 보던 크기를 기억한다)
  static const double _rowPx = 26;

  /// 확대하지 않았을 때 한 단의 높이(px)와, 마지막으로 적어 둔 확대 정도
  double _rowH1 = 0;
  double _lastScale = 0;

  /// 손으로 확대·축소하면 그 크기를 파트에 적어 둔다
  void _rememberZoom() {
    final s = _view.value.getMaxScaleOnAxis();
    if (!_placed || _rowH1 <= 0 || (s - _lastScale).abs() < 0.001) return;
    _lastScale = s;
    _p.rowPx = s * _rowH1;
    Store.saveSoon();
  }

  /// 지금 화면에 띄운 구간 (차트가 여러 쪽에 걸친 파트는 단이 넘어가면 바뀐다)
  late int _seg = _p.segIndexFor(_p.row);
  Seg get _s => _p.segs[_seg];

  /// 구간 i의 차트를 띄운다
  Future<void> _showSeg(int i) async {
    setState(() {
      _placed = false;
      _seg = i;
      _crop = null;
    });
    _view.value = Matrix4.identity();
    await _load();
  }

  /// 단이 바뀐 뒤: 다른 구간으로 넘어갔으면 그 구간 차트로 바꾸고, 아니면 지금 단을 따라간다
  Future<void> _settle({bool note = false}) async {
    final want = _p.segIndexFor(_p.row);
    if (want == _seg) {
      _follow();
    } else {
      await _showSeg(want);
      if (note && mounted) toast(context, '${_s.page}쪽 차트로 넘어왔어요');
    }
    if (mounted) await _maybeAskPieces();
  }

  /// 차트 창 크기가 정해지면 기억하고, 처음 한 번은 지금 단에 맞춰 놓는다
  void _onChartLayout(Size size) {
    _viewport = size;
    if (_placed) return;
    _placed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _follow(first: true);
    });
  }

  /// 지금 단이 창 가운데에 오게 옮긴다. first면 확대 정도와 좌우 위치도 정한다
  void _follow({bool first = false}) {
    final crop = _crop;
    final vp = _viewport;
    if (crop == null || vp.isEmpty) return;
    final p = _p;
    // 확대하지 않았을 때 차트는 창 너비에 맞춰 가운데에 놓인다
    var w = vp.width;
    var h = w * crop.image.height / crop.image.width;
    if (h > vp.height) {
      h = vp.height;
      w = h * crop.image.width / crop.image.height;
    }
    final left = (vp.width - w) / 2;
    final top = (vp.height - h) / 2;
    final band = _s.bandOf(p.row);
    final rowH = (band.$2 - band.$1) / crop.rect.height * h;
    _rowH1 = rowH;
    final yc = top + ((band.$1 + band.$2) / 2 - crop.rect.top) / crop.rect.height * h;
    final m = _view.value;
    var s = m.getMaxScaleOnAxis();
    var tx = m.storage[12];
    if (first) {
      s = ((p.rowPx ?? _rowPx) / rowH).clamp(1.0, 14.0);
      _lastScale = s;
      // 격자의 가운데가 창 가운데에 오게 (좁아지는 차트는 가운데부터 칸이 있다)
      final gb = _s.bounds;
      final gx = left + (gb.center.dx - crop.rect.left) / crop.rect.width * w;
      tx = vp.width / 2 - gx * s;
    }
    final ty = (vp.height / 2 - yc * s).clamp(vp.height - vp.height * s, 0.0);
    // 이 단에서 뜨는 칸이 화면에 하나도 안 보이면(되돌아뜨기·나뉜 조각) 뜨기 시작하는 칸이 보이게 옆으로 옮긴다
    final spans = p.bandXIn(_s);
    if (spans != null && spans.isNotEmpty) {
      double sx(double v) => (left + (v - crop.rect.left) / crop.rect.width * w) * s;
      final seen = spans.any((e) => sx(e.$2) + tx > 0 && sx(e.$1) + tx < vp.width);
      if (!seen) {
        final fr = p.readsFromRight(p.row);
        final start = fr ? sx(spans.last.$2) : sx(spans.first.$1);
        tx = fr ? vp.width * 0.85 - start : vp.width * 0.15 - start;
      }
    }
    tx = tx.clamp(vp.width - vp.width * s, 0.0);
    _view.value = Matrix4.diagonal3Values(s, s, 1)..setTranslationRaw(tx, ty, 0);
  }

  Part get _p => widget.part;

  /// 화면에 보여줄 범위: 사용자가 잡은 영역 (번호 칸까지 보이게)
  Rect get _show {
    final b = _s.bounds;
    final a = _s.area ?? b;
    final r = a.expandToInclude(b.inflate(0.004));
    return Rect.fromLTRB(r.left.clamp(0.0, 1.0), r.top.clamp(0.0, 1.0), r.right.clamp(0.0, 1.0), r.bottom.clamp(0.0, 1.0));
  }

  Future<void> _load() async {
    try {
      final c = await renderCrop((await widget.project.openDoc()).pages[_s.page - 1], _show, longSide: 2600).timeout(const Duration(seconds: 40));
      if (!mounted) return;
      setState(() {
        _crop = c;
        _error = c == null ? '차트를 그리지 못했습니다.' : null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _maybeAskPieces();
      });
    } catch (e) {
      if (mounted) setState(() => _error = '차트를 그리지 못했습니다.\n$e');
    }
  }

  /// 고친 것을 저장하고, 이 작품을 최근에 뜬 작품으로 적는다
  void _touch() {
    widget.project.markUsed();
    Store.touch();
  }

  /// 예전에 만든 파트: 단마다 뜨는 칸을 한 번 찾아 둔다 (코 번호·코 수 안내에 쓴다)
  Future<void> _checkCells() async {
    final todo = [for (final sg in _p.segs) if (sg.hasGrid && !sg.cellsChecked) sg];
    if (todo.isEmpty) return;
    try {
      final doc = await widget.project.openDoc();
      for (final sg in todo) {
        await fillInsideCells(doc, sg);
      }
      _touch();
      if (mounted) {
        setState(() {});
        await _maybeAskPieces();
      }
    } catch (_) {}
  }

  void _onStore() {
    if (mounted) setState(() {});
  }

  void _next() {
    late StepResult res;
    setState(() {
      res = _p.nextRow();
      _p.touched = true;
    });
    _settle(note: true);
    _touch();
    // 평소에는 알림 없이 넘어간다. 반복이 새로 시작될 때만 짧게 알린다
    if (res == StepResult.piece) {
      final z = _p.zoneAt(_p.row);
      final was = _p.piecesDone.isEmpty || z == null ? '' : '${pieceName(_p.piecesDone.last, z.count)} 조각을 다 떴어요 · ';
      toast(context, '$was이제 ${_p.pieceLabel} ${_p.row}단부터 떠요', duration: const Duration(seconds: 4));
      return;
    }
    final note = repNote(_p, res);
    if (note != null) toast(context, note, duration: const Duration(milliseconds: 1800));
  }

  void _prev() {
    var ok = false;
    setState(() => ok = _p.prevRow());
    if (!ok) {
      toast(context, '첫 단입니다');
      return;
    }
    _settle(note: true);
    _touch();
  }

  void _goTo(int r) {
    final p = _p;
    if (r < p.firstRow || r > p.lastRow) {
      toast(context, '${p.firstRow}~${p.lastRow}단 사이로 적어주세요');
      return;
    }
    setState(() {
      p
        ..jumpTo(r)
        ..touched = true;
    });
    _settle();
    _touch();
    toast(context, '$r단으로 이동했습니다');
  }

  /// 나뉜 단에 처음 왔으면 묻는다 (_PieceActions)
  Future<void> _maybeAskPieces();
}
