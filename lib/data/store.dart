// 앱 상태와 저장 창구: 작품 목록을 들고 있고, 화면은 저장할 일이 있으면 이것만 부른다.
// 바뀌면 touch()로 알리고(목록 화면이 듣는다) 잠깐 뒤 한꺼번에 저장한다
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:pdfrx/pdfrx.dart';

import '../models/models.dart';
import 'docs.dart';
import 'storage.dart';

export 'docs.dart' show ProjectDoc;

class Store {
  static final List<Project> projects = [];
  static int _seq = 0;
  static Timer? _timer;

  /// 작품·파트·진행이 바뀔 때마다 올린다 (목록 화면이 듣고 다시 그린다)
  static final ValueNotifier<int> changed = ValueNotifier<int>(0);

  /// 저장에 실패했을 때의 안내 (홈 화면이 듣는다)
  static ValueNotifier<String?> get saveError => Storage.error;

  static String uid() => '${DateTime.now().microsecondsSinceEpoch}-${_seq++}';

  /// 앱을 열 때: 저장소를 열고 작품들을 읽는다
  static Future<void> load() async {
    await Storage.init();
    projects.addAll(Storage.loadAll());
  }

  /// 바뀌었다고 알리고 저장을 예약한다
  static void touch() {
    changed.value++;
    saveSoon();
  }

  /// 잠깐 기다렸다가 한꺼번에 저장한다 (다음 단을 빠르게 눌러도 한 번만)
  static void saveSoon() {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 300), () => unawaited(saveNow()));
  }

  /// 기다리던 저장을 바로 한다 (앱을 내릴 때, 백업 전)
  static Future<void> saveNow() {
    _timer?.cancel();
    _timer = null;
    return Storage.saveAll(projects);
  }

  // ---- 작품 ----

  /// 새 작품: 도안 파일과 정보를 저장한 뒤 목록에 넣는다. 저장에 실패하면 예외 (목록은 그대로)
  static Future<void> addProject(Project p, Uint8List pdf, PdfDocument doc) async {
    await Storage.addProject(p, pdf);
    keepDoc(p.id, doc);
    projects.add(p);
    touch();
  }

  /// 작품과 그 도안, 사진을 지운다
  static Future<void> removeProject(Project p) async {
    projects.remove(p);
    forgetDoc(p.id);
    for (final id in p.info.photoIds) {
      _photos.remove(id);
    }
    await Storage.deleteProject(p.id, photos: p.info.photoIds);
    touch();
  }

  /// 백업에서 읽은 작품: 같은 작품은 바꾸고 나머지는 그대로 둔다
  static Future<void> putProjects(List<Project> ps, Map<String, Uint8List> files) async {
    for (final e in files.entries) {
      await Storage.putFile(e.key, Uint8List.fromList(e.value));
      _photos.remove(e.key);
    }
    for (final p in ps) {
      projects.removeWhere((x) => x.id == p.id);
      forgetDoc(p.id);
      projects.add(p);
      await Storage.putProject(p);
    }
    touch();
  }

  /// 저장된 파일 하나 (도안 PDF는 작품 id, 사진은 사진 id)
  static Future<Uint8List?> file(String id) => Storage.readFile(id);

  // ---- 사진 ----

  /// 한 번 읽은 사진은 기억해 둔다 (탭을 오갈 때 다시 읽지 않게)
  static final Map<String, Future<Uint8List?>> _photos = {};

  static Future<Uint8List?> photo(String id) => _photos.putIfAbsent(id, () => Storage.readFile(id));

  /// 사진을 저장하고 새 id를 돌려준다
  static Future<String> addPhoto(Uint8List bytes) async {
    final id = 'ph-${uid()}';
    await Storage.putFile(id, bytes);
    _photos[id] = Future.value(bytes);
    return id;
  }

  static Future<void> removePhotos(Iterable<String> ids) async {
    for (final id in [...ids]) {
      _photos.remove(id);
      await Storage.deleteFile(id);
    }
  }
}
