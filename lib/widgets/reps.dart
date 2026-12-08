// 반복: 구간 반복(몇 단~몇 단을 몇 번)과 전체 반복(차트 전체를 몇 번) (웹앱 sheets/reps.js)
import 'package:material_ui/material_ui.dart';

import '../model/models.dart';
import '../model/progress.dart';
import '../theme.dart';
import 'common.dart';

String _times(int? t, String unit) => t == null ? '횟수 미정' : '$t$unit';

/// 단 카드 아래 반복 띠에 넣는 말. 반복이 없으면 null
String? repBarText(Part p) {
  if (!p.hasReps) return null;
  final out = <String>[];
  final a = p.done ? null : p.activeRange;
  if (a != null) out.add('${a.$1.from}~${a.$1.to}단 반복 · ${a.$2}${a.$1.times != null ? '/${a.$1.times}' : ''}회차');
  final w = p.whole;
  if (w != null) out.add('${a != null ? '' : '전체 반복 · '}${p.rep}번째${w.times != null ? ' / ${w.times}개' : ''}');
  if (out.isEmpty) out.add('구간 반복 ${p.ranges.map((g) => '${g.from}~${g.to}단').join(', ')}');
  return out.join(' · ');
}

/// '다음 단' 결과에 따라 짧게 알릴 말
String? repNote(Part p, StepResult res) {
  if (res == StepResult.range) {
    final a = p.activeRange;
    return a == null ? null : '${a.$1.from}~${a.$1.to}단 반복 ${a.$2}${a.$1.times != null ? '/${a.$1.times}' : ''}회차';
  }
  if (res == StepResult.repeat) return '${p.rep - 1}번째 완료 · ${p.rep}번째 시작';
  return null;
}

class _F {
  const _F(this.key, this.label, this.value, this.unit, {this.optional = false});
  final String key, label, unit;
  final int? value;
  final bool optional;
}

class _Extra {
  const _Extra(this.label, this.value, {this.danger = false, this.top = false});
  final String label, value;
  final bool danger, top;
}

/// 숫자 칸 몇 개짜리 작은 입력 창. 저장하면 값들, 아래 버튼이면 {'extra': 값}, 취소면 null
Future<Map<String, Object?>?> _form(BuildContext context, String title, String hint, List<_F> fields, [List<_Extra> extra = const []]) {
  final ctl = {for (final f in fields) f.key: TextEditingController(text: f.value?.toString() ?? '')};
  int? num(String k) => int.tryParse(ctl[k]!.text.replaceAll(RegExp(r'\D'), ''));
  Widget ex(BuildContext ctx, _Extra x) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: SizedBox(
          height: 44,
          child: x.danger
              ? FilledButton(onPressed: () => Navigator.of(ctx).pop({'extra': x.value}), style: FilledButton.styleFrom(backgroundColor: Palette.mark), child: Text(x.label))
              : OutlinedButton(onPressed: () => Navigator.of(ctx).pop({'extra': x.value}), child: Text(x.label)),
        ),
      );
  return showDialog<Map<String, Object?>>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Palette.white,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Palette.ink)),
              const SizedBox(height: 8),
              Text(hint, style: const TextStyle(fontSize: 13, height: 1.45, color: Palette.muted)),
              const SizedBox(height: 12),
              for (final x in extra.where((x) => x.top)) ex(ctx, x),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final f in fields)
                    SizedBox(
                      width: 151,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(f.label, style: const TextStyle(fontSize: 13, color: Palette.muted)),
                          const SizedBox(height: 4),
                          TextField(
                            controller: ctl[f.key],
                            keyboardType: TextInputType.number,
                            style: numStyle(size: 16),
                            decoration: inputDecoration(hint: f.optional ? '미정' : null).copyWith(
                              suffixIcon: Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: Text(f.unit, style: const TextStyle(fontSize: 13, color: Palette.muted)),
                              ),
                              suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              for (final x in extra.where((x) => !x.top)) ex(ctx, x),
              Row(
                children: [
                  Expanded(child: OutlinedButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('취소'))),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(ctx).pop({for (final f in fields) f.key: num(f.key)}),
                      child: const Text('저장'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  ).whenComplete(() {
    for (final c in ctl.values) {
      c.dispose();
    }
  });
}

/// 도안에서 두 단을 고르게 하는 함수 (뜨기 화면이 준다). 취소하면 null
typedef PickRows = Future<(int, int)?> Function();

Future<bool> _editRange(BuildContext context, Part p, RepRange? g, PickRows pick, {(int?, int?, int?)? pre, bool viaPick = false}) async {
  final isNew = g == null;
  if (viaPick) {
    final got = await pick();
    if (got == null || !context.mounted) return false;
    return _editRange(context, p, g, pick, pre: (got.$1, got.$2, g?.times));
  }
  final act = p.activeRange;
  final cur = g != null && act?.$1 == g ? act!.$2 : null;
  final r = await _form(
    context,
    isNew ? '구간 반복 추가' : '${g.from}~${g.to}단 반복',
    '끝 단에서 다음 단을 누르면 시작 단으로 돌아갑니다. 횟수를 비우면 직접 끝낼 때까지 반복합니다.',
    [
      _F('from', '시작', pre?.$1 ?? g?.from ?? p.row, '단'),
      _F('to', '끝', pre?.$2 ?? g?.to, '단'),
      _F('times', '횟수', pre?.$3 ?? g?.times, '회', optional: true),
      if (cur != null) _F('iter', '지금', cur, '회차'),
    ],
    [
      const _Extra('도안에서 시작·끝 단 고르기', 'pick', top: true),
      if (!isNew && cur != null && g.times == null) const _Extra('이 반복 끝내고 다음 단으로', 'end'),
      if (!isNew) const _Extra('이 반복 지우기', 'del', danger: true),
    ],
  );
  if (r == null || !context.mounted) return false;
  if (r['extra'] == 'pick') {
    final got = await pick();
    if (!context.mounted) return false;
    if (got == null && isNew) return false;
    return _editRange(context, p, g, pick, pre: got == null ? pre : (got.$1, got.$2, pre?.$3 ?? g?.times));
  }
  if (r['extra'] == 'del') {
    p.ranges.remove(g);
    p.rr.remove(g!.id);
    return true;
  }
  if (r['extra'] == 'end') {
    p.endRange(g!);
    return true;
  }
  final from = r['from'] as int?, to = r['to'] as int?;
  var times = r['times'] as int?;
  if (times != null && times <= 0) times = null;
  if (times == 1) {
    toast(context, '1회는 반복이 아니에요. 2회 이상을 적거나 비워 두세요.');
    return _editRange(context, p, g, pick, pre: (from, to, null));
  }
  final bad = p.rangeProblem(from, to, g?.id);
  if (bad != null) {
    toast(context, bad);
    return _editRange(context, p, g, pick, pre: (from, to, times));
  }
  final id = g?.id ?? Store.uid();
  if (isNew) {
    p.ranges.add(RepRange(id: id, from: from!, to: to!, times: times));
  } else {
    g
      ..from = from!
      ..to = to!
      ..times = times;
  }
  p.ranges.sort((a, b) => a.from.compareTo(b.from));
  final iter = r['iter'] as int?;
  if (iter != null) p.rr[id] = (times != null ? iter.clamp(1, times) : (iter < 1 ? 1 : iter));
  return true;
}

Future<bool> _editWhole(BuildContext context, Part p) async {
  final w = p.whole;
  final r = await _form(
    context,
    '전체 반복',
    '차트 전체를 여러 번 뜹니다. 모티브처럼 같은 것을 여러 장 뜰 때 쓰세요. 개수를 비우면 직접 끝낼 때까지 셉니다.',
    [
      _F('times', '몇 개', w?.times, '개', optional: true),
      if (w != null) _F('now', '지금', p.rep, '번째'),
    ],
    [if (w != null) const _Extra('전체 반복 끄기', 'del', danger: true)],
  );
  if (r == null) return false;
  if (r['extra'] == 'del') {
    p
      ..whole = null
      ..rep = 1;
    return true;
  }
  final t = r['times'] as int?;
  p.whole = WholeRepeat(t != null && t > 1 ? t : null);
  final now = r['now'] as int?;
  if (now != null) p.rep = p.whole!.times != null ? now.clamp(1, p.whole!.times!) : (now < 1 ? 1 : now);
  return true;
}

/// 반복 목록. 무엇이든 바뀌었으면 true
Future<bool> repeatSheet(BuildContext context, Part p, PickRows pick) async {
  var changed = false;
  while (context.mounted) {
    final act = p.done ? null : p.activeRange;
    final w = p.whole;
    Widget item(BuildContext ctx, String title, String sub, String v) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: InkWell(
            onTap: () => Navigator.of(ctx).pop(v),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: Palette.line)),
              child: Row(
                children: [
                  Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Palette.ink))),
                  Text(sub, style: const TextStyle(fontSize: 13, color: Palette.muted)),
                ],
              ),
            ),
          ),
        );
    Widget label(String t) => Padding(padding: const EdgeInsets.fromLTRB(0, 10, 0, 6), child: Text(t, style: labelStyle));
    final v = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Palette.white,
      constraints: const BoxConstraints(maxWidth: 520),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 12, 8, 4),
                child: Text('반복', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Palette.muted)),
              ),
              label('구간 반복 · 몇 단부터 몇 단까지를 여러 번'),
              for (final (i, g) in p.ranges.indexed)
                item(ctx, '${g.from}~${g.to}단 × ${_times(g.times, '회')}', act?.$1 == g ? '지금 ${act!.$2}회차' : '고치기', 'r$i'),
              Row(
                children: [
                  Expanded(child: DashedButton(label: '도안에서 고르기', onTap: () => Navigator.of(ctx).pop('addpick'))),
                  const SizedBox(width: 8),
                  Expanded(child: DashedButton(label: '단 번호 입력', onTap: () => Navigator.of(ctx).pop('add'))),
                ],
              ),
              label('전체 반복 · 차트 전체를 여러 번 (모티브 등)'),
              if (w != null)
                item(ctx, '전체 × ${_times(w.times, '개')}', '지금 ${p.rep}번째', 'whole')
              else
                DashedButton(label: '전체 반복 켜기', onTap: () => Navigator.of(ctx).pop('whole')),
              InkWell(
                onTap: () => Navigator.of(ctx).pop(),
                child: Container(
                  margin: const EdgeInsets.only(top: 8),
                  constraints: const BoxConstraints(minHeight: 52),
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(border: Border(top: BorderSide(color: Palette.line))),
                  child: const Text('닫기', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Palette.ink)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (v == null || !context.mounted) break;
    bool did;
    if (v.startsWith('r')) {
      did = await _editRange(context, p, p.ranges[int.parse(v.substring(1))], pick);
    } else if (v == 'addpick') {
      did = await _editRange(context, p, null, pick, viaPick: true);
    } else if (v == 'add') {
      did = await _editRange(context, p, null, pick);
    } else {
      did = await _editWhole(context, p);
    }
    if (did) {
      changed = true;
      Store.touch();
    }
  }
  return changed;
}
