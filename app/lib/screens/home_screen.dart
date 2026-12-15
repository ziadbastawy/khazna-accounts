import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../alarms.dart';
import '../api.dart';
import '../models.dart';
import '../widgets/post_card.dart';
import 'alarm_setup_screen.dart';
import 'post_screen.dart';

const _refreshEvery = Duration(seconds: 60);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.api, required this.onForgetKey});

  final BoardApi api;
  final Future<void> Function() onForgetKey;

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  List<Post> _posts = [];
  final Map<String, String> _urls = {};
  DateTime? _urlsFetchedAt;
  bool _loading = true;
  bool _alarmsReady = true;
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    _timer = Timer.periodic(_refreshEvery, (_) => _refresh(silent: true));
    _checkAlarmSetup(openIfMissing: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh(silent: true);
      _checkAlarmSetup();
    }
  }

  Future<void> refresh({bool silent = false}) => _refresh(silent: silent);

  Future<void> _checkAlarmSetup({bool openIfMissing = false}) async {
    final ok = await alarmPermissionsOk();
    if (!mounted) return;
    setState(() => _alarmsReady = ok);
    if (!ok && openIfMissing) _openAlarmSetup();
  }

  Future<void> _openAlarmSetup() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AlarmSetupScreen()));
    _checkAlarmSetup();
  }

  Future<void> _refresh({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final posts = await widget.api.fetchPosts();
      await _ensureUrls(posts);
      await syncAlarms(posts);
      if (!mounted) return;
      setState(() {
        _posts = posts;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Signed links last an hour; renew them all after 45 minutes.
  Future<void> _ensureUrls(List<Post> posts) async {
    final stale = _urlsFetchedAt == null ||
        DateTime.now().difference(_urlsFetchedAt!) > const Duration(minutes: 45);
    if (stale) _urls.clear();
    final missing = [
      for (final p in posts)
        for (final m in p.files)
          if (!_urls.containsKey(m.path)) m.path,
    ];
    if (missing.isEmpty) return;
    _urls.addAll(await widget.api.signedUrls(missing));
    if (stale) _urlsFetchedAt = DateTime.now();
  }

  /// Marking a post Done deletes its media files to free storage.
  Future<void> _setStatus(Post post, PostStatus status) async {
    final clearMedia = status == PostStatus.done && post.files.isNotEmpty;
    if (clearMedia && !await _confirmDone()) {
      setState(() {}); // put the dropdown back
      return;
    }
    final previousStatus = post.status;
    final previousMedia = post.media;
    final previousCover = post.cover;
    setState(() {
      post.status = status;
      if (clearMedia) {
        post.media = [];
        post.cover = null;
      }
    });
    try {
      await widget.api.updateStatus(post.id, status, clearMedia: clearMedia);
      await syncAlarms(_posts); // started or finished posts stop ringing
    } catch (e) {
      if (!mounted) return;
      setState(() {
        post.status = previousStatus;
        post.media = previousMedia;
        post.cover = previousCover;
      });
      _toast('Could not update: $e');
      return;
    }
    if (clearMedia) {
      try {
        await widget.api.removeFiles([for (final m in [...previousMedia, ?previousCover]) m.path]);
      } catch (e) {
        _toast('Files were not deleted: $e');
      }
    }
  }

  Future<bool> _confirmDone() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mark as done?'),
        content: const Text('Its photos/videos will be deleted from the board to free up storage. '
            'Copies you saved to the gallery stay on the phone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Mark done')),
        ],
      ),
    );
    return yes == true;
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _open(Post post) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PostScreen(
        post: post,
        urls: _urls,
        onStatus: (s) => _setStatus(post, s),
      ),
    ));
    if (mounted) setState(() {});
  }

  Future<void> _confirmForget() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Disconnect this phone?'),
        content: const Text('You will need the secret link again to reconnect.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Disconnect')),
        ],
      ),
    );
    if (yes == true) await widget.onForgetKey();
  }

  @override
  Widget build(BuildContext context) {
    final byStatus = {
      for (final s in PostStatus.values) s: _posts.where((p) => p.status == s).toList(),
    };
    // Done: most recent first.
    byStatus[PostStatus.done] = byStatus[PostStatus.done]!.reversed.toList();

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Como'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Refresh',
              onPressed: _loading ? null : _refresh,
            ),
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'alarms') _openAlarmSetup();
                if (v == 'forget') _confirmForget();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'alarms', child: Text('Alarm setup')),
                PopupMenuItem(value: 'forget', child: Text('Disconnect')),
              ],
            ),
          ],
          bottom: TabBar(tabs: [
            for (final s in PostStatus.values) Tab(text: '${s.label} (${byStatus[s]!.length})'),
          ]),
        ),
        body: Column(
          children: [
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            if (!_alarmsReady)
              MaterialBanner(
                leading: const Icon(Icons.alarm_off, color: Colors.orange),
                content: const Text('Alarms are not fully set up, so reminders may not ring.'),
                actions: [TextButton(onPressed: _openAlarmSetup, child: const Text('Fix'))],
              ),
            if (_error != null)
              MaterialBanner(
                content: Text('Offline or server error: $_error'),
                actions: [TextButton(onPressed: _refresh, child: const Text('Retry'))],
              ),
            Expanded(
              child: TabBarView(children: [
                for (final s in PostStatus.values) _list(byStatus[s]!),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _list(List<Post> posts) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: posts.isEmpty
          ? ListView(children: const [
              SizedBox(height: 120),
              Center(child: Text('Nothing here')),
            ])
          : ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 6),
              itemCount: posts.length,
              itemBuilder: (_, i) => PostCard(
                post: posts[i],
                urls: _urls,
                onTap: () => _open(posts[i]),
                onStatus: (s) => _setStatus(posts[i], s),
              ),
            ),
    );
  }
}
