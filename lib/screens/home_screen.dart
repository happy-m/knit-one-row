// 첫 화면: 내 작품 목록과 새 작품 (웹앱의 views/home.js)
import 'dart:async';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../data/backup.dart';
import '../data/cloud.dart';
import '../data/store.dart';
import '../data/terms.dart';
import '../logic/summary.dart';
import '../models/models.dart';
import '../platform/files.dart';
import '../theme.dart';
import '../version.dart';
import '../widgets/auth_parts.dart' show DocScreen;
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/icons.dart';
import 'login_screen.dart';
import 'new_project_screen.dart';
import 'open_part.dart';
import 'project_screen.dart';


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

  bool _newPwOpen = false;

  /// 비밀번호 재설정 메일 속 링크로 들어왔으면 새 비밀번호 화면을 띄운다
  void _onCloud() {
    _onChanged();
    if (!Cloud.recovering || _newPwOpen || !mounted) return;
    _newPwOpen = true;
    push<void>(context, const NewPasswordScreen()).whenComplete(() {
      _newPwOpen = false;
      Cloud.recovering = false;
    });
  }

  @override
  void initState() {
    super.initState();
    Store.changed.addListener(_onChanged);
    Store.saveError.addListener(_onChanged);
    Cloud.changed.addListener(_onCloud);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onCloud()); // 링크로 앱이 열렸을 때
  }

  @override
  void dispose() {
    Store.changed.removeListener(_onChanged);
    Store.saveError.removeListener(_onChanged);
    Cloud.changed.removeListener(_onCloud);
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
        // 기기마다 저장하는 곳 이름이 다르다
        body: '작품 ${b.count}개 · ${mb}MB\n도안과 기록은 이 앱 안에만 있어서 앱을 지우면 함께 지워집니다. ${switch (defaultTargetPlatform) {
          TargetPlatform.iOS || TargetPlatform.macOS => "다음 화면에서 '파일에 저장'을 골라 '파일' 앱이나 iCloud Drive에 넣어 두세요.",
          TargetPlatform.android => '다음 화면에서 Google Drive나 내 파일(다운로드 폴더)처럼 앱 밖에 저장해 두세요.',
          _ => '내려받은 파일을 클라우드나 다른 기기처럼 안전한 곳에 넣어 두세요.',
        }}',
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

  /// 오른쪽 위 ⋯ : 백업과 앱 정보.
  /// 파일 고르기는 누른 그 순간에 열어야 한다 (사파리는 창이 닫힌 뒤에 열면 막는다)
  Future<void> _menu() async {
    Widget row(BuildContext ctx, String label, String? sub, Future<void> Function() act) => SheetRow(
          onTap: () {
            Navigator.of(ctx).pop();
            act();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(child: Text(label, style: const TextStyle(fontSize: 16, color: Palette.ink))),
                if (sub != null) Text(sub, style: const TextStyle(fontSize: 14, color: Palette.muted)),
              ],
            ),
          ),
        );
    final email = Cloud.email;
    await showSheet<void>(context, '뜨개한단 v$appVersion', (ctx) => [
          if (email == null)
            row(ctx, '로그인', '서버에 작품 저장', () => push<void>(context, const LoginScreen()))
          else ...[
            row(ctx, '지금 동기화', _syncWhen(), _syncNow),
            row(ctx, '로그아웃', email, _signOut),
            row(ctx, '회원 탈퇴', null, _deleteAccount),
          ],
          row(ctx, '백업 내보내기', _backupWhen(), _export),
          row(ctx, '백업 가져오기', null, _import),
          row(ctx, '이용약관', null, () => push<void>(context, DocScreen(title: '이용약관', text: termsText))),
          row(ctx, '개인정보 처리방침', null,
              () => push<void>(context, DocScreen(title: '개인정보 처리방침', text: privacyPolicyText))),
        ]);
  }

  String _syncWhen() {
    if (Cloud.error != null) return '동기화 안 됨';
    final t = Cloud.lastSync;
    return t == null ? '' : '${_ago(t)} 동기화';
  }

  Future<void> _syncNow() async {
    await Store.saveNow();
    await Cloud.sync();
    if (mounted) toast(context, Cloud.error ?? '서버와 맞췄어요.');
  }

  Future<void> _signOut() async {
    final ok = await confirm(
      context,
      title: '로그아웃할까요?',
      body: '이 기기의 작품은 그대로 남아요. 다시 로그인하면 이어서 서버에 저장해요.',
      ok: '로그아웃',
    );
    if (!ok) return;
    await Store.saveNow();
    await Cloud.signOut();
    if (mounted) toast(context, '로그아웃했어요.');
  }

  Future<void> _deleteAccount() async {
    final ok = await confirm(
      context,
      title: '탈퇴할까요?',
      body: '서버에 저장된 계정과 작품이 모두 지워지고 되돌릴 수 없어요. 이 기기의 작품은 그대로 남아요.',
      ok: '탈퇴',
      danger: true,
    );
    if (!ok) return;
    try {
      await Store.saveNow();
      await Cloud.deleteAccount();
      if (mounted) toast(context, '탈퇴했어요. 서버의 계정과 작품을 지웠어요.');
    } catch (e) {
      if (mounted) toast(context, '탈퇴하지 못했어요: $e');
    }
  }

  /// 작품 열기. 다른 기기에서 받아 온 작품이라 도안 PDF가 없으면 다시 고르게 한다
  Future<void> _open(Project p, Widget screen) async {
    if (await Store.hasDoc(p)) {
      if (mounted) _push(screen);
      return;
    }
    if (!mounted) return;
    final ok = await confirm(
      context,
      title: '도안 PDF가 이 기기에 없어요',
      body: "'${p.fileName}' (${p.pages}쪽)\n다른 기기에서 받아 온 작품이에요. 같은 도안 PDF를 골라 주시면 이어서 뜰 수 있어요.",
      ok: 'PDF 고르기',
    );
    if (!ok || !mounted) return;
    try {
      const pdf = XTypeGroup(label: 'PDF', extensions: ['pdf'], mimeTypes: ['application/pdf'], uniformTypeIdentifiers: ['com.adobe.pdf']);
      final file = await openFile(acceptedTypeGroups: const [pdf]);
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      final doc = await PdfDocument.openData(bytes, sourceName: file.name);
      if (doc.pages.length != p.pages) {
        await doc.dispose();
        if (mounted) toast(context, '쪽수가 달라요 (${doc.pages.length}쪽). ${p.pages}쪽인 같은 도안을 골라 주세요.');
        return;
      }
      await Store.attachDoc(p, bytes, doc);
      if (mounted) _push(screen);
    } catch (e) {
      if (mounted) toast(context, 'PDF를 열지 못했습니다: $e');
    }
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
                        onOpen: () => _open(p, ProjectScreen(project: p)),
                        onResume: (part) => _open(p, partScreen(p, part)),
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

String _ago(DateTime t) => ago(t, DateTime.now());

/// 작품 카드: 도안 표지와 지금 단, 이름, 어디까지 떴는지, 이어 뜨기
class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project, required this.onOpen, required this.onResume});

  final Project project;
  final VoidCallback onOpen;
  final ValueChanged<Part> onResume;

  @override
  Widget build(BuildContext context) {
    final p = project;
    final sm = summarize(p);
    // 표지 위 배지: 바탕, 글자색
    final (bg, fg) = switch (sm.badge) {
      CardBadge.notStarted => (Palette.white, Palette.ink),
      CardBadge.needsGrid => (Palette.mark, Colors.white),
      CardBadge.row => (Palette.highlight, Palette.ink),
      CardBadge.done => (Palette.mocha, Colors.white),
    };
    final badge = (sm.badgeText, bg, fg);
    final sub = sm.sub;
    final pct = sm.pct;
    final when = sm.when;
    final resume = sm.resume;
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
                    Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: sm.badge == CardBadge.needsGrid ? Palette.mark : Palette.muted)),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(value: pct, minHeight: 4, backgroundColor: Palette.track, color: pct >= 1 ? Palette.mocha : Palette.highlightLine),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Expanded(child: Text(when, style: const TextStyle(fontSize: 12, color: Palette.muted))),
                        if (resume != null)
                          OutlinedButton(
                            onPressed: () => onResume(resume),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              side: const BorderSide(color: Palette.ink, width: 1.5),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [const PlayIcon(color: Palette.ink), const SizedBox(width: 6), Text(resume.touched ? '이어 뜨기' : '뜨기 시작')],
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
