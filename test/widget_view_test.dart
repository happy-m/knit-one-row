// 홈 화면 위젯에 보일 글자와 위젯 버튼 (logic/widget_view.dart)
import 'package:flutter_test/flutter_test.dart';
import 'package:knit_one_row/logic/widget_view.dart';
import 'package:knit_one_row/models/models.dart';

import 'helpers.dart';

Project proj() => Project(id: 'x', name: '큐브벨', size: '', fileName: '', fileSize: 0, pages: 23, created: 0);

void main() {
  test('작품이 없으면 안내', () {
    final v = widgetView(null, null);
    expect(v['w_state'], widgetEmpty);
    expect(v['w_title'], '뜨는 중인 작품이 없어요');
  });

  test('격자를 안 맞춘 파트는 안내만', () {
    final v = widgetView(proj(), Part(id: 'a', name: '뒷판', kind: PartKind.chart, pages: [8]));
    expect(v['w_state'], widgetEmpty);
    expect(v['w_title'], '큐브벨 · 뒷판');
  });

  test('뜨는 중: 단, 전체 단, 겉면·읽는 방향, 진행률', () {
    final p = flatPart(rows: 59)..row = 13;
    final v = widgetView(proj(), p);
    expect(v['w_state'], widgetActive);
    expect((v['w_row'], v['w_total'], v['w_pill']), ('13', '/ 59단', ''));
    expect(v['w_side'], '겉면 · ← 왼쪽으로');
    expect(v['w_pct'], '20');
  });

  test('반복 구간 안: 회차 배지와 구간 설명', () {
    final p = flatPart(rows: 10)..ranges = [RepRange(id: 'a', from: 3, to: 5, times: 3)];
    for (var i = 0; i < 5; i++) {
      widgetStep(p, 'next'); // 2,3,4,5,3
    }
    final v = widgetView(proj(), p);
    expect(v['w_pill'], '반복 2/3회');
    expect(v['w_sub'], startsWith('3~5단 반복'));
  });

  test('다 뜬 파트', () {
    final p = flatPart(rows: 2)..done = true;
    expect(widgetView(proj(), p)['w_state'], widgetDone);
  });

  test('위젯 버튼: 다음 단, 이전 단, 끝에서는 다 뜸', () {
    final p = flatPart(rows: 2);
    expect(widgetStep(p, 'next'), isTrue);
    expect(p.row, 2);
    expect(widgetStep(p, 'prev'), isTrue);
    expect(p.row, 1);
    expect(widgetStep(p, 'prev'), isFalse);
    widgetStep(p, 'next');
    widgetStep(p, 'next');
    expect(p.done, isTrue);
    expect(widgetStep(p, 'next'), isFalse);
  });

  test('격자를 안 맞춘 파트는 버튼이 아무 일도 안 함', () {
    final p = Part(id: 'a', name: '뒷판', kind: PartKind.chart, pages: [8]);
    expect(widgetStep(p, 'next'), isFalse);
  });
}
