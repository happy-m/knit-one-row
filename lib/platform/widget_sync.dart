// 홈 화면 위젯 연결. 안드로이드 앱에서만 동작하고, 웹에서는 아무 일도 하지 않는다
export 'widget_sync_stub.dart' if (dart.library.io) 'widget_sync_io.dart';
