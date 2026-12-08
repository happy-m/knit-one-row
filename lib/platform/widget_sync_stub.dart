// 웹: 홈 화면 위젯이 없다
class WidgetSync {
  static Future<void> init() async {}
  static Future<bool> pull() async => false;
  static Future<void> publish() async {}
  static Future<Uri?> launchedUri() async => null;
  static Stream<Uri?> get clicks => const Stream.empty();
}
