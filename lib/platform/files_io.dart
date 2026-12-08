// 앱(안드로이드): 저장할 곳을 골라 저장한다. 사진은 줄여 PNG로
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';

/// 파일을 내보낸다. 사용자가 닫으면 false
Future<bool> exportFile(Uint8List bytes, String name) async {
  final loc = await getSaveLocation(suggestedName: name);
  if (loc == null) return false;
  await XFile.fromData(bytes, name: name).saveTo(loc.path);
  return true;
}

/// 사진을 긴 변 [maxSide]px 이하로 줄인다. 열 수 없는 그림이면 null
Future<Uint8List?> shrinkPhoto(Uint8List bytes, {int maxSide = 1600}) async {
  try {
    final probe = await ui.instantiateImageCodec(bytes);
    final f0 = await probe.getNextFrame();
    final w0 = f0.image.width, h0 = f0.image.height;
    f0.image.dispose();
    final k = math.min(1.0, maxSide / math.max(w0, h0));
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: math.max(1, (w0 * k).round()), targetHeight: math.max(1, (h0 * k).round()));
    final img = (await codec.getNextFrame()).image;
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return data?.buffer.asUint8List();
  } catch (_) {
    return null;
  }
}
