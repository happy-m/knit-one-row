// 글 설명 도안: 뜨는 방식 (평면·원통·안 정함, 평면이면 첫 단의 면). 고르면 단 카드에 지금 단이 겉면인지 안면인지 나온다
import 'package:material_ui/material_ui.dart';

import '../../data/store.dart';
import '../../models/models.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dialogs.dart';
import '../text_knit_screen.dart';

/// 어떻게 뜨나요?: 평면, 원통, 안 정함
enum _Way { flat, round, none }

class TextModeScreen extends StatefulWidget {
  const TextModeScreen({super.key, required this.project, required this.part});

  final Project project;
  final Part part;

  @override
  State<TextModeScreen> createState() => _TextModeScreenState();
}

class _TextModeScreenState extends State<TextModeScreen> {
  late _Way _way = switch (widget.part.round) { null => _Way.none, true => _Way.round, false => _Way.flat };
  late bool _firstRs = widget.part.firstRightSide;

  void _finish(bool start) {
    widget.part
      ..round = switch (_way) { _Way.none => null, _Way.round => true, _Way.flat => false }
      ..firstRightSide = _firstRs;
    Store.touch();
    if (start) {
      replaceWith(context, TextKnitScreen(project: widget.project, part: widget.part));
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final part = widget.part;
    return Scaffold(
      appBar: Header(title: '뜨는 방식', sub: '${part.name} · ${part.pagesLabel}'),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  Field(
                    label: '어떻게 뜨나요?',
                    strong: true,
                    hint: '고르면 단 카드에 지금 단이 겉면인지 안면인지 나와요',
                    child: Choice<_Way>(
                      value: _way,
                      options: const {_Way.flat: '평면뜨기', _Way.round: '원통뜨기', _Way.none: '안 정함'},
                      onChanged: (v) => setState(() => _way = v),
                    ),
                  ),
                  if (_way == _Way.flat) ...[
                    Field(
                      label: '첫 단(1단)은 어느 면인가요?',
                      strong: true,
                      child: Choice<bool>(
                        value: _firstRs,
                        options: const {true: '겉면', false: '안면'},
                        onChanged: (v) => setState(() => _firstRs = v),
                      ),
                    ),
                    Field(
                      label: '이렇게 표시됩니다',
                      strong: true,
                      hint: '반복한 단까지 처음부터 세어 번갈아 표시해요',
                      child: Container(
                        decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Palette.line)),
                        child: Column(
                          children: [
                            for (var i = 3; i >= 0; i--)
                              Container(
                                constraints: const BoxConstraints(minHeight: 36),
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(border: i == 0 ? null : const Border(bottom: BorderSide(color: Palette.line))),
                                child: Row(
                                  children: [
                                    SizedBox(width: 52, child: Text('${i + 1}단', style: numStyle(size: 13))),
                                    Text((i.isEven == _firstRs) ? '겉면' : '안면', style: const TextStyle(color: Palette.muted, fontSize: 12)),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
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
