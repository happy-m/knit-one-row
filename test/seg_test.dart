// 여러 쪽에 걸친 파트와 격자 위치 (models/seg.dart, part.dart)
import 'package:flutter_test/flutter_test.dart';
import 'package:knit_one_row/models/models.dart';

import 'helpers.dart';

Part twoPages() {
  final p = Part(id: 'p', name: '앞판', kind: PartKind.chart, pages: [8, 9])..round = false;
  p.segs[0]
    ..blocks = [block(59)]
    ..rowStart = 1;
  p.segs[1]
    ..blocks = [block(9)]
    ..rowStart = 60;
  return p;
}

void main() {
  test('여러 쪽: 단 범위와 쪽 찾기', () {
    final p = twoPages();
    expect((p.firstRow, p.lastRow, p.rows), (1, 68, 68));
    expect(p.pagesLabel, '8·9쪽');
    expect(p.segIndexFor(59), 0);
    expect(p.segIndexFor(60), 1);
    expect(p.segIndexFor(200), 1); // 범위 밖은 가까운 쪽
  });

  test('격자가 덜 잡힌 쪽이 있으면 준비 안 됨', () {
    final p = Part(id: 'p', name: 'x', kind: PartKind.chart, pages: [1, 2])..round = false;
    p.segs[0].blocks = [block(5)];
    expect(p.hasGrid, isFalse);
    expect(p.status, PartStatus.setup);
  });

  group('단 위치', () {
    final s = Seg(1)..blocks = [block(4)];
    test('1단은 맨 아래 칸', () => expect(s.bandOf(1), (0.75, 1.0)));
    test('맨 위 단', () => expect(s.bandOf(4), (0.0, 0.25)));
    test('범위 밖은 가까운 단', () => expect(s.bandOf(9), (0.0, 0.25)));
    test('y로 단 찾기', () => expect(s.rowAtY(0.3), 3));
  });

  test('떨어진 덩어리 두 개는 아래부터 이어서 센다', () {
    final s = Seg(1)..blocks = [block(2, top: 0, bottom: 0.2), block(3, top: 0.5, bottom: 0.8)];
    expect(s.rows, 5);
    expect(s.bandOf(1).$2, closeTo(0.8, 1e-9));
    expect(s.bandOf(5).$1, 0.0); // 맨 위 단은 위 덩어리 맨 위
    expect(s.bandOf(3).$1, closeTo(0.5, 1e-9)); // 아래 덩어리 맨 위 단
  });

  test('코 번호: 오른쪽에서 시작', () {
    final s = Seg(1)..blocks = [block(2, cols: 4)];
    expect(s.colAtX(0.95), 1);
    expect(s.colAtX(0.05), 4);
    s.rtl = false;
    expect(s.colAtX(0.05), 1);
    expect(s.colSpan(2), (0.25, 0.5));
  });
}
