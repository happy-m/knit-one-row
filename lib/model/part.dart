// 파트: 도안의 한 부분(뒷판, 소매…)과 그 격자·진행·반복·메모·핀
import 'dart:ui' show Rect;

import 'calib.dart';
import 'gridfind.dart';
import 'progress.dart';

/// 파트의 상태: 격자 맞추기 전, 시작 전, 뜨는 중, 완료
enum PartStatus { setup, ready, active, done }

enum PartKind { chart, circ, text }

/// 구간 반복: from~to단을 times번 (null이면 횟수 미정)
class RepRange {
  RepRange({required this.id, required this.from, required this.to, this.times});

  final String id;
  int from, to;
  int? times;
}

/// 전체 반복: 차트 전체를 times번 (null이면 횟수 미정)
class WholeRepeat {
  WholeRepeat(this.times);

  int? times;
}

/// 도안 핀: S(오늘 시작한 곳), E(여기까지 뜸), M1·M2(자유 표시)
const pinKinds = {'S': 'Start', 'E': 'End', 'M1': 'Marker 1', 'M2': 'Marker 2'};

class KnitPin {
  KnitPin({required this.x, required this.y, required this.label, required this.at});

  /// 꽂은 자리 (쪽 기준 0~1)
  final double x, y;

  /// "7단 12번 칸"
  final String label;
  final int at;

  /// 짧게: "7단 12칸"
  String get where => label.replaceAll('번 칸', '칸');

  Map<String, Object?> toJson() => {'x': x, 'y': y, 'label': label, 'at': at};
  static KnitPin fromJson(Map j) => KnitPin(
        x: (j['x'] as num).toDouble(),
        y: (j['y'] as num).toDouble(),
        label: '${j['label'] ?? ''}',
        at: (j['at'] as num?)?.toInt() ?? 0,
      );
}

/// 단 메모 (웹앱의 part.memos)
class RowMemo {
  RowMemo(this.row, this.text);

  int row;
  String text;
}

class Part {
  Part({required this.id, required this.name, required this.kind, required this.page});

  final String id;
  String name;
  PartKind kind;

  /// 차트가 있는 쪽 (1부터)
  int page;

  /// 사용자가 잡은 차트 영역 (쪽 기준 0~1)
  Rect? area;

  /// 격자 덩어리들, 위에서 아래로 (선 위치는 쪽 기준 0~1). 위아래로 떨어진 차트를 한 파트로 묶으면 여러 개
  List<GridBlock>? blocks;

  /// 단 메모, 단 번호 순
  List<RowMemo> memos = [];

  RowMemo? memoAt(int r) {
    for (final m in memos) {
      if (m.row == r) return m;
    }
    return null;
  }

  /// 이 단 다음으로 메모가 있는 단
  RowMemo? nextMemo(int r) {
    RowMemo? best;
    for (final m in memos) {
      if (m.row > r && (best == null || m.row < best.row)) best = m;
    }
    return best;
  }

  /// 직접 맞추기에서 찍은 기준점 (단: 세로, 코: 가로). 자동으로 맞췄으면 null
  Pair? calRows, calCols;

  /// 맨 아래 단 번호, 코 번호가 시작하는 값과 방향
  int rowStart = 1;
  int colStart = 1;
  bool rtl = true;

  /// 뜨는 방식: 원통인지, 평면이면 첫 단이 겉면인지. null이면 아직 안 정함
  bool? round;
  bool firstRightSide = true;

  /// 진행
  int row = 1;
  bool done = false;
  bool touched = false;

  /// 마지막으로 보던 확대 정도: 한 단이 화면에서 차지하는 높이(px). 없으면 기본값
  double? rowPx;

  /// 전체 반복에서 지금 몇 번째(1부터), 구간 반복별 지금 회차, 지금 단에서 표시한 칸
  int rep = 1;
  Map<String, int> rr = {};
  int? mark;

  /// 반복: 구간 반복들과 전체 반복 (웹앱의 part.reps)
  List<RepRange> ranges = [];
  WholeRepeat? whole;

  /// 도안 핀 S·E·M1·M2 (웹앱의 part.pins)
  Map<String, KnitPin> pins = {};

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'kind': kind.name,
        'page': page,
        if (area != null) 'area': [area!.left, area!.top, area!.right, area!.bottom],
        if (blocks != null) 'blocks': [for (final b in blocks!) {'xs': b.xs, 'ys': b.ys}],
        if (calRows != null) 'calRows': calRows!.toJson(),
        if (calCols != null) 'calCols': calCols!.toJson(),
        'rowStart': rowStart,
        'colStart': colStart,
        'rtl': rtl,
        'round': round,
        'firstRightSide': firstRightSide,
        'memos': [for (final m in memos) {'row': m.row, 'text': m.text}],
        'row': row,
        'done': done,
        'touched': touched,
        if (rowPx != null) 'rowPx': rowPx,
        'rep': rep,
        'rr': rr,
        'mark': mark,
        'reps': {
          'ranges': [for (final g in ranges) {'id': g.id, 'from': g.from, 'to': g.to, 'times': g.times}],
          'whole': whole == null ? null : {'times': whole!.times},
        },
        'pins': {for (final e in pins.entries) e.key: e.value.toJson()},
      };

  /// 같은 격자 설정을 쓰고 진행은 처음부터 (웹앱의 파트 복제)
  Part copyAs(String newId, String newName) => Part.fromJson({...toJson(), 'id': newId, 'name': newName})
    ..resetProgress()
    ..pins = {};

  /// 진행 위치를 처음으로
  void resetProgress() {
    row = firstRow;
    done = false;
    touched = false;
    rep = 1;
    rr = {};
    mark = null;
  }

  static Part fromJson(Map<String, Object?> j) {
    List<double> nums(Object? v) => [for (final x in v! as List) (x as num).toDouble()];
    final a = j['area'] == null ? null : nums(j['area']);
    return Part(
      id: j['id']! as String,
      name: j['name']! as String,
      kind: PartKind.values.firstWhere((k) => k.name == j['kind'], orElse: () => PartKind.chart),
      page: j['page']! as int,
    )
      ..area = a == null ? null : Rect.fromLTRB(a[0], a[1], a[2], a[3])
      ..blocks = j['blocks'] == null
          ? null
          : [for (final b in j['blocks']! as List) GridBlock(nums((b as Map)['xs']), nums(b['ys']))]
      ..calRows = j['calRows'] == null ? null : Pair.fromJson(j['calRows'] as Map)
      ..calCols = j['calCols'] == null ? null : Pair.fromJson(j['calCols'] as Map)
      ..rowStart = j['rowStart'] as int? ?? 1
      ..colStart = j['colStart'] as int? ?? 1
      ..rtl = j['rtl'] as bool? ?? true
      ..round = j['round'] as bool?
      ..firstRightSide = j['firstRightSide'] as bool? ?? true
      ..memos = [
        for (final m in (j['memos'] as List? ?? const []))
          RowMemo(((m as Map)['row'] as num).toInt(), '${m['text'] ?? ''}'),
      ]
      ..row = j['row'] as int? ?? 1
      ..done = j['done'] as bool? ?? false
      ..touched = j['touched'] as bool? ?? false
      ..rowPx = (j['rowPx'] as num?)?.toDouble()
      ..rep = (j['rep'] as num?)?.toInt() ?? 1
      ..rr = {for (final e in ((j['rr'] as Map?) ?? const {}).entries) '${e.key}': (e.value as num).toInt()}
      ..mark = (j['mark'] as num?)?.toInt()
      ..ranges = [
        for (final g in (((j['reps'] as Map?)?['ranges'] as List?) ?? const []))
          RepRange(
            id: '${(g as Map)['id']}',
            from: (g['from'] as num).toInt(),
            to: (g['to'] as num).toInt(),
            times: (g['times'] as num?)?.toInt(),
          ),
      ]
      ..whole = (j['reps'] as Map?)?['whole'] == null
          ? null
          : WholeRepeat((((j['reps'] as Map)['whole'] as Map)['times'] as num?)?.toInt())
      ..pins = {for (final e in ((j['pins'] as Map?) ?? const {}).entries) '${e.key}': KnitPin.fromJson(e.value as Map)};
  }

  /// 상태: 격자 맞추기 전(setup), 다 뜸(done), 뜨는 중(active), 아직 시작 전(ready). 웹앱의 partStatus와 같다
  PartStatus get status => !ready
      ? PartStatus.setup
      : done
          ? PartStatus.done
          : touched
              ? PartStatus.active
              : PartStatus.ready;

  bool get hasGrid => blocks != null && blocks!.isNotEmpty;
  bool get ready => hasGrid && round != null;
  int get rows => hasGrid ? blocks!.fold(0, (a, b) => a + b.rows) : 0;
  int get cols => hasGrid ? blocks!.fold(0, (a, b) => b.cols > a ? b.cols : a) : 0;
  int get firstRow => rowStart;
  int get lastRow => rowStart + rows - 1;

  /// 지금 단이 겉면인지 (원통은 늘 겉면). 반복으로 실제로 뜬 순서를 따른다
  bool get rightSideNow {
    if (round ?? false) return true;
    return (knitIndex % 2 == 0) == firstRightSide;
  }

  /// 그 단이 겉면인지 (반복 없이 단 번호만으로. 미리보기용)
  bool isRightSide(int r) {
    if (round ?? false) return true;
    final even = (r - firstRow) % 2 == 0;
    return even ? firstRightSide : !firstRightSide;
  }

  /// 단 번호 → 위에서부터 센 줄 번호
  int rowIndexOf(int r) => rows - 1 - (r - rowStart);

  /// 위에서부터 센 줄 번호 → 그 줄의 위·아래 위치 (쪽 기준 0~1)
  (double, double) bandOf(int index) {
    var i = index.clamp(0, rows - 1);
    for (final b in blocks!) {
      if (i < b.rows) return (b.ys[i], b.ys[i + 1]);
      i -= b.rows;
    }
    final last = blocks!.last;
    return (last.ys[last.rows - 1], last.ys[last.rows]);
  }
}
