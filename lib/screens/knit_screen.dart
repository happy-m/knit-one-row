// 뜨기 화면: 차트 위에 지금 단을 띠로 표시하고 다음 단·이전 단으로 옮긴다
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../logic/chart/pieces.dart';
import '../logic/chart/stitch_cells.dart';
import '../logic/detect.dart';
import '../logic/progress.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/cell_compare.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/keypad.dart';
import '../widgets/legend.dart';
import '../widgets/memo.dart';
import '../widgets/pieces_sheet.dart';
import '../widgets/reps.dart';
import '../widgets/row_menu.dart';
import '../widgets/seg_chips.dart';
import '../widgets/videos.dart';
import 'doc_screen.dart';
import 'knit/chart_view.dart';
import 'knit/controls.dart';
import 'knit/top_bar.dart';
import 'open_part.dart';

part 'knit/base_actions.dart';
part 'knit/chart_taps.dart';
part 'knit/piece_actions.dart';
part 'knit/row_tools.dart';

class KnitScreen extends StatefulWidget {
  const KnitScreen({super.key, required this.project, required this.part});

  final Project project;
  final Part part;

  @override
  State<KnitScreen> createState() => _KnitScreenState();
}

class _KnitScreenState extends State<KnitScreen> with _KnitBase, _PieceActions, _ChartTaps, _RowTools {
  @override
  void initState() {
    super.initState();
    widget.project.lastPartId = _p.id;
    // 연 것도 '뜬' 것으로 본다 (홈 목록이 최근 순)
    WidgetsBinding.instance.addPostFrameCallback((_) => _touch());
    // 홈 화면 위젯에서 단을 옮기고 돌아오면 다시 그린다
    Store.changed.addListener(_onStore);
    _p.syncPieces();
    _checkCells();
    _view.addListener(_rememberZoom);
    _load();
  }

  @override
  void dispose() {
    Store.changed.removeListener(_onStore);
    _view.dispose();
    super.dispose();
  }

  // ---- 화면 ----

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final proj = widget.project;
    final crop = _crop;
    final memoHere = p.done ? null : p.memoAt(p.row);
    final repBar = repBarText(p);
    final picking = _picking != null;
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
                    legendOn: _legend,
                    onSwitch: _switch,
                    onLegend: _toggleLegend,
                    onVideo: () => videoMenu(context, proj),
                    onDoc: () => push<void>(context, DocScreen(project: proj)),
                  ),
                  if (p.segs.length > 1)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SegChips(
                        labels: [for (final x in p.segs) '${x.page}쪽 · ${x.firstRow}~${x.lastRow}단'],
                        current: _seg,
                        here: p.segIndexFor(p.row),
                        onTap: (i) async {
                          if (i == _seg) return;
                          await _showSeg(i);
                          final at = p.segIndexFor(p.row);
                          if (i != at && mounted) toast(context, '${p.segs[i].page}쪽 차트를 보는 중입니다. 지금 단은 ${p.segs[at].page}쪽에 있어요.');
                        },
                      ),
                    ),
                  Expanded(
                    child: _error != null
                        ? Center(child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Palette.mark)))
                        : crop == null
                            ? const Center(child: CircularProgressIndicator())
                            : KnitChartView(
                                crop: crop,
                                part: p,
                                seg: _s,
                                segIndex: _seg,
                                view: _view,
                                onLayout: _onChartLayout,
                                onTap: _chartTap,
                                onLongPress: _chartLongPress,
                                onFollow: _follow,
                              ),
                  ),
                  if (memoHere != null) MemoCard(memo: memoHere, onTap: _memo),
                  KnitControls(part: p, onRowCard: _rowMenu, onNext: _next, onPrev: _prev, onMemo: _memo, onPiece: _switchPiece),
                  if (repBar != null) RepBar(text: repBar, onTap: _reps),
                ],
              ),
            ),
            if (_legend)
              Positioned(
                left: 10,
                right: 10,
                top: 64,
                height: (MediaQuery.sizeOf(context).height * 0.48).clamp(0.0, 420.0),
                child: LegendPanel(
                  project: proj,
                  onClose: () => setState(() => _legend = false),
                  onEdit: () async {
                    await manageLegends(context, proj);
                    if (mounted) setState(() => _legend = proj.legends.isNotEmpty);
                  },
                ),
              ),
            if (picking || _arming != null)
              Positioned(
                left: 12,
                right: 12,
                top: 10,
                child: PickBar(
                  text: picking
                      ? (_pickFrom == null ? '반복 시작 단을 도안에서 탭하세요' : '시작 $_pickFrom단 · 끝 단을 탭하세요')
                      : '${pinKinds[_arming]} 핀을 꽂을 자리를 탭하세요',
                  onCancel: () => picking ? _endPick(null) : setState(() => _arming = null),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
