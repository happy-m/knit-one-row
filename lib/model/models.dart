// 작품과 파트. 바뀌면 Store.touch()로 알리고, storage.dart가 저장한다
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart' show ValueNotifier;

import 'package:pdfrx/pdfrx.dart';

import 'calib.dart';
import 'gridfind.dart';
import 'info.dart';
import 'progress.dart';
import 'storage.dart';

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

/// 기호 설명 영역 하나: 쪽과 그 안의 사각형 (쪽 기준 0~1)
class Legend {
  Legend(this.page, this.area);

  final int page;
  final Rect area;
}

/// 참고 영상·링크. src: 'qr' | 'link' | 'manual'
class Video {
  Video({required this.url, this.title = '', this.page, required this.src, this.renamed = false});

  final String url;
  String title;
  final int? page;
  final String src;
  bool renamed;

  bool get isYoutube => RegExp(r'(^|//)(www\.|m\.)?(youtube\.com|youtu\.be)/', caseSensitive: false).hasMatch(url);
  String get host {
    final h = Uri.tryParse(url)?.host ?? '';
    return h.startsWith('www.') ? h.substring(4) : h;
  }

  String get name => title.isNotEmpty ? title : '${page != null ? '$page쪽 ' : ''}${isYoutube ? '영상' : '링크'}';

  /// 종류 · 어디서 왔는지 · 사이트
  String get sub {
    final kind = isYoutube ? '유튜브' : RegExp('영상|동영상|video', caseSensitive: false).hasMatch(title) ? '영상' : '링크';
    final from = page != null ? '$page쪽 ${src == 'qr' ? 'QR' : '링크'}' : '직접 추가';
    return '$kind · $from · $host';
  }

  Map<String, Object?> toJson() => {'url': url, 'title': title, 'page': page, 'src': src, 'renamed': renamed};
  static Video fromJson(Map j) => Video(
        url: '${j['url']}',
        title: '${j['title'] ?? ''}',
        page: (j['page'] as num?)?.toInt(),
        src: '${j['src'] ?? 'manual'}',
        renamed: j['renamed'] == true,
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
  String get status => !ready ? 'setup' : done ? 'done' : touched ? 'active' : 'ready';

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

class Project {
  Project({
    required this.id,
    required this.name,
    required this.size,
    required this.fileName,
    required this.fileSize,
    required this.pages,
    required this.created,
    PdfDocument? doc,
  }) : _doc = doc;

  final String id;
  String name;
  String size;
  final String fileName;

  /// PDF 파일 크기(바이트)와 쪽수. 목록에서 PDF를 열지 않고 보이도록 따로 둔다
  final int fileSize;
  final int pages;
  final int created;
  final List<Part> parts = [];
  String? lastPartId;
  ProjectInfo info = ProjectInfo();

  /// 기호 설명 영역들 (여러 페이지·여러 군데)
  List<Legend> legends = [];

  /// 참고 영상·링크 목록과, 도안에서 한 번 찾아봤는지
  List<Video> videos = [];
  bool videosScanned = false;

  PdfDocument? _doc;
  Future<PdfDocument>? _opening;

  /// 도안 PDF. 처음 부를 때 저장소에서 읽어 연다 (작품마다 한 번)
  Future<PdfDocument> openDoc() {
    final d = _doc;
    if (d != null) return Future.value(d);
    return _opening ??= () async {
      try {
        final bytes = await Storage.readFile(id);
        if (bytes == null) throw StateError('도안 파일을 찾을 수 없습니다');
        final doc = await PdfDocument.openData(bytes, sourceName: fileName);
        _doc = doc;
        return doc;
      } catch (_) {
        _opening = null; // 다음에 다시 시도할 수 있게
        rethrow;
      }
    }();
  }

  /// 이어서 뜰 파트: 마지막에 뜬 파트(다 뜨지 않았으면), 아니면 처음으로 다 뜨지 않은 파트
  Part? get currentPart {
    if (parts.isEmpty) return null;
    for (final x in parts) {
      if (x.id == lastPartId && !x.done) return x;
    }
    for (final x in parts) {
      if (!x.done) return x;
    }
    return parts.last;
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'size': size,
        'fileName': fileName,
        'fileSize': fileSize,
        'pages': pages,
        'created': created,
        'lastPartId': lastPartId,
        'info': info.toJson(),
        'legends': [for (final l in legends) {'page': l.page, 'area': [l.area.left, l.area.top, l.area.width, l.area.height]}],
        'videos': [for (final v in videos) v.toJson()],
        'videosScanned': videosScanned,
        'parts': [for (final x in parts) x.toJson()],
      };

  static Project fromJson(Map<String, Object?> j) => Project(
        id: j['id']! as String,
        name: j['name']! as String,
        size: j['size'] as String? ?? '',
        fileName: j['fileName'] as String? ?? '',
        fileSize: j['fileSize'] as int? ?? 0,
        pages: j['pages']! as int,
        created: j['created'] as int? ?? 0,
      )
        ..lastPartId = j['lastPartId'] as String?
        ..info = ProjectInfo.fromJson(j['info'] as Map?)
        ..legends = [
          for (final l in (j['legends'] as List? ?? const []))
            Legend(
              ((l as Map)['page'] as num).toInt(),
              Rect.fromLTWH(
                ((l['area'] as List)[0] as num).toDouble(),
                ((l['area'] as List)[1] as num).toDouble(),
                ((l['area'] as List)[2] as num).toDouble(),
                ((l['area'] as List)[3] as num).toDouble(),
              ),
            ),
        ]
        ..videos = [for (final v in (j['videos'] as List? ?? const [])) Video.fromJson(v as Map)]
        ..videosScanned = j['videosScanned'] == true
        ..parts.addAll([for (final x in (j['parts'] as List? ?? const [])) Part.fromJson((x as Map).cast<String, Object?>())]);
}

class Store {
  static final List<Project> projects = [];
  static int _seq = 0;

  /// 작품·파트·진행이 바뀔 때마다 올린다 (목록 화면이 듣고 다시 그린다)
  static final ValueNotifier<int> changed = ValueNotifier<int>(0);
  static void touch() {
    changed.value++;
    Storage.scheduleSave();
  }
  static String uid() => '${DateTime.now().microsecondsSinceEpoch}-${_seq++}';
}
