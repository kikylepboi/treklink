import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/socket_service.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'chat_room_screen.dart';

/// KF05 — daftar percakapan.
class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});
  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  List<ChatThread> _threads = [];
  bool _loading = true;
  String? _error;
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _load();
    // Pesan masuk saat daftar terbuka langsung memperbarui urutan
    // dan penanda belum dibaca, tanpa perlu tarik-untuk-segarkan.
    _sub = context.read<SocketService>().notifications.listen((_) => _load());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await context.read<ApiClient>().threads();
      if (mounted) setState(() { _threads = list; _loading = false; _error = null; });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pesan', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20)),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: Builder(builder: (_) {
          if (_loading) return const Center(child: CircularProgressIndicator());
          if (_error != null) return ErrorNote(message: _error!, onRetry: _load);
          if (_threads.isEmpty) {
            return ListView(children: const [
              SizedBox(height: 100),
              EmptyState(
                title: 'Belum ada percakapan',
                body: 'Mulai obrolan lewat profil pengguna lain atau pelatihmu.',
              ),
            ]);
          }
          return ListView.separated(
            itemCount: _threads.length,
            separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
            itemBuilder: (_, i) {
              final t = _threads[i];
              return ListTile(
                tileColor: Palette.card,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                leading: Avatar(name: t.name, colorHex: t.avatarColor, size: 44),
                title: Row(children: [
                  Expanded(
                    child: Text(t.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                  ),
                  if (t.lastAt != null)
                    Text(timeAgo(t.lastAt!),
                        style: const TextStyle(fontSize: 11.5, color: Palette.muted)),
                ]),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    t.lastMessage ?? 'Belum ada pesan',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: t.unread > 0 ? Palette.ink : Palette.muted,
                      fontWeight: t.unread > 0 ? FontWeight.w500 : FontWeight.w400,
                    ),
                  ),
                ),
                trailing: t.unread > 0
                    ? Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: const BoxDecoration(
                            color: Palette.effort, shape: BoxShape.circle),
                        child: Text('${t.unread}',
                            style: const TextStyle(
                                color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                      )
                    : null,
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatRoomScreen(
                        threadId: t.threadId,
                        otherId: t.otherId,
                        otherName: t.name,
                        otherColor: t.avatarColor,
                      ),
                    ),
                  );
                  _load();
                },
              );
            },
          );
        }),
      ),
    );
  }
}
