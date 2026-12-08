// 작품과 파트. 바뀌면 Store.touch()로 알리고, storage.dart가 저장한다
import 'package:flutter/foundation.dart' show ValueNotifier;

import 'project.dart';
import 'storage.dart';

export 'part.dart';
export 'project.dart';
export 'seg.dart';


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
