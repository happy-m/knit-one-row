// 저장 형식: 그대로 되읽히는지, 예전 기록을 읽을 수 있는지
import 'package:flutter_test/flutter_test.dart';
import 'package:knit_one_row/models/models.dart';

import 'helpers.dart';

void main() {
  test('파트를 저장했다 읽으면 그대로', () {
    final p = flatPart(rows: 6)
      ..ranges = [RepRange(id: 'a', from: 2, to: 3, times: 2)]
      ..whole = WholeRepeat(null)
      ..memos = [RowMemo(4, '코 줄이기')]
      ..row = 3
      ..rr = {'a': 2}
      ..touched = true
      ..pins = {'S': KnitPin(x: 0.5, y: 0.5, label: '3단 2칸', at: 1, seg: 0)};
    final q = Part.fromJson(p.toJson());
    expect(q.toJson(), p.toJson());
    expect(q.status, PartStatus.active);
  });

  test('예전 기록(쪽 하나짜리)은 구간 하나로 읽는다', () {
    final q = Part.fromJson({
      'id': 'old',
      'name': '소매',
      'kind': 'chart',
      'page': 3,
      'blocks': [
        {'xs': [0, 0.5, 1], 'ys': [0, 0.5, 1]},
      ],
      'rowStart': 5,
      'round': false,
      'row': 6,
    });
    expect(q.segs.length, 1);
    expect(q.pages, [3]);
    expect((q.firstRow, q.lastRow, q.row), (5, 6, 6));
  });

  test('작품: 최근 사용 시각이 없으면 만든 때로', () {
    final pr = Project.fromJson({'id': 'x', 'name': '큐브벨', 'pages': 23, 'created': 100});
    expect(pr.updated, 100);
    final back = Project.fromJson(pr.toJson());
    expect(back.toJson(), pr.toJson());
  });

  group('바늘 종류', () {
    test('예전 이름 줄바늘·막대바늘은 대바늘로', () {
      expect(Needle.fromJson({'kind': '줄바늘'}).kind, '대바늘');
      expect(Needle.fromJson({'kind': '막대바늘'}).kind, '대바늘');
    });
    test('지금 목록에 있는 이름은 그대로', () => expect(Needle.fromJson({'kind': '아프간바늘'}).kind, '아프간바늘'));
    test('모르는 이름은 대바늘로', () => expect(Needle.fromJson({'kind': '???'}).kind, '대바늘'));
  });

  test('작품 정보의 사진 목록', () {
    final i = ProjectInfo.fromJson({
      'gauge': {
        'photos': ['g1'],
        'after': {
          'photos': ['g2'],
        },
      },
      'memos': [
        {
          'id': 'm',
          'text': '',
          'photos': ['m1'],
        },
      ],
    });
    expect(i.photoIds, ['g1', 'g2', 'm1']);
    expect(i.hasGauge, isTrue);
  });
}
