// 격자 맞추기 4단계: 뜨는 방식 (평면/원통, 첫 단의 면)
import 'package:material_ui/material_ui.dart';

import '../model/models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'knit_screen.dart';

class ModeScreen extends StatefulWidget {
  const ModeScreen({super.key, required this.project, required this.part});

  final Project project;
  final Part part;

  @override
  State<ModeScreen> createState() => _ModeScreenState();
}

class _ModeScreenState extends State<ModeScreen> {
  late bool _round = widget.part.round ?? false;
  late bool _firstRs = widget.part.firstRightSide;

  bool _isRs(int r) {
    if (_round) return true;
    final even = (r - widget.part.firstRow) % 2 == 0;
    return even ? _firstRs : !_firstRs;
  }

  void _finish(bool start) {
    final part = widget.part
      ..round = _round
      ..firstRightSide = _firstRs;
    part.row = part.row.clamp(part.firstRow, part.lastRow);
    Store.touch();
    final nav = Navigator.of(context);
    if (start) {
      nav.pushReplacement(MaterialPageRoute<void>(builder: (_) => KnitScreen(project: widget.project, part: part)));
    } else {
      nav.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final part = widget.part;
    final lo = part.firstRow;
    return Scaffold(
      appBar: appHeader(context, '격자 맞추기', sub: '${part.name} · ${part.page}쪽'),
      body: SafeArea(
        child: Column(
          children: [
            const Steps(now: 4),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Field(
                    label: '어떻게 뜨나요?',
                    hint: '평면은 단마다 읽는 방향이 바뀌고, 원통은 항상 같은 방향입니다',
                    child: Seg<bool>(
                      value: _round,
                      options: const {false: '평면뜨기', true: '원통뜨기'},
                      onChanged: (v) => setState(() => _round = v),
                    ),
                  ),
                  if (!_round)
                    Field(
                      label: '첫 단($lo단)은 어느 면인가요?',
                      child: Seg<bool>(
                        value: _firstRs,
                        options: const {true: '겉면', false: '안면'},
                        onChanged: (v) => setState(() => _firstRs = v),
                      ),
                    ),
                  Field(
                    label: '이렇게 읽게 됩니다',
                    child: Container(
                      decoration: BoxDecoration(
                        color: Palette.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Palette.line),
                      ),
                      child: Column(
                        children: [
                          for (var i = 3; i >= 0; i--)
                            if (lo + i <= part.lastRow)
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                                child: Row(
                                  children: [
                                    SizedBox(width: 52, child: Text('${lo + i}단', style: const TextStyle(fontWeight: FontWeight.w800))),
                                    SizedBox(
                                      width: 40,
                                      child: Text(_round ? '' : (_isRs(lo + i) ? '겉면' : '안면'), style: const TextStyle(color: Palette.muted, fontSize: 13)),
                                    ),
                                    const Expanded(child: Divider(color: Palette.line)),
                                    const SizedBox(width: 8),
                                    Icon(_isRs(lo + i) ? Icons.arrow_back : Icons.arrow_forward, size: 18, color: Palette.mocha),
                                    const SizedBox(width: 6),
                                    Text(_isRs(lo + i) ? '오른쪽에서 왼쪽' : '왼쪽에서 오른쪽', style: const TextStyle(color: Palette.muted, fontSize: 12.5)),
                                  ],
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Footer(
              children: [
                OutlinedButton(onPressed: () => _finish(false), child: const Text('저장하고 목록으로')),
                FilledButton(onPressed: () => _finish(true), child: const Text('완료하고 뜨기 시작')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
