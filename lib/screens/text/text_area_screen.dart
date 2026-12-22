// 글 설명 도안: 뜨면서 볼 설명 부분을 사각형으로 감싸고, 마지막 구간에서 목표 단수를 적는다 (웹앱 views/cal.js의 viewTextSetup)
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../data/store.dart';
import '../../logic/detect.dart';
import '../../models/models.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/rect_picker.dart';
import '../../widgets/seg_chips.dart';
import '../open_part.dart';
import '../part_add_screen.dart';
import 'text_mode_screen.dart';

class TextAreaScreen extends StatefulWidget {
  const TextAreaScreen({super.key, required this.project, required this.part, this.seg = 0});

  final Project project;
  final Part part;

  /// 잡을 구간 번호 (설명이 여러 쪽에 걸친 파트는 쪽마다 잡는다)
  final int seg;

  @override
  State<TextAreaScreen> createState() => _TextAreaScreenState();
}

class _TextAreaScreenState extends State<TextAreaScreen> {
  ui.Image? _image;
  String? _error;
  Rect? _area;
  late final _goal = TextEditingController(text: widget.part.goal?.toString() ?? '');

  Part get _p => widget.part;
  int get _si => widget.seg.clamp(0, _p.segs.length - 1);
  Seg get _s => _p.segs[_si];
  bool get _last => _si >= _p.segs.length - 1;

  @override
  void initState() {
    super.initState();
    // 따로 안 잡아도 넘어갈 수 있게 처음에는 쪽 거의 전체로 둔다
    _area = _s.area ?? const Rect.fromLTWH(0.03, 0.03, 0.94, 0.94);
    _load();
  }

  @override
  void dispose() {
    _goal.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final page = (await widget.project.openDoc()).pages[_s.page - 1];
      final img = await renderPage(page).timeout(const Duration(seconds: 40));
      if (!mounted) return;
      setState(() => _image = img);
      if (img == null) setState(() => _error = '이 쪽을 그리지 못했습니다.');
    } catch (e) {
      if (mounted) setState(() => _error = '이 쪽을 그리지 못했습니다.\n$e');
    }
  }

  /// 잡은 영역과 목표 단수를 파트에 넣는다
  void _keep() {
    _s.area = _area;
    if (_last) {
      final g = int.tryParse(_goal.text.replaceAll(RegExp(r'\D'), ''));
      _p.goal = g != null && g > 0 ? g : null;
      // 목표 단수를 줄였으면 지금 단이 그 안에 들게
      if (_p.row > _p.lastRow) {
        _p
          ..row = _p.lastRow
          ..done = false;
      }
    }
    Store.touch();
  }

  /// 다음 구간으로, 또는 마지막이면 뜨기 시작
  Future<void> _next() async {
    _keep();
    await replaceWith(
      context,
      _last ? TextModeScreen(project: widget.project, part: _p) : TextAreaScreen(project: widget.project, part: _p, seg: _si + 1),
    );
  }

  void _saveAndClose() {
    _keep();
    Navigator.of(context).pop();
  }

  /// 페이지 다시 고르기: 지금 잡던 영역은 남겨 두고 파트 고치기로
  Future<void> _repick() async {
    _s.area = _area;
    Store.touch();
    final before = _p.pages.join(','), kind = _p.kind;
    await push<void>(context, PartAddScreen(project: widget.project, part: _p));
    if (!mounted) return;
    // 도안 형태를 바꿨으면 그 형태의 화면으로 (기호 차트면 격자 맞추기, 모티브면 모티브 맞추기)
    if (_p.kind != kind) return replaceWith(context, partScreen(widget.project, _p));
    if (_p.pages.join(',') == before) return;
    final i = _p.segs.indexWhere((s) => s.area == null);
    await replaceWith(context, TextAreaScreen(project: widget.project, part: _p, seg: i < 0 ? 0 : i));
  }

  @override
  Widget build(BuildContext context) {
    final img = _image;
    final many = _p.segs.length > 1;
    return Scaffold(
      appBar: Header(title: '설명 영역', sub: '${_p.name} · ${_s.page}쪽${many ? ' · 구간 ${_si + 1}/${_p.segs.length}' : ''}'),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (many)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: SegChips(
                    labels: [for (final (i, x) in _p.segs.indexed) '${i + 1} · ${x.page}쪽${x.area != null ? ' · 잡음' : ''}'],
                    current: _si,
                    onTap: (i) {
                      if (i == _si) return;
                      _s.area = _area;
                      replaceWith(context, TextAreaScreen(project: widget.project, part: _p, seg: i));
                    },
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: Text(
                many
                    ? '${_s.page}쪽에서 이 파트에 해당하는 설명만 사각형으로 감싸주세요. 같은 쪽의 나머지는 다른 파트가 쓸 수 있습니다.'
                    : '뜨면서 볼 설명 부분을 사각형으로 감싸주세요. 그대로 두면 쪽 전체를 봅니다.',
                style: const TextStyle(fontSize: 16, height: 1.5, color: Palette.ink),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _error != null
                    ? Center(child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Palette.mark)))
                    : img == null
                        ? const Center(child: CircularProgressIndicator())
                        : RectPicker(image: img, area: _area, onChanged: (a) => setState(() => _area = a)),
              ),
            ),
            if (_last)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Field(
                  label: '목표 단수 (반복 포함, 선택)',
                  hint: '반복한 단까지 모두 센 총 단수예요',
                  strong: true,
                  child: TextField(
                    controller: _goal,
                    keyboardType: TextInputType.number,
                    style: numStyle(size: 16),
                    decoration: inputDecoration(hint: '정해진 단수가 없으면 비워두세요').copyWith(
                      suffixIcon: const Padding(
                        padding: EdgeInsets.only(right: 12),
                        child: Text('단', style: TextStyle(fontSize: 14, color: Palette.muted)),
                      ),
                      suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                    ),
                  ),
                ),
              ),
            LinkButton(label: '페이지 다시 고르기', onTap: _repick),
            Footer(
              children: [
                OutlinedButton(onPressed: _area == null ? null : _saveAndClose, child: const Text('저장하고 목록으로')),
                FilledButton(
                  onPressed: _area == null ? null : _next,
                  child: Text(_last ? '다음: 뜨는 방식' : '다음 구간 (${_p.segs[_si + 1].page}쪽)'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
