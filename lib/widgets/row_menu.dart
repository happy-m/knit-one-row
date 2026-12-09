// 단 카드를 눌렀을 때 뜨는 도구 목록: 단 이동, 메모, 반복, 핀 네 칸 (웹앱 knit/shell.js의 rowMenu)
import 'package:material_ui/material_ui.dart';

import '../logic/chart/pieces.dart';
import '../models/models.dart';
import '../theme.dart';
import 'common.dart';
import 'dialogs.dart';
import 'icons.dart';
import 'pieces_sheet.dart';

enum RowAct { jump, memo, reps, memoList, pin, unpin, pieces }

/// 고른 동작. pin·unpin이면 kind에 핀 종류(S·E·M1·M2)
typedef RowAction = ({RowAct act, String? kind});

RowAction _a(RowAct act, [String? kind]) => (act: act, kind: kind);

Future<RowAction?> rowMenu(BuildContext context, Part part, int row) async {
  final pl = part.pieceLabel;
  final split = part.splitZones.isNotEmpty;
  final v = await showSheet<RowAction>(context, '지금 $row단${pl == null ? '' : ' · $pl'}', (ctx) {
    void pick(RowAction a) => Navigator.of(ctx).pop(a);
    Widget tool(String icon, String label, RowAct act) => Expanded(
          child: SheetTile(
            onTap: () => pick(_a(act)),
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LineIcon(icon, size: 24, color: Palette.ink),
                const SizedBox(height: 6),
                Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Palette.ink)),
              ],
            ),
          ),
        );
    return [
      Row(children: [
        tool(Ico.updown, '단 이동', RowAct.jump),
        const SizedBox(width: 8),
        tool(Ico.memo, '메모 입력', RowAct.memo),
        const SizedBox(width: 8),
        tool(Ico.repeat, '반복', RowAct.reps),
      ]),
      if (part.memos.isNotEmpty) LinkButton(label: '메모 전체 보기 (${part.memos.length}개)', onTap: () => pick(_a(RowAct.memoList))),
      const Padding(
        padding: EdgeInsets.fromLTRB(0, 10, 0, 6),
        child: Text('핀 · 누르고 도안을 탭하면 꽂힙니다', style: labelStyle),
      ),
      Row(children: [
        for (final (i, e) in pinKinds.entries.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          // 꽂힌 핀은 unpin으로 돌려주고, 아래에서 옮길지 뺄지 다시 묻는다
          Expanded(child: _PinTile(kind: e.key, name: e.value, pin: part.pins[e.key], onTap: () => pick(_a(part.pins[e.key] == null ? RowAct.pin : RowAct.unpin, e.key)))),
        ],
      ]),
      const SizedBox(height: 8),
      if (split)
        SheetRow(
          onTap: () => pick(_a(RowAct.pieces)),
          child: Row(
            children: [
              const Expanded(child: Text('나뉜 조각 뜨는 방식', style: TextStyle(fontSize: 16, color: Palette.ink))),
              Text('${piecesModeLabel(part)} ›', style: const TextStyle(fontSize: 14, color: Palette.muted)),
            ],
          ),
        ),
    ];
  });
  if (v == null || v.act != RowAct.unpin || !context.mounted) return v;
  final k = v.kind!;
  final act = await sheet(context, '${pinKinds[k]} 핀 · ${part.pins[k]!.where}', const [
    SheetItem('옮기기', RowAct.pin),
    SheetItem('빼기', RowAct.unpin, danger: true),
  ]);
  return act == null ? null : _a(act, k);
}

class _PinTile extends StatelessWidget {
  const _PinTile({required this.kind, required this.name, required this.pin, required this.onTap});

  final String kind, name;
  final KnitPin? pin;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final on = pin != null;
    return Semantics(
      button: true,
      label: '$name 핀${on ? ' (${pin!.where})' : ' 꽂기'}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(2, 10, 2, 8),
          decoration: BoxDecoration(
            color: Palette.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: on ? Palette.ink : Palette.line, width: 1.5),
          ),
          child: Column(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: on ? pinColor(kind) : Palette.white,
                  shape: BoxShape.circle,
                  border: on ? null : Border.all(color: const Color(0xFFBBBBB6), width: 1.5),
                ),
                child: Text(kind, style: TextStyle(fontSize: kind.length > 1 ? 11 : 13, fontWeight: FontWeight.w800, color: on ? Colors.white : const Color(0xFFA3A3A0))),
              ),
              const SizedBox(height: 3),
              Text(name, maxLines: 1, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Palette.ink)),
              Text(pin?.where ?? '없음', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Palette.muted)),
            ],
          ),
        ),
      ),
    );
  }
}
