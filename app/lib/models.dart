enum Platform {
  instagram('instagram', 'Instagram'),
  tiktok('tiktok', 'TikTok'),
  both('both', 'Instagram + TikTok');

  const Platform(this.value, this.label);
  final String value;
  final String label;

  static Platform parse(String v) =>
      Platform.values.firstWhere((p) => p.value == v, orElse: () => Platform.instagram);
}

enum PostStatus {
  undone('undone', 'Undone'),
  inProgress('in_progress', 'In progress'),
  done('done', 'Done');

  const PostStatus(this.value, this.label);
  final String value;
  final String label;

  static PostStatus parse(String v) =>
      PostStatus.values.firstWhere((s) => s.value == v, orElse: () => PostStatus.undone);
}

class MediaItem {
  MediaItem({required this.path, required this.isVideo, this.name, this.size});

  final String path;
  final bool isVideo;
  final String? name;
  final int? size;

  factory MediaItem.fromJson(Map<String, dynamic> j) => MediaItem(
        path: j['path'] as String,
        isVideo: j['type'] == 'video',
        name: j['name'] as String?,
        size: (j['size'] as num?)?.toInt(),
      );

  /// File name to use when saving to the phone.
  String get fileName => name ?? path.split('/').last;
}

class Post {
  Post({
    required this.id,
    required this.platform,
    required this.caption,
    required this.sound,
    required this.scheduledAt,
    required this.status,
    required this.media,
    required this.cover,
    required this.updatedAt,
  });

  final String id;
  final Platform platform;
  final String caption;

  /// Sound to use: a link or a name (free text, may be empty).
  final String sound;
  final DateTime scheduledAt;
  PostStatus status;
  List<MediaItem> media;
  /// Optional cover image (for example a reel's cover).
  MediaItem? cover;
  final DateTime updatedAt;

  /// Every stored file: media plus the cover.
  List<MediaItem> get files => [...media, ?cover];

  factory Post.fromJson(Map<String, dynamic> j) => Post(
        id: j['id'] as String,
        platform: Platform.parse(j['platform'] as String),
        caption: (j['caption'] as String?) ?? '',
        sound: (j['sound'] as String?) ?? '',
        scheduledAt: DateTime.parse(j['scheduled_at'] as String).toLocal(),
        status: PostStatus.parse(j['status'] as String),
        media: ((j['media'] as List?) ?? const [])
            .map((m) => MediaItem.fromJson(Map<String, dynamic>.from(m as Map)))
            .toList(),
        cover: j['cover'] == null ? null : MediaItem.fromJson(Map<String, dynamic>.from(j['cover'] as Map)),
        updatedAt: DateTime.parse(j['updated_at'] as String).toLocal(),
      );

  bool get isOverdue => status == PostStatus.undone && scheduledAt.isBefore(DateTime.now());

  String get mediaSummary {
    if (files.isEmpty) return status == PostStatus.done ? 'Media cleared' : 'No media';
    final main = media.isEmpty
        ? null
        : media.first.isVideo
            ? '1 video'
            : media.length == 1
                ? '1 photo'
                : '${media.length} photos';
    return [?main, if (cover != null) 'cover'].join(' + ');
  }
}
