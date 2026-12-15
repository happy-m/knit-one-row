// 뜨기 화면 아래쪽: 메모 카드, 단 카드와 다음 단·이전 단·메모 버튼, 반복 띠, 그리고 고르는 중 안내 띠
import 'package:material_ui/material_ui.dart';

import '../../logic/chart/pieces.dart';
import '../../logic/progress.dart';
import '../../logic/chart/row_guide.dart';
import '../../models/models.dart';
import '../../theme.dart';
import '../../widgets/icons.dart';

const _pad = EdgeInsets.fromLTRB(12, 0, 12, 12);

/// 메모가 있는 단에 오면 보이는 카드. 단이 바뀔 때마다 한 번 깜빡인다. 누르면 고치기
class MemoCard extends StatelessWidget {
  const MemoCard({super.key, required this.memo, required this.onTap});

  final RowMemo memo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: TweenAnimationBuilder<double>(
          key: ValueKey(memo.row),
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 900),
          builder: (context, t, child) => Transform.scale(
            scale: 0.96 + 0.04 * Curves.easeOut.transform(t),
            child: GestureDetector(
              onTap: onTap,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Color.lerp(const Color(0xFFFDE7EA), Palette.white, t < 0.6 ? 0 : (t - 0.6) / 0.4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Palette.mark, width: 2),
                ),
                child: child,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${memo.row}단 메모', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Palette.mark)),
              const SizedBox(height: 2),
              Text(memo.text, style: const TextStyle(fontSize: 16, height: 1.4, color: Palette.ink)),
            ],
          ),
        ),
      );
}

/// 단 카드: 지금 단, 읽는 방향, 반복까지 센 순번, 메모 안내. 누르면 도구 목록
class RowCard extends StatelessWidget {
  const RowCard({super.key, required this.part, required this.onTap, this.onPiece});

  final Part part;
  final VoidCallback onTap;

  /// 조각 칩을 눌렀을 때 (따로 뜨는 중일 때만 칩이 보인다)
  final VoidCallback? onPiece;

  @override
  Widget build(BuildContext context) {
    final p = part;
    final rs = p.rightSideNow;
    final here = p.done ? null : p.memoAt(p.row);
    final next = p.done ? null : p.nextMemo(p.row);
    final memoHint = here != null
        ? '이 단에 메모'
        : next != null
            ? '다음 메모 ${next.row}단 · ${next.row - p.row}단 남음'
            : null;
    const small = TextStyle(fontSize: 12, color: Palette.muted);
    // 단마다 코 수가 다른 차트: 이 단 코 수와, 지난 단보다 늘거나 줄었는지
    final sts = p.done ? null : p.stitchesAt(p.row);
    final textSmall = p.isText && !p.done ? _textSmall(p) : null;
    final guide = p.rowGuide;
    return Semantics(
      button: true,
      label: '단 이동·메모·반복·핀',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(color: Palette.white, border: Border.all(color: Palette.ink), borderRadius: BorderRadius.circular(12)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  // 따로 뜨는 중이면 '지금' 자리에 조각 칩 (누르면 다른 조각으로)
                  if (p.pieceLabel == null)
                    Text(p.done ? '완료' : '지금', style: small)
                  else
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Semantics(
                          button: true,
                          label: '${p.pieceLabel} · 다른 조각으로 바꾸기',
                          child: GestureDetector(
                            onTap: onPiece,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(8, 2, 7, 2),
                              decoration: BoxDecoration(color: Palette.mochaSoft, borderRadius: BorderRadius.circular(999)),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(child: Text(p.pieceLabel!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Palette.mocha))),
                                  const SizedBox(width: 3),
                                  const LineIcon(Ico.swap, size: 12, stroke: 2.4, color: Palette.mocha),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (p.pieceLabel == null) const Spacer(),
                  const LineIcon(Ico.edit, size: 14, color: Palette.ink),
                  const SizedBox(width: 3),
                  const Text('이동·핀', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Palette.ink)),
                ],
              ),
              const SizedBox(height: 3),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text('${p.shownRow}', style: numStyle(size: 34, height: 1.1)),
                  const SizedBox(width: 6),
                  const Text('단', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Palette.ink)),
                  const SizedBox(width: 6),
                  if (p.totalRows != null) Text('/ ${p.totalRows}', style: numStyle(size: 14, color: Palette.muted)),
                  // 단마다 코 수가 다른 차트: 이 단 코 수
                  if (sts != null) ...[
                    const Spacer(),
                    Text('$sts', style: numStyle(size: 16)),
                    const Text('코', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Palette.ink)),
                  ],
                ],
              ),
              const SizedBox(height: 3),
              Text(
                p.done
                    ? '${p.name} 완료'
                    : p.isText || p.isCirc
                        ? _textLine(p)
                        : (p.round ?? false)
                        ? '원통 · 오른쪽에서 왼쪽'
                        : '${rs ? '겉면 · 왼쪽' : '안면 · 오른쪽'}으로 읽기',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, color: Palette.ink),
              ),
              if (textSmall != null)
                Text(textSmall, style: small)
              else if (!p.isText && p.hasReps && !p.done)
                Text.rich(
                  TextSpan(children: [
                    const TextSpan(text: '처음부터 '),
                    TextSpan(text: '${p.knitIndex + 1}', style: numStyle(size: 12, color: Palette.muted)),
                    const TextSpan(text: '단째'),
                  ]),
                  style: small,
                ),
              if (guide != null)
                Text(
                  guide.text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: guide.kind == GuideKind.now
                      ? const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Palette.mark)
                      : const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Palette.muted),
                ),
              if (memoHint != null)
                Row(
                  children: [
                    if (here != null) const Padding(padding: EdgeInsets.only(right: 3), child: LineIcon(Ico.memo, size: 13, stroke: 2.4, color: Palette.mark)),
                    Flexible(
                      child: Text(
                        memoHint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: here != null ? FontWeight.w700 : FontWeight.w500,
                          color: here != null ? Palette.mark : Palette.muted,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 글 도안의 단 카드 한 줄: 몇 단까지 떴는지와 남은 단. 목표 단수가 있으면 카드 폭에 맞게 짧게 쓴다
/// 뜨는 방식을 정했으면 면이 앞에 오고 뜬 단 수는 아래 작은 줄로 내려간다 ('겉면 · 20단 남음')
String _textLine(Part p) {
  final n = p.shownRow;
  final t = p.totalRows;
  final face = p.textFace;
  final done = n > 1 ? '${n - 1}단 뜸' : '첫 단';
  if (t == null) {
    final s = n > 1 ? '${n - 1}단까지 떴습니다' : '첫 단을 뜨는 중';
    return face == null ? s : '$face · $s';
  }
  final left = '${(t - n + 1).clamp(0, t)}단 남음';
  return face == null ? '$done · $left' : '$face · $left';
}

/// 글 도안 단 카드의 작은 줄: 면을 정했으면 뜬 단 수, 반복이 있으면 형광펜이 찾는 도안 단 번호
String? _textSmall(Part p) {
  final bits = <String>[
    if (p.textFace != null && p.totalRows != null) p.shownRow > 1 ? '${p.shownRow - 1}단 뜸' : '첫 단',
    if (p.hasReps) '도안 ${p.row}단',
  ];
  return bits.isEmpty ? null : bits.join(' · ');
}

/// 아래 조작부 (웹앱의 .k-ctrl): 왼쪽 단 카드, 오른쪽 다음 단과 이전 단·메모
class KnitControls extends StatelessWidget {
  const KnitControls({super.key, required this.part, required this.onRowCard, required this.onNext, required this.onPrev, required this.onMemo, this.onPiece});

  final Part part;
  final VoidCallback onRowCard, onNext, onPrev, onMemo;
  final VoidCallback? onPiece;

  Widget _small(String label, String icon, double size, VoidCallback onTap) => Expanded(
        child: Semantics(
          label: label,
          child: OutlinedButton(
            onPressed: onTap,
            style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LineIcon(icon, size: size - 2, color: Palette.ink),
                const SizedBox(height: 2),
                Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Palette.ink)),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Padding(
        padding: _pad,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 12, child: RowCard(part: part, onTap: onRowCard, onPiece: onPiece)),
              const SizedBox(width: 10),
              Expanded(
                flex: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 60),
                        child: FilledButton(
                          onPressed: part.done ? null : onNext,
                          style: FilledButton.styleFrom(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            disabledBackgroundColor: Palette.muted,
                            disabledForegroundColor: Colors.white,
                            textStyle: const TextStyle(fontFamily: 'Pretendard', fontSize: 24, fontWeight: FontWeight.w700),
                          ),
                          child: Text(part.done ? '완료' : '다음 단'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 46,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _small('이전 단', Ico.undo, 20, onPrev),
                          const SizedBox(width: 8),
                          _small('메모', Ico.memo, 18, onMemo),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

/// 반복 띠: 지금 반복 회차. 누르면 반복 고치기
class RepBar extends StatelessWidget {
  const RepBar({super.key, required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: _pad,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: Palette.mochaSoft, borderRadius: BorderRadius.circular(12), border: Border.all(color: Palette.mocha)),
            child: Row(
              children: [
                const LineIcon(Ico.repeat, size: 16, color: Palette.mocha),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Palette.mocha)),
                ),
              ],
            ),
          ),
        ),
      );
}

/// 도안에서 무언가를 고르는 중일 때 위에 뜨는 안내 띠 (반복 단 고르기, 핀 꽂기)
class PickBar extends StatelessWidget {
  const PickBar({super.key, required this.text, required this.onCancel});

  final String text;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
        decoration: BoxDecoration(
          color: Palette.ink,
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 20, offset: Offset(0, 6))],
        ),
        child: Row(
          children: [
            Expanded(child: Text(text, style: const TextStyle(fontSize: 14, color: Colors.white, fontWeight: FontWeight.w600))),
            GestureDetector(
              onTap: onCancel,
              child: Container(
                constraints: const BoxConstraints(minHeight: 36),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: const Color(0x2EFFFFFF), borderRadius: BorderRadius.circular(8)),
                child: const Text('취소', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
              ),
            ),
          ],
        ),
      );
}
