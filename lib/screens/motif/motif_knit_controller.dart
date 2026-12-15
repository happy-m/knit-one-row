// 모티브·원형 차트 뜨기 화면의 컨트롤러: 고리 하나가 한 단. 다음 단·이전 단·단 이동·반복·메모·핀은 기호 차트와 같고(KnitController),
// 도안 탭만 다르다 (핀 꽂기, 반복 단 고르기). 화면(위젯)을 모른다
import '../../models/models.dart';
import '../knit/knit_controller.dart';

class MotifKnitController extends KnitController {
  MotifKnitController({required super.project, required super.part, super.onSave});

  Ring? get ring => part.segs.first.ring;

  @override
  void open() {
    project.lastPartId = part.id;
    seg = 0;
  }

  @override
  void settle({bool note = false}) => emit(const KnitFollow());

  @override
  void showSeg(int i) {}

  @override
  void maybeAskPieces() {}

  @override
  Future<void> loadCells() async {}

  @override
  void next() {
    final was = part.done;
    super.next();
    if (!was && part.done) emit(const KnitMessage('마지막 단까지 떴습니다.'));
  }

  /// 차트를 탭했을 때 (x, y: 쪽 기준 0~1)
  @override
  void tap(double x, double y) {
    final p = part;
    final row = ring?.rowAt(x, y);
    if (picking != null) {
      if (row == null) {
        return emit(const KnitMessage('단 고리 안쪽을 탭해 주세요. 안 되면 취소하고 번호로 입력하세요.'));
      }
      final f = pickFrom;
      if (f == null) {
        pickFrom = row;
        notifyListeners();
      } else {
        endPick((f < row ? f : row, f < row ? row : f));
      }
      return;
    }
    final k = arming;
    if (k != null) {
      final where = row == null ? '${s.page}쪽' : '$row단';
      arming = null;
      p.pins[k] = KnitPin(x: x, y: y, label: where, at: DateTime.now().millisecondsSinceEpoch, seg: 0);
      notifyListeners();
      save();
      emit(KnitMessage('${pinKinds[k]} 핀을 꽂았습니다 · $where'));
    }
  }

  @override
  void longPress(double x, double y) => tap(x, y);
}
