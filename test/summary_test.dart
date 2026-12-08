// 홈 화면 작품 카드에 보일 것 (logic/summary.dart)
import 'package:flutter_test/flutter_test.dart';
import 'package:knit_one_row/logic/summary.dart';
import 'package:knit_one_row/models/models.dart';

import 'helpers.dart';

final now = DateTime(2026, 12, 8, 21);
int at(int y, int m, int d, [int h = 12]) => DateTime(y, m, d, h).millisecondsSinceEpoch;

Project proj({List<Part> parts = const [], String size = ''}) => Project(id: 'x', name: '큐브벨', size: size, fileName: '', fileSize: 0, pages: 23, created: at(2026, 11, 27))
  ..updated = at(2026, 12, 8, 9)
  ..parts.addAll(parts);

void main() {
  group('언제', () {
    test('오늘·어제·며칠 전·날짜', () {
      expect(ago(DateTime(2026, 12, 8, 0, 5), now), '오늘');
      expect(ago(DateTime(2026, 12, 7, 23), now), '어제');
      expect(ago(DateTime(2026, 12, 3), now), '5일 전');
      expect(ago(DateTime(2026, 11, 27), now), '11월 27일');
    });
  });

  test('파트가 없으면 시작 전, 이어 뜰 것 없음', () {
    final s = summarize(proj(), now: now);
    expect((s.badge, s.badgeText, s.sub, s.resume), (CardBadge.notStarted, '시작 전', '파트를 추가하세요', null));
    expect(s.when, '11월 27일 만듦');
  });

  test('격자를 아직 안 맞춘 파트', () {
    final part = Part(id: 'a', name: '뒷판', kind: PartKind.chart, pages: [8]);
    final s = summarize(proj(parts: [part]), now: now);
    expect((s.badge, s.badgeText, s.resume), (CardBadge.needsGrid, '격자 필요', null));
    expect(s.sub, contains('격자 맞추기'));
  });

  test('격자는 맞췄지만 아직 안 뜸: 배지는 시작 전, 이어 뜨기는 됨', () {
    final part = flatPart(rows: 59);
    final s = summarize(proj(parts: [part]), now: now);
    expect(s.badge, CardBadge.notStarted);
    expect(s.resume, part);
    expect(s.sub, '뒷판 · 1 / 59단');
  });

  test('뜨는 중: 지금 단 배지와 진행률, 언제 떴는지', () {
    final part = flatPart(rows: 10)
      ..row = 6
      ..touched = true;
    final s = summarize(proj(parts: [part], size: 'M'), now: now);
    expect((s.badge, s.badgeText), (CardBadge.row, '6단'));
    expect(s.sub, '뒷판 · 6 / 10단 · M');
    expect(s.pct, closeTo(0.5, 1e-9));
    expect(s.when, '오늘 뜸');
  });

  test('다 뜬 작품: 완료, 이어 뜨기 없음', () {
    final part = flatPart(rows: 10)
      ..done = true
      ..touched = true;
    final s = summarize(proj(parts: [part]), now: now);
    expect((s.badge, s.badgeText, s.pct, s.resume), (CardBadge.done, '완료', 1.0, null));
  });

  test('마지막에 뜬 파트가 끝났으면 다음 안 끝난 파트로', () {
    final a = flatPart(rows: 10)
      ..done = true
      ..touched = true;
    final b = Part(id: 'p2', name: '앞판', kind: PartKind.chart, pages: [9])
      ..round = false;
    b.segs[0].blocks = [block(5)];
    final pr = proj(parts: [a, b])..lastPartId = a.id;
    final s = summarize(pr, now: now);
    expect(s.resume, b);
    expect(s.sub, startsWith('앞판'));
  });
}
