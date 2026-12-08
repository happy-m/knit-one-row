// 첫 화면: 내 작품 목록과 새 작품 (웹앱의 views/home.js)
import 'dart:async';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../model/models.dart';
import '../model/storage.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/icons.dart';
import 'area_screen.dart';
import 'knit_screen.dart';
import 'new_project_screen.dart';
import 'project_screen.dart';

const appVersion = '0.5.0';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// 지금 하고 있는 일 (어디서 멈췄는지 화면에서 보이게)
  String _step = '';
  String? _error;

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    Store.changed.addListener(_onChanged);
    Storage.error.addListener(_onChanged);
  }

  @override
  void dispose() {
    Store.changed.removeListener(_onChanged);
    Storage.error.removeListener(_onChanged);
    super.dispose();
  }

  Future<void> _pick() async {
    setState(() => _error = null);
    try {
      // 고르는 동안에는 버튼을 막지 않는다 (브라우저에 따라 '취소'를 알려 주지 않는다)
      const pdf = XTypeGroup(
        label: 'PDF',
        extensions: ['pdf'],
        mimeTypes: ['application/pdf'],
        uniformTypeIdentifiers: ['com.adobe.pdf'],
      );
      final file = await openFile(acceptedTypeGroups: const [pdf]);
      if (file == null || !mounted) return;
      setState(() => _step = '파일 읽는 중… (${file.name})');
      final bytes = await file.readAsBytes().timeout(const Duration(seconds: 30));
      setState(() => _step = 'PDF 여는 중…');
      final doc = await PdfDocument.openData(bytes, sourceName: file.name).timeout(const Duration(seconds: 40));
      if (!mounted) return;
      setState(() => _step = '');
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => NewProjectScreen(fileName: file.name, bytes: bytes, doc: doc)),
      );
    } catch (e) {
      if (mounted) setState(() => _error = '여기서 멈췄습니다: $_step\n$e');
    } finally {
      if (mounted) setState(() => _step = '');
    }
  }

  void _push(Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final projects = Store.projects;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('내 작품', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: Palette.ink)),
                  ),
                  FilledButton(
                    onPressed: _pick,
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 44), textStyle: const TextStyle(fontFamily: 'Pretendard', fontSize: 14, fontWeight: FontWeight.w700)),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [LineIcon(Ico.plus, size: 18, stroke: 2.2, color: Colors.white), SizedBox(width: 6), Text('새 작품')],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  for (final p in projects.reversed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ProjectRow(
                        project: p,
                        onOpen: () => _push(ProjectScreen(project: p)),
                        onResume: (part) => _push(part.ready ? KnitScreen(project: p, part: part) : AreaScreen(project: p, part: part)),
                      ),
                    ),
                  if (projects.isEmpty)
                    DashedBox(
                      onTap: _pick,
                      child: const Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              LineIcon(Ico.plus, size: 18, stroke: 2.2, color: Palette.ink),
                              SizedBox(width: 6),
                              Text('도안 PDF로 새 작품', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Palette.ink)),
                            ],
                          ),
                          SizedBox(height: 6),
                          Text('파일 앱에서 도안 PDF를 고르면 시작해요', style: TextStyle(fontSize: 13, color: Palette.muted)),
                        ],
                      ),
                    ),
                  if (_step.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(_step, textAlign: TextAlign.center, style: const TextStyle(color: Palette.muted, fontSize: 13)),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Palette.mark)),
                    ),
                  const SizedBox(height: 20),
                  Text('v$appVersion · Flutter 시험판', textAlign: TextAlign.center, style: numStyle(size: 12, color: Palette.muted)),
                  if (Storage.error.value != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(Storage.error.value!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Palette.mark)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 작품 한 줄 (웹앱의 .proj-row): 진행 고리, 이름, 지금 어디인지, 이어서 뜨기 버튼
class _ProjectRow extends StatelessWidget {
  const _ProjectRow({required this.project, required this.onOpen, required this.onResume});

  final Project project;
  final VoidCallback onOpen;
  final ValueChanged<Part> onResume;

  @override
  Widget build(BuildContext context) {
    final p = project;
    final cur = p.currentPart;
    final doneCount = p.parts.where((x) => x.done).length;
    final bits = <InlineSpan>[];
    void add(InlineSpan s) {
      if (bits.isNotEmpty) bits.add(const TextSpan(text: ' · '));
      bits.add(s);
    }

    var pct = 0.0;
    Widget center = Text('–', style: _ringText(Palette.muted, 15));
    var alert = false;
    var done = false;
    if (cur != null) {
      add(TextSpan(text: cur.name));
      if (cur.status == 'setup') {
        add(const TextSpan(text: '격자 맞추기 필요', style: TextStyle(color: Palette.mark, fontWeight: FontWeight.w700)));
        center = Text('!', style: _ringText(Palette.mark, 20));
        alert = true;
      } else if (cur.status == 'done') {
        add(const TextSpan(text: '완료'));
        pct = 1;
        done = true;
        center = const LineIcon(Ico.check, size: 22, stroke: 2.6, color: Palette.mocha);
      } else {
        add(TextSpan(text: '${cur.row} / ${cur.lastRow}단'));
        pct = ((cur.row - cur.firstRow) / cur.rows).clamp(0.0, 1.0);
        center = Text('${cur.row}단', style: _ringText(Palette.ink, '${cur.row}'.length > 2 ? 12 : 15));
      }
      add(TextSpan(text: '파트 $doneCount/${p.parts.length}'));
    } else {
      add(const TextSpan(text: '파트를 추가하세요'));
    }
    if (p.size.isNotEmpty) add(TextSpan(text: p.size));
    return CardBox(
      padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Row(
                  children: [
                    SizedBox(
                      width: 56,
                      height: 56,
                      child: CustomPaint(
                        painter: _Ring(pct: pct, alert: alert, done: done),
                        child: Center(child: center),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Palette.ink)),
                          const SizedBox(height: 3),
                          Text.rich(TextSpan(children: bits), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: Palette.muted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (cur != null && !alert && !done) ...[
            const SizedBox(width: 10),
            Semantics(
              button: true,
              label: '${p.name} 이어서 뜨기',
              child: GestureDetector(
                onTap: () => onResume(cur),
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: const BoxDecoration(color: Palette.mocha, shape: BoxShape.circle),
                  child: const Padding(padding: EdgeInsets.only(left: 2), child: Center(child: PlayIcon())),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

TextStyle _ringText(Color c, double size) =>
    TextStyle(fontSize: size, fontWeight: FontWeight.w800, letterSpacing: -0.3, color: c, fontFeatures: const [FontFeature.tabularFigures()]);

/// 진행 고리 (웹앱의 .ring: 바깥 6px 두께, 위에서 시계 방향)
class _Ring extends CustomPainter {
  _Ring({required this.pct, required this.alert, required this.done});

  final double pct;
  final bool alert;
  final bool done;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()..color = alert ? Palette.mark : Palette.track);
    if (!alert && pct > 0) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, 2 * math.pi * pct, true, Paint()..color = Palette.mocha);
    }
    canvas.drawCircle(c, r - 6, Paint()..color = Palette.white);
  }

  @override
  bool shouldRepaint(_Ring old) => old.pct != pct || old.alert != alert || old.done != done;
}
