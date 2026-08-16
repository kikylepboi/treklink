import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../config.dart';
import '../models/models.dart';

/// KF05 — kanal pesan real-time.
///
/// WebSocket dipakai alih-alih polling berkala agar pesan sampai tanpa jeda
/// dan tanpa membangunkan radio perangkat setiap beberapa detik, yang
/// langsung berdampak ke konsumsi baterai (KNF03).
class SocketService extends ChangeNotifier {
  io.Socket? _socket;

  final _incoming = StreamController<ChatMessage>.broadcast();
  final _notify = StreamController<ChatMessage>.broadcast();

  /// Pesan pada percakapan yang sedang dibuka.
  Stream<ChatMessage> get incoming => _incoming.stream;

  /// Pesan untuk percakapan lain, dipakai memunculkan penanda belum dibaca.
  Stream<ChatMessage> get notifications => _notify.stream;

  bool get isConnected => _socket?.connected ?? false;

  void connect(String token) {
    disconnect();
    _socket = io.io(
      AppConfig.apiBase,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token})
          .enableReconnection()
          .setReconnectionDelay(1000)
          .build(),
    );

    _socket!
      ..onConnect((_) => notifyListeners())
      ..onDisconnect((_) => notifyListeners())
      ..on('message:new', (d) => _incoming.add(ChatMessage.fromJson(Map<String, dynamic>.from(d))))
      ..on('message:notify', (d) => _notify.add(ChatMessage.fromJson(Map<String, dynamic>.from(d))));
  }

  void joinThread(String threadId) => _socket?.emit('thread:join', threadId);

  /// Mengirim pesan dan menunggu konfirmasi server sebelum menandai terkirim.
  Future<ChatMessage> send({
    required String threadId,
    required String toUserId,
    required String text,
  }) {
    final completer = Completer<ChatMessage>();
    final socket = _socket;
    if (socket == null || !socket.connected) {
      return Future.error('Tidak terhubung ke server pesan.');
    }

    socket.emitWithAck(
      'message:send',
      {'threadId': threadId, 'toUserId': toUserId, 'text': text},
      ack: (res) {
        final r = Map<String, dynamic>.from(res ?? {});
        if (r['error'] != null) {
          completer.completeError(r['error']);
        } else {
          completer.complete(ChatMessage.fromJson(Map<String, dynamic>.from(r['message'])));
        }
      },
    );

    return completer.future.timeout(
      const Duration(seconds: 10),
      onTimeout: () => throw 'Pesan gagal terkirim, coba lagi.',
    );
  }

  void disconnect() {
    _socket?.dispose();
    _socket = null;
  }

  @override
  void dispose() {
    disconnect();
    _incoming.close();
    _notify.close();
    super.dispose();
  }
}
