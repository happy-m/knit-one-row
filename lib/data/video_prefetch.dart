// 참고 영상 미리 찾기: 도안 PDF의 QR 코드·링크를 뒤에서 찾아 둔다.
// 작품을 만들 때 시작하고, '영상' 버튼은 찾아 둔 결과를 바로 보여 준다 (아직 찾는 중이면 그것만 기다린다)
import 'package:flutter/foundation.dart' show ValueNotifier;

import '../logic/videos.dart';
import '../models/models.dart';
import 'store.dart';

class VideoPrefetch {
  static final Map<String, Future<List<Video>?>> _running = {};

  /// 지금 찾는 중인 쪽 (지금, 전체). 찾는 중이 아니면 null
  static final Map<String, ValueNotifier<(int, int)?>> progress = {};

  static bool isRunning(Project p) => _running.containsKey(p.id);

  /// 찾기 시작 (이미 찾았거나 찾는 중이면 그대로). 끝나면 작품의 영상 목록에 넣는다
  static Future<List<Video>?> start(Project p, {bool again = false}) {
    final run = _running[p.id];
    if (run != null) return run;
    if (p.videosScanned && !again) return Future.value(p.videos);
    final note = progress.putIfAbsent(p.id, () => ValueNotifier(null));
    final f = () async {
      try {
        final doc = await p.openDoc();
        final found = await scanVideos(doc, (n, total) => note.value = (n, total));
        if (Store.projects.contains(p)) {
          p
            ..videos = mergeVideos(p.videos, found)
            ..videosScanned = true;
          Store.touch();
        }
        return found;
      } catch (_) {
        return null;
      } finally {
        note.value = null;
        _running.remove(p.id);
      }
    }();
    _running[p.id] = f;
    return f;
  }
}
