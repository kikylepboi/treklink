import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/socket_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

class ChatRoomScreen extends StatefulWidget {
  const ChatRoomScreen({
    super.key,
    required this.threadId,
    required this.otherId,
    required this.otherName,
    required this.otherColor,
  });

  final String threadId, otherId, otherName, otherColor;

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<ChatMessage> _messages = [];
  bool _loading = true, _sending = false;
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    final socket = context.read<SocketService>();
    socket.joinThread(widget.threadId);
    _sub = socket.incoming.listen((m) {
      // Pesan sendiri sudah ditambahkan saat ack diterima; hindari ganda.
      if (_messages.any((x) => x.id == m.id)) return;
      setState(() => _messages.add(m));
      _scrollToEnd();
    });
    _load();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await context.read<ApiClient>().messages(widget.threadId);
      if (!mounted) return;
      setState(() { _messages = list; _loading = false; });
      _scrollToEnd();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        showMessage(context, e.message, isError: true);
      }
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 240), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final msg = await context.read<SocketService>().send(
            threadId: widget.threadId,
            toUserId: widget.otherId,
            text: text,
          );
      _input.clear();
      if (!_messages.any((x) => x.id == msg.id)) {
        setState(() => _messages.add(msg));
      }
      _scrollToEnd();
    } catch (e) {
      if (mounted) showMessage(context, '$e', isError: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.read<AuthService>().user!.id;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(children: [
          Avatar(name: widget.otherName, colorHex: widget.otherColor, size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Text(widget.otherName,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
          ),
        ]),
      ),
      body: Column(children: [
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _messages.isEmpty
                  ? const EmptyState(
                      title: 'Belum ada pesan',
                      body: 'Sapa duluan. Pesan terkirim langsung tanpa perlu memuat ulang.')
                  : ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.all(14),
                      itemCount: _messages.length,
                      itemBuilder: (_, i) {
                        final m = _messages[i];
                        final mine = m.senderId == me;
                        return Align(
                          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                          child: Container(
                            constraints: BoxConstraints(
                                maxWidth: MediaQuery.of(context).size.width * 0.76),
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            padding: const EdgeInsets.fromLTRB(13, 10, 13, 8),
                            decoration: BoxDecoration(
                              color: mine ? Palette.route : Palette.card,
                              border: mine ? null : Border.all(color: Palette.line),
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(16),
                                topRight: const Radius.circular(16),
                                bottomLeft: Radius.circular(mine ? 16 : 5),
                                bottomRight: Radius.circular(mine ? 5 : 16),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m.text,
                                    style: TextStyle(
                                        color: mine ? Colors.white : Palette.ink,
                                        fontSize: 14.5, height: 1.4)),
                                const SizedBox(height: 4),
                                Text(
                                  '${m.createdAt.hour.toString().padLeft(2, '0')}.'
                                  '${m.createdAt.minute.toString().padLeft(2, '0')}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontFamily: 'monospace',
                                    color: mine ? Colors.white70 : Palette.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
        ),
        Container(
          padding: EdgeInsets.fromLTRB(
              12, 10, 12, 10 + MediaQuery.of(context).padding.bottom),
          decoration: const BoxDecoration(
            color: Palette.card,
            border: Border(top: BorderSide(color: Palette.line)),
          ),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _input,
                maxLength: 500,
                textInputAction: TextInputAction.send,
                decoration: const InputDecoration(
                  hintText: 'Tulis pesan...',
                  counterText: '',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(999))),
                ),
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: _sending ? null : _send,
              icon: const Icon(Icons.send, size: 19),
            ),
          ]),
        ),
      ]),
    );
  }
}
