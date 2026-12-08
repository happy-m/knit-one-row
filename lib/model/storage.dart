// 저장소: 작품·파트 정보(JSON)와 도안 PDF 파일.
// 웹에서는 IndexedDB, 앱에서는 기기 안의 파일에 둔다 (Hive가 알아서 고른다). 웹앱의 db.js에 해당
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:hive_ce_flutter/hive_flutter.dart';

import 'models.dart';
import 'persist_stub.dart' if (dart.library.js_interop) 'persist_web.dart';

class Storage {
  static late Box<String> _projects;
  static late LazyBox<Uint8List> _files;
  static Timer? _timer;
  static bool ready = false;

  /// 저장에 실패하면 화면에 알린다 (홈 화면이 듣는다)
  static final ValueNotifier<String?> error = ValueNotifier<String?>(null);

  static Future<void> init() async {
    try {
      await Hive.initFlutter('knit');
      _projects = await Hive.openBox<String>('projects');
      _files = await Hive.openLazyBox<Uint8List>('files');
      ready = true;
    } catch (e) {
      error.value = '저장소를 열지 못해 작품이 저장되지 않습니다. ($e)';
      return;
    }
    // 브라우저가 저장소를 마음대로 비우지 않게 부탁한다 (웹앱과 같음)
    unawaited(askPersist());
  }

  /// 저장된 작품을 만든 순서대로 읽는다. 읽지 못한 작품은 건너뛴다
  static List<Project> loadAll() {
    final out = <Project>[];
    if (!ready) return out;
    for (final raw in _projects.values) {
      try {
        out.add(Project.fromJson((jsonDecode(raw) as Map).cast<String, Object?>()));
      } catch (_) {
        // 깨진 기록은 무시한다
      }
    }
    out.sort((a, b) => a.created.compareTo(b.created));
    return out;
  }

  static Future<Uint8List?> readFile(String id) async => ready ? _files.get(id) : null;

  /// 새 작품: 파일을 먼저 저장한 뒤 정보를 저장한다
  static Future<void> addProject(Project p, Uint8List bytes) async {
    if (!ready) return; // 저장소가 없으면 이번만 메모리에서 쓴다 (홈 화면에 알림이 떠 있다)
    await _files.put(p.id, bytes);
    await _projects.put(p.id, jsonEncode(p.toJson()));
  }

  static Future<void> deleteProject(String id, {List<String> photos = const []}) async {
    if (!ready) return;
    await _projects.delete(id);
    await _files.delete(id);
    for (final p in photos) {
      await _files.delete(p);
    }
  }

  /// 사진·도안 같은 파일 하나 저장·삭제 (id로 찾는다)
  static Future<void> putFile(String id, Uint8List bytes) async {
    if (ready) await _files.put(id, bytes);
  }

  static Future<void> deleteFile(String id) async {
    if (ready) await _files.delete(id);
  }

  /// 작품 정보를 바로 저장한다 (백업 가져오기)
  static Future<void> putProject(Project p) async {
    if (ready) await _projects.put(p.id, jsonEncode(p.toJson()));
  }

  /// 바뀐 뒤 잠깐 기다렸다가 한꺼번에 저장한다 (다음 단을 빠르게 눌러도 한 번만)
  static void scheduleSave() {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 300), () => unawaited(saveNow()));
  }

  static Future<void> saveNow() async {
    _timer?.cancel();
    _timer = null;
    if (!ready) return;
    try {
      final now = {for (final p in Store.projects) p.id: jsonEncode(p.toJson())};
      final changed = <String, String>{};
      for (final e in now.entries) {
        if (_projects.get(e.key) != e.value) changed[e.key] = e.value;
      }
      if (changed.isNotEmpty) await _projects.putAll(changed);
      error.value = null;
    } catch (e) {
      error.value = '저장하지 못했습니다: $e';
    }
  }
}
