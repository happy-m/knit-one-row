// 글 설명 도안 뜨기 화면의 컨트롤러: 단은 숫자로 세고, 읽는 줄에 형광펜 띠를 둔다 (웹앱 views/knit/text.js).
// 다음 단·이전 단·단 이동·반복·메모·핀은 기호 차트와 같고(KnitController), 도안 탭과 단이 바뀐 뒤 줄 옮기기만 다르다.
// 화면(위젯)을 모른다
import '../../data/docs.dart';
import '../../logic/progress.dart';
import '../../logic/text_lines.dart';
import '../../models/models.dart';
import '../knit/knit_controller.dart';

class TextKnitController extends KnitController {
  TextKnitController({required super.project, required super.part, super.onSave});

  /// 구간마다 읽은 글 줄들. 아직 못 읽었으면 null
  List<List<TextLineBox>>? lines;

  /// 지난번 단 (단 번호가 줄었는지 보고, 같은 번호 줄이 여럿이면 위·아래 어느 쪽을 고를지 정한다)
  int _lastRow = 1;

  @override
  void open() {
    project.lastPartId = part.id;
    final l = part.line;
    seg = l == null ? 0 : l.seg.clamp(0, part.segs.length - 1);
    _lastRow = part.row;
  }

  /// 쪽의 글자를 읽어 줄을 모은다. 읽는 줄이 아직 없으면 지금 단의 줄을 찾아 둔다
  Future<void> loadLines() async {
    try {
      final doc = await project.openDoc();
      lines = [
        for (final sg in part.segs)
          sg.area == null ? const <TextLineBox>[] : await readTextLines(doc.pages[sg.page - 1], sg.area!),
      ];
    } catch (_) {
      lines = [for (final _ in part.segs) const <TextLineBox>[]];
    }
    if (part.line == null) {
      settle();
    } else {
      notifyListeners();
    }
  }

  /// 처음 열 때 확대할 기준이 되는 보통 줄 높이 (쪽 기준). 모르면 null
  double? get lineHeight => typicalLineHeight(lines?[seg] ?? const []);

  /// 처음부터 n번째 단(반복 포함)으로 옮긴다
  void goToKnit(int n) {
    part
      ..seekKnit(n)
      ..touched = true;
    notifyListeners();
    settle();
    save();
    emit(KnitMessage('$n단으로 이동했습니다'));
  }

  @override
  void next() {
    final was = part.done;
    super.next();
    if (!was && part.done) emit(const KnitMessage('목표 단수까지 떴습니다.'));
  }

  /// 단이 바뀐 뒤: 그 단의 줄로 형광펜을 옮기고, 그 줄이 보이게 한다
  @override
  void settle({bool note = false}) {
    final back = part.row < _lastRow;
    _lastRow = part.row;
    final all = lines;
    if (all != null && !part.done) {
      final l = lineForRow(part, part.row, all, back: back);
      final cur = part.line;
      if (l != null && (cur == null || !cur.same(l))) {
        part.line = l;
        save();
      }
    }
    final want = part.line?.seg ?? seg;
    if (want != seg) {
      seg = want;
      notifyListeners();
      emit(KnitShowSeg(want));
    } else {
      emit(const KnitFollow());
    }
  }

  @override
  void showSeg(int i) {
    if (i == seg) return;
    seg = i;
    notifyListeners();
    emit(KnitShowSeg(i));
  }

  /// 글 도안은 나뉜 조각을 묻지 않는다
  @override
  void maybeAskPieces() {}

  @override
  Future<void> loadCells() async {}

  /// 도안을 탭했을 때 (x, y: 쪽 기준 0~1)
  @override
  void tap(double x, double y) {
    final p = part;
    final ls = lines?[seg] ?? const <TextLineBox>[];
    if (picking != null) {
      // "5단: …"처럼 단 번호로 시작하는 줄을 탭하면 그 번호를 고른다
      final r = rowAtLine(ls, y);
      if (r == null) {
        return emit(const KnitMessage("단 번호로 시작하는 줄(예: '5단: …')을 탭해 주세요. 안 되면 취소하고 번호로 입력하세요."));
      }
      final f = pickFrom;
      if (f == null) {
        pickFrom = r;
        notifyListeners();
      } else {
        endPick((f < r ? f : r, f < r ? r : f));
      }
      return;
    }
    final k = arming;
    if (k != null) {
      final where = '${s.page}쪽';
      arming = null;
      p.pins[k] = KnitPin(x: x, y: y, label: where, at: DateTime.now().millisecondsSinceEpoch, seg: seg);
      notifyListeners();
      save();
      emit(KnitMessage('${pinKinds[k]} 핀을 꽂았습니다 · $where'));
      return;
    }
    if (p.done) return;
    // 가장 가까운 글 줄로. 줄이 없는 곳(그림 등)이면 탭한 높이에 얇은 띠
    final hit = lineNear(ls, y);
    final l = TextLine(seg: seg, top: hit?.top ?? y - 0.008, bot: hit?.bot ?? y + 0.008);
    final off = p.line?.same(l) ?? false;
    p.line = off ? null : l;
    // 이 단에서 읽는 줄로 기억한다 (반복으로 이 단에 다시 오면 이 줄로)
    if (off) {
      p.lineAt.remove(p.row);
    } else {
      p.lineAt[p.row] = l;
    }
    notifyListeners();
    save();
  }

  /// 길게 눌러도 탭과 같다 (글 도안에는 칸이 없다)
  @override
  void longPress(double x, double y) => tap(x, y);
}
