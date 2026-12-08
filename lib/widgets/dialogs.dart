// 아래에서 올라오는 목록, 확인 창, 글 한 줄 묻기 (웹앱 ui.js의 sheet, dialog, ask)
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'common.dart';

class SheetItem<T> {
  const SheetItem(this.label, this.value, {this.danger = false, this.sub});

  final String label;
  final T value;
  final bool danger;
  final String? sub;
}

/// 고른 항목의 value, 닫으면 null
Future<T?> sheet<T>(BuildContext context, String title, List<SheetItem<T>> items) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Palette.white,
    constraints: const BoxConstraints(maxWidth: 520),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (ctx) {
      Widget row(Widget child, VoidCallback onTap, {bool center = false}) => InkWell(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              alignment: center ? Alignment.center : Alignment.centerLeft,
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: Palette.line))),
              child: child,
            ),
          );
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
                  child: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Palette.muted)),
                ),
                for (final it in items)
                  row(
                    Row(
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
                                  Text(it.sub!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: Palette.muted)),
                              ],
                            ),
                          ),
                        ),
                        if (it.sub != null && it.sub!.length <= 14) Text(it.sub!, style: const TextStyle(fontSize: 13, color: Palette.muted)),
                      ],
                    ),
                    () => Navigator.of(ctx).pop(it.value),
                  ),
                row(
                  const Text('닫기', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Palette.ink)),
                  () => Navigator.of(ctx).pop(),
                  center: true,
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

Widget _dialog({required String title, Widget? body, required List<Widget> buttons}) => Dialog(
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
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Palette.ink)),
              if (body != null) ...[const SizedBox(height: 12), body],
              const SizedBox(height: 12),
              Row(children: [for (final (i, b) in buttons.indexed) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: b)]]),
            ],
          ),
        ),
      ),
    );

/// 확인 창. danger면 확인 버튼이 빨갛다
Future<bool> confirm(BuildContext context, {required String title, String body = '', required String ok, bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => _dialog(
      title: title,
      body: body.isEmpty ? null : Text(body, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.5, color: Palette.ink)),
      buttons: [
        OutlinedButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('취소')),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: danger ? FilledButton.styleFrom(backgroundColor: Palette.mark) : null,
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// 글 한 줄 묻기. 취소하면 null, 빈 글은 받지 않는다
Future<String?> ask(BuildContext context, String title, {String value = '', String? label, String? placeholder}) {
  final c = TextEditingController(text: value);
  return showDialog<String>(
    context: context,
    builder: (ctx) {
      void done() {
        final v = c.text.trim();
        if (v.isNotEmpty) Navigator.of(ctx).pop(v);
      }

      return _dialog(
        title: title,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (label != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(label, style: labelStyle)),
            TextField(controller: c, autofocus: true, style: inputStyle, decoration: inputDecoration(hint: placeholder), onSubmitted: (_) => done()),
          ],
        ),
        buttons: [
          OutlinedButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('취소')),
          FilledButton(onPressed: done, child: const Text('확인')),
        ],
      );
    },
  ).whenComplete(c.dispose);
}
