// 뜨기 화면의 컨트롤러: 사용자가 누른 것을 받아 파트(모델)를 바꾸고, 화면이 할 일을 알린다.
// 화면(위젯)을 모른다. 토스트·창 띄우기·차트 다시 그리기는 KnitEvent로 알리고, 화면(KnitScreen)이 처리한다
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/docs.dart';
import '../../data/store.dart';
import '../../logic/chart/pieces.dart';
import '../../logic/chart/stitch_cells.dart';
import '../../logic/progress.dart';
import '../../logic/rep_text.dart';
import '../../models/models.dart';

/// 화면이 해야 할 일
sealed class KnitEvent {
  const KnitEvent();
}

/// 짧은 안내를 띄운다
class KnitMessage extends KnitEvent {
  const KnitMessage(this.text, {this.duration = const Duration(milliseconds: 2800)});
  final String text;
  final Duration duration;
}

/// 지금 단이 화면 가운데에 오게 옮긴다
class KnitFollow extends KnitEvent {
  const KnitFollow();
}

/// 구간(seg)의 차트를 새로 그린다
class KnitShowSeg extends KnitEvent {
  const KnitShowSeg(this.seg);
  final int seg;
}

/// 나뉜 조각을 어떻게 뜰지 묻는다
class KnitAskPieces extends KnitEvent {
  const KnitAskPieces(this.zone);
  final SplitZone zone;
}

/// 누른 칸을 크게 잘라 기호표와 견줘 보인다 (cell: 쪽 기준 0~1)
class KnitCompareCell extends KnitEvent {
  const KnitCompareCell({required this.page, required this.cell, required this.label});
  final int page;
  final ({double left, double top, double right, double bottom}) cell;
  final String label;
}

class KnitController extends ChangeNotifier {
  KnitController({required this.project, required this.part, void Function()? onSave}) : _onSave = onSave {
    seg = part.segIndexFor(part.row);
  }

  final Project project;
  final Part part;
  final void Function()? _onSave;

  final _events = StreamController<KnitEvent>.broadcast(sync: true);

  /// 화면이 들을 일들
  Stream<KnitEvent> get events => _events.stream;

  /// 화면에 일을 알린다 (글 도안 컨트롤러도 쓴다)
  @protected
  void emit(KnitEvent e) {
    if (!_events.isClosed) _events.add(e);
  }

  bool _disposed = false;

  /// 화면이 닫힌 뒤(비동기 작업이 늦게 끝난 때)에는 알리지 않는다
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _events.close();
    picking?.complete(null);
    super.dispose();
  }

  /// 고친 것을 저장하고, 이 작품을 최근에 뜬 작품으로 적는다
  void save() {
    final s = _onSave;
    if (s != null) return s();
    project.markUsed();
    Store.touch();
  }

  /// 화면을 열 때
  void open() {
    project.lastPartId = part.id;
    part.syncPieces();
  }

  /// 예전에 만든 파트: 단마다 뜨는 칸을 한 번 찾아 둔다 (코 번호·코 수 안내에 쓴다)
  Future<void> loadCells() async {
    final todo = [for (final sg in part.segs) if (sg.hasGrid && !sg.cellsChecked) sg];
    if (todo.isEmpty) return;
    try {
      final doc = await project.openDoc();
      for (final sg in todo) {
        await fillInsideCells(doc, sg);
      }
      save();
      notifyListeners();
      maybeAskPieces();
    } catch (_) {}
  }

  /// 모델이 밖(홈 화면 위젯 등)에서 바뀌었을 때
  void refresh() => notifyListeners();

  // ---- 보는 구간 ----

  /// 지금 화면에 띄운 구간 (차트가 여러 쪽에 걸친 파트는 단이 넘어가면 바뀐다)
  late int seg;
  Seg get s => part.segs[seg];

  /// 구간 칩을 눌러 다른 쪽 차트를 본다
  void showSeg(int i) {
    if (i == seg) return;
    seg = i;
    notifyListeners();
    emit(KnitShowSeg(i));
    final at = part.segIndexFor(part.row);
    if (i != at) emit(KnitMessage('${part.segs[i].page}쪽 차트를 보는 중입니다. 지금 단은 ${part.segs[at].page}쪽에 있어요.'));
  }

  /// 단이 바뀐 뒤: 다른 구간으로 넘어갔으면 그 구간 차트로 바꾸고, 아니면 지금 단을 따라간다
  void settle({bool note = false}) {
    final want = part.segIndexFor(part.row);
    if (want == seg) {
      emit(const KnitFollow());
    } else {
      seg = want;
      notifyListeners();
      emit(KnitShowSeg(want));
      if (note) emit(KnitMessage('${s.page}쪽 차트로 넘어왔어요'));
    }
    maybeAskPieces();
  }

  /// 손으로 확대·축소한 크기를 파트에 적어 둔다 (한 단이 화면에서 보이는 높이 px)
  void rememberRowPx(double px) {
    part.rowPx = px;
    Store.saveSoon();
  }

  // ---- 단 옮기기 ----

  void next() {
    final res = part.nextRow();
    part.touched = true;
    notifyListeners();
    settle(note: true);
    save();
    // 평소에는 알림 없이 넘어간다. 반복이 새로 시작되거나 조각이 바뀔 때만 짧게 알린다
    if (res == StepResult.piece) {
      final z = part.zoneAt(part.row);
      final was = part.piecesDone.isEmpty || z == null ? '' : '${part.pieceName(part.piecesDone.last, z)} 조각을 다 떴어요 · ';
      emit(KnitMessage('$was이제 ${part.pieceLabel} ${part.row}단부터 떠요', duration: const Duration(seconds: 4)));
      return;
    }
    final note = repNote(part, res);
    if (note != null) emit(KnitMessage(note, duration: const Duration(milliseconds: 1800)));
  }

  void prev() {
    final ok = part.prevRow();
    notifyListeners();
    if (!ok) return emit(const KnitMessage('첫 단입니다'));
    settle(note: true);
    save();
  }

  void goTo(int r) {
    final p = part;
    if (r < p.firstRow || r > p.lastRow) return emit(KnitMessage('${p.firstRow}~${p.lastRow}단 사이로 적어주세요'));
    p
      ..jumpTo(r)
      ..touched = true;
    notifyListeners();
    settle();
    save();
    emit(KnitMessage('$r단으로 이동했습니다'));
  }

  // ---- 도안 탭: 칸 표시, 반복 단 고르기, 핀 꽂기, 칸 비교 ----

  /// 반복 시작·끝 단을 고르는 중이면 (첫 단, 끝날 때 알릴 곳)
  int? pickFrom;
  Completer<(int, int)?>? picking;

  /// 다음 탭에 꽂을 핀 종류
  String? arming;

  /// 도안에서 반복 시작·끝 단을 고르게 한다
  Future<(int, int)?> pickRows() {
    picking?.complete(null);
    final c = Completer<(int, int)?>();
    picking = c;
    pickFrom = null;
    notifyListeners();
    return c.future;
  }

  void endPick((int, int)? v) {
    final c = picking;
    picking = null;
    pickFrom = null;
    notifyListeners();
    c?.complete(v);
  }

  /// 도안을 탭했을 때 (x, y: 쪽 기준 0~1)
  void tap(double x, double y) {
    final p = part;
    final sg = s;
    final r = sg.rowAtY(y);
    if (picking != null) {
      final f = pickFrom;
      if (f == null) {
        pickFrom = r;
        notifyListeners();
      } else {
        endPick((f < r ? f : r, f < r ? r : f));
      }
      return;
    }
    final k = arming;
    if (k != null) {
      // 칸 한가운데에 맞춰 꽂는다. 코 번호는 그 단에서 뜨기 시작하는 쪽 끝부터 센다
      final fr = p.readsFromRight(r);
      final c = sg.stitchAt(r, x, fromRight: fr, runs: p.runsAt(sg, r));
      final span = c == null ? null : sg.stitchSpan(r, c, fromRight: fr, runs: p.runsAt(sg, r));
      final where = c == null ? '$r단' : '$r단 $c번 칸';
      arming = null;
      p.pins[k] = KnitPin(x: span == null ? x : (span.$1 + span.$2) / 2, y: sg.rowCenter(r), label: where, at: DateTime.now().millisecondsSinceEpoch, seg: seg);
      notifyListeners();
      save();
      emit(KnitMessage('${pinKinds[k]} 핀을 꽂았습니다 · $where'));
      return;
    }
    if (p.done) return;
    if (r != p.row) return emit(const KnitMessage('다른 단으로 가려면 그 단을 길게 누르세요'));
    final c = sg.stitchAt(r, x, fromRight: p.readsFromRight(r), runs: p.runsAt(sg, r));
    if (c == null) return emit(const KnitMessage('이 단에서는 뜨지 않는 칸이에요'));
    p
      ..mark = p.mark == c ? null : c
      ..touched = true;
    notifyListeners();
    save();
  }

  /// 도안을 길게 눌렀을 때: 다른 단이면 그 단으로, 지금 단의 칸이면 기호표와 견줘 본다
  void longPress(double x, double y) {
    if (picking != null || arming != null) return tap(x, y);
    final p = part, sg = s;
    final r = sg.rowAtY(y);
    if (r != p.row || p.done) return goTo(r);
    final fr = p.readsFromRight(r);
    final c = sg.stitchAt(r, x, fromRight: fr, runs: p.runsAt(sg, r));
    final span = c == null ? null : sg.stitchSpan(r, c, fromRight: fr, runs: p.runsAt(sg, r));
    if (c == null || span == null) return emit(const KnitMessage('이 단에서는 뜨지 않는 칸이에요'));
    final (t, b) = sg.bandOf(r);
    emit(KnitCompareCell(page: sg.page, cell: (left: span.$1, top: t, right: span.$2, bottom: b), label: '$r단 $c번 칸'));
  }

  /// 핀 꽂기 시작 (다음 탭에 꽂힌다)
  void armPin(String k) {
    arming = k;
    notifyListeners();
    emit(KnitMessage('${pinKinds[k]} 핀을 꽂을 자리를 도안에서 탭하세요', duration: const Duration(seconds: 5)));
  }

  void cancelArming() {
    arming = null;
    notifyListeners();
  }

  void unpin(String k) {
    part.pins.remove(k);
    notifyListeners();
    save();
    emit(KnitMessage('${pinKinds[k]} 핀을 뺐습니다'));
  }

  // ---- 나뉜 조각 ----

  bool _askedPieces = false;

  /// 나뉜 단에 처음 왔으면 조각을 어떻게 뜰지 한 번 묻는다
  void maybeAskPieces() {
    final p = part;
    if (_askedPieces || p.done || p.pieceMode != null) return;
    final z = p.zoneAt(p.row);
    if (z == null) return;
    _askedPieces = true;
    emit(KnitAskPieces(z));
  }

  /// 조각 뜨는 방식을 정한 뒤 (묻는 창에서 파트에 넣은 다음)
  void piecesChosen({bool settleRow = false}) {
    notifyListeners();
    if (settleRow) {
      settle();
    } else {
      emit(const KnitFollow());
    }
    save();
  }

  /// 조각 칩을 눌렀을 때 바꿔 뜰 조각들 (두 조각이면 다른 하나뿐)
  List<int> get otherPieces {
    final z = part.apartZone;
    if (z == null) return const [];
    return [
      for (var k = 0; k < z.count; k++)
        if (k != part.piece) k,
    ];
  }

  /// 다른 조각으로 바꿔 뜨기
  void switchPiece(int to) {
    if (part.apartZone == null) return;
    part
      ..switchPiece(to)
      ..touched = true;
    notifyListeners();
    settle();
    save();
    emit(KnitMessage('${part.pieceLabel} ${part.row}단으로 바꿨어요'));
  }

  // ---- 단 카드 메뉴에서 고친 뒤 ----

  /// 메모를 고친 뒤
  void memosChanged() => notifyListeners();

  /// 반복을 고친 뒤
  void repsChanged() {
    notifyListeners();
    settle();
  }

  // ---- 기호 설명 ----

  /// 기호 설명을 띄우는지
  bool legendOn = false;

  void setLegend(bool on) {
    legendOn = on;
    notifyListeners();
  }
}
