import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/post_card.dart';

/// KF04 — linimasa aktivitas dari pengguna yang diikuti.
class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key, this.onStartTracking});
  final VoidCallback? onStartTracking;
  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  List<Post> _posts = [];
  bool _loading = true;
  String? _error;
  String _scope = 'following';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final posts = await context.read<ApiClient>().feed(scope: _scope);
      if (mounted) setState(() { _posts = posts; _loading = false; });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    }
  }

  /// Perubahan tampil dulu, permintaan menyusul. Kalau server menolak,
  /// keadaan dikembalikan supaya angka tidak berbohong.
  Future<void> _toggleLike(Post post) async {
    final wanted = !post.likedByMe;
    final index = _posts.indexWhere((p) => p.postId == post.postId);
    setState(() => _posts[index] = post.copyWith(
        likedByMe: wanted, likeCount: post.likeCount + (wanted ? 1 : -1)));
    try {
      await context.read<ApiClient>().setLike(post.postId, wanted);
    } catch (_) {
      if (!mounted) return;
      setState(() => _posts[index] = post);
      showMessage(context, 'Gagal menyimpan reaksi.', isError: true);
    }
  }

  Future<void> _openComments(Post post) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Palette.paper,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _CommentSheet(postId: post.postId),
    );
    // Hitungan komentar bisa berubah selama lembar terbuka, jadi selalu segarkan.
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: RichText(
          text: const TextSpan(
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            children: [
              TextSpan(text: 'Trek', style: TextStyle(color: Palette.route)),
              TextSpan(text: 'Link', style: TextStyle(color: Palette.effort)),
            ],
          ),
        ),
        actions: [
          IconButton(
            onPressed: widget.onStartTracking,
            icon: const Icon(Icons.add),
            tooltip: 'Mulai sesi baru',
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Row(children: [
                for (final (key, label) in [('following', 'Diikuti'), ('mine', 'Milik saya')])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: _scope == key,
                      onSelected: (_) { setState(() => _scope = key); _load(); },
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: Builder(builder: (context) {
          if (_loading) return const Center(child: CircularProgressIndicator());
          if (_error != null) return ErrorNote(message: _error!, onRetry: _load);
          if (_posts.isEmpty) {
            return ListView(children: [
              const SizedBox(height: 80),
              EmptyState(
                title: 'Belum ada apa-apa di sini',
                body: _scope == 'mine'
                    ? 'Rekam sesi pertamamu, lalu bagikan ke feed.'
                    : 'Ikuti pengguna lain, atau bagikan sesimu sendiri.',
                action: FilledButton(
                  onPressed: widget.onStartTracking,
                  child: const Text('Mulai sesi'),
                ),
              ),
            ]);
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: _posts.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) => PostCard(
              post: _posts[i],
              onToggleLike: () => _toggleLike(_posts[i]),
              onOpenComments: () => _openComments(_posts[i]),
            ),
          );
        }),
      ),
    );
  }
}

class _CommentSheet extends StatefulWidget {
  const _CommentSheet({required this.postId});
  final String postId;
  @override
  State<_CommentSheet> createState() => _CommentSheetState();
}

class _CommentSheetState extends State<_CommentSheet> {
  final _input = TextEditingController();
  List<Comment> _comments = [];
  bool _loading = true, _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final list = await context.read<ApiClient>().comments(widget.postId);
    if (mounted) setState(() { _comments = list; _loading = false; });
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await context.read<ApiClient>().addComment(widget.postId, text);
      _input.clear();
      await _load();
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (_, controller) => Column(
          children: [
            Container(
              width: 38, height: 4,
              margin: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                  color: Palette.line, borderRadius: BorderRadius.circular(2)),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Komentar',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _comments.isEmpty
                      ? const EmptyState(
                          title: 'Belum ada komentar',
                          body: 'Jadi yang pertama memberi dukungan.')
                      : ListView.builder(
                          controller: controller,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _comments.length,
                          itemBuilder: (_, i) {
                            final c = _comments[i];
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Avatar(name: c.name, colorHex: c.avatarColor, size: 32),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(children: [
                                          Text(c.name,
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w600, fontSize: 13.5)),
                                          const SizedBox(width: 6),
                                          Text(timeAgo(c.createdAt),
                                              style: const TextStyle(
                                                  fontSize: 11, color: Palette.muted)),
                                        ]),
                                        const SizedBox(height: 2),
                                        Text(c.text,
                                            style: const TextStyle(fontSize: 14, height: 1.4)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
              decoration: const BoxDecoration(
                color: Palette.card,
                border: Border(top: BorderSide(color: Palette.line)),
              ),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    maxLength: 240,
                    decoration: const InputDecoration(
                        hintText: 'Tulis komentar...', counterText: ''),
                    onSubmitted: (_) => _send(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _sending ? null : _send,
                  icon: const Icon(Icons.send, size: 18),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
