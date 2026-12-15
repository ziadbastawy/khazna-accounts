import 'dart:io';

import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'models.dart';

const galleryAlbum = 'Como';

/// Downloads a media file and saves it into the phone's gallery (album "Como"),
/// so it is ready to pick from Instagram or TikTok.
Future<void> saveToGallery(MediaItem item, String url) async {
  if (!await Gal.hasPermission(toAlbum: true)) {
    final granted = await Gal.requestPermission(toAlbum: true);
    if (!granted) throw Exception('Gallery permission was denied');
  }

  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/${DateTime.now().millisecondsSinceEpoch}-${item.fileName}');
  final res = await http.get(Uri.parse(url));
  if (res.statusCode != 200) throw Exception('Download failed (HTTP ${res.statusCode})');
  await file.writeAsBytes(res.bodyBytes);

  try {
    if (item.isVideo) {
      await Gal.putVideo(file.path, album: galleryAlbum);
    } else {
      await Gal.putImage(file.path, album: galleryAlbum);
    }
  } finally {
    if (await file.exists()) await file.delete();
  }
}
