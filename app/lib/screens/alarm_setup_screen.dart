import 'package:alarm/alarm.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../alarms.dart';

/// Checks the permissions alarms need and lets the person fix each one.
class AlarmSetupScreen extends StatefulWidget {
  const AlarmSetupScreen({super.key});

  @override
  State<AlarmSetupScreen> createState() => _AlarmSetupScreenState();
}

class _Item {
  const _Item(this.permission, this.title, this.why);
  final Permission permission;
  final String title;
  final String why;
}

const _items = [
  _Item(Permission.notification, 'Notifications',
      'The alarm shows as a notification with a Stop button.'),
  _Item(Permission.scheduleExactAlarm, 'Alarms & reminders',
      'Lets the alarm ring at the exact minute.'),
  _Item(Permission.ignoreBatteryOptimizations, 'No battery restrictions',
      'Lets Como check for new posts in the background, even when closed.'),
];

/// True when everything an alarm needs is allowed.
Future<bool> alarmPermissionsOk() async {
  for (final item in _items) {
    if (!await item.permission.isGranted) return false;
  }
  return true;
}

class _AlarmSetupScreenState extends State<AlarmSetupScreen> with WidgetsBindingObserver {
  final Map<Permission, bool> _granted = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from the system settings page.
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    for (final item in _items) {
      _granted[item.permission] = await item.permission.isGranted;
    }
    if (mounted) setState(() {});
  }

  Future<void> _fix(Permission p) async {
    final status = await p.request();
    if (status.isPermanentlyDenied) await openAppSettings();
    await _check();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Alarm setup')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Como rings like an alarm 5 minutes before each post, and again at the post '
            'time if it is still Undone. Allow the items below so it can ring even when '
            'the phone is locked or the app is closed.',
          ),
          const SizedBox(height: 16),
          for (final item in _items)
            Card(
              child: ListTile(
                leading: Icon(
                  _granted[item.permission] == true ? Icons.check_circle : Icons.error_outline,
                  color: _granted[item.permission] == true ? Colors.green : Colors.orange,
                ),
                title: Text(item.title),
                subtitle: Text(item.why),
                trailing: _granted[item.permission] == true
                    ? null
                    : TextButton(onPressed: () => _fix(item.permission), child: const Text('Allow')),
              ),
            ),
          const SizedBox(height: 16),
          const Text(
            'On Xiaomi, Oppo, Samsung and similar phones, also allow "Autostart" for Como '
            'in the phone settings if you have that option.',
            style: TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () async {
              await setTestAlarm();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Test alarm in 10 seconds. Try locking the phone.'),
              ));
            },
            icon: const Icon(Icons.alarm),
            label: const Text('Test alarm (rings in 10 seconds)'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => Alarm.stop(1),
            child: const Text('Cancel test alarm'),
          ),
        ],
      ),
    );
  }
}
