// 서버와 맞추기의 '무엇을 할지'만 정한다 (서버·저장소를 부르지 않아서 시험하기 쉽다).
// 작품 하나 = 서버의 한 줄. 작품 JSON이 마지막으로 올린 것과 같은지는 지문(fingerprint)으로 본다
import 'dart:convert';

/// 글자열의 지문 (FNV-1a 32비트). 기기마다·실행마다 같은 값이 나온다
String fingerprint(String s) {
  var h = 0x811c9dc5;
  for (final c in utf8.encode(s)) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h.toRadixString(16).padLeft(8, '0');
}

/// 서버에서 받은 한 줄
class RemoteRow {
  RemoteRow({required this.id, required this.data, required this.deleted, required this.updatedAt});

  final String id;
  final Map<String, Object?> data;
  final bool deleted;
  final String updatedAt;
}

/// 받아 온 줄들로 할 일
class PullPlan {
  /// 서버 것으로 바꾸거나 새로 넣을 작품 JSON
  final List<Map<String, Object?>> put = [];

  /// 기기에서 지울 작품 id
  final List<String> remove = [];
}

/// 받아 온 줄을 기기 작품과 견준다.
/// local: 기기의 작품 id → 지금 JSON, pushed: id → 마지막으로 올린 JSON의 지문.
/// 기기에서 고치고 아직 안 올린 작품은 기기 것을 지킨다 (곧 올라간다)
PullPlan planPull(List<RemoteRow> rows, Map<String, String> local, Map<String, String> pushed) {
  final plan = PullPlan();
  for (final r in rows) {
    final mine = local[r.id];
    final dirty = mine != null && pushed[r.id] != fingerprint(mine);
    if (dirty) continue;
    if (r.deleted) {
      if (mine != null) plan.remove.add(r.id);
    } else {
      plan.put.add(r.data);
    }
  }
  return plan;
}

/// 올려야 할 작품 id: 마지막으로 올린 것과 달라진 작품
List<String> planPush(Map<String, String> local, Map<String, String> pushed) =>
    [for (final e in local.entries) if (pushed[e.key] != fingerprint(e.value)) e.key];
