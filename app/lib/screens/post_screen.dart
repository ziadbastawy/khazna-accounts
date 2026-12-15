import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../downloader.dart';
import '../models.dart';
import '../widgets/common.dart';

/// Everything needed to publish: media to save, caption to copy, status.
class PostScreen extends StatefulWidget {
  const PostScreen({super.key, required this.post, required this.urls, required this.onStatus});

  final Post post;
  final Map<String, String> urls;
  final Future<void> Function(PostStatus) onStatus;

  @override
  State<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends State<PostScreen> {
  final Set<String> _saving = {};
  final Set<String> _saved = {};

  Post get post => widget.post;

  void _toast(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _save(MediaItem item) async {
    final url = widget.urls[item.path];
    if (url == null) return _toast('Link expired, go back and refresh');
    setState(() => _saving.add(item.path));
    try {
      await saveToGallery(item, url);
      setState(() => _saved.add(item.path));
    } catch (e) {
      _toast('Could not save ${item.fileName}: $e');
    } finally {
      if (mounted) setState(() => _saving.remove(item.path));
    }
  }

  Future<void> _saveAll() async {
    for (final m in post.files) {
      if (!_saved.contains(m.path)) await _save(m);
    }
    if (mounted && _saved.length == post.files.length) {
      _toast('Saved to gallery (album "$galleryAlbum")');
    }
  }

  Future<void> _copySound() async {
    await Clipboard.setData(ClipboardData(text: post.sound));
    _toast('Sound copied');
  }

  Future<void> _copyCaption() async {
    await Clipboard.setData(ClipboardData(text: post.caption));
    _toast('Caption copied');
  }

  @override
  Widget build(BuildContext context) {
    final busy = _saving.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          PlatformBadge(post.platform),
          const SizedBox(width: 10),
          Expanded(
            child: Text(formatWhen(post.scheduledAt),
                style: const TextStyle(fontSize: 14), overflow: TextOverflow.ellipsis),
          ),
        ]),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Status
          Text('Status', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<PostStatus>(
            segments: [
              for (final s in PostStatus.values) ButtonSegment(value: s, label: Text(s.label)),
            ],
            selected: {post.status},
            onSelectionChanged: (sel) async {
              await widget.onStatus(sel.first);
              if (mounted) setState(() {});
            },
          ),
          const SizedBox(height: 24),

          // Media
          Row(children: [
            Text('Media · ${post.mediaSummary}', style: Theme.of(context).textTheme.titleSmall),
            const Spacer(),
            if (post.files.isNotEmpty)
              FilledButton.tonalIcon(
                onPressed: busy ? null : _saveAll,
                icon: const Icon(Icons.download),
                label: const Text('Save all'),
              ),
          ]),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in post.files)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (m == post.cover) const Text('Cover', style: TextStyle(fontSize: 12)),
                    MediaThumb(item: m, url: widget.urls[m.path], size: 104),
                    TextButton.icon(
                      onPressed: _saving.contains(m.path) ? null : () => _save(m),
                      icon: _saving.contains(m.path)
                          ? const SizedBox(
                              width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                          : Icon(_saved.contains(m.path) ? Icons.check : Icons.download, size: 18),
                      label: Text(_saved.contains(m.path) ? 'Saved' : 'Save'),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 24),

          // Caption
          Row(children: [
            Text('Caption', style: Theme.of(context).textTheme.titleSmall),
            const Spacer(),
            FilledButton.tonalIcon(
              onPressed: post.caption.isEmpty ? null : _copyCaption,
              icon: const Icon(Icons.copy),
              label: const Text('Copy'),
            ),
          ]),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: SelectableText(post.caption.isEmpty ? '(no caption)' : post.caption),
          ),
          if (post.sound.isNotEmpty) ...[
            const SizedBox(height: 24),
            Row(children: [
              Text('Sound', style: Theme.of(context).textTheme.titleSmall),
              const Spacer(),
              FilledButton.tonalIcon(
                onPressed: _copySound,
                icon: const Icon(Icons.music_note),
                label: const Text('Copy'),
              ),
            ]),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(post.sound),
            ),
          ],
        ],
      ),
    );
  }
}
