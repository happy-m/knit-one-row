import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'data/store.dart';
import 'models/models.dart';
import 'screens/home_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await pdfrxFlutterInitialize();
  await Store.load();
  runApp(const KnitApp());
}

class KnitApp extends StatefulWidget {
  const KnitApp({super.key});

  @override
  State<KnitApp> createState() => _KnitAppState();
}

class _KnitAppState extends State<KnitApp> {
  // 앱을 내리거나 닫을 때 기다리던 저장을 바로 한다
  late final AppLifecycleListener _life = AppLifecycleListener(onHide: Store.saveNow, onPause: Store.saveNow);

  @override
  void initState() {
    super.initState();
    _life;
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '뜨개한단',
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      home: const HomeScreen(),
    );
  }
}
