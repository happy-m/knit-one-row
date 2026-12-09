import 'package:flutter_test/flutter_test.dart';
import 'package:knit_one_row/logic/progress.dart';
import 'package:knit_one_row/logic/chart/row_guide.dart';
import 'package:knit_one_row/models/models.dart';

import 'helpers.dart';

/// 아래에서 위로 센 단별 뜨는 칸으로 파트를 만든다 (lines[0] = 1단)
Part chart(List<List<(int, int)>> lines, {int cols = 20}) {
  final p = flatPart(rows: lines.length);
  p.segs[0]
    ..blocks = [block(lines.length, cols: cols)]
    ..cells = lines.reversed.toList();
  return p;
}

void main() {
  // 1단 20코 → 2·3단 되돌아뜨기 → 4·5단 20코 → 6단 양쪽 1코씩 줄임
  List<List<(int, int)>> lines() => [
        [(0, 19)],
        [(5, 14)],
        [(4, 16)],
        [(0, 19)],
        [(0, 19)],
        [(1, 18)],
      ];

  test('되돌아뜨기 구간: 확 줄었다가 다시 돌아오는 단들', () {
    expect(chart(lines()).shortRows, {2: 4, 3: 4});
  });

  test('코 안내 한 줄', () {
    final p = chart(lines());
    String? at(int r) => (p..row = r).rowGuide?.text;
    expect(at(2), '이 단은 10코만 떠요');
    expect((p..row = 2).rowGuide!.kind, GuideKind.now);
    expect(at(3), '이 단은 13코만 떠요');
    // 줄이는 기호는 5단에 있고 6단부터 좁아진다: 5단에서 줄인다
    expect(at(4), '다음 단 양쪽 1코씩 줄임');
    expect((p..row = 4).rowGuide!.kind, GuideKind.info);
    expect(at(5), '양쪽 1코씩 줄임');
    expect((p..row = 5).rowGuide!.kind, GuideKind.now);
    expect(at(6), isNull);
    expect(at(1), '다음 단은 10코만 떠요');
  });

  test('한쪽만 줄여도 위치 없이 코 수만 (줄이는 단 = 다음 단이 좁아지는 단)', () {
    final p = chart([
      [(0, 9)],
      [(0, 8)],
    ], cols: 10)
      ..row = 1;
    expect(p.rowGuide!.text, '1코 줄임');
  });

  test('뒤집는 곳: 차트에 되돌아뜨기 기호가 있을 때만', () {
    final p = chart(lines())..row = 2;
    expect(p.turnsIn(p.segs[0]), isEmpty);
    p.segs[0].shortMarks = true;
    final t = p.turnsIn(p.segs[0]);
    expect(t.length, 1);
    expect(t.single.$2, !p.readsFromRight(2));
    expect((p..row = 4).turnsIn(p.segs[0]), isEmpty);
  });

  test('두 조각이면 조각별 코 수 (뜨는 순서대로)', () {
    final p = chart([
      [(0, 3), (6, 9)],
      [(0, 3), (6, 8)],
      [(0, 3), (6, 8)],
    ], cols: 10);
    final t = p.piecesText(3)!;
    expect(t, p.readsFromRight(3) ? '3코 · 4코' : '4코 · 3코');
    expect((p..row = 3).rowGuide!.text, t);
  });

  test('다음 단: 구간 반복 끝이면 처음 단으로', () {
    final p = chart(lines());
    p.row = 3;
    expect(p.nextRowNo, 4);
    p.ranges.add(RepRange(id: 'a', from: 2, to: 3, times: 2));
    expect(p.nextRowNo, 2);
  });

  test('늘림은 넓어진 그 단에서', () {
    final p = chart([
      [(1, 8)],
      [(0, 9)],
    ], cols: 10);
    expect((p..row = 1).rowGuide!.text, '다음 단 양쪽 1코씩 늘림');
    expect((p..row = 2).rowGuide!.text, '양쪽 1코씩 늘림');
  });

  test('양 끝이 다르게 바뀌면 합친 코 수', () {
    // 왼쪽 1코, 오른쪽 2코 줄임
    final p = chart([
      [(0, 9)],
      [(1, 7)],
    ], cols: 10);
    expect((p..row = 1).rowGuide!.text, '3코 줄임');
  });

  test('양쪽 2코씩 줄임', () {
    final p = chart([
      [(0, 9)],
      [(2, 7)],
    ], cols: 10);
    expect((p..row = 1).rowGuide!.text, '양쪽 2코씩 줄임');
  });
}
