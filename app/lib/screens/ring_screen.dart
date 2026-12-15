import 'package:alarm/alarm.dart';
import 'package:material_ui/material_ui.dart';

import '../alarms.dart';
import '../models.dart';
import '../widgets/common.dart';

/// Full-screen view shown while an alarm rings (also over the lock screen).
class RingScreen extends StatelessWidget {
  const RingScreen({super.key, required this.alarm, required this.onStartPost});

  final AlarmSettings alarm;

  /// Stops the alarm and moves the post to In progress.
  final Future<void> Function(String postId) onStartPost;

  @override
  Widget build(BuildContext context) {
    final info = AlarmInfo.fromPayload(alarm.payload);
    final isTikTok = info?.platform == Platform.tiktok;
    final heading = info == null
        ? 'Post reminder'
        : info.kind == AlarmKind.before
            ? 'Post in ${reminderLead.inMinutes} minutes'
            : 'Post is due now';

    Future<void> stop() async {
      await Alarm.stop(alarm.id);
      if (context.mounted) Navigator.of(context).maybePop();
    }

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: isTikTok ? const Color(0xFF121212) : const Color(0xFFFFF4F8),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(),
                const Icon(Icons.alarm, size: 72, color: Color(0xFFDD2A7B)),
                const SizedBox(height: 16),
                Text(
                  heading,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: isTikTok ? Colors.white : Colors.black87,
                  ),
                ),
                if (info != null) ...[
                  const SizedBox(height: 12),
                  Center(child: PlatformBadge(info.platform)),
                  const SizedBox(height: 8),
                  Text(
                    formatWhen(info.scheduledAt),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: isTikTok ? Colors.white70 : Colors.black54),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    info.caption,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: isTikTok ? Colors.white : Colors.black87),
                  ),
                ],
                const Spacer(),
                if (info != null && info.postId != 'test')
                  FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                    onPressed: () async {
                      await Alarm.stop(alarm.id);
                      await onStartPost(info.postId);
                    },
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Start now (In progress)'),
                  ),
                const SizedBox(height: 12),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    foregroundColor: isTikTok ? Colors.white : null,
                  ),
                  onPressed: stop,
                  child: const Text('Stop alarm'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
