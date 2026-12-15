// 여러 화면이 함께 쓰는 부품: 머리글, 입력 칸, 선택 버튼, 아래 버튼 줄, 단계 표시, 알림 띠. 모양은 웹앱(app.css)과 같다
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'icons.dart';

/// 화면 머리글 (웹앱의 .head): 뒤로, 제목 20px, 작은 부제목, 오른쪽 버튼
class Header extends StatelessWidget implements PreferredSizeWidget {
  const Header({super.key, required this.title, this.sub = '', this.right = const [], this.onBack});

  final String title;
  final String sub;
  final List<Widget> right;
  final VoidCallback? onBack;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
        child: Row(
          children: [
            IconBtn(paths: Ico.back, label: '뒤로', onTap: onBack ?? () => Navigator.of(context).maybePop()),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Palette.ink, height: 1.25)),
                  if (sub.isNotEmpty)
                    Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Palette.muted)),
                ],
              ),
            ),
            ...right,
          ],
        ),
      ),
    );
  }
}

/// 글자 없는 44×44 버튼 (웹앱의 .icon-btn). 손을 올려도 영어 안내가 뜨지 않게 Material 툴팁을 쓰지 않는다
class IconBtn extends StatelessWidget {
  const IconBtn({super.key, required this.paths, required this.label, required this.onTap, this.size = 20});

  final String paths;
  final String label;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(width: 44, height: 44, child: Center(child: LineIcon(paths, size: size, color: Palette.ink))),
      ),
    );
  }
}

/// 이름표 + 내용 + 작은 도움말 (웹앱의 .field)
class Field extends StatelessWidget {
  const Field({super.key, required this.label, required this.child, this.hint, this.strong = false});

  final String label;
  final Widget child;
  final String? hint;

  /// 질문형 이름표(웹앱의 .label: 13px 600)인지, 입력 칸 이름표(12px)인지
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: strong ? labelStyle : const TextStyle(fontSize: 12, color: Palette.muted)),
          const SizedBox(height: 6),
          child,
          if (hint != null) ...[
            const SizedBox(height: 6),
            Text(hint!, style: hintStyle),
          ],
        ],
      ),
    );
  }
}

const labelStyle = TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Palette.muted);
const hintStyle = TextStyle(fontSize: 12, color: Palette.muted, height: 1.5);

/// 입력 칸 (웹앱의 .input: 높이 48, 둥글기 10, 16px)
InputDecoration inputDecoration({String? hint}) {
  OutlineInputBorder border(Color c, [double w = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c, width: w));
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: Color(0xFFA9AEA8)),
    filled: true,
    fillColor: Palette.white,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    border: border(Palette.line),
    enabledBorder: border(Palette.line),
    focusedBorder: border(Palette.mocha, 2),
  );
}

const inputStyle = TextStyle(fontSize: 16, color: Palette.ink);

/// 나란히 놓인 선택 버튼, 하나만 고른다 (웹앱의 .seg: 고른 것은 모카색으로 채움)
class Choice<T> extends StatelessWidget {
  const Choice({super.key, required this.value, required this.options, required this.onChanged});

  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (i, e) in options.entries.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              onTap: () => onChanged(e.key),
              child: Container(
                height: 48,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                // 고른 것은 진한 테두리와 체크 (갈색으로 채운 버튼은 실행 버튼에만 쓴다)
                decoration: BoxDecoration(
                  color: Palette.white,
                  border: Border.all(color: e.key == value ? Palette.ink : Palette.line, width: e.key == value ? 2 : 1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (e.key == value) ...[const LineIcon(Ico.check, size: 16, stroke: 2.6, color: Palette.ink), const SizedBox(width: 4)],
                    // 긴 이름('모티브·원형 차트')은 잘리지 않게 글자를 줄여서 다 보인다
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          e.value,
                          maxLines: 1,
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: e.key == value ? Palette.ink : Palette.muted),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// 설명이 붙은 큰 선택 칸 (고르면 진한 테두리와 체크). 고른 것에만 extra를 아래에 더 보여 준다
class OptionCard extends StatelessWidget {
  const OptionCard({super.key, required this.title, required this.sub, required this.selected, required this.onTap, this.extra});

  final String title, sub;
  final bool selected;
  final VoidCallback onTap;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          decoration: BoxDecoration(
            color: Palette.white,
            border: Border.all(color: selected ? Palette.ink : Palette.line, width: selected ? 2 : 1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: selected ? Palette.ink : Palette.muted))),
                  if (selected) const LineIcon(Ico.check, size: 18, stroke: 2.6, color: Palette.ink),
                ],
              ),
              const SizedBox(height: 3),
              Text(sub, style: const TextStyle(fontSize: 12, height: 1.45, color: Palette.muted)),
              if (selected && extra != null) extra!,
            ],
          ),
        ),
      ),
    );
  }
}

/// 흰 바탕 테두리 상자 (웹앱의 .card)
class CardBox extends StatelessWidget {
  const CardBox({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.radius = 12, this.border});

  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final Border? border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Palette.white,
        border: border ?? Border.all(color: Palette.line),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: child,
    );
  }
}

/// 점선 테두리 버튼 (웹앱의 .btn.dashed: "+ 파트 추가")
/// '+ 무엇 추가' 버튼: 테두리 없이 갈색 글자 (작품 화면의 '파트 추가'와 같은 모양)
class AddButton extends StatelessWidget {
  const AddButton({super.key, required this.label, required this.onTap, this.height = 48});

  final String label;
  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) => Center(
        child: TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            foregroundColor: Palette.mocha,
            minimumSize: Size(120, height),
            textStyle: const TextStyle(fontFamily: 'Pretendard', fontSize: 16, fontWeight: FontWeight.w700),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const LineIcon(Ico.plus, size: 18, stroke: 2.2, color: Palette.mocha),
              const SizedBox(width: 6),
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            ],
          ),
        ),
      );
}

class _DashedBorder extends CustomPainter {
  _DashedBorder({required this.color, this.radius = 12}) : width = 1.5;

  final Color color;
  final double radius;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius((Offset.zero & size).deflate(width / 2), Radius.circular(radius));
    final path = Path()..addRRect(rr);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}

/// 점선 상자 안에 아무것이나 (웹앱의 .empty-card)
class DashedBox extends StatelessWidget {
  const DashedBox({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: CustomPaint(
        painter: _DashedBorder(color: Palette.line, radius: 12),
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 18), child: child),
      ),
    );
  }
}

/// 화면 아래 버튼 줄 (웹앱의 .footer)
class Footer extends StatelessWidget {
  const Footer({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
      child: Row(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: children[i]),
          ],
        ],
      ),
    );
  }
}

/// 밑줄 글자 버튼 (웹앱의 .link-btn)
class LinkButton extends StatelessWidget {
  const LinkButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        height: 44,
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: onTap == null ? Palette.muted : Palette.ink,
              decoration: TextDecoration.underline,
              decorationColor: Palette.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// 격자 맞추기 단계 표시 (웹앱의 .steps: 번호 동그라미 + 이름)
class Steps extends StatelessWidget {
  const Steps({super.key, required this.now, this.labels = const ['영역', '단 번호', '코 번호', '뜨는 방식']});

  final int now;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Column(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i + 1 <= now ? Palette.mocha : Palette.white,
                      border: Border.all(color: i + 1 <= now ? Palette.mocha : Palette.line),
                    ),
                    child: Text('${i + 1}', style: numStyle(size: 12, color: i + 1 <= now ? Colors.white : Palette.ink)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: i + 1 == now ? FontWeight.w700 : FontWeight.w400,
                      color: i + 1 == now ? Palette.ink : Palette.muted,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 위쪽에 잠깐 뜨는 알림 띠 (웹앱의 .toast)
OverlayEntry? _toast;
Timer? _toastTimer;

void toast(BuildContext context, String message, {Duration duration = const Duration(milliseconds: 2800)}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  _toast?.remove();
  _toastTimer?.cancel();
  final top = MediaQuery.paddingOf(context).top + 64;
  final entry = OverlayEntry(
    builder: (context) => Positioned(
      top: top,
      left: 16,
      right: 16,
      child: IgnorePointer(
        child: Center(
          child: Material(
            color: const Color(0x00000000),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Palette.ink,
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [BoxShadow(color: Color(0x592F3B33), blurRadius: 18, offset: Offset(0, 6))],
              ),
              child: Text(message, style: const TextStyle(fontFamily: 'Pretendard', color: Colors.white, fontSize: 14, height: 1.45)),
            ),
          ),
        ),
      ),
    ),
  );
  _toast = entry;
  overlay.insert(entry);
  _toastTimer = Timer(duration, () {
    if (_toast == entry) {
      entry.remove();
      _toast = null;
    }
  });
}
