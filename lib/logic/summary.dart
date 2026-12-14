// 홈 화면 작품 카드에 보여 줄 것: 표지 배지, 한 줄 설명, 진행률, 이어 뜰 파트, 언제 떴는지
import '../models/models.dart';
import 'progress.dart';

/// 표지 위 배지 종류
enum CardBadge { notStarted, needsGrid, row, done }

class ProjectSummary {
  const ProjectSummary({required this.badge, required this.badgeText, required this.sub, required this.pct, required this.resume, required this.when});

  final CardBadge badge;
  final String badgeText;

  /// 이름 아래 한 줄 (지금 파트와 단, 사이즈)
  final String sub;

  /// 지금 파트 진행률 0~1
  final double pct;

  /// '이어 뜨기'로 바로 열 파트. 없으면(격자 필요·완료·파트 없음) null
  final Part? resume;

  /// '오늘 뜸', '3일 전 뜸', '11월 27일 만듦' 등
  final String when;
}

/// 오늘·어제·N일 전·M월 D일 (날짜 기준)
String ago(DateTime t, DateTime now) {
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(t.year, t.month, t.day)).inDays;
  if (days <= 0) return '오늘';
  if (days == 1) return '어제';
  if (days < 7) return '$days일 전';
  return '${t.month}월 ${t.day}일';
}

ProjectSummary summarize(Project p, {DateTime? now}) {
  final t = now ?? DateTime.now();
  final cur = p.currentPart;
  var badge = CardBadge.notStarted;
  var badgeText = '시작 전';
  var sub = '파트를 추가하세요';
  var pct = 0.0;
  Part? resume;
  if (cur != null) {
    switch (cur.status) {
      case PartStatus.setup:
        badge = CardBadge.needsGrid;
        badgeText = cur.isText ? '영역 필요' : '격자 필요';
        sub = '${cur.name} · ${cur.isText ? '설명 영역 잡기' : '격자 맞추기'}가 남았어요';
      case PartStatus.done:
        badge = CardBadge.done;
        badgeText = '완료';
        sub = '${cur.name} · 다 떴어요';
        pct = 1;
      case PartStatus.ready || PartStatus.active:
        if (cur.touched) {
          badge = CardBadge.row;
          badgeText = '${cur.shownRow}단';
        }
        sub = cur.totalRows == null ? '${cur.name} · ${cur.shownRow}단' : '${cur.name} · ${cur.shownRow} / ${cur.totalRows}단';
        pct = cur.progressFrac;
        resume = cur;
    }
  }
  if (p.size.isNotEmpty) sub += ' · ${p.size}';
  final knitted = p.parts.any((x) => x.touched);
  final when = knitted
      ? '${ago(DateTime.fromMillisecondsSinceEpoch(p.updated), t)} 뜸'
      : '${ago(DateTime.fromMillisecondsSinceEpoch(p.created), t)} 만듦';
  return ProjectSummary(badge: badge, badgeText: badgeText, sub: sub, pct: pct, resume: resume, when: when);
}
