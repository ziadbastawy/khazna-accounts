import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'models.dart';

class ApiException implements Exception {
  ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Talks to Supabase's REST and Storage APIs directly. Every request carries
/// the board key in `x-board-key`; the database rejects anything without it.
class BoardApi {
  BoardApi(this.boardKey, {http.Client? client}) : _http = client ?? http.Client();

  final String boardKey;
  final http.Client _http;

  Map<String, String> get _headers => {
        'apikey': supabasePublishableKey,
        'x-board-key': boardKey,
        'Content-Type': 'application/json',
      };

  Uri _rest(String path, [Map<String, String>? query]) =>
      Uri.parse('$supabaseUrl/rest/v1/$path').replace(queryParameters: query);

  /// True when the key is the board's current key.
  Future<bool> checkKey() async {
    final res = await _http.post(_rest('rpc/has_board_key'), headers: _headers, body: '{}');
    _ensureOk(res);
    return jsonDecode(res.body) == true;
  }

  Future<List<Post>> fetchPosts() async {
    final res = await _http.get(
      _rest('posts', {'select': '*', 'order': 'scheduled_at.asc'}),
      headers: _headers,
    );
    _ensureOk(res);
    final list = jsonDecode(res.body) as List;
    return list.map((j) => Post.fromJson(Map<String, dynamic>.from(j as Map))).toList();
  }

  /// Changes the status. With [clearMedia] the post's media list is emptied
  /// too (call [removeFiles] afterwards to free the storage).
  Future<void> updateStatus(String postId, PostStatus status, {bool clearMedia = false}) async {
    final res = await _http.patch(
      _rest('posts', {'id': 'eq.$postId'}),
      headers: {..._headers, 'Prefer': 'return=minimal'},
      body: jsonEncode({'status': status.value, if (clearMedia) ...{'media': [], 'cover': null}}),
    );
    _ensureOk(res);
  }

  Future<void> removeFiles(List<String> paths) async {
    if (paths.isEmpty) return;
    final req = http.Request('DELETE', Uri.parse('$supabaseUrl/storage/v1/object/$mediaBucket'))
      ..headers.addAll(_headers)
      ..body = jsonEncode({'prefixes': paths});
    final res = await http.Response.fromStream(await _http.send(req));
    _ensureOk(res);
  }

  /// Temporary download links for media files (valid for [expiresIn] seconds).
  Future<Map<String, String>> signedUrls(List<String> paths, {int expiresIn = 3600}) async {
    if (paths.isEmpty) return {};
    final res = await _http.post(
      Uri.parse('$supabaseUrl/storage/v1/object/sign/$mediaBucket'),
      headers: _headers,
      body: jsonEncode({'expiresIn': expiresIn, 'paths': paths}),
    );
    _ensureOk(res);
    final out = <String, String>{};
    for (final item in jsonDecode(res.body) as List) {
      final m = item as Map;
      final signed = m['signedURL'] as String?;
      if (signed != null) out[m['path'] as String] = '$supabaseUrl/storage/v1$signed';
    }
    return out;
  }

  void _ensureOk(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) return;
    String msg = 'HTTP ${res.statusCode}';
    try {
      final body = jsonDecode(res.body);
      if (body is Map && body['message'] != null) msg = body['message'].toString();
    } catch (_) {}
    throw ApiException(msg);
  }
}
