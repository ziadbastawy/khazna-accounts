import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models.dart';

const instagramGradient = LinearGradient(
  colors: [Color(0xFFF58529), Color(0xFFDD2A7B), Color(0xFF8134AF)],
);
const tiktokCyan = Color(0xFF25F4EE);
const tiktokRed = Color(0xFFFE2C55);

class PlatformBadge extends StatelessWidget {
  const PlatformBadge(this.platform, {super.key});
  final Platform platform;

  @override
  Widget build(BuildContext context) {
    final isIg = platform == Platform.instagram;
    final isBoth = platform == Platform.both;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        gradient: isIg
            ? instagramGradient
            : isBoth
                ? const LinearGradient(
                    colors: [Color(0xFFDD2A7B), Color(0xFF8134AF), Colors.black],
                    stops: [0, 0.45, 0.55],
                  )
                : null,
        color: isIg || isBoth ? null : Colors.black,
        borderRadius: BorderRadius.circular(999),
        border: isIg ? null : Border.all(color: Colors.white24),
      ),
      child: Text(
        platform.label,
        style: TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          shadows: isIg || isBoth
              ? null
              : const [
                  Shadow(color: tiktokCyan, offset: Offset(-1, 0)),
                  Shadow(color: tiktokRed, offset: Offset(1, 0)),
                ],
        ),
      ),
    );
  }
}

String formatWhen(DateTime d) {
  final date = DateFormat('EEE d MMM, h:mm a').format(d);
  return '$date · ${relative(d)}';
}

String relative(DateTime d) {
  final mins = d.difference(DateTime.now()).inMinutes;
  final abs = mins.abs();
  if (abs < 1) return 'now';
  final text = abs < 60
      ? '${abs}m'
      : abs < 48 * 60
          ? '${(abs / 60).round()}h'
          : '${(abs / 1440).round()}d';
  return mins > 0 ? 'in $text' : '$text ago';
}

class StatusDropdown extends StatelessWidget {
  const StatusDropdown({super.key, required this.value, required this.onChanged, this.dark = false});

  final PostStatus value;
  final ValueChanged<PostStatus> onChanged;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return DropdownButton<PostStatus>(
      value: value,
      isDense: true,
      underline: const SizedBox.shrink(),
      dropdownColor: dark ? const Color(0xFF222222) : null,
      style: TextStyle(color: dark ? Colors.white : Colors.black87, fontSize: 14),
      iconEnabledColor: dark ? Colors.white70 : null,
      items: [
        for (final s in PostStatus.values) DropdownMenuItem(value: s, child: Text(s.label)),
      ],
      onChanged: (s) {
        if (s != null && s != value) onChanged(s);
      },
    );
  }
}

/// Square-ish preview of a media file; videos show a play marker.
class MediaThumb extends StatelessWidget {
  const MediaThumb({super.key, required this.item, required this.url, this.size = 72});

  final MediaItem item;
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: Colors.black26,
      child: Icon(item.isVideo ? Icons.movie : Icons.image, color: Colors.white70),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: size,
        height: item.isVideo ? size * 16 / 9 * 0.75 : size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (!item.isVideo && url != null)
              Image.network(
                url!,
                fit: BoxFit.cover,
                cacheWidth: (size * 3).round(),
                errorBuilder: (_, _, _) => placeholder,
              )
            else
              placeholder,
            if (item.isVideo)
              const Positioned(
                left: 4,
                bottom: 4,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: Colors.black54),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    child: Text('▶ Reel', style: TextStyle(color: Colors.white, fontSize: 11)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
