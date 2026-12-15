import 'package:material_ui/material_ui.dart';

import '../models.dart';
import 'common.dart';

/// Card in the list. Instagram posts are light with the Instagram gradient on
/// the side; TikTok posts are dark with TikTok's cyan and red.
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.urls,
    required this.onTap,
    required this.onStatus,
  });

  final Post post;
  final Map<String, String> urls;
  final VoidCallback onTap;
  final ValueChanged<PostStatus> onStatus;

  @override
  Widget build(BuildContext context) {
    final isTikTok = post.platform == Platform.tiktok;
    final fg = isTikTok ? Colors.white : Colors.black87;
    final muted = isTikTok ? Colors.white60 : Colors.black54;
    final overdueColor = isTikTok ? tiktokRed : Theme.of(context).colorScheme.error;

    final body = Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  PlatformBadge(post.platform),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      formatWhen(post.scheduledAt),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: post.isOverdue ? overdueColor : muted,
                        fontWeight: post.isOverdue ? FontWeight.w700 : FontWeight.normal,
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                Text(
                  post.caption.isEmpty ? 'No caption' : post.caption,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: post.caption.isEmpty ? muted : fg),
                ),
                if (post.sound.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '♪ ${post.sound}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                ],
                const SizedBox(height: 4),
                Row(children: [
                  StatusDropdown(value: post.status, onChanged: onStatus, dark: isTikTok),
                  const Spacer(),
                  Text(post.mediaSummary, style: TextStyle(fontSize: 12, color: muted)),
                ]),
              ],
            ),
          ),
          if (post.files.isNotEmpty) ...[
            const SizedBox(width: 12),
            // The cover, when there is one, is the best preview.
            MediaThumb(
              item: post.cover ?? post.media.first,
              url: urls[(post.cover ?? post.media.first).path],
            ),
          ],
        ],
      ),
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      color: isTikTok
          ? const Color(0xFF121212)
          : post.isOverdue
              ? const Color(0xFFFFF1EE)
              : Colors.white,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 5,
                decoration: BoxDecoration(
                  gradient: isTikTok
                      ? const LinearGradient(colors: [tiktokCyan, tiktokRed])
                      : post.platform == Platform.both
                          ? const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xFFDD2A7B), Color(0xFFDD2A7B), tiktokCyan, tiktokCyan],
                              stops: [0, 0.5, 0.5, 1],
                            )
                          : const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFFF58529), Color(0xFFDD2A7B), Color(0xFF8134AF)],
                        ),
                ),
              ),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}
