// 계정과 서버 저장 (Supabase). 기기 저장소(Hive)가 늘 먼저이고, 로그인했으면 서버와 맞춘다.
// 로그인: 이메일로 받은 6자리 코드 (또는 메일 속 링크). 계정 자체는 Supabase가 관리한다 (auth.users).
// 올리는 것: 작품 JSON(파트·진행·메모). 도안 PDF·사진은 아직 올리지 않는다
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show ValueNotifier, kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import 'storage.dart';
import 'store.dart';
import 'sync_plan.dart';

/// 공개해도 되는 값 (publishable key). 데이터는 테이블의 RLS가 지킨다
const _url = 'https://avgrxxsuwhbybqhgzwzi.supabase.co';
const _key = 'sb_publishable_-9unrOTdDBE70_4HQ1bYNQ_m6Oz_Bvy';

/// dev 판은 상용판과 섞이지 않게 링크 주소와 서버 테이블을 따로 쓴다
const _dev = bool.fromEnvironment('KNIT_DEV');

/// 앱에서 메일 속 링크를 눌렀을 때 돌아올 주소 (build.gradle.kts의 authScheme과 같게)
const _appRedirect = _dev ? 'knitonerowdev://login-callback/' : 'knitonerow://login-callback/';

/// 작품을 두는 테이블 (supabase/schema.sql)
const _table = _dev ? 'dev_projects' : 'projects';

class Cloud {
  static bool _ready = false;
  static bool _running = false;
  static bool _again = false;

  /// 로그인 상태·동기화 결과가 바뀌면 올린다 (메뉴가 듣는다)
  static final ValueNotifier<int> changed = ValueNotifier<int>(0);

  /// 마지막 동기화에서 난 문제 (없으면 null)
  static String? error;
  static DateTime? lastSync;

  static SupabaseClient get _db => Supabase.instance.client;

  static User? get user => _ready ? _db.auth.currentUser : null;
  static String? get email => user?.email;

  /// 앱을 열 때 한 번. 인터넷이 없어도 앱은 그대로 쓴다
  static Future<void> init() async {
    try {
      await Supabase.initialize(url: _url, publishableKey: _key);
      _ready = true;
    } catch (e) {
      error = '서버에 연결하지 못했습니다: $e';
      return;
    }
    Store.onRemoved = _tombstone;
    _db.auth.onAuthStateChange.listen((s) {
      changed.value++;
      if (s.event == AuthChangeEvent.signedIn) unawaited(sync());
    });
    if (user != null) unawaited(sync());
  }

  // ---- 로그인 ----

  /// 코드(와 링크)를 메일로 보낸다. 처음인 이메일이면 계정도 만든다
  static Future<void> sendCode(String email) => _db.auth.signInWithOtp(
        email: email.trim(),
        shouldCreateUser: true,
        emailRedirectTo: kIsWeb ? '${Uri.base.origin}${Uri.base.path}' : _appRedirect,
      );

  /// 메일로 받은 코드로 로그인한다. 틀리면 AuthException
  static Future<void> verify(String email, String code) async {
    await _db.auth.verifyOTP(type: OtpType.email, email: email.trim(), token: code.trim());
  }

  /// 로그아웃. 기기의 작품은 그대로 둔다
  static Future<void> signOut() async {
    await _db.auth.signOut();
    changed.value++;
  }

  // ---- 동기화 ----

  static const _kUser = 'cloud.user', _kPushed = 'cloud.pushed', _kCursor = 'cloud.cursor', _kGone = 'cloud.deleted';

  static Map<String, String> _map(String key) {
    try {
      return (jsonDecode(Storage.meta(key) ?? '{}') as Map).cast<String, String>();
    } catch (_) {
      return {};
    }
  }

  static List<String> _list(String key) {
    try {
      return (jsonDecode(Storage.meta(key) ?? '[]') as List).cast<String>();
    } catch (_) {
      return [];
    }
  }

  /// 기기에서 지운 작품: 서버에 올렸던 것이면 '지움'을 남겨 다음 동기화 때 알린다
  static void _tombstone(String id) {
    if (!_map(_kPushed).containsKey(id)) return;
    final gone = {..._list(_kGone), id};
    unawaited(Storage.setMeta(_kGone, jsonEncode([...gone])));
  }

  /// 저장할 때마다 부른다 (로그인 안 했으면 아무것도 안 한다)
  static Future<void> afterSave() async {
    if (user != null) await sync();
  }

  /// 서버에서 바뀐 것을 받고, 기기에서 바뀐 것을 올린다. 동시에 두 번 돌지 않는다
  static Future<void> sync() async {
    final u = user;
    if (u == null || !Storage.ready) return;
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      // 다른 계정으로 바꿔 들어왔으면 처음부터 맞춘다
      if (Storage.meta(_kUser) != u.id) {
        await Storage.setMeta(_kUser, u.id);
        await Storage.setMeta(_kPushed, '{}');
        await Storage.setMeta(_kCursor, '');
        await Storage.setMeta(_kGone, '[]');
      }
      await _pull();
      await _push(u.id);
      error = null;
      lastSync = DateTime.now();
    } catch (e) {
      error = '동기화하지 못했습니다: $e';
    } finally {
      _running = false;
      changed.value++;
    }
    if (_again) {
      _again = false;
      await sync();
    }
  }

  static Map<String, String> _localJson() => {for (final p in Store.projects) p.id: jsonEncode(p.toJson())};

  static Future<void> _pull() async {
    final cursor = Storage.meta(_kCursor) ?? '';
    var q = _db.from(_table).select('id,data,deleted,updated_at');
    if (cursor.isNotEmpty) q = q.gt('updated_at', cursor);
    final res = await q.order('updated_at').limit(1000);
    if (res.isEmpty) return;
    final rows = [
      for (final r in res)
        RemoteRow(
          id: r['id'] as String,
          data: (r['data'] as Map).cast<String, Object?>(),
          deleted: r['deleted'] == true,
          updatedAt: r['updated_at'] as String,
        ),
    ];
    final local = _localJson();
    final pushed = _map(_kPushed);
    final plan = planPull(rows, local, pushed);
    for (final id in plan.remove) {
      final p = Store.projects.where((x) => x.id == id).firstOrNull;
      if (p != null) await Store.removeProject(p, fromCloud: true);
      pushed.remove(id);
    }
    for (final j in plan.put) {
      final Project p;
      try {
        p = Project.fromJson(j);
      } catch (_) {
        continue; // 읽지 못하는 줄은 건너뛴다
      }
      final json = jsonEncode(p.toJson());
      pushed[p.id] = fingerprint(json);
      if (local[p.id] == json) continue; // 이미 같다
      await Store.putRemote(p);
    }
    await Storage.setMeta(_kPushed, jsonEncode(pushed));
    await Storage.setMeta(_kCursor, rows.last.updatedAt);
  }

  static Future<void> _push(String uid) async {
    final local = _localJson();
    final pushed = _map(_kPushed);
    final gone = _list(_kGone);
    final ids = planPush(local, pushed);
    final rows = [
      for (final id in ids) {'user_id': uid, 'id': id, 'data': jsonDecode(local[id]!), 'deleted': false},
      for (final id in gone)
        if (!local.containsKey(id)) {'user_id': uid, 'id': id, 'data': <String, Object?>{}, 'deleted': true},
    ];
    if (rows.isEmpty) return;
    await _db.from(_table).upsert(rows, onConflict: 'user_id,id');
    for (final id in ids) {
      pushed[id] = fingerprint(local[id]!);
    }
    for (final id in gone) {
      pushed.remove(id);
    }
    await Storage.setMeta(_kPushed, jsonEncode(pushed));
    await Storage.setMeta(_kGone, '[]');
  }
}
