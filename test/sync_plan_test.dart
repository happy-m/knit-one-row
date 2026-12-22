import 'package:flutter_test/flutter_test.dart';
import 'package:knit_one_row/data/sync_plan.dart';

RemoteRow row(String id, {bool deleted = false, Map<String, Object?>? data}) =>
    RemoteRow(id: id, data: data ?? {'id': id}, deleted: deleted, updatedAt: '2026-12-22T00:00:00Z');

void main() {
  test('지문은 같은 글이면 같고, 다르면 다르다', () {
    expect(fingerprint('{"a":1}'), fingerprint('{"a":1}'));
    expect(fingerprint('{"a":1}'), isNot(fingerprint('{"a":2}')));
    expect(fingerprint('뜨개'), hasLength(8));
  });

  test('올린 뒤 바뀐 작품만 올린다', () {
    final local = {'a': 'A1', 'b': 'B1', 'c': 'C1'};
    final pushed = {'a': fingerprint('A1'), 'b': fingerprint('B0')};
    expect(planPush(local, pushed), ['b', 'c']);
  });

  test('서버 작품은 넣고, 기기에서 안 고친 작품은 서버 것으로 바꾼다', () {
    final plan = planPull([row('new'), row('a', data: {'id': 'a', 'v': 2})], {'a': 'A1'}, {'a': fingerprint('A1')});
    expect(plan.put.map((j) => j['id']), ['new', 'a']);
    expect(plan.remove, isEmpty);
  });

  test('기기에서 고치고 아직 안 올린 작품은 기기 것을 지킨다', () {
    final plan = planPull([row('a'), row('b', deleted: true)], {'a': 'A2', 'b': 'B2'}, {'a': fingerprint('A1'), 'b': fingerprint('B1')});
    expect(plan.put, isEmpty);
    expect(plan.remove, isEmpty);
  });

  test('서버에서 지운 작품은 기기에서도 지운다 (없으면 그냥 넘어간다)', () {
    final plan = planPull([row('a', deleted: true), row('x', deleted: true)], {'a': 'A1'}, {'a': fingerprint('A1')});
    expect(plan.remove, ['a']);
    expect(plan.put, isEmpty);
  });
}
