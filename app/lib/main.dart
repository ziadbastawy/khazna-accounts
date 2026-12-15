import 'dart:async';

import 'package:alarm/alarm.dart';
import 'package:alarm/utils/alarm_set.dart';
import 'package:material_ui/material_ui.dart';

import 'alarms.dart';
import 'api.dart';
import 'background.dart';
import 'board_key.dart';
import 'models.dart';
import 'screens/home_screen.dart';
import 'screens/ring_screen.dart';
import 'screens/setup_screen.dart';

final navigatorKey = GlobalKey<NavigatorState>();
final homeKey = GlobalKey<HomeScreenState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Alarm.init();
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
  StreamSubscription<AlarmSet>? _ringSub;
  int? _showingAlarmId;

  @override
  void initState() {
    super.initState();
    loadBoardKey().then((k) async {
      setState(() {
        _key = k;
        _loading = false;
      });
      if (k != null) await startBackgroundSync();
    });
    _ringSub = Alarm.ringing.listen(_onRinging);
    // When an alarm opened the app, the navigator is only ready after the
    // first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => _onRinging(Alarm.ringing.value));
  }

  @override
  void dispose() {
    _ringSub?.cancel();
    super.dispose();
  }

  /// Shows the full-screen alarm page for the first ringing alarm.
  Future<void> _onRinging(AlarmSet set) async {
    if (set.alarms.isEmpty || _showingAlarmId != null) return;
    final alarm = set.alarms.first;
    final nav = navigatorKey.currentState;
    if (nav == null) return;
    _showingAlarmId = alarm.id;
    await nav.push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => RingScreen(alarm: alarm, onStartPost: _startPost),
    ));
    _showingAlarmId = null;
    // Another alarm may still be ringing.
    final still = Alarm.ringing.value;
    if (still.alarms.isNotEmpty) _onRinging(still);
  }

  /// From the alarm page: mark the post In progress, which also cancels its
  /// remaining alarm.
  Future<void> _startPost(String postId) async {
    final key = _key;
    if (key != null) {
      try {
        final api = BoardApi(key);
        await api.updateStatus(postId, PostStatus.inProgress);
        await syncAlarms(await api.fetchPosts());
      } catch (_) {
        // Offline: the at-time alarm may still ring; it can be stopped too.
      }
    }
    navigatorKey.currentState?.maybePop();
    homeKey.currentState?.refresh(silent: true);
  }

  Future<void> _onKey(String key) async {
    await saveBoardKey(key);
    setState(() => _key = key);
    await startBackgroundSync();
  }

  Future<void> _onForget() async {
    await clearBoardKey();
    await syncAlarms(const []); // cancel all alarms
    setState(() => _key = null);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Como',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF0C66E4),
        useMaterial3: true,
      ),
      home: _loading
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : _key == null
              ? SetupScreen(onKey: _onKey)
              : HomeScreen(key: homeKey, api: BoardApi(_key!), onForgetKey: _onForget),
    );
  }
}
