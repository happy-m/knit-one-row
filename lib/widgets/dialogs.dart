// 아래에서 올라오는 목록, 확인 창, 글·숫자 묻기 (웹앱 ui.js의 sheet, dialog, ask).
// 다른 창들도 여기의 showSheet·SheetTile·DialogFrame으로 같은 틀을 쓴다
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'common.dart';

/// 화면 이동: 늘 같은 방식으로 새 화면을 연다
Future<T?> push<T>(BuildContext context, Widget screen, {bool fullscreen = false}) =>
    Navigator.of(context).push<T>(MaterialPageRoute<T>(fullscreenDialog: fullscreen, builder: (_) => screen));

Future<void> replaceWith(BuildContext context, Widget screen) =>
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => screen));

// ---- 아래에서 올라오는 창 ----

/// 아래 창의 틀: 제목, 내용, 맨 아래 '닫기'. 내용은 children(ctx)로 만든다
Future<T?> showSheet<T>(BuildContext context, String title, List<Widget> Function(BuildContext ctx) children) =>
    showLiveSheet<T>(context, () => title, (ctx, _) => children(ctx));

/// 열어 둔 채로 내용이 바뀌는 아래 창 (목록에서 항목을 지울 때 등). refresh를 부르면 제목과 내용을 다시 만든다
Future<T?> showLiveSheet<T>(BuildContext context, String Function() title, List<Widget> Function(BuildContext ctx, VoidCallback refresh) children) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Palette.white,
    constraints: const BoxConstraints(maxWidth: 520),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => StatefulBuilder(
      builder: (ctx, setState) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
                child: Text(title(), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Palette.muted)),
              ),
              ...children(ctx, () => setState(() {})),
              SheetRow(
                center: true,
                onTap: () => Navigator.of(ctx).pop(),
                child: const Text('닫기', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Palette.ink)),
              ),
            ],
          ),
        ),
      ),
      ),
    ),
  );
}

/// 아래 창의 한 줄 (위쪽에 가는 선)
class SheetRow extends StatelessWidget {
  const SheetRow({super.key, required this.child, required this.onTap, this.center = false});

  final Widget child;
  final VoidCallback onTap;
  final bool center;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          alignment: center ? Alignment.center : Alignment.centerLeft,
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: Palette.line))),
          child: child,
        ),
      );
}

/// 아래 창 안의 테두리 있는 칸 (반복 항목, 파트 고르기 등). 내용은 child
class SheetTile extends StatelessWidget {
  const SheetTile({super.key, required this.child, required this.onTap, this.selected = false, this.padding = const EdgeInsets.symmetric(horizontal: 14)});

  final Widget child;
  final VoidCallback onTap;
  final bool selected;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: padding,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Palette.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? Palette.ink : Palette.line, width: selected ? 2 : 1),
          ),
          child: child,
        ),
      );
}

class SheetItem<T> {
  const SheetItem(this.label, this.value, {this.danger = false, this.sub});

  final String label;
  final T value;
  final bool danger;
  final String? sub;
}

/// 고르는 목록. 고른 항목의 value, 닫으면 null
Future<T?> sheet<T>(BuildContext context, String title, List<SheetItem<T>> items) {
  return showSheet<T>(context, title, (ctx) => [
        for (final it in items)
          SheetRow(
            onTap: () => Navigator.of(ctx).pop(it.value),
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(it.label, style: TextStyle(fontSize: 16, color: it.danger ? Palette.mark : Palette.ink)),
                        // 긴 설명은 아래 줄에
                        if (it.sub != null && it.sub!.length > 14)
                          Text(it.sub!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, color: Palette.muted)),
                      ],
                    ),
                  ),
                ),
                if (it.sub != null && it.sub!.length <= 14) Text(it.sub!, style: const TextStyle(fontSize: 14, color: Palette.muted)),
              ],
            ),
          ),
      ]);
}

// ---- 가운데 창 ----

/// 가운데 창의 틀: 제목, 내용, 아래 버튼 줄(같은 너비)
class DialogFrame extends StatelessWidget {
  const DialogFrame({super.key, required this.title, this.body, required this.buttons});

  final String title;
  final Widget? body;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: Palette.white,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Palette.ink)),
                if (body != null) ...[const SizedBox(height: 12), body!],
                const SizedBox(height: 12),
                Row(children: [for (final (i, b) in buttons.indexed) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: b)]]),
              ],
            ),
          ),
        ),
      );
}

/// 빨간 확인 버튼 (삭제 등)
Widget dangerButton(String label, VoidCallback onPressed) =>
    FilledButton(onPressed: onPressed, style: FilledButton.styleFrom(backgroundColor: Palette.mark), child: Text(label));

/// 확인 창. danger면 확인 버튼이 빨갛다
/// [cancel]: 왼쪽 버튼 글자 (기본 '취소')
Future<bool> confirm(BuildContext context, {required String title, String body = '', required String ok, String cancel = '취소', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => DialogFrame(
      title: title,
      body: body.isEmpty ? null : Text(body, style: const TextStyle(fontSize: 16, height: 1.5, color: Palette.ink)),
      buttons: [
        OutlinedButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(cancel)),
        danger ? dangerButton(ok, () => Navigator.of(ctx).pop(true)) : FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(ok)),
      ],
    ),
  );
  return r ?? false;
}

/// 글 한 줄 묻기. 취소하면 null, 빈 글은 받지 않는다
Future<String?> ask(BuildContext context, String title, {String value = '', String? label, String? placeholder, String ok = '확인', bool number = false}) {
  final c = TextEditingController(text: value);
  return showDialog<String>(
    context: context,
    builder: (ctx) {
      void done() {
        final v = c.text.trim();
        if (v.isNotEmpty) Navigator.of(ctx).pop(v);
      }

      return DialogFrame(
        title: title,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (label != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(label, style: labelStyle)),
            TextField(
              controller: c,
              autofocus: true,
              keyboardType: number ? TextInputType.number : null,
              style: inputStyle,
              decoration: inputDecoration(hint: placeholder),
              onSubmitted: (_) => done(),
            ),
          ],
        ),
        buttons: [
          OutlinedButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('취소')),
          FilledButton(onPressed: done, child: Text(ok)),
        ],
      );
    },
  ).whenComplete(c.dispose);
}

/// 숫자 하나 묻기. 취소하거나 숫자가 아니면 null
Future<int?> askNumber(BuildContext context, String title, {required int value, String? label, String ok = '확인'}) async {
  final s = await ask(context, title, value: '$value', label: label, ok: ok, number: true);
  return s == null ? null : int.tryParse(s.replaceAll(RegExp(r'\D'), ''));
}
