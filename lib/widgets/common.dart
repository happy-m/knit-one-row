// 여러 화면이 함께 쓰는 부품: 머리글, 입력 칸, 둘 중 하나 고르기, 아래 버튼 줄, 단계 표시
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// 화면 머리글: 뒤로 버튼, 제목, 작은 부제목
PreferredSizeWidget appHeader(BuildContext context, String title, {String sub = '', List<Widget> actions = const []}) {
  return AppBar(
    titleSpacing: 0,
    title: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Palette.ink)),
        if (sub.isNotEmpty)
          Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Palette.muted)),
      ],
    ),
    actions: actions,
  );
}

/// 이름표 + 내용 + 작은 도움말
class Field extends StatelessWidget {
  const Field({super.key, required this.label, required this.child, this.hint});

  final String label;
  final Widget child;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: const TextStyle(fontSize: 13, color: Palette.muted, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          child,
          if (hint != null) ...[
            const SizedBox(height: 6),
            Text(hint!, style: const TextStyle(fontSize: 12.5, color: Palette.muted, height: 1.4)),
          ],
        ],
      ),
    );
  }
}

InputDecoration inputDecoration({String? hint}) {
  OutlineInputBorder border(Color c) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c));
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: Color(0xFFAAAAAA)),
    filled: true,
    fillColor: Palette.white,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: border(Palette.line),
    enabledBorder: border(Palette.line),
    focusedBorder: border(Palette.mocha),
  );
}

/// 나란히 놓인 선택 버튼 (하나만 고른다)
class Seg<T> extends StatelessWidget {
  const Seg({super.key, required this.value, required this.options, required this.onChanged});

  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: const Color(0xFFEAEAE6), borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          for (final e in options.entries)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(e.key),
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: e.key == value ? Palette.white : const Color(0x00000000),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    e.value,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: e.key == value ? Palette.ink : Palette.muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 화면 아래 버튼 줄
class Footer extends StatelessWidget {
  const Footer({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Row(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: children[i]),
          ],
        ],
      ),
    );
  }
}

/// 격자 맞추기 단계 표시: 영역 → 단 번호 → 코 번호 → 뜨는 방식
class Steps extends StatelessWidget {
  const Steps({super.key, required this.now});

  final int now;
  static const labels = ['영역', '단 번호', '코 번호', '뜨는 방식'];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Column(
                children: [
                  Container(
                    height: 4,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: i + 1 <= now ? Palette.mocha : Palette.line,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${i + 1} ${labels[i]}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: i + 1 == now ? FontWeight.w800 : FontWeight.w400,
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

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
}
