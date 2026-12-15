import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'board_key.dart';
import 'screens/home_screen.dart';
import 'screens/setup_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ComoApp());
}

class ComoApp extends StatefulWidget {
  const ComoApp({super.key});

  @override
  State<ComoApp> createState() => _ComoAppState();
}

class _ComoAppState extends State<ComoApp> {
  String? _key;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    loadBoardKey().then((k) => setState(() {
          _key = k;
          _loading = false;
        }));
  }

  Future<void> _onKey(String key) async {
    await saveBoardKey(key);
    setState(() => _key = key);
  }

  Future<void> _onForget() async {
    await clearBoardKey();
    setState(() => _key = null);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Como',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF0C66E4),
        useMaterial3: true,
      ),
      home: _loading
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : _key == null
              ? SetupScreen(onKey: _onKey)
              : HomeScreen(api: BoardApi(_key!), onForgetKey: _onForget),
    );
  }
}
