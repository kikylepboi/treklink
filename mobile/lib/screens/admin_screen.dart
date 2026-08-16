import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';

/// KF07 — kelola akun dan moderasi konten.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  Map<String, dynamic>? _overview;
  List<Map<String, dynamic>> _users = [];
  List<Post> _posts = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final api = context.read<ApiClient>();
    try {
      final results =
          await Future.wait([api.adminOverview(), api.adminUsers(), api.adminPosts()]);
      if (!mounted) return;
      setState(() {
        _overview = results[0] as Map<String, dynamic>;
        _users = results[1] as List<Map<String, dynamic>>;
        _posts = results[2] as List<Post>;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    }
  }

  Future<void> _toggleSuspend(Map<String, dynamic> user) async {
    final suspend = !(user['suspended'] as bool);
    final sure = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(suspend ? 'Tangguhkan akun?' : 'Pulihkan akun?'),
        content: Text(suspend
            ? '${user['name']} tidak bisa masuk dan postingannya disembunyikan dari feed.'
            : '${user['name']} bisa masuk kembali dan postingannya muncul lagi.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: suspend ? Palette.warn : Palette.route),
            onPressed: () => Navigator.pop(context, true),
            child: Text(suspend ? 'Tangguhkan' : 'Pulihkan'),
          ),
        ],
      ),
    );
    if (sure != true) return;

    try {
      await context.read<ApiClient>().adminSetSuspended(user['id'], suspend);
      await _load();
      if (mounted) {
        showMessage(context,
            suspend ? '${user['name']} ditangguhkan.' : '${user['name']} dipulihkan.');
      }
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message, isError: true);
    }
  }

  Future<void> _deletePost(Post post) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus postingan?'),
        content: const Text(
            'Postingan disembunyikan dari feed. Datanya tetap tersimpan '
            'dengan penanda waktu penghapusan agar jejak audit terjaga.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Palette.warn),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (sure != true) return;

    try {
      await context.read<ApiClient>().adminDeletePost(post.postId);
      await _load();
      if (mounted) showMessage(context, 'Postingan dihapus.');
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.read<AuthService>().user!;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Konsol Admin',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20)),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.power_settings_new),
            onPressed: () => context.read<AuthService>().logout(),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          labelColor: Palette.route,
          unselectedLabelColor: Palette.ink2,
          indicatorColor: Palette.route,
          tabs: const [Tab(text: 'Akun'), Tab(text: 'Moderasi konten')],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorNote(message: _error!, onRetry: _load)
              : Column(children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(children: [
                      _Stat('${_overview!['users']}', 'Pengguna'),
                      const SizedBox(width: 10),
                      _Stat('${_overview!['posts']}', 'Postingan'),
                      const SizedBox(width: 10),
                      _Stat('${_overview!['rejected']}', 'Data ditolak'),
                    ]),
                  ),
                  Expanded(
                    child: TabBarView(
                      controller: _tabs,
                      children: [
                        _UserList(users: _users, meId: me.id, onToggle: _toggleSuspend),
                        _PostList(posts: _posts, onDelete: _deletePost),
                      ],
                    ),
                  ),
                ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);
  final String value, label;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(children: [
              Text(value, style: metricSmall),
              const SizedBox(height: 4),
              Text(label.toUpperCase(), style: labelStyle),
            ]),
          ),
        ),
      );
}

class _UserList extends StatelessWidget {
  const _UserList({required this.users, required this.meId, required this.onToggle});
  final List<Map<String, dynamic>> users;
  final String meId;
  final Future<void> Function(Map<String, dynamic>) onToggle;

  @override
  Widget build(BuildContext context) => ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        itemCount: users.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final u = users[i];
          final suspended = u['suspended'] as bool;
          final isMe = u['id'] == meId;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(children: [
              Opacity(
                opacity: suspended ? 0.45 : 1,
                child: Avatar(name: u['name'], colorHex: u['avatar_color'] ?? '#0B6E75'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Flexible(
                        child: Text(u['name'],
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 14)),
                      ),
                      const SizedBox(width: 6),
                      Chip2(u['role'],
                          tone: u['role'] == 'admin'
                              ? Palette.gold
                              : u['role'] == 'pelatih'
                                  ? Palette.effort
                                  : Palette.route),
                      if (suspended) ...[
                        const SizedBox(width: 4),
                        const Chip2('Ditangguhkan', tone: Palette.warn),
                      ],
                    ]),
                    const SizedBox(height: 2),
                    Text('@${u['username']} · ${u['activity_count']} aktivitas',
                        style: const TextStyle(fontSize: 12, color: Palette.muted)),
                  ],
                ),
              ),
              if (isMe)
                const Text('kamu', style: TextStyle(fontSize: 12, color: Palette.muted))
              else
                TextButton(
                  onPressed: () => onToggle(u),
                  child: Text(suspended ? 'Pulihkan' : 'Tangguhkan',
                      style: TextStyle(
                          color: suspended ? Palette.route : Palette.warn,
                          fontWeight: FontWeight.w600)),
                ),
            ]),
          );
        },
      );
}

class _PostList extends StatelessWidget {
  const _PostList({required this.posts, required this.onDelete});
  final List<Post> posts;
  final Future<void> Function(Post) onDelete;

  @override
  Widget build(BuildContext context) {
    if (posts.isEmpty) {
      return const EmptyState(
          title: 'Tidak ada konten', body: 'Belum ada postingan yang perlu dimoderasi.');
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: posts.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final p = posts[i];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Avatar(name: p.name, colorHex: p.avatarColor, size: 34),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                  const SizedBox(height: 2),
                  Text(p.contentText.isEmpty ? '(tanpa teks)' : p.contentText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: Palette.ink2, height: 1.4)),
                  const SizedBox(height: 3),
                  Text(
                    '${timeAgo(p.createdAt)} · ${p.likeCount} suka · ${p.commentCount} komentar',
                    style: const TextStyle(fontSize: 11.5, color: Palette.muted),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => onDelete(p),
              child: const Text('Hapus',
                  style: TextStyle(color: Palette.warn, fontWeight: FontWeight.w600)),
            ),
          ]),
        );
      },
    );
  }
}
