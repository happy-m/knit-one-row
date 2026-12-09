// 반복 안내 문구: 단 카드 아래 반복 띠, '다음 단'을 눌렀을 때 알릴 말
import '../models/models.dart';
import 'progress.dart';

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
