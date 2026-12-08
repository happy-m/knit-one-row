// 첫 화면: 내 작품 목록과 새 작품 (웹앱의 views/home.js)
import 'dart:async';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../data/backup.dart';
import '../data/store.dart';
import '../logic/progress.dart';
import '../models/models.dart';
import '../platform/files.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/icons.dart';
import 'new_project_screen.dart';
import 'open_part.dart';
import 'project_screen.dart';

const appVersion = '0.13.0';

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
    Store.saveError.addListener(_onChanged);
  }

  @override
  void dispose() {
    Store.changed.removeListener(_onChanged);
    Store.saveError.removeListener(_onChanged);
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
      await push<void>(context, NewProjectScreen(fileName: file.name, bytes: bytes, doc: doc));
    } catch (e) {
      if (mounted) setState(() => _error = '여기서 멈췄습니다: $_step\n$e');
    } finally {
      if (mounted) setState(() => _step = '');
    }
  }

  Future<void> _export() async {
    if (Store.projects.isEmpty) {
      toast(context, '아직 백업할 작품이 없습니다.');
      return;
    }
    try {
      final b = await buildBackup();
      if (!mounted) return;
      final mb = (b.bytes.length / 1024 / 1024).toStringAsFixed(1);
      final ok = await confirm(
        context,
        title: '백업 파일이 준비됐어요',
        body: "작품 ${b.count}개 · ${mb}MB\n도안과 기록은 이 앱 안에만 있어서 앱을 지우면 함께 지워집니다. 다음 화면에서 '파일에 저장'을 골라 '파일' 앱이나 iCloud Drive에 넣어 두세요.",
        ok: '내보내기',
      );
      if (!ok) return;
      await exportFile(b.bytes, b.name);
      await Store.markBackedUp();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) toast(context, '백업을 만들지 못했습니다: $e');
    }
  }

  Future<void> _import() async {
    try {
      final file = await openFile();
      if (file == null || !mounted) return;
      final b = readBackup(await file.readAsBytes());
      if (!mounted) return;
      final d = DateTime.fromMillisecondsSinceEpoch(b.created);
      final ok = await confirm(
        context,
        title: '백업을 가져올까요?',
        body: '${d.year}.${d.month}.${d.day}에 만든 백업 · 작품 ${b.projects.length}개\n같은 작품이 이미 있으면 백업 내용으로 바뀝니다. 다른 작품은 그대로 둡니다.',
        ok: '가져오기',
      );
      if (!ok) return;
      final n = await restoreBackup(b);
      if (mounted) toast(context, '작품 $n개를 가져왔습니다.');
    } on BackupError catch (e) {
      if (mounted) toast(context, e.message);
    } catch (e) {
      if (mounted) toast(context, '백업 파일을 읽지 못했습니다: $e');
    }
  }

  void _push(Widget screen) => push<void>(context, screen);

  /// 오른쪽 위 ⋯ : 백업과 앱 정보
  Future<void> _menu() async {
    final v = await sheet<String>(context, '뜨개한단 v$appVersion · Flutter 시험판', [
      SheetItem('백업 내보내기', 'export', sub: _backupWhen()),
      const SheetItem('백업 가져오기', 'import'),
    ]);
    if (v == 'export') await _export();
    if (v == 'import') await _import();
  }

  /// 마지막 백업이 언제인지 한 줄
  String _backupWhen() {
    final t = Store.lastBackup;
    return t == null ? '아직 백업하지 않았어요' : '마지막 백업 ${_ago(t)}';
  }

  @override
  Widget build(BuildContext context) {
    // 최근에 뜬(열거나 단을 옮긴) 작품이 위로
    final projects = [...Store.projects]..sort((a, b) => b.updated.compareTo(a.updated));
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 8, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('내 작품', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.5, color: Palette.ink)),
                  ),
                  FilledButton(
                    onPressed: _pick,
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 44), textStyle: const TextStyle(fontFamily: 'Pretendard', fontSize: 16, fontWeight: FontWeight.w700)),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [LineIcon(Ico.plus, size: 18, stroke: 2.2, color: Colors.white), SizedBox(width: 6), Text('새 작품')],
                    ),
                  ),
                  IconBtn(paths: Ico.more, label: '백업과 앱 정보', onTap: _menu),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  for (final p in projects)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ProjectCard(
                        project: p,
                        onOpen: () => _push(ProjectScreen(project: p)),
                        onResume: (part) => _push(partScreen(p, part)),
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
                              Text('도안 PDF로 새 작품', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Palette.ink)),
                            ],
                          ),
                          SizedBox(height: 6),
                          Text('파일 앱에서 도안 PDF를 고르면 시작해요', style: TextStyle(fontSize: 14, color: Palette.muted)),
                        ],
                      ),
                    ),
                  if (_step.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(_step, textAlign: TextAlign.center, style: const TextStyle(color: Palette.muted, fontSize: 14)),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Palette.mark)),
                    ),
                  if (projects.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text('${_backupWhen()} · 백업은 오른쪽 위 ⋯ 메뉴에', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Palette.muted)),
                    ),
                  if (Store.saveError.value != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(Store.saveError.value!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Palette.mark)),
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

/// 오늘·어제·N일 전·M월 D일
String _ago(DateTime t) {
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(t.year, t.month, t.day)).inDays;
  if (days <= 0) return '오늘';
  if (days == 1) return '어제';
  if (days < 7) return '$days일 전';
  return '${t.month}월 ${t.day}일';
}

/// 작품 카드: 도안 표지와 지금 단, 이름, 어디까지 떴는지, 이어 뜨기
class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project, required this.onOpen, required this.onResume});

  final Project project;
  final VoidCallback onOpen;
  final ValueChanged<Part> onResume;

  @override
  Widget build(BuildContext context) {
    final p = project;
    final cur = p.currentPart;
    // 표지 위 배지: 글자, 바탕, 글자색
    var badge = ('시작 전', Palette.white, Palette.ink);
    var sub = '파트를 추가하세요';
    var pct = 0.0;
    var canResume = false;
    if (cur != null) {
      if (cur.status == PartStatus.setup) {
        badge = ('격자 필요', Palette.mark, Colors.white);
        sub = '${cur.name} · 격자 맞추기가 남았어요';
      } else if (cur.status == PartStatus.done) {
        badge = ('완료', Palette.mocha, Colors.white);
        sub = '${cur.name} · 다 떴어요';
        pct = 1;
      } else {
        if (cur.touched) badge = ('${cur.row}단', Palette.highlight, Palette.ink);
        sub = '${cur.name} · ${cur.row} / ${cur.lastRow}단';
        pct = cur.progressFrac;
        canResume = true;
      }
    }
    if (p.size.isNotEmpty) sub += ' · ${p.size}';
    final knitted = p.parts.any((x) => x.touched);
    final when = knitted ? '${_ago(DateTime.fromMillisecondsSinceEpoch(p.updated))} 뜸' : '${_ago(DateTime.fromMillisecondsSinceEpoch(p.created))} 만듦';
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onOpen,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Palette.line)),
        child: SizedBox(
          height: 128,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 표지 (도안 1쪽)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 96,
                  height: 128,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      FutureBuilder<Uint8List?>(
                        future: Store.cover(p),
                        builder: (_, s) => s.data == null
                            ? const ColoredBox(color: Palette.track)
                            : Image.memory(s.data!, fit: BoxFit.cover, alignment: Alignment.topCenter, gaplessPlayback: true),
                      ),
                      Positioned(
                        left: 6,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: badge.$2,
                            borderRadius: BorderRadius.circular(8),
                            border: badge.$2 == Palette.white ? Border.all(color: Palette.line) : null,
                          ),
                          child: Text(badge.$1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: badge.$3)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 2),
                    Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Palette.ink)),
                    const SizedBox(height: 4),
                    Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: cur?.status == PartStatus.setup ? Palette.mark : Palette.muted)),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(value: pct, minHeight: 4, backgroundColor: Palette.track, color: pct >= 1 ? Palette.mocha : Palette.highlightLine),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Expanded(child: Text(when, style: const TextStyle(fontSize: 12, color: Palette.muted))),
                        if (canResume)
                          OutlinedButton(
                            onPressed: () => onResume(cur!),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              side: const BorderSide(color: Palette.ink, width: 1.5),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [PlayIcon(color: Palette.ink), SizedBox(width: 6), Text('이어 뜨기')],
                            ),
                          )
                        else
                          OutlinedButton(onPressed: onOpen, style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)), child: const Text('열기')),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
