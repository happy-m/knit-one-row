// 홈 화면 위젯(안드로이드)에 보일 글자와 위젯 버튼이 하는 일. 플랫폼과 무관한 계산만 둔다.
// 키 이름은 android/.../KnitWidgetProvider.kt가 읽는 이름과 같아야 한다
import '../models/models.dart';
import 'progress.dart';

/// 위젯 상태: 단을 올릴 수 있음 / 다 뜸 / 보여 줄 파트 없음
const widgetActive = 'active', widgetDone = 'done', widgetEmpty = 'empty';

/// 위젯이 보여 줄 글자들 (모두 문자열)
Map<String, String> widgetView(Project? project, Part? part) {
  if (project == null || part == null) {
    return {
      'w_state': widgetEmpty,
      'w_title': '뜨는 중인 작품이 없어요',
      'w_message': '앱에서 작품을 열면 여기에 지금 단이 나와요',
    };
  }
  final title = '${project.name} · ${part.name}';
  if (part.status == PartStatus.setup) {
    return {
      'w_state': widgetEmpty,
      'w_title': title,
      'w_message': '${part.isText ? '설명 영역 잡기' : '격자 맞추기'}를 마치면 여기서 단을 올릴 수 있어요',
    };
  }
  if (part.done) {
    return {'w_state': widgetDone, 'w_project': project.name, 'w_part': part.name, 'w_pct': '100'};
  }
  final rs = part.rightSideNow;
  final round = part.round ?? false;
  final side = part.isCirc ? '모티브' : part.isText ? (part.textFace ?? '글 설명') : round ? '원통' : (rs ? '겉면 · ← 왼쪽으로' : '안면 · 오른쪽으로 →');
  final face = part.isCirc ? '모티브' : part.isText ? (part.textFace ?? '글 설명') : round ? '원통' : (rs ? '겉면' : '안면');
  var pill = '';
  var sub = '';
  final ar = part.activeRange;
  if (ar != null) {
    final (g, iter) = ar;
    pill = g.times == null ? '반복 $iter회째' : '반복 $iter/${g.times}회';
    sub = '${g.from}~${g.to}단 반복 · $face';
  } else if (part.whole != null) {
    final t = part.whole!.times;
    pill = t == null ? '전체 ${part.rep}회째' : '전체 ${part.rep}/$t회';
    sub = '${part.isText ? '설명' : '차트'} 전체 반복 · $face';
  }
  return {
    'w_state': widgetActive,
    'w_project': project.name,
    'w_part': part.name,
    'w_row': '${part.shownRow}',
    'w_total': part.totalRows == null ? '단' : '/ ${part.totalRows}단',
    'w_side': side,
    'w_pill': pill,
    'w_sub': sub,
    'w_pct': '${(part.progressFrac * 100).round()}',
  };
}

/// 위젯 버튼: 'next'는 다음 단, 'prev'는 이전 단. 바뀌었으면 true
bool widgetStep(Part part, String action) {
  if (part.status != PartStatus.ready && part.status != PartStatus.active) return false;
  switch (action) {
    case 'next':
      if (part.done) return false;
      part.nextRow();
      part.touched = true;
      return true;
    case 'prev':
      final moved = part.prevRow();
      if (moved) part.touched = true;
      return moved;
  }
  return false;
}
