// 글 설명 도안: 글 줄 묶기, 단이 바뀔 때 비출 줄, 파트 저장·범위, 뜨기 컨트롤러 (logic/text_lines.dart, screens/text/text_knit_controller.dart)
import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:knit_one_row/logic/progress.dart';
import 'package:knit_one_row/logic/row_card_text.dart';
import 'package:knit_one_row/logic/summary.dart';
import 'package:knit_one_row/logic/text_lines.dart';
import 'package:knit_one_row/logic/widget_view.dart';
import 'package:knit_one_row/models/models.dart';
import 'package:knit_one_row/screens/knit/knit_controller.dart';
import 'package:knit_one_row/screens/text/text_knit_controller.dart';

Project proj([List<Part> parts = const []]) => Project(id: 'x', name: '큐브벨', size: '', fileName: '', fileSize: 0, pages: 2, created: 0)..parts.addAll(parts);

/// 한 줄의 글자들: y높이(0~1)에서 왼쪽 x부터 글자마다 0.01씩
List<TextChar> line(String t, double y, {double x = 0.1, double h = 0.01}) => [
      for (var i = 0; i < t.length; i++) (box: Rect.fromLTWH(x + i * 0.01, y, 0.01, h), ch: t[i]),
    ];

const all = Rect.fromLTWH(0, 0, 1, 1);

Part textPart({int? goal, int segs = 1}) {
  final p = Part(id: 't', name: '몸판', kind: PartKind.text, pages: [for (var i = 0; i < segs; i++) i + 1])..goal = goal;
  for (final s in p.segs) {
    s.area = all;
  }
  return p;
}

void main() {
  group('글 줄 묶기', () {
    test('같은 높이 글자는 한 줄, 단 번호로 시작하면 번호를 붙인다', () {
      final ls = groupTextLines([
        ...line('1단: 겉뜨기', 0.10),
        ...line('2-3단(안면): 안뜨기', 0.13),
        ...line('4-5단을 6번 반복', 0.16),
        ...line('12 단 코줄임', 0.19),
        ...line('설명만 있는 줄', 0.22),
      ], all);
      expect(ls.length, 5);
      expect([for (final l in ls) (l.row, l.rowTo)], [(1, 1), (2, 3), (null, null), (12, 12), (null, null)]);
      expect(ls[0].top, closeTo(0.10, 1e-9));
      expect(ls[0].bot, closeTo(0.11, 1e-9));
    });

    test('글자 순서가 섞여 있어도 왼쪽부터 읽는다', () {
      final ls = groupTextLines([...line('단: 겉뜨기', 0.3, x: 0.11), ...line('7', 0.3)], all);
      expect(ls.single.row, 7);
    });

    test('영역 밖 글자와 빈칸은 뺀다', () {
      final ls = groupTextLines([...line('1단 안', 0.1), ...line('9단 밖', 0.6)], const Rect.fromLTRB(0, 0, 1, 0.5));
      expect(ls.single.row, 1);
    });

    test('탭한 높이에서 가까운 줄, 멀면 없음', () {
      final ls = groupTextLines([...line('1단', 0.1), ...line('2단', 0.2)], all);
      expect(lineNear(ls, 0.105)!.row, 1);
      expect(lineNear(ls, 0.19)!.row, 2);
      expect(lineNear(ls, 0.5), isNull);
      expect(rowAtLine(ls, 0.205), 2);
      expect(rowAtLine(ls, 0.15), isNull);
    });
  });

  group('단이 바뀔 때 비출 줄', () {
    final ls = [
      groupTextLines([...line('1단: 겉', 0.1), ...line('2-4단(겉면): 무늬', 0.2), ...line('3단: 코늘림', 0.3), ...line('3단: 다시', 0.6)], all),
    ];

    test('그 단 번호로 시작하는 줄. 묶음 줄보다 한 단짜리 줄을 먼저', () {
      final p = textPart();
      expect(lineForRow(p, 1, ls, back: false)!.top, closeTo(0.1, 1e-9));
      expect(lineForRow(p, 2, ls, back: false)!.top, closeTo(0.2, 1e-9));
      expect(lineForRow(p, 3, ls, back: false)!.top, closeTo(0.3, 1e-9));
      expect(lineForRow(p, 9, ls, back: false), isNull);
    });

    test('같은 번호가 여럿이면 앞으로 갈 때는 지금 줄 아래, 돌아갈 때는 위에서 가까운 것', () {
      final p = textPart()..line = const TextLine(seg: 0, top: 0.5, bot: 0.51);
      expect(lineForRow(p, 3, ls, back: false)!.top, closeTo(0.6, 1e-9));
      expect(lineForRow(p, 3, ls, back: true)!.top, closeTo(0.3, 1e-9));
    });

    test('그 단에서 직접 골라 둔 줄이 먼저', () {
      final p = textPart()..lineAt[1] = const TextLine(seg: 0, top: 0.8, bot: 0.81);
      expect(lineForRow(p, 1, ls, back: false)!.top, 0.8);
    });
  });

  group('글 설명 파트', () {
    test('설명 영역을 잡으면 바로 뜰 수 있고, 단 범위는 1단부터 목표 단수까지', () {
      final p = Part(id: 't', name: '몸판', kind: PartKind.text, pages: [3]);
      expect(p.status, PartStatus.setup);
      p.segs[0].area = all;
      expect(p.ready, isTrue);
      expect((p.firstRow, p.lastRow, p.totalRows), (1, 9999, null));
      p.goal = 20;
      expect((p.lastRow, p.totalRows), (20, 20));
    });

    test('저장했다 읽어도 목표 단수와 읽는 줄이 남는다', () {
      final p = textPart(goal: 12)
        ..row = 4
        ..line = const TextLine(seg: 0, top: 0.2, bot: 0.21)
        ..lineAt[4] = const TextLine(seg: 0, top: 0.2, bot: 0.21);
      final q = Part.fromJson(p.toJson());
      expect((q.kind, q.goal, q.row, q.line!.top, q.lineAt[4]!.bot), (PartKind.text, 12, 4, 0.2, 0.21));
      expect(q.segs[0].area, all);
    });

    test('처음으로 돌리면 읽는 줄도 지운다', () {
      final p = textPart(goal: 5)
        ..row = 3
        ..line = const TextLine(seg: 0, top: 0.2, bot: 0.21);
      p.resetProgress();
      expect((p.row, p.line), (1, null));
    });

    test('목표 단수를 넘기면 완료', () {
      final p = textPart(goal: 2);
      p.nextRow();
      expect(p.row, 2);
      p.nextRow();
      expect(p.done, isTrue);
    });

    test('목표 단수는 반복까지 센 총 단수: 4~5단 7번이면 도안 41단에서 53단째로 끝난다', () {
      final p = textPart(goal: 53)..ranges = [RepRange(id: 'a', from: 4, to: 5, times: 7)];
      expect((p.lastRow, p.totalRows, p.passLength), (41, 53, 53));
      p.seekKnit(34);
      expect((p.row, p.shownRow), (22, 34));
      p.seekKnit(9);
      expect((p.row, p.iterOf(p.ranges.single), p.shownRow), (5, 3, 9));
      p.seekKnit(53);
      expect((p.row, p.shownRow, p.done), (41, 53, false));
      p.nextRow();
      expect(p.done, isTrue);
    });

    test('뜨는 방식: 안 정함이면 면 없음, 평면은 반복까지 센 순서로 겉·안을 번갈아, 원통은 늘 원통', () {
      final p = textPart(goal: 53)..ranges = [RepRange(id: 'a', from: 4, to: 5, times: 7)];
      expect(p.textFace, isNull);
      p
        ..round = false
        ..firstRightSide = false;
      p.seekKnit(1);
      expect(p.textFace, '안면');
      p.seekKnit(34);
      expect(p.textFace, '겉면');
      expect(widgetView(proj([p]), p)['w_side'], '겉면');
      p.round = true;
      expect(p.textFace, '원통');
    });

    test('단 메모는 단 카드에 보이는 단(처음부터 센 단)에 뜬다. 반복 때문에 도안 단 번호가 같아도 다른 단에는 안 뜬다', () {
      final q = textPart(goal: 53)..ranges = [RepRange(id: 'a', from: 4, to: 5, times: 7)];
      q.memos.add(RowMemo(22, '메모'));
      q.seekKnit(22);
      expect((q.shownRow, q.memoHere?.text), (22, '메모'));
      q.seekKnit(34);
      expect((q.row, q.shownRow, q.memoHere), (22, 34, null));
      q.seekKnit(20);
      expect(q.memoAhead?.row, 22);
    });

    test('단 카드 글: 뜬 단·남은 단, 면을 정하면 면이 앞에, 반복이 있으면 도안 단 번호', () {
      final p = textPart(goal: 6);
      expect((cardLine(p), cardSmallLine(p)), ('첫 단 · 6단 남음', null));
      p.nextRow();
      expect(cardLine(p), '1단 뜸 · 5단 남음');
      final q = textPart(goal: 53)..ranges = [RepRange(id: 'a', from: 4, to: 5, times: 7)];
      q.seekKnit(34);
      expect((cardLine(q), cardSmallLine(q)), ('33단 뜸 · 20단 남음', '도안 22단'));
      q
        ..round = false
        ..firstRightSide = false;
      expect((cardLine(q), cardSmallLine(q)), ('겉면 · 20단 남음', '33단 뜸 · 도안 22단'));
      final n = textPart()..row = 3;
      expect(cardLine(n), '2단까지 떴습니다');
    });

    test('작품 카드는 처음부터 센 단으로', () {
      final p = textPart(goal: 53)
        ..ranges = [RepRange(id: 'a', from: 4, to: 5, times: 7)]
        ..touched = true;
      p.seekKnit(34);
      expect(summarize(proj([p])).sub, '몸판 · 34 / 53단');
      expect(widgetView(proj([p]), p)['w_row'], '34');
    });

    test('홈 카드와 위젯: 목표 단수가 없으면 단만', () {
      final p = textPart()
        ..row = 7
        ..touched = true;
      expect(summarize(proj([p])).sub, '몸판 · 7단');
      final v = widgetView(proj([p]), p);
      expect((v['w_row'], v['w_total'], v['w_side']), ('7', '단', '글 설명'));
      p.goal = 30;
      expect(summarize(proj([p])).sub, '몸판 · 7 / 30단');
    });

    test('영역을 안 잡은 파트는 영역 필요', () {
      final p = Part(id: 't', name: '몸판', kind: PartKind.text, pages: [3]);
      expect(summarize(proj([p])).badgeText, '영역 필요');
    });
  });

  group('글 도안 뜨기 컨트롤러', () {
    TextKnitController rig(Part p, List<KnitEvent> ev) {
      final c = TextKnitController(project: proj([p]), part: p, onSave: () {})
        ..open()
        ..lines = [
          groupTextLines([...line('1단: 겉', 0.1), ...line('2단: 안', 0.2), ...line('3단: 겉', 0.3)], all),
        ];
      c.events.listen(ev.add);
      return c;
    }

    test('다음 단이면 그 단 번호 줄로 형광펜이 옮겨 간다', () {
      final ev = <KnitEvent>[];
      final c = rig(textPart(goal: 3), ev);
      c.next();
      expect(c.part.row, 2);
      expect(c.part.line!.top, closeTo(0.2, 1e-9));
      expect(ev.whereType<KnitFollow>(), isNotEmpty);
    });

    test('줄을 탭하면 그 줄로 옮기고 이 단의 줄로 기억한다. 같은 줄을 다시 탭하면 끈다', () {
      final c = rig(textPart(goal: 3), []);
      c.tap(0.5, 0.305);
      expect(c.part.line!.top, closeTo(0.3, 1e-9));
      expect(c.part.lineAt[1]!.top, closeTo(0.3, 1e-9));
      c.tap(0.5, 0.302);
      expect(c.part.line, isNull);
      expect(c.part.lineAt.containsKey(1), isFalse);
    });

    test('반복 단 고르기: 단 번호로 시작하는 줄을 탭한다', () async {
      final ev = <KnitEvent>[];
      final c = rig(textPart(goal: 3), ev);
      final f = c.pickRows();
      c.tap(0.5, 0.5);
      expect([for (final e in ev) if (e is KnitMessage) e.text].single, contains('단 번호로 시작하는 줄'));
      c.tap(0.5, 0.305);
      c.tap(0.5, 0.105);
      expect(await f, (1, 3));
    });

    test('단 이동은 처음부터 센 단으로', () {
      final p = textPart(goal: 10)..ranges = [RepRange(id: 'a', from: 2, to: 3, times: 2)];
      final c = rig(p, []);
      c.goToKnit(5);
      expect((p.row, p.shownRow), (3, 5));
    });

    test('핀은 쪽 이름으로 꽂힌다', () {
      final c = rig(textPart(goal: 3), []);
      c.armPin('S');
      c.tap(0.4, 0.5);
      expect((c.part.pins['S']!.label, c.part.pins['S']!.y), ('1쪽', 0.5));
    });

    test('목표 단수까지 뜨면 알린다', () {
      final ev = <KnitEvent>[];
      final c = rig(textPart(goal: 1), ev);
      c.next();
      expect(c.part.done, isTrue);
      expect([for (final e in ev) if (e is KnitMessage) e.text], contains('목표 단수까지 떴습니다.'));
    });

    test('다른 구간의 줄로 가면 그 구간을 띄운다', () {
      final ev = <KnitEvent>[];
      final p = textPart(goal: 5, segs: 2);
      final c = TextKnitController(project: proj([p]), part: p, onSave: () {})
        ..open()
        ..lines = [
          groupTextLines(line('1단: 겉', 0.1), all),
          groupTextLines(line('2단: 안', 0.1), all),
        ];
      c.events.listen(ev.add);
      c.next();
      expect((c.seg, c.part.line!.seg), (1, 1));
      expect(ev.whereType<KnitShowSeg>().single.seg, 1);
    });
  });
}
