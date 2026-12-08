// 도안 PDF 열기: 작품마다 한 번 저장소에서 읽어 열고, 연 것은 기억해 둔다
import 'package:pdfrx/pdfrx.dart';

import '../models/models.dart';
import 'storage.dart';

final Map<String, PdfDocument> _open = {};
final Map<String, Future<PdfDocument>> _opening = {};

/// 이미 연 도안을 기억해 둔다 (새 작품을 만들 때)
void keepDoc(String projectId, PdfDocument doc) => _open[projectId] = doc;

/// 작품을 지울 때 연 도안도 잊는다
void forgetDoc(String projectId) {
  _open.remove(projectId);
  _opening.remove(projectId);
}

extension ProjectDoc on Project {
  /// 도안 PDF. 처음 부를 때 저장소에서 읽어 연다 (작품마다 한 번)
  Future<PdfDocument> openDoc() {
    final d = _open[id];
    if (d != null) return Future.value(d);
    return _opening[id] ??= () async {
      try {
        final bytes = await Storage.readFile(id);
        if (bytes == null) throw StateError('도안 파일을 찾을 수 없습니다');
        final doc = await PdfDocument.openData(bytes, sourceName: fileName);
        _open[id] = doc;
        return doc;
      } catch (_) {
        _opening.remove(id); // 다음에 다시 시도할 수 있게
        rethrow;
      }
    }();
  }
}
