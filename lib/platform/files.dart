// 기기에 따라 다른 파일 일: 파일 내보내기, 사진 줄이기. 웹은 files_web.dart, 앱은 files_io.dart
export 'files_io.dart' if (dart.library.js_interop) 'files_web.dart';
