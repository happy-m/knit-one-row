// 파트의 상태 표시: 격자 맞추기 / 시작 전 / N단 / 완료 (작품 화면과 파트 바꾸기 목록이 같이 쓴다)
import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../theme.dart';
import 'icons.dart';

class PartBadge extends StatelessWidget {
  const PartBadge({super.key, required this.part});

  final Part part;

  @override
  Widget build(BuildContext context) {
    const strong = TextStyle(fontSize: 14, fontWeight: FontWeight.w600);
    return switch (part.status) {
      PartStatus.setup => Text(part.isText ? '영역 지정' : '격자 맞추기', style: strong.copyWith(color: Palette.mark)),
      PartStatus.done => Row(mainAxisSize: MainAxisSize.min, children: [
          const LineIcon(Ico.check, size: 16, color: Palette.mocha),
          const SizedBox(width: 4),
          Text('완료', style: strong.copyWith(color: Palette.mocha)),
        ]),
      PartStatus.active => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
          decoration: BoxDecoration(color: Palette.highlight, borderRadius: BorderRadius.circular(8)),
          child: Text('${part.row}단', style: numStyle(size: 14)),
        ),
      PartStatus.ready => const Text('시작 전', style: TextStyle(fontSize: 12, color: Palette.muted)),
    };
  }
}
