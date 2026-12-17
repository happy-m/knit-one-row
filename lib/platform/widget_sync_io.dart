// 홈 화면 위젯 (안드로이드).
// - 앱은 저장할 때마다 마지막으로 뜬 파트를 위젯 저장소에 적고 위젯을 다시 그린다 (publish)
// - 위젯 버튼은 앱이 꺼져 있어도 뒤에서 widgetTap을 실행한다. 이때는 앱 저장소(Hive)를 열지 않고
//   위젯 저장소에 둔 파트 사본으로 단을 옮긴다 (두 곳에서 동시에 Hive를 열면 망가질 수 있어서)
// - 앱이 다시 열리면 위젯에서 옮긴 단을 작품에 반영한다 (pull)
import 'dart:convert';
import 'dart:io';

import 'package:home_widget/home_widget.dart';
import 'package:path_provider/path_provider.dart';

import '../data/store.dart';
import '../logic/widget_view.dart';
import '../models/models.dart';

const _provider = 'KnitWidgetProvider';
// 위젯 클래스 전체 이름. dev 앱은 패키지 이름 끝에 .dev가 붙어 짧은 이름으로는 못 찾으니 항상 전체 이름으로 부른다
const _providerClass = 'io.github.happym.knit_one_row.$_provider';

Future<String?> _get(String key) => HomeWidget.getWidgetData<String>(key);
Future<void> _put(String key, String value) => HomeWidget.saveWidgetData<String>(key, value);

Future<void> _putView(Map<String, String> v) async {
  // 상태가 바뀌면 이전 글자가 남지 않게 모든 칸을 다시 적는다
  for (final k in const ['w_state', 'w_title', 'w_message', 'w_project', 'w_part', 'w_row', 'w_total', 'w_side', 'w_pill', 'w_sub', 'w_pct']) {
    await _put(k, v[k] ?? '');
  }
}

class WidgetSync {
  static bool get _on => Platform.isAndroid;

  /// 앱을 열 때: 위젯 버튼이 부를 함수를 등록하고, 위젯에서 옮긴 단을 반영한 뒤 위젯을 맞춘다
  static Future<void> init() async {
    if (!_on) return;
    try {
      await HomeWidget.registerInteractivityCallback(widgetTap);
      await pull();
      await publish();
    } catch (_) {}
  }

  /// 위젯에서 옮긴 단을 작품에 반영한다. 반영한 게 있으면 true
  static Future<bool> pull() async {
    if (!_on) return false;
    try {
      final changed = int.tryParse(await _get('w_changed') ?? '') ?? 0;
      if (changed <= 0) return false;
      await _put('w_changed', '0');
      final pid = await _get('w_project_id');
      final json = await _get('w_part_json');
      if (pid == null || json == null) return false;
      final w = Part.fromJson((jsonDecode(json) as Map).cast<String, dynamic>());
      final project = Store.projects.where((x) => x.id == pid).firstOrNull;
      final part = project?.parts.where((x) => x.id == w.id).firstOrNull;
      if (project == null || part == null) return false;
      part
        ..row = w.row
        ..done = w.done
        ..rep = w.rep
        ..rr = w.rr
        ..touched = w.touched
        ..mark = null;
      if (changed > project.updated) project.updated = changed;
      Store.touch();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 마지막으로 뜬 파트를 위젯에 적고 다시 그린다
  static Future<void> publish() async {
    if (!_on) return;
    try {
      // 위젯에서 옮긴 단이 아직 반영 안 됐으면 먼저 반영 (덮어쓰지 않게)
      if ((int.tryParse(await _get('w_changed') ?? '') ?? 0) > 0) await pull();
      final projects = [...Store.projects]..sort((a, b) => b.updated.compareTo(a.updated));
      final project = projects.firstOrNull;
      final part = project?.currentPart;
      await _putView(widgetView(project, part));
      await _put('w_project_id', project?.id ?? '');
      await _put('w_part_json', part == null ? '' : jsonEncode(part.toJson()));
      if (project != null && await _get('w_cover_id') != project.id) {
        final bytes = await Store.cover(project);
        if (bytes != null) {
          final dir = await getApplicationSupportDirectory();
          final f = File('${dir.path}/widget_cover.png');
          await f.writeAsBytes(bytes, flush: true);
          await _put('w_cover', f.path);
          await _put('w_cover_id', project.id);
        }
      }
      await HomeWidget.updateWidget(qualifiedAndroidName: _providerClass);
    } catch (_) {}
  }

  /// 위젯을 눌러 앱이 열렸으면 그 주소 (knitonerow://open)
  static Future<Uri?> launchedUri() async {
    if (!_on) return null;
    try {
      return await HomeWidget.initiallyLaunchedFromHomeWidget();
    } catch (_) {
      return null;
    }
  }

  /// 앱이 켜져 있을 때 위젯을 누른 것
  static Stream<Uri?> get clicks => _on ? HomeWidget.widgetClicked : const Stream.empty();
}

/// 위젯 버튼 (뒤에서 따로 실행된다): knitonerow://next 또는 knitonerow://prev
@pragma('vm:entry-point')
Future<void> widgetTap(Uri? uri) async {
  final action = uri?.host ?? '';
  final json = await _get('w_part_json');
  final pid = await _get('w_project_id');
  if (json == null || json.isEmpty || pid == null) return;
  final part = Part.fromJson((jsonDecode(json) as Map).cast<String, dynamic>());
  if (!widgetStep(part, action)) return;
  // 화면에 보일 글자는 작품 이름만 있으면 되므로, 이름만 가진 작품으로 계산한다
  final name = await _get('w_project') ?? '';
  final shell = Project(id: pid, name: name, size: '', fileName: '', fileSize: 0, pages: 0, created: 0);
  await _putView(widgetView(shell, part));
  await _put('w_part_json', jsonEncode(part.toJson()));
  await _put('w_changed', '${DateTime.now().millisecondsSinceEpoch}');
  await HomeWidget.updateWidget(qualifiedAndroidName: _providerClass);
}
