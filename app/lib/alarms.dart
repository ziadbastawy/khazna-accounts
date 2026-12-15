import 'dart:convert';

import 'package:alarm/alarm.dart';
import 'dart:ui' show Color;

import 'models.dart';

/// How long before the post time the first alarm rings.
const reminderLead = Duration(minutes: 5);

enum AlarmKind {
  /// 5 minutes before: get the post ready.
  before,

  /// At the post time, only if the post is still Undone.
  atTime,
}

/// What an alarm is about, stored in the alarm's payload.
class AlarmInfo {
  AlarmInfo({
    required this.postId,
    required this.kind,
    required this.platform,
    required this.scheduledAt,
    required this.caption,
  });

  final String postId;
  final AlarmKind kind;
  final Platform platform;
  final DateTime scheduledAt;
  final String caption;

  String toPayload() => jsonEncode({
        'postId': postId,
        'kind': kind.name,
        'platform': platform.value,
        'scheduledAt': scheduledAt.toIso8601String(),
        'caption': caption,
      });

  static AlarmInfo? fromPayload(String? payload) {
    if (payload == null) return null;
    try {
      final j = jsonDecode(payload) as Map<String, dynamic>;
      return AlarmInfo(
        postId: j['postId'] as String,
        kind: AlarmKind.values.byName(j['kind'] as String),
        platform: Platform.parse(j['platform'] as String),
        scheduledAt: DateTime.parse(j['scheduledAt'] as String),
        caption: (j['caption'] as String?) ?? '',
      );
    } catch (_) {
      return null;
    }
  }
}

/// Stable alarm id for a post and alarm kind (positive 31-bit int).
int alarmId(String postId, AlarmKind kind) {
  // FNV-1a, so the id is the same in every isolate and after restarts.
  var h = 0x811c9dc5;
  for (final c in postId.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return ((h & 0x3fffffff) << 1) | kind.index;
}

/// Makes the phone's alarms match the posts: every Undone post in the future
/// gets an alarm 5 minutes before and one at the post time. Alarms of posts
/// that were started, finished, deleted or moved are cancelled.
Future<void> syncAlarms(List<Post> posts) async {
  final now = DateTime.now();
  final wanted = <int, AlarmSettings>{};

  for (final post in posts) {
    if (post.status != PostStatus.undone) continue;
    final times = {
      AlarmKind.before: post.scheduledAt.subtract(reminderLead),
      AlarmKind.atTime: post.scheduledAt,
    };
    for (final entry in times.entries) {
      if (!entry.value.isAfter(now)) continue;
      final id = alarmId(post.id, entry.key);
      wanted[id] = _settings(id, entry.value, AlarmInfo(
        postId: post.id,
        kind: entry.key,
        platform: post.platform,
        scheduledAt: post.scheduledAt,
        caption: post.caption,
      ));
    }
  }

  final existing = await Alarm.getAlarms();
  final ringing = Alarm.ringing.value.alarms.map((a) => a.id).toSet();

  for (final alarm in existing) {
    // Leave a ringing alarm alone: the person stops it themselves.
    if (!wanted.containsKey(alarm.id) && !ringing.contains(alarm.id)) {
      await Alarm.stop(alarm.id);
    }
  }
  final byId = {for (final a in existing) a.id: a};
  for (final settings in wanted.values) {
    final current = byId[settings.id];
    if (current != null &&
        current.dateTime == settings.dateTime &&
        current.payload == settings.payload) {
      continue; // already set as wanted
    }
    await Alarm.set(alarmSettings: settings);
  }
}

AlarmSettings _settings(int id, DateTime at, AlarmInfo info) {
  final time = _hhmm(info.scheduledAt);
  final title = info.kind == AlarmKind.before
      ? '${info.platform.label} post at $time: get it ready'
      : '${info.platform.label} post is due now ($time)';
  final body = info.caption.isEmpty
      ? 'Open Como to see the post.'
      : info.caption.replaceAll('\n', ' ');
  return AlarmSettings(
    id: id,
    dateTime: at,
    assetAudioPath: null, // the phone's default alarm sound
    loopAudio: true, // rings until stopped
    vibrate: true,
    warningNotificationOnKill: false,
    androidFullScreenIntent: true,
    androidStopAlarmOnTermination: false,
    androidStaleAfter: const Duration(minutes: 30),
    payload: info.toPayload(),
    volumeSettings: VolumeSettings.fade(
      fadeDuration: const Duration(seconds: 3),
    ),
    notificationSettings: NotificationSettings(
      title: title,
      body: body.length > 120 ? '${body.substring(0, 120)}…' : body,
      stopButton: 'Stop',
      iconColor: const Color(0xFF0C66E4),
      androidStopAlarmOnDismiss: false,
    ),
  );
}

/// A test alarm, to check sound and permissions.
Future<void> setTestAlarm() => Alarm.set(
      alarmSettings: _settings(
        1,
        DateTime.now().add(const Duration(seconds: 10)),
        AlarmInfo(
          postId: 'test',
          kind: AlarmKind.before,
          platform: Platform.instagram,
          scheduledAt: DateTime.now().add(reminderLead),
          caption: 'Test alarm. Press Stop to silence it.',
        ),
      ),
    );

String _hhmm(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '$h:$m ${d.hour < 12 ? 'AM' : 'PM'}';
}
