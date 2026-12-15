import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../models.dart';

/// Full-screen preview: plays a video, or shows a zoomable image.
class MediaViewer extends StatelessWidget {
  const MediaViewer({super.key, required this.item, required this.url});

  final MediaItem item;
  final String url;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(item.fileName, style: const TextStyle(fontSize: 14)),
      ),
      body: SafeArea(
        child: item.isVideo
            ? _VideoView(url: url)
            : InteractiveViewer(
                maxScale: 5,
                child: Center(child: Image.network(url, fit: BoxFit.contain)),
              ),
      ),
    );
  }
}

class _VideoView extends StatefulWidget {
  const _VideoView({required this.url});
  final String url;

  @override
  State<_VideoView> createState() => _VideoViewState();
}

class _VideoViewState extends State<_VideoView> {
  late final VideoPlayerController _c;
  String? _error;

  @override
  void initState() {
    super.initState();
    _c = VideoPlayerController.networkUrl(Uri.parse(widget.url))
      ..setLooping(true)
      ..addListener(() {
        if (mounted) setState(() {});
      });
    _c.initialize().then((_) => _c.play()).catchError((Object e) {
      if (mounted) setState(() => _error = 'Could not play this video: $e');
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  String _fmt(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, style: const TextStyle(color: Colors.white70)),
        ),
      );
    }
    if (!_c.value.isInitialized) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    final v = _c.value;
    return Column(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: () => v.isPlaying ? _c.pause() : _c.play(),
            child: Center(
              child: AspectRatio(
                aspectRatio: v.aspectRatio,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    VideoPlayer(_c),
                    if (!v.isPlaying)
                      const Icon(Icons.play_circle_fill, size: 72, color: Colors.white70),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Row(
            children: [
              IconButton(
                color: Colors.white,
                icon: Icon(v.isPlaying ? Icons.pause : Icons.play_arrow),
                onPressed: () => v.isPlaying ? _c.pause() : _c.play(),
              ),
              Expanded(
                child: VideoProgressIndicator(
                  _c,
                  allowScrubbing: true,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
              const SizedBox(width: 12),
              Text('${_fmt(v.position)} / ${_fmt(v.duration)}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        ),
      ],
    );
  }
}
