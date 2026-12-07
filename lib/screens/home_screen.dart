// 첫 화면: 작품 목록과 새 작품
import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../model/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'new_project_screen.dart';
import 'project_screen.dart';

const appVersion = '0.3.0';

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
  }

  @override
  void dispose() {
    Store.changed.removeListener(_onChanged);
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
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) setState(() => _error = '여기서 멈췄습니다: $_step\n$e');
    } finally {
      if (mounted) setState(() => _step = '');
    }
  }

  Future<void> _open(Project p) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProjectScreen(project: p)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final projects = Store.projects;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('뜨개한단', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Palette.ink)),
                ),
                FilledButton.icon(
                  onPressed: _pick,
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('새 작품', style: TextStyle(fontSize: 14)),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (projects.isEmpty)
              GestureDetector(
                onTap: _pick,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                  decoration: BoxDecoration(
                    color: Palette.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Palette.line),
                  ),
                  child: const Column(
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add, color: Palette.mocha),
                          SizedBox(width: 4),
                          Text('도안 PDF로 새 작품', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Palette.ink)),
                        ],
                      ),
                      SizedBox(height: 6),
                      Text('파일 앱에서 도안 PDF를 고르면 시작해요', style: TextStyle(color: Palette.muted, fontSize: 13)),
                    ],
                  ),
                ),
              ),
            for (final p in projects.reversed) _ProjectRow(project: p, onTap: () => _open(p)),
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
            const SizedBox(height: 28),
            const Text(
              'Flutter 시험판 $appVersion · 아직 저장되지 않아 앱을 닫으면 작품이 사라집니다',
              textAlign: TextAlign.center,
              style: TextStyle(color: Palette.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProjectRow extends StatelessWidget {
  const _ProjectRow({required this.project, required this.onTap});

  final Project project;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = project;
    Part? cur;
    for (final x in p.parts) {
      if (x.id == p.lastPartId) cur = x;
    }
    cur ??= p.parts.isEmpty ? null : p.parts.first;
    final sub = cur == null
        ? '파트 없음'
        : cur.ready
            ? '${cur.name} · ${cur.row}단 / ${cur.lastRow}'
            : '${cur.name} · 설정 중';
    final pct = cur != null && cur.ready && cur.rows > 0 ? ((cur.done ? cur.rows : cur.row - cur.firstRow) / cur.rows).clamp(0.0, 1.0) : 0.0;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Palette.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Palette.line),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 40,
              height: 40,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(value: pct, strokeWidth: 4, backgroundColor: Palette.line, color: Palette.mocha),
                  Text('${(pct * 100).round()}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Palette.ink)),
                  const SizedBox(height: 2),
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: Palette.muted)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Palette.muted),
          ],
        ),
      ),
    );
  }
}
