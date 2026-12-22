import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'data/cloud.dart';
import 'data/store.dart';
import 'models/models.dart';
import 'platform/widget_sync.dart';
import 'screens/home_screen.dart';
import 'screens/open_part.dart';
import 'screens/project_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await pdfrxFlutterInitialize();
  await Store.load();
  Store.afterSave = () async {
    await WidgetSync.publish();
    unawaited(Cloud.afterSave()); // 서버는 기다리지 않는다 (인터넷이 느려도 저장은 끝난다)
  };
  await WidgetSync.init();
  await Cloud.init();
  runApp(const KnitApp());
}

class KnitApp extends StatefulWidget {
  const KnitApp({super.key});

  @override
  State<KnitApp> createState() => _KnitAppState();
}

class _KnitAppState extends State<KnitApp> {
  final _nav = GlobalKey<NavigatorState>();
  StreamSubscription<Uri?>? _clicks;

  // 앱을 내리거나 닫을 때 기다리던 저장을 바로 한다. 다시 열면 홈 화면 위젯에서 옮긴 단을 반영한다
  late final AppLifecycleListener _life = AppLifecycleListener(
    onHide: Store.saveNow,
    onPause: Store.saveNow,
    onResume: () => unawaited(WidgetSync.pull()),
  );

  @override
  void initState() {
    super.initState();
    _life;
    // 홈 화면 위젯을 눌러 열었으면 그 파트의 뜨기 화면으로
    WidgetSync.launchedUri().then(_fromWidget);
    _clicks = WidgetSync.clicks.listen(_fromWidget);
  }

  /// 위젯을 누르면: 마지막으로 뜬 작품의 이어 뜰 파트를 연다 (없으면 작품 화면)
  Future<void> _fromWidget(Uri? uri) async {
    if (uri == null || uri.host != 'open') return;
    await WidgetSync.pull();
    final projects = [...Store.projects]..sort((a, b) => b.updated.compareTo(a.updated));
    final p = projects.firstOrNull;
    if (p == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final nav = _nav.currentState;
      if (nav == null) return;
      nav.popUntil((r) => r.isFirst);
      final part = p.currentPart;
      final ready = part != null && (part.status == PartStatus.ready || part.status == PartStatus.active);
      nav.push(MaterialPageRoute<void>(builder: (_) => ready ? partScreen(p, part) : ProjectScreen(project: p)));
    });
  }

  @override
  void dispose() {
    _clicks?.cancel();
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '뜨개한단',
      navigatorKey: _nav,
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      home: const HomeScreen(),
    );
  }
}
