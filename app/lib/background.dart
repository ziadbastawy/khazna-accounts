import 'dart:ui' show DartPluginRegistrant;

import 'package:alarm/alarm.dart';
import 'package:flutter/widgets.dart' show WidgetsFlutterBinding;
import 'package:workmanager/workmanager.dart';

import 'alarms.dart';
import 'api.dart';
import 'board_key.dart';

const syncTaskName = 'como-sync';

/// Runs in the background about every 15 minutes (Android's minimum), even
/// when the app is closed: fetches the posts and updates the alarms, so a
/// post added on the website gets its alarm without opening the app.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    try {
      final key = await loadBoardKey();
      if (key == null) return true;
      await Alarm.init();
      final posts = await BoardApi(key).fetchPosts();
      await syncAlarms(posts);
      return true;
    } catch (_) {
      return false; // WorkManager retries later
    }
  });
}

Future<void> startBackgroundSync() async {
  await Workmanager().initialize(callbackDispatcher);
  await Workmanager().registerPeriodicTask(
    syncTaskName,
    syncTaskName,
    frequency: const Duration(minutes: 15),
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
  );
}
