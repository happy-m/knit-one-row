// 두 조각 이상으로 나뉜 단을 어떻게 뜰지 묻는 창 (처음 나뉜 단에 왔을 때 한 번, 단 카드 메뉴에서 다시)
import 'package:material_ui/material_ui.dart';

import '../logic/pieces.dart';
import '../models/models.dart';
import '../theme.dart';
import 'common.dart';
import 'icons.dart';

/// 고르면 파트에 넣고 true
Future<bool> askPieces(BuildContext context, Part p, SplitZone z) async {
  final r = await showModalBottomSheet<(String, bool)>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Palette.white,
    constraints: const BoxConstraints(maxWidth: 520),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => _PiecesSheet(zone: z, last: p.lastRow, mode: p.pieceMode ?? 'apart', firstRight: p.pieceFirstRight),
  );
  if (r == null) return false;
  p.setPieceMode(r.$1, firstRight: r.$2);
  return true;
}

/// 단 카드 메뉴에 보일 지금 방식
String piecesModeLabel(Part p) => switch (p.pieceMode) {
      'apart' => '한 조각씩 따로',
      'together' => '한 바늘에 같이',
      _ => '정하지 않음',
    };

class _PiecesSheet extends StatefulWidget {
  const _PiecesSheet({required this.zone, required this.last, required this.mode, required this.firstRight});

  final SplitZone zone;
  final int last;
  final String mode;
  final bool firstRight;

  @override
  State<_PiecesSheet> createState() => _PiecesSheetState();
}

class _PiecesSheetState extends State<_PiecesSheet> {
  late String _mode = widget.mode;
  late bool _firstRight = widget.firstRight;

  Widget _option(String key, String title, String sub, {Widget? extra}) {
    final on = _mode == key;
    return GestureDetector(
      onTap: () => setState(() => _mode = key),
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: BoxDecoration(
          color: Palette.white,
          border: Border.all(color: on ? Palette.ink : Palette.line, width: on ? 2 : 1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: on ? Palette.ink : Palette.muted))),
                if (on) const LineIcon(Ico.check, size: 18, stroke: 2.6, color: Palette.ink),
              ],
            ),
            const SizedBox(height: 3),
            Text(sub, style: const TextStyle(fontSize: 12, height: 1.45, color: Palette.muted)),
            if (on && extra != null) extra,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final z = widget.zone;
    final two = z.count == 2;
    final range = '${z.from}~${z.to}단';
    final join = z.to < widget.last ? ' → ${z.to + 1}단부터 이어서' : '';
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('$range · ${two ? '두' : '${z.count}'} 조각', style: const TextStyle(fontSize: 12, color: Palette.muted)),
            const SizedBox(height: 2),
            Text('${two ? '두 조각을' : '조각들을'} 어떻게 뜨나요?', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Palette.ink)),
            const SizedBox(height: 4),
            _option(
              'apart',
              '한 조각씩 따로',
              '한 조각 $range → 다른 조각 $range$join',
              extra: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('먼저 뜰 조각', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Palette.ink)),
                    const SizedBox(height: 6),
                    Choice<bool>(
                      value: _firstRight,
                      options: two ? const {true: '오른쪽', false: '왼쪽'} : {false: '1번', true: '${z.count}번'},
                      onChanged: (v) => setState(() => _firstRight = v),
                    ),
                  ],
                ),
              ),
            ),
            _option('together', '한 바늘에 같이', '한 단에 ${two ? '두 조각을' : '조각들을'} 이어서 떠요'),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () => Navigator.of(context).pop((_mode, _firstRight)),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              child: const Text('이대로 뜨기'),
            ),
            const SizedBox(height: 8),
            const Text('나중에 단 카드 메뉴에서 바꿀 수 있어요', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Palette.muted)),
          ],
        ),
      ),
    );
  }
}
