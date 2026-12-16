// 단 이동 숫자 자판 (웹앱 sheets/dialogs.js의 keypad): 큰 숫자 칸으로 단 번호를 적는다
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// lo~hi 사이의 단 번호를 받는다. 취소하면 null.
/// 단 이동이 아닌 데(전체 단 수 묻기 등)에 쓸 때는 title·action·note로 문구를 바꾼다 (note: 숫자를 적었을 때 아래 줄)
Future<int?> keypad(BuildContext context, {required int lo, required int hi, required int current, String? title, String? action, String? note}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Palette.white,
    constraints: const BoxConstraints(maxWidth: 520),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => _Keypad(lo: lo, hi: hi, current: current, title: title, action: action, note: note),
  );
}

class _Keypad extends StatefulWidget {
  const _Keypad({required this.lo, required this.hi, required this.current, this.title, this.action, this.note});

  final int lo, hi, current;
  final String? title, action, note;

  @override
  State<_Keypad> createState() => _KeypadState();
}

class _KeypadState extends State<_Keypad> {
  String _val = '';

  void _key(String k) {
    if (k == '취소') return Navigator.of(context).pop();
    setState(() {
      if (k == '지움') {
        if (_val.isNotEmpty) _val = _val.substring(0, _val.length - 1);
      } else if (_val.length < 4) {
        _val += k;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final lo = widget.lo, hi = widget.hi;
    final n = int.tryParse(_val);
    final ok = n != null && n >= lo && n <= hi;
    final note = _val.isEmpty
        ? '지금 ${widget.current}단'
        : ok
            ? widget.note ?? '이동하면 ${n - 1 >= lo ? '${n - 1}단까지 뜬 것으로' : '처음부터 시작으로'} 표시됩니다'
            : '$lo~$hi 사이로 적어주세요';
    const small = TextStyle(fontSize: 14, color: Palette.muted);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  Expanded(child: Text(widget.title ?? '몇 단으로 갈까요?', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Palette.ink))),
                  Text('$lo~$hi단', style: small),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 52,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: Palette.ink, width: 2)),
                    child: Row(
                      children: [
                        Text(_val, style: numStyle(size: 28)),
                        const SizedBox(width: 6),
                        const Text('단', style: TextStyle(fontSize: 16, color: Palette.ink)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(height: 52, child: FilledButton(onPressed: ok ? () => Navigator.of(context).pop(n) : null, child: Text(widget.action ?? '이동'))),
              ],
            ),
            Padding(padding: const EdgeInsets.fromLTRB(4, 10, 4, 10), child: Text(note, style: small)),
            for (final row in const [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9'],
              ['취소', '0', '지움'],
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    for (final (i, k) in row.indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(child: _keyBtn(k)),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _keyBtn(String k) {
    final digit = k.length == 1;
    return InkWell(
      onTap: () => _key(k),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: digit ? Palette.white : Palette.ground,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Palette.line),
        ),
        child: Text(k, style: digit ? numStyle(size: 22) : const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Palette.ink)),
      ),
    );
  }
}
