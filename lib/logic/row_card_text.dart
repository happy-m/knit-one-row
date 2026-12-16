// 단 카드에 쓰는 글 (글 설명·모티브 도안): 몇 단 떴고 몇 단 남았는지, 지금 면, 도안 단 번호. 화면(위젯)을 모른다
import '../models/models.dart';
import 'progress.dart';

/// 글 도안의 단 카드 한 줄: 몇 단까지 떴는지와 남은 단. 목표 단수가 있으면 카드 폭에 맞게 짧게 쓴다
/// 뜨는 방식을 정했으면 면이 앞에 오고 뜬 단 수는 아래 작은 줄로 내려간다 ('겉면 · 20단 남음')
String cardLine(Part p) {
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
String? cardSmallLine(Part p) {
  final bits = <String>[
    if (p.textFace != null && p.totalRows != null) p.shownRow > 1 ? '${p.shownRow - 1}단 뜸' : '첫 단',
    if (p.hasReps) '도안 ${p.row}단',
  ];
  return bits.isEmpty ? null : bits.join(' · ');
}
