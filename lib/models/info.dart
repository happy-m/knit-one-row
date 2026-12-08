// 작품 정보: 실, 바늘, 게이지, 메모, 기간. 웹앱(views/info.js)과 같은 모양으로 저장한다
const needleKinds = ['대바늘', '장갑바늘', '코바늘', '아프간바늘', '기타'];

/// 예전 목록의 이름 (줄바늘·막대바늘은 대바늘로 읽는다)
const _oldKinds = {'줄바늘': '대바늘', '막대바늘': '대바늘'};

String _s(Object? v) => v == null ? '' : '$v';

class Yarn {
  String name = '', color = '', amount = '', note = '';

  bool get empty => name.isEmpty && color.isEmpty && amount.isEmpty;

  Map<String, Object?> toJson() => {'name': name, 'color': color, 'amount': amount, 'note': note};
  static Yarn fromJson(Map j) => Yarn()
    ..name = _s(j['name'])
    ..color = _s(j['color'])
    ..amount = _s(j['amount'])
    ..note = _s(j['note']);
}

class Needle {
  String kind = '대바늘', mm = '', note = '';

  bool get empty => mm.isEmpty && note.isEmpty;

  Map<String, Object?> toJson() => {'kind': kind, 'mm': mm, 'note': note};
  static Needle fromJson(Map j) => Needle()
    ..kind = () {
      final k = _oldKinds[j['kind']] ?? j['kind'];
      return k is String && needleKinds.contains(k) ? k : '대바늘';
    }()
    ..mm = _s(j['mm'])
    ..note = _s(j['note']);
}

class Gauge {
  String sts = '', rows = '';
  List<String> photos = [];

  Map<String, Object?> toJson() => {'sts': sts, 'rows': rows, 'photos': photos};
  static Gauge fromJson(Map? j) => Gauge()
    ..sts = _s(j?['sts'])
    ..rows = _s(j?['rows'])
    ..photos = [for (final x in (j?['photos'] as List? ?? const [])) '$x'];
}

class Memo {
  Memo({required this.id, this.text = '', this.at});

  final String id;
  String text;
  int? at;
  List<String> photos = [];

  Map<String, Object?> toJson() => {'id': id, 'text': text, 'at': at, 'photos': photos};
  static Memo fromJson(Map j) => Memo(id: _s(j['id']), text: _s(j['text']), at: (j['at'] as num?)?.toInt())
    ..photos = [for (final x in (j['photos'] as List? ?? const [])) '$x'];
}

class ProjectInfo {
  List<Yarn> yarns = [];
  List<Needle> needles = [];
  Gauge gauge = Gauge();
  Gauge after = Gauge(); // 세탁 후
  String gaugeNote = '';
  List<Memo> memos = [];

  /// 'YYYY-MM-DD' 또는 빈 글
  String start = '', end = '';

  bool get hasGauge =>
      gauge.sts.isNotEmpty || gauge.rows.isNotEmpty || after.sts.isNotEmpty || after.rows.isNotEmpty || gauge.photos.isNotEmpty || after.photos.isNotEmpty;

  /// 붙인 사진 id 전부 (게이지·메모)
  List<String> get photoIds => [...gauge.photos, ...after.photos, for (final m in memos) ...m.photos];

  Map<String, Object?> toJson() => {
        'yarns': [for (final x in yarns) x.toJson()],
        'needles': [for (final x in needles) x.toJson()],
        'gauge': {...gauge.toJson(), 'note': gaugeNote, 'after': after.toJson()},
        'memos': [for (final x in memos) x.toJson()],
        'start': start,
        'end': end,
      };

  static ProjectInfo fromJson(Map? j) {
    final i = ProjectInfo();
    if (j == null) return i;
    final g = j['gauge'] as Map?;
    i
      ..yarns = [for (final x in (j['yarns'] as List? ?? const [])) Yarn.fromJson(x as Map)]
      ..needles = [for (final x in (j['needles'] as List? ?? const [])) Needle.fromJson(x as Map)]
      ..gauge = Gauge.fromJson(g)
      ..after = Gauge.fromJson(g?['after'] as Map?)
      ..gaugeNote = _s(g?['note'])
      ..start = _s(j['start'])
      ..end = _s(j['end']);
    if (j['memos'] is List) {
      i.memos = [for (final x in j['memos'] as List) Memo.fromJson(x as Map)];
    } else if (_s(j['memo']).isNotEmpty) {
      i.memos = [Memo(id: 'm0', text: _s(j['memo']))]; // 예전 형식 (메모 한 덩어리)
    }
    return i;
  }
}

/// 'YYYY-MM-DD' → 'YYYY.M.D'
String fmtDate(String d) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(d);
  return m == null ? d : '${m[1]}.${int.parse(m[2]!)}.${int.parse(m[3]!)}';
}

/// 작품 화면 카드에 보일 줄들 (제목, 내용)
List<(String, String)> infoLines(ProjectInfo info) {
  final out = <(String, String)>[];
  final ys = info.yarns.where((y) => !y.empty);
  if (ys.isNotEmpty) out.add(('실', ys.map((y) => [y.name, y.color, y.amount].where((s) => s.isNotEmpty).join(' · ')).join('\n')));
  final ns = info.needles.where((n) => !n.empty);
  if (ns.isNotEmpty) {
    out.add(('바늘', ns.map((n) => [n.kind, if (n.mm.isNotEmpty) '${n.mm}mm', n.note].where((s) => s.isNotEmpty).join(' · ')).join('\n')));
  }
  final gl = <String>[];
  bool has(Gauge g) => g.sts.isNotEmpty || g.rows.isNotEmpty;
  String one(Gauge g) {
    final ph = g.photos.isNotEmpty ? ' · 사진 ${g.photos.length}' : '';
    return has(g) ? '${g.sts.isEmpty ? '?' : g.sts}코 × ${g.rows.isEmpty ? '?' : g.rows}단$ph' : '사진 ${g.photos.length}장';
  }

  bool any(Gauge g) => has(g) || g.photos.isNotEmpty;
  final both = any(info.after);
  if (any(info.gauge)) gl.add('${both ? '세탁 전 ' : ''}${one(info.gauge)}');
  if (both) gl.add('세탁 후 ${one(info.after)}');
  if (gl.isNotEmpty) out.add(('게이지', [...gl, if (info.gaugeNote.isNotEmpty) info.gaugeNote].join('\n')));
  if (info.start.isNotEmpty || info.end.isNotEmpty) {
    out.add(('기간', '${info.start.isEmpty ? '?' : fmtDate(info.start)} ~ ${info.end.isEmpty ? '진행 중' : fmtDate(info.end)}'));
  }
  final ms = info.memos.where((m) => m.text.isNotEmpty || m.photos.isNotEmpty).toList();
  if (ms.isNotEmpty) {
    final first = ms.first.text.isEmpty ? '사진 메모' : ms.first.text.split('\n').first;
    out.add(('메모', '${first.length > 40 ? first.substring(0, 40) : first}${ms.length > 1 ? ' 외 ${ms.length - 1}개' : ''}'));
  }
  return out;
}
