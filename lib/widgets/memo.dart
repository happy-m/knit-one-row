// 단 메모: 쓰기 창, 목록, 단 카드를 눌렀을 때의 도구 목록 (웹앱 sheets/memo.js)
import 'package:material_ui/material_ui.dart';

import '../model/models.dart';
import '../theme.dart';
import 'common.dart';
import 'dialogs.dart';

/// 메모 쓰기 창. 단 번호도 여기서 고친다. 바뀌었으면 true
Future<bool> editMemo(BuildContext context, Part part, int row) async {
  final r = await showDialog<(int, String?)>(context: context, builder: (_) => _MemoDialog(part: part, row: row));
  if (r == null || !context.mounted) return false;
  final (n, text) = r;
  final m = part.memoAt(n);
  if (text == null) {
    part.memos.remove(m);
  } else if (m != null) {
    m.text = text;
  } else {
    part.memos.add(RowMemo(n, text));
  }
  part.memos.sort((a, b) => a.row.compareTo(b.row));
  Store.touch();
  toast(context, text == null ? '$n단 메모를 지웠습니다' : '$n단 메모를 저장했습니다');
  return true;
}

class _MemoDialog extends StatefulWidget {
  const _MemoDialog({required this.part, required this.row});

  final Part part;
  final int row;

  @override
  State<_MemoDialog> createState() => _MemoDialogState();
}

class _MemoDialogState extends State<_MemoDialog> {
  late final _row = TextEditingController(text: '${widget.row}');
  late final _text = TextEditingController(text: widget.part.memoAt(widget.row)?.text ?? '');
  bool _typed = false;

  int? get _n => int.tryParse(_row.text.replaceAll(RegExp(r'\D'), ''));

  @override
  void dispose() {
    _row.dispose();
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final n = _n;
    if (n == null || n < 1) {
      toast(context, '단 번호를 적어주세요');
      return;
    }
    final v = _text.text.trim();
    if (v.isNotEmpty) {
      Navigator.of(context).pop((n, v));
    } else if (widget.part.memoAt(n) != null) {
      Navigator.of(context).pop((n, null));
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final has = _n != null && widget.part.memoAt(_n!) != null;
    return Dialog(
      backgroundColor: Palette.white,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('단 메모', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Palette.ink)),
              const SizedBox(height: 12),
              Row(
                children: [
                  SizedBox(
                    width: 96,
                    child: TextField(
                      controller: _row,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      style: numStyle(size: 20),
                      decoration: inputDecoration(),
                      onChanged: (_) => setState(() {
                        // 단 번호를 바꾸면 그 단의 메모를 불러온다 (아직 아무것도 안 적었을 때)
                        if (!_typed) _text.text = (_n == null ? null : widget.part.memoAt(_n!)?.text) ?? '';
                      }),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text('단에', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Palette.ink)),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _text,
                autofocus: true,
                minLines: 4,
                maxLines: 8,
                keyboardType: TextInputType.multiline,
                style: inputStyle,
                decoration: inputDecoration(hint: '예: 여기서부터 코 줄이기'),
                onChanged: (_) => _typed = true,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (has) ...[
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).pop((_n!, null)),
                        style: FilledButton.styleFrom(backgroundColor: Palette.mark),
                        child: const Text('삭제'),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(child: OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('취소'))),
                  const SizedBox(width: 8),
                  Expanded(child: FilledButton(onPressed: _save, child: const Text('저장'))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 메모 목록. canJump면 고른 메모의 단으로 이동할지 묻고, 이동할 단 번호를 돌려준다
Future<int?> memoList(BuildContext context, Part part, {bool canJump = false, int curRow = 1}) async {
  final list = [...part.memos]..sort((a, b) => a.row.compareTo(b.row));
  final v = await sheet<int>(context, '${part.name} · 단 메모 ${list.length}개', [
    const SheetItem('+ 새 메모', -1),
    for (final m in list) SheetItem('${m.row}단', m.row, sub: m.text.length > 40 ? '${m.text.substring(0, 40)}…' : m.text.split('\n').first),
  ]);
  if (v == null || !context.mounted) return null;
  if (v == -1) {
    await editMemo(context, part, curRow);
    return null;
  }
  if (!canJump) {
    await editMemo(context, part, v);
    return null;
  }
  final a = await sheet(context, '$v단 메모', const [SheetItem('메모 고치기', 'edit'), SheetItem('이 단으로 이동', 'jump')]);
  if (!context.mounted) return null;
  if (a == 'edit') {
    await editMemo(context, part, v);
    return null;
  }
  return a == 'jump' ? v : null;
}

/// 단 카드를 눌렀을 때 뜨는 도구 목록: 'jump' | 'memo' | 'list' | null
Future<String?> rowMenu(BuildContext context, Part part, int row) {
  Widget tile(BuildContext ctx, String icon, String label, String v) => Expanded(
        child: InkWell(
          onTap: () => Navigator.of(ctx).pop(v),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: Palette.line)),
            child: Column(
              children: [
                Text(icon, style: const TextStyle(fontSize: 22, height: 1, color: Palette.ink)),
                const SizedBox(height: 6),
                Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Palette.ink)),
              ],
            ),
          ),
        ),
      );
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Palette.white,
    constraints: const BoxConstraints(maxWidth: 520),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
              child: Text('지금 $row단', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Palette.muted)),
            ),
            Row(children: [tile(ctx, '⇅', '단 이동', 'jump'), const SizedBox(width: 8), tile(ctx, '✎', '메모 입력', 'memo')]),
            if (part.memos.isNotEmpty) LinkButton(label: '메모 전체 보기 (${part.memos.length}개)', onTap: () => Navigator.of(ctx).pop('list')),
            InkWell(
              onTap: () => Navigator.of(ctx).pop(),
              child: Container(
                margin: const EdgeInsets.only(top: 8),
                constraints: const BoxConstraints(minHeight: 52),
                alignment: Alignment.center,
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: Palette.line))),
                child: const Text('닫기', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Palette.ink)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
