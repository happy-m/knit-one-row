// 뜨기 화면 세 가지(기호 차트·글 설명·모티브)가 같이 쓰는 틀: 위 막대, 도안 자리, 메모 카드, 아래 조작부, 반복 띠,
// 기호표 창, 고르기 안내 막대와, 거기서 띄우는 창들(단 메뉴·메모·반복·파트 바꾸기·기호표).
// 화면마다 다른 것(도안 그림, 구간 칩, 안내 문구, 단 이동 방식)만 넘겨받는다
import 'package:material_ui/material_ui.dart';

import '../../data/store.dart';
import '../../logic/progress.dart';
import '../../logic/rep_text.dart';
import '../../models/models.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/keypad.dart';
import '../../widgets/legend.dart';
import '../../widgets/memo.dart';
import '../../widgets/reps.dart';
import '../../widgets/row_menu.dart';
import '../../widgets/videos.dart';
import '../doc_screen.dart';
import '../open_part.dart';
import 'controls.dart';
import 'knit_controller.dart';
import 'top_bar.dart';

mixin KnitShell<W extends StatefulWidget> on State<W> {
  /// 이 화면의 컨트롤러
  KnitController get controller;

  Project get _project => controller.project;
  Part get _part => controller.part;

  // ---- 창 띄우기 ----

  /// 지금 단의 메모 쓰기
  /// 메모 카드를 밀어서 지울 때
  void deleteMemo(RowMemo m) {
    _part.memos.remove(m);
    Store.touch();
    controller.memosChanged();
    toast(context, '${m.row}단 메모를 지웠습니다');
  }

  Future<void> editMemoHere() async {
    if (await editMemo(context, _part, _part.shownRow) && mounted) controller.memosChanged();
  }

  /// 단 카드에 보이는 번호의 단으로 옮긴다 (메모 목록에서 '이 단으로 이동'). 글 도안 화면은 처음부터 센 단으로 옮기게 바꿔 쓴다
  void goToShown(int r) => controller.goTo(r);

  /// 반복 설정
  Future<void> openReps() async {
    if (await repeatSheet(context, _part, controller.pickRows)) controller.repsChanged();
  }

  /// 다른 파트로 바꾸기
  Future<void> switchPart() async {
    final pick = await pickPart(context, _project, _part);
    if (pick == null || pick.id == _part.id || !mounted) return;
    await replaceWith(context, partScreen(_project, pick));
  }

  /// 기호표 켜고 끄기 (없으면 먼저 기호표 영역을 잡는다)
  Future<void> toggleLegend() async {
    if (controller.legendOn) return controller.setLegend(false);
    if (_project.legends.isEmpty && !await setupLegend(context, _project)) return;
    if (mounted && _project.legends.isNotEmpty) controller.setLegend(true);
  }

  /// 단 카드를 눌렀을 때의 메뉴.
  /// shown: 메뉴에 보일 지금 단 (기본은 도안 단 번호). jump: 단 이동 (기본은 도안 단 번호로). pieces: 나뉜 조각 묻기
  Future<void> openRowMenu({int? shown, Future<void> Function()? jump, Future<void> Function()? pieces}) async {
    final p = _part;
    final a = await rowMenu(context, p, shown ?? p.row);
    if (!mounted || a == null) return;
    switch (a.act) {
      case RowAct.jump:
        if (jump != null) {
          await jump();
        } else {
          final r = await keypad(context, lo: p.firstRow, hi: p.lastRow, current: p.row);
          if (r != null && mounted) controller.goTo(r);
        }
      case RowAct.memo:
        await editMemoHere();
      case RowAct.reps:
        await openReps();
      case RowAct.memoList:
        final r = await memoList(context, p, canJump: true, curRow: p.shownRow);
        if (!mounted) return;
        if (r != null) {
          goToShown(r);
        } else {
          controller.memosChanged();
        }
      case RowAct.pin:
        controller.armPin(a.kind!);
      case RowAct.unpin:
        controller.unpin(a.kind!);
      case RowAct.pieces:
        await pieces?.call();
    }
  }

  // ---- 화면 ----

  /// 뜨기 화면의 틀.
  /// chips: 위 막대 아래의 구간 칩. body: 도안 자리. hint: 도안 아래 한 줄 안내.
  /// pickStart, pickEnd: 반복 단을 도안에서 고를 때의 안내 (시작 단, 끝 단). onPiece: 조각 칩을 눌렀을 때
  Widget knitShell({
    Widget? chips,
    required Widget body,
    String? hint,
    required VoidCallback onRowCard,
    required String pickStart,
    required String Function(int from) pickEnd,
    VoidCallback? onPiece,
  }) {
    final c = controller;
    final p = _part, proj = _project;
    final memoHere = p.memoHere;
    final repBar = repBarText(p);
    final picking = c.picking != null;
    final from = c.pickFrom;
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: Column(
                children: [
                  KnitTopBar(
                    project: proj,
                    part: p,
                    legendOn: c.legendOn,
                    onSwitch: switchPart,
                    onLegend: toggleLegend,
                    onVideo: () => videoMenu(context, proj),
                    onDoc: () => push<void>(context, DocScreen(project: proj)),
                  ),
                  if (chips != null) Align(alignment: Alignment.centerLeft, child: chips),
                  Expanded(child: body),
                  if (hint != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                      child: Text(hint, textAlign: TextAlign.center, style: hintStyle),
                    ),
                  if (memoHere != null) MemoCard(memo: memoHere, onTap: editMemoHere, onDelete: () => deleteMemo(memoHere)),
                  KnitControls(part: p, onRowCard: onRowCard, onNext: c.next, onPrev: c.prev, onMemo: editMemoHere, onPiece: onPiece),
                  if (repBar != null) RepBar(text: repBar, onTap: openReps),
                ],
              ),
            ),
            if (c.legendOn)
              Positioned(
                left: 10,
                right: 10,
                top: 64,
                height: (MediaQuery.sizeOf(context).height * 0.48).clamp(0.0, 420.0),
                child: LegendPanel(
                  project: proj,
                  onClose: () => c.setLegend(false),
                  onEdit: () async {
                    await manageLegends(context, proj);
                    if (mounted) c.setLegend(proj.legends.isNotEmpty);
                  },
                ),
              ),
            if (picking || c.arming != null)
              Positioned(
                left: 12,
                right: 12,
                top: 10,
                child: PickBar(
                  text: picking ? (from == null ? pickStart : pickEnd(from)) : '${pinKinds[c.arming]} 핀을 꽂을 자리를 탭하세요',
                  onCancel: () => picking ? c.endPick(null) : c.cancelArming(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 도안 자리: 못 그렸으면 이유, 그리는 중이면 돌아가는 표시, 다 됐으면 그림
Widget chartSlot({required String? error, required bool ready, required Widget Function() child}) => error != null
    ? Center(child: Text(error, textAlign: TextAlign.center, style: const TextStyle(color: Palette.mark)))
    : !ready
        ? const Center(child: CircularProgressIndicator())
        : child();
