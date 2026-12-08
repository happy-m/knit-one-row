// 단 이동·반복·진행률 (logic/progress.dart)
import 'package:flutter_test/flutter_test.dart';
import 'package:knit_one_row/logic/progress.dart';
import 'package:knit_one_row/models/models.dart';

import 'helpers.dart';

List<int> steps(Part p, int n) => walk(p, n, (p) => p.nextRow());

void main() {
  group('다음 단', () {
    test('1단부터 끝 단까지 가고 끝나면 다 뜬 것으로', () {
      final p = flatPart(rows: 3);
      expect(p.row, 1);
      expect(p.nextRow(), StepResult.next);
      expect(p.nextRow(), StepResult.next);
      expect(p.row, 3);
      expect(p.nextRow(), StepResult.finished);
      expect(p.done, isTrue);
      expect(p.nextRow(), StepResult.finished);
    });

    test('표시한 칸은 단을 옮기면 지워진다', () {
      final p = flatPart()..mark = 3;
      p.nextRow();
      expect(p.mark, isNull);
    });
  });

  group('구간 반복', () {
    test('3~5단 2회: 5단 다음에 3단으로 돌아갔다가 6단으로', () {
      final p = flatPart(rows: 8)..ranges = [RepRange(id: 'a', from: 3, to: 5, times: 2)];
      expect(steps(p, 7), [2, 3, 4, 5, 3, 4, 5]);
      expect(p.activeRange?.$2, 2);
      expect(steps(p, 1), [6]);
    });

    test('이전 단으로 반복 회차도 되돌린다', () {
      final p = flatPart(rows: 8)..ranges = [RepRange(id: 'a', from: 3, to: 5, times: 2)];
      steps(p, 5); // 2,3,4,5,3 → 2회차 3단
      expect(p.activeRange?.$2, 2);
      expect(p.prevRow(), isTrue);
      expect(p.row, 5);
      expect(p.activeRange?.$2, 1);
    });

    test('구간을 지나 되돌아 들어가면 마지막 회차', () {
      final p = flatPart(rows: 8)..ranges = [RepRange(id: 'a', from: 3, to: 5, times: 2)];
      steps(p, 8); // ... 6단
      expect(p.row, 6);
      p.prevRow();
      expect(p.row, 5);
      expect(p.activeRange?.$2, 2);
    });

    test('횟수 미정 구간은 끝낼 때까지 돈다', () {
      final p = flatPart(rows: 6)..ranges = [RepRange(id: 'a', from: 2, to: 3)];
      expect(steps(p, 6), [2, 3, 2, 3, 2, 3]);
      expect(p.endRange(p.ranges.first), StepResult.next);
      expect(p.row, 4);
    });

    test('뜬 순번은 반복한 단도 센다', () {
      final p = flatPart(rows: 8)..ranges = [RepRange(id: 'a', from: 3, to: 5, times: 2)];
      steps(p, 8);
      expect(p.row, 6);
      expect(p.knitIndex, 8); // 1,2,3,4,5,3,4,5,6 → 0부터 8
    });
  });

  group('전체 반복', () {
    test('끝 단 다음에 1단으로, 정한 횟수를 다 뜨면 끝', () {
      final p = flatPart(rows: 2)..whole = WholeRepeat(2);
      expect(p.nextRow(), StepResult.next);
      expect(p.nextRow(), StepResult.repeat);
      expect((p.row, p.rep), (1, 2));
      p.nextRow();
      expect(p.nextRow(), StepResult.finished);
    });

    test('이전 단으로 앞 반복의 끝 단으로', () {
      final p = flatPart(rows: 2)..whole = WholeRepeat(2);
      steps(p, 2);
      expect(p.prevRow(), isTrue);
      expect((p.row, p.rep), (2, 1));
    });
  });

  test('진행률', () {
    final p = flatPart(rows: 10);
    expect(p.progressFrac, 0);
    steps(p, 5);
    expect(p.progressFrac, closeTo(0.5, 1e-9));
    p.done = true;
    expect(p.progressFrac, 1);
  });

  test('겉면·안면은 실제로 뜬 순서를 따른다', () {
    final p = flatPart(rows: 6)..ranges = [RepRange(id: 'a', from: 2, to: 3, times: 2)];
    expect(p.rightSideNow, isTrue); // 1단
    steps(p, 3); // 2,3,2 → 순번 3
    expect(p.row, 2);
    expect(p.rightSideNow, isFalse);
    expect(p.isRightSide(2), isFalse);
  });

  test('원통뜨기는 늘 겉면', () {
    final p = flatPart()..round = true;
    p.nextRow();
    expect(p.rightSideNow, isTrue);
  });

  group('반복 구간 검사', () {
    final p = flatPart(rows: 10)..ranges = [RepRange(id: 'a', from: 3, to: 5, times: 2)];
    test('겹치면 안내', () => expect(p.rangeProblem(4, 6, null), contains('겹칩니다')));
    test('자기 자신은 겹침이 아님', () => expect(p.rangeProblem(3, 6, 'a'), isNull));
    test('범위 밖', () => expect(p.rangeProblem(0, 2, null), isNotNull));
    test('차트 전체는 전체 반복으로', () => expect(p.rangeProblem(1, 10, null), contains('전체 반복')));
  });

  test('단 이동은 범위 안으로', () {
    final p = flatPart(rows: 10)..done = true;
    p.jumpTo(99);
    expect(p.row, 10);
    expect(p.done, isFalse);
  });
}
