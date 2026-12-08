// 웹: navigator.storage.persist()로 저장소를 지우지 말아 달라고 부탁한다
import 'dart:js_interop';

import 'package:web/web.dart' as web;

Future<void> askPersist() async {
  try {
    await web.window.navigator.storage.persist().toDart;
  } catch (_) {
    // 지원하지 않는 브라우저는 그냥 넘어간다
  }
}
