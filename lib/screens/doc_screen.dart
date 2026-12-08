// 도안 전체 보기: 모든 쪽을 위아래로 이어 보여 주고 −/+로 크기를 바꾼다 (웹앱 openDoc)
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../model/detect.dart';
import '../model/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/icons.dart';

class DocScreen extends StatefulWidget {
  const DocScreen({super.key, required this.project});

  final Project project;

  @override
  State<DocScreen> createState() => _DocScreenState();
}

class _DocScreenState extends State<DocScreen> {
  static const _zooms = [1.0, 1.6, 2.4, 3.5];
  int _zi = 0;
  PdfDocument? _doc;
  final _v = ScrollController();
  final Map<(int, int), Future<ui.Image?>> _imgs = {};

  @override
  void initState() {
    super.initState();
    widget.project.openDoc().then((d) {
      if (mounted) setState(() => _doc = d);
    });
  }

  @override
  void dispose() {
    _v.dispose();
    super.dispose();
  }

  void _zoom(int d) {
    final n = (_zi + d).clamp(0, _zooms.length - 1);
    if (n == _zi) return;
    // 같은 곳을 계속 보이게 비율로 맞춘다
    final frac = _v.hasClients && _v.position.maxScrollExtent > 0 ? _v.offset / _v.position.maxScrollExtent : 0.0;
    setState(() => _zi = n);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_v.hasClients) _v.jumpTo(frac * _v.position.maxScrollExtent);
    });
  }

  Widget _btn(String t, String label, VoidCallback onTap) => Semantics(
        button: true,
        label: label,
        child: SizedBox(
          width: 44,
          height: 44,
          child: OutlinedButton(onPressed: onTap, style: OutlinedButton.styleFrom(padding: EdgeInsets.zero), child: Text(t, style: const TextStyle(fontSize: 20))),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final doc = _doc;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
              child: Row(
                children: [
                  const Expanded(child: Text('도안', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Palette.ink))),
                  _btn('−', '축소', () => _zoom(-1)),
                  const SizedBox(width: 6),
                  _btn('+', '확대', () => _zoom(1)),
                  const SizedBox(width: 6),
                  IconBtn(paths: Ico.close, label: '닫기', onTap: () => Navigator.of(context).pop()),
                ],
              ),
            ),
            Expanded(
              child: doc == null
                  ? const Center(child: CircularProgressIndicator())
                  : LayoutBuilder(
                      builder: (context, box) {
                        final cw = (box.maxWidth - 24) * _zooms[_zi];
                        final longSide = (cw * MediaQuery.devicePixelRatioOf(context)).clamp(600.0, 3000.0);
                        return SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: SizedBox(
                            width: cw + 24,
                            height: box.maxHeight,
                            child: ListView.builder(
                              controller: _v,
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                              itemCount: doc.pages.length,
                              itemBuilder: (context, i) {
                                final pg = doc.pages[i];
                                final f = _imgs.putIfAbsent((i, longSide.round()), () => renderPage(pg, longSide: longSide));
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: SizedBox(
                                    width: cw,
                                    height: cw * pg.height / pg.width,
                                    child: Stack(
                                      children: [
                                        Positioned.fill(
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(color: Palette.white, border: Border.all(color: Palette.line)),
                                            child: FutureBuilder(
                                              future: f,
                                              builder: (_, s) => s.data == null ? const SizedBox() : RawImage(image: s.data, fit: BoxFit.fill),
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          left: 8,
                                          top: 8,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(color: const Color(0xCC2F3B33), borderRadius: BorderRadius.circular(8)),
                                            child: Text('${i + 1}쪽', style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w600)),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
