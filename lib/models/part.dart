// 파트: 도안의 한 부분(뒷판, 소매…)과 그 격자·진행·반복·메모·핀
import 'seg.dart';

/// 파트의 상태: 격자 맞추기 전, 시작 전, 진행 중, 완료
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
  KnitPin({required this.x, required this.y, required this.label, required this.at, this.seg = 0});

  /// 꽂은 구간 번호
  final int seg;

  /// 꽂은 자리 (쪽 기준 0~1)
  final double x, y;

  /// "7단 12번 칸"
  final String label;
  final int at;

  /// 짧게: "7단 12칸"
  String get where => label.replaceAll('번 칸', '칸');

  Map<String, Object?> toJson() => {'x': x, 'y': y, 'label': label, 'at': at, 'seg': seg};
  static KnitPin fromJson(Map j) => KnitPin(
        x: (j['x'] as num).toDouble(),
        y: (j['y'] as num).toDouble(),
        label: '${j['label'] ?? ''}',
        at: (j['at'] as num?)?.toInt() ?? 0,
        seg: (j['seg'] as num?)?.toInt() ?? 0,
      );
}

/// 글 도안에서 읽는 줄: 구간 번호와 그 줄의 위·아래 (쪽 기준 0~1)
class TextLine {
  const TextLine({required this.seg, required this.top, required this.bot});

  final int seg;
  final double top, bot;

  /// 같은 줄인지 (위치가 거의 같으면)
  bool same(TextLine o) => o.seg == seg && (o.top - top).abs() < 0.002;

  Map<String, Object?> toJson() => {'seg': seg, 'top': top, 'bot': bot};
  static TextLine? fromJson(Object? j) => j is Map
      ? TextLine(seg: (j['seg'] as num?)?.toInt() ?? 0, top: (j['top'] as num).toDouble(), bot: (j['bot'] as num).toDouble())
      : null;
}

/// 단 메모 (웹앱의 part.memos)
class RowMemo {
  RowMemo(this.row, this.text);

  int row;
  String text;
}

class Part {
  Part({required this.id, required this.name, required this.kind, required List<int> pages}) : segs = [for (final p in pages) Seg(p)];

  final String id;
  String name;
  PartKind kind;

  /// 구간들: 차트가 있는 쪽마다 하나, 뜨는 순서대로 (보통 하나)
  List<Seg> segs;

  /// 고른 쪽들 (순서대로)
  List<int> get pages => [for (final s in segs) s.page];

  /// "8쪽", "8·9쪽"
  String get pagesLabel => '${pages.toSet().join('·')}쪽';

  /// 마지막으로 보던 확대 정도: 한 단이 화면에서 차지하는 높이(px). 없으면 기본값
  double? rowPx;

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

  // ---- 글 설명 도안 (kind == text) ----

  bool get isText => kind == PartKind.text;

  /// 모티브·원형 차트인지 (가운데에서 바깥으로 한 바퀴씩 뜨는 차트. 첫 구간만 쓴다)
  bool get isCirc => kind == PartKind.circ;
  int get _circRows => segs.isEmpty ? 0 : (segs.first.ring?.n ?? 0);

  /// 목표 단수: 구간 반복까지 모두 센 총 단수 (도안의 '53단이 될 때까지'). 정해진 단수가 없으면 null
  int? goal;

  /// 지금 읽는 줄 (형광펜 띠)
  TextLine? line;

  /// 단마다 직접 골라 둔 읽는 줄 (반복으로 같은 단에 돌아오면 같은 줄을 비춘다)
  Map<int, TextLine> lineAt = {};

  /// 화면에 보일 전체 단 수. 글 도안은 반복까지 센 실제 단 수(전체 반복이 있으면 그 횟수만큼)이고, 모르면 null
  int? get totalRows {
    if (!isText) return lastRow;
    final g = goal, w = whole;
    if (g == null || w == null) return g;
    final t = w.times;
    return t == null ? null : g * t;
  }

  /// 구간 반복으로 더 뜨는 단 수 (횟수 미정 구간은 1번으로 센다)
  int get _rangeExtra => ranges.fold(0, (n, g) => n + ((g.times ?? 1) - 1) * (g.to - g.from + 1));

  /// 뜨는 방식: 원통인지, 평면이면 첫 단이 겉면인지. null이면 아직 안 정함
  bool? round;
  bool firstRightSide = true;

  /// 진행
  int row = 1;
  bool done = false;
  bool touched = false;

  /// 전체 반복에서 지금 몇 번째(1부터), 구간 반복별 지금 회차, 지금 단에서 표시한 칸
  int rep = 1;
  Map<String, int> rr = {};
  int? mark;

  /// 반복: 구간 반복들과 전체 반복 (웹앱의 part.reps)
  List<RepRange> ranges = [];
  WholeRepeat? whole;

  /// 도안 핀 S·E·M1·M2 (웹앱의 part.pins)
  Map<String, KnitPin> pins = {};

  // ---- 두 조각 이상으로 나뉜 단 (예: 뒷판 아래쪽 트임) ----

  /// 나뉜 단을 뜨는 방식: null(아직 안 물음), 'apart'(한 조각씩 따로), 'together'(한 바늘에 같이)
  String? pieceMode;

  /// 따로 뜰 때 오른쪽 조각부터 뜨는지
  bool pieceFirstRight = true;

  /// 따로 뜰 때 지금 조각 (왼쪽부터 0)
  int piece = 0;

  /// 따로 뜰 때 멈춰 둔 다른 조각들의 단
  Map<int, int> pieceRows = {};

  /// 다 뜬 조각들 (다 뜬 차례로)
  List<int> piecesDone = [];

  /// 이 조각 상태가 속한 나뉜 구간의 첫 단 (다른 구간에 들어서면 새로 시작한다)
  int? pieceZone;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'kind': kind.name,
        'segs': [for (final s in segs) s.toJson()],
        if (rowPx != null) 'rowPx': rowPx,
        'round': round,
        'firstRightSide': firstRightSide,
        'memos': [for (final m in memos) {'row': m.row, 'text': m.text}],
        'row': row,
        'done': done,
        'touched': touched,
        'rep': rep,
        'rr': rr,
        'mark': mark,
        'reps': {
          'ranges': [for (final g in ranges) {'id': g.id, 'from': g.from, 'to': g.to, 'times': g.times}],
          'whole': whole == null ? null : {'times': whole!.times},
        },
        'pins': {for (final e in pins.entries) e.key: e.value.toJson()},
        if (isText)
          'text': {
            'goal': goal,
            'line': line?.toJson(),
            'lineAt': {for (final e in lineAt.entries) '${e.key}': e.value.toJson()},
          },
        if (pieceMode != null)
          'pieces': {
            'mode': pieceMode,
            'firstRight': pieceFirstRight,
            'piece': piece,
            'rows': {for (final e in pieceRows.entries) '${e.key}': e.value},
            'done': piecesDone,
            'zone': pieceZone,
          },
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
    piece = 0;
    pieceRows = {};
    piecesDone = [];
    pieceZone = null;
    line = null;
  }

  static Part fromJson(Map<String, Object?> j) {
    return Part(
      id: j['id']! as String,
      name: j['name']! as String,
      kind: PartKind.values.firstWhere((k) => k.name == j['kind'], orElse: () => PartKind.chart),
      pages: const [],
    )
      // 예전 기록은 구간 없이 쪽·격자가 파트에 바로 들어 있다: 구간 하나로 읽는다
      ..segs = j['segs'] is List ? [for (final s in j['segs']! as List) Seg.fromJson(s as Map)] : [Seg.fromJson(j)]
      ..rowPx = (j['rowPx'] as num?)?.toDouble()
      ..round = j['round'] as bool?
      ..firstRightSide = j['firstRightSide'] as bool? ?? true
      ..memos = [
        for (final m in (j['memos'] as List? ?? const []))
          RowMemo(((m as Map)['row'] as num).toInt(), '${m['text'] ?? ''}'),
      ]
      ..row = j['row'] as int? ?? 1
      ..done = j['done'] as bool? ?? false
      ..touched = j['touched'] as bool? ?? false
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
      ..pins = {for (final e in ((j['pins'] as Map?) ?? const {}).entries) '${e.key}': KnitPin.fromJson(e.value as Map)}
      .._readPieces(j['pieces'])
      .._readText(j['text']);
  }

  void _readText(Object? v) {
    if (v is! Map) return;
    goal = (v['goal'] as num?)?.toInt();
    line = TextLine.fromJson(v['line']);
    lineAt = {
      for (final e in ((v['lineAt'] as Map?) ?? const {}).entries)
        if (TextLine.fromJson(e.value) case final l?) int.parse('${e.key}'): l,
    };
  }

  void _readPieces(Object? v) {
    if (v is! Map) return;
    pieceMode = v['mode'] as String?;
    pieceFirstRight = v['firstRight'] as bool? ?? true;
    piece = (v['piece'] as num?)?.toInt() ?? 0;
    pieceRows = {for (final e in ((v['rows'] as Map?) ?? const {}).entries) int.parse('${e.key}'): (e.value as num).toInt()};
    piecesDone = [for (final x in (v['done'] as List? ?? const [])) (x as num).toInt()];
    pieceZone = (v['zone'] as num?)?.toInt();
  }

  /// 상태: 격자 맞추기 전(setup), 다 뜸(done), 진행 중(active), 아직 시작 전(ready). 웹앱의 partStatus와 같다
  PartStatus get status => !ready
      ? PartStatus.setup
      : done
          ? PartStatus.done
          : touched
              ? PartStatus.active
              : PartStatus.ready;

  /// 모든 구간의 격자를 맞췄는지 (글 도안은 모든 구간의 설명 영역을 잡았는지)
  bool get hasGrid => isCirc ? _circRows > 0 : segs.isNotEmpty && segs.every((s) => isText ? s.area != null : s.hasGrid);
  bool get ready => hasGrid && (isText || isCirc || round != null);

  /// 파트 전체의 단 범위: 구간들의 단 번호를 모두 합친 것. 글 도안은 1단부터 목표 단수까지 (없으면 끝없이)
  int get firstRow => isText || isCirc ? 1 : segs.where((s) => s.hasGrid).fold<int?>(null, (m, s) => m == null || s.firstRow < m ? s.firstRow : m) ?? 1;
  /// 글 도안은 목표 단수에서 반복으로 더 뜨는 단을 뺀 도안 번호 (반복 구간 끝보다 앞당기지는 않는다)
  int get _textLast {
    final g = goal;
    if (g == null) return 9999;
    var last = g - _rangeExtra;
    for (final r in ranges) {
      if (r.to > last) last = r.to;
    }
    return last < 1 ? 1 : last;
  }

  int get lastRow => isCirc ? (_circRows < 1 ? 1 : _circRows) : isText ? _textLast : segs.where((s) => s.hasGrid).fold<int?>(null, (m, s) => m == null || s.lastRow > m ? s.lastRow : m) ?? 1;
  int get rows => lastRow - firstRow + 1;

  /// 그 단이 들어 있는 구간 번호. 어느 구간에도 없으면 가장 가까운 구간
  int segIndexFor(int row) {
    var best = 0;
    var bd = 1 << 30;
    for (final (i, s) in segs.indexed) {
      if (!s.hasGrid) continue;
      if (s.contains(row)) return i;
      final d = row < s.firstRow ? s.firstRow - row : row - s.lastRow;
      if (d < bd) {
        bd = d;
        best = i;
      }
    }
    return best;
  }

  /// 그 단이 겉면인지 (반복 없이 단 번호만으로. 미리보기용)
  bool isRightSide(int r) {
    if (round ?? false) return true;
    final even = (r - firstRow) % 2 == 0;
    return even ? firstRightSide : !firstRightSide;
  }
}
