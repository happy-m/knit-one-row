// 구간 칩: 차트가 여러 쪽에 걸친 파트에서 구간(쪽)을 고르는 줄 (웹앱의 .seg-chips)
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class SegChips extends StatelessWidget {
  const SegChips({super.key, required this.labels, required this.current, required this.onTap, this.here});

  final List<String> labels;

  /// 지금 보고 있는 구간
  final int current;

  /// 지금 단이 있는 구간 (보고 있는 구간과 다를 때 점으로 알린다)
  final int? here;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: Row(
          children: [
            for (final (i, t) in labels.indexed)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: GestureDetector(
                  onTap: () => onTap(i),
                  child: Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == current ? Palette.mocha : Palette.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: i == current ? Palette.mocha : Palette.line),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (i == here && i != current)
                          Container(width: 6, height: 6, margin: const EdgeInsets.only(right: 6), decoration: const BoxDecoration(color: Palette.mark, shape: BoxShape.circle)),
                        Text(t, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: i == current ? Colors.white : Palette.ink)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}
