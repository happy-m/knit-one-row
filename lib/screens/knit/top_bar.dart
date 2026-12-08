// 뜨기 화면 위쪽 줄 (웹앱의 .k-top): 뒤로, 파트 바꾸기, 읽는 방향, 기호·영상·도안
import 'package:material_ui/material_ui.dart';

import '../../logic/progress.dart';
import '../../models/models.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/icons.dart';
import '../../widgets/part_badge.dart';

class KnitTopBar extends StatelessWidget {
  const KnitTopBar({
    super.key,
    required this.project,
    required this.part,
    required this.legendOn,
    required this.onSwitch,
    required this.onLegend,
    required this.onVideo,
    required this.onDoc,
  });

  final Project project;
  final Part part;
  final bool legendOn;
  final VoidCallback onSwitch, onLegend, onVideo, onDoc;

  Widget _btn(String label, VoidCallback onTap, {bool on = false}) => Padding(
        padding: const EdgeInsets.only(left: 6),
        child: SizedBox(
          height: 44,
          child: OutlinedButton(
            onPressed: onTap,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 11),
              side: on ? const BorderSide(color: Palette.ink, width: 2) : null,
              textStyle: const TextStyle(fontFamily: 'Pretendard', fontSize: 14, fontWeight: FontWeight.w600),
            ),
            child: Text(label),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final p = part;
    final rs = p.rightSideNow;
    final idx = project.parts.indexOf(p);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        children: [
          IconBtn(paths: Ico.back, label: '파트 목록으로', onTap: () => Navigator.of(context).maybePop()),
          const SizedBox(width: 6),
          // 파트 바꾸기 상자: 자리가 모자라면 이름이 줄어든다
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Semantics(
                button: true,
                label: '다른 파트로 바꾸기',
                child: GestureDetector(
                  onTap: onSwitch,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Palette.line)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Palette.ink, height: 1.25)),
                              Text(
                                '${project.size.isNotEmpty ? '사이즈 ${project.size} · ' : ''}파트 ${idx + 1}/${project.parts.length}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, color: Palette.muted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        const LineIcon(Ico.chev, size: 18, color: Palette.ink),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          // 읽는 방향
          Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Palette.line)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                LineIcon(p.done ? Ico.check : (rs ? Ico.left : Ico.right), size: 16, color: Palette.ink),
                const SizedBox(width: 6),
                Text(
                  p.done ? '완료' : ((p.round ?? false) ? '원통' : (rs ? '겉면' : '안면')),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Palette.ink),
                ),
              ],
            ),
          ),
          _btn('기호', onLegend, on: legendOn),
          _btn('영상', onVideo),
          _btn('도안', onDoc),
        ],
      ),
    );
  }
}

/// 다른 파트 고르기. 닫으면 null
Future<Part?> pickPart(BuildContext context, Project project, Part current) {
  return showSheet<Part>(context, '파트 바꾸기', (ctx) => [
        for (final (i, x) in project.parts.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SheetTile(
              selected: x.id == current.id,
              onTap: () => Navigator.of(ctx).pop(x),
              child: Row(
                children: [
                  SizedBox(width: 20, child: Text('${i + 1}', style: numStyle(size: 14, color: Palette.muted))),
                  const SizedBox(width: 12),
                  Expanded(child: Text(x.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Palette.ink))),
                  PartBadge(part: x),
                ],
              ),
            ),
          ),
      ]);
}
