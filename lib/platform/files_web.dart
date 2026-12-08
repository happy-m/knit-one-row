// 웹: 공유 시트(아이폰 '파일에 저장')로 내보내고, 안 되면 내려받기. 사진은 캔버스로 줄여 JPEG로
import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// 파일을 내보낸다. 사용자가 공유 시트를 닫으면 false
Future<bool> exportFile(Uint8List bytes, String name) async {
  final file = web.File(<web.BlobPart>[bytes.toJS].toJS, name, web.FilePropertyBag(type: 'application/octet-stream'));
  final nav = web.window.navigator;
  final data = web.ShareData(files: <web.File>[file].toJS);
  var canShare = false;
  try {
    canShare = nav.canShare(data);
  } catch (_) {}
  if (canShare) {
    try {
      await nav.share(data).toDart;
      return true;
    } catch (e) {
      // 사용자가 닫은 경우 (AbortError)
      if (e.toString().contains('Abort')) return false;
    }
  }
  final url = web.URL.createObjectURL(file);
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = name;
  web.document.body!.append(a);
  a.click();
  a.remove();
  Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
  return true;
}

/// 사진을 긴 변 [maxSide]px 이하 JPEG로 줄인다. 열 수 없는 그림이면 null
Future<Uint8List?> shrinkPhoto(Uint8List bytes, {int maxSide = 1600}) async {
  try {
    final blob = web.Blob(<web.BlobPart>[bytes.toJS].toJS);
    final bmp = await web.window.createImageBitmap(blob).toDart;
    final k = math.min(1.0, maxSide / math.max(bmp.width, bmp.height));
    final w = math.max(1, (bmp.width * k).round()), h = math.max(1, (bmp.height * k).round());
    final canvas = web.HTMLCanvasElement()
      ..width = w
      ..height = h;
    final ctx = canvas.getContext('2d')! as web.CanvasRenderingContext2D;
    ctx.drawImage(bmp, 0, 0, w, h);
    bmp.close();
    final done = Completer<web.Blob?>();
    canvas.toBlob(((web.Blob? b) => done.complete(b)).toJS, 'image/jpeg', 0.85.toJS);
    final out = await done.future;
    if (out == null) return null;
    return (await out.arrayBuffer().toDart).toDart.asUint8List();
  } catch (_) {
    return null;
  }
}
