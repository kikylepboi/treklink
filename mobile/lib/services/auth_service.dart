import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/models.dart';
import 'api_client.dart';
import 'socket_service.dart';

/// Menyimpan sesi dan menyebarkan status login ke seluruh aplikasi.
///
/// Token disimpan di secure storage (Keychain di iOS, EncryptedSharedPreferences
/// di Android), bukan SharedPreferences biasa.
class AuthService extends ChangeNotifier {
  AuthService(this.api, this.socket);

  final ApiClient api;
  final SocketService socket;
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'treklink_token';

  AppUser? _user;
  bool _restoring = true;

  AppUser? get user => _user;
  bool get isLoggedIn => _user != null;
  bool get isRestoring => _restoring;

  /// Dipanggil saat aplikasi dibuka: coba pakai token yang tersimpan.
  Future<void> restore() async {
    try {
      final token = await _storage.read(key: _tokenKey);
      if (token != null) {
        api.setToken(token);
        _user = await api.me();
        socket.connect(token);
      }
    } catch (_) {
      // Token kedaluwarsa atau akun ditangguhkan. Bersihkan diam-diam.
      await _storage.delete(key: _tokenKey);
      api.setToken(null);
      _user = null;
    } finally {
      _restoring = false;
      notifyListeners();
    }
  }

  Future<void> _accept(({AppUser user, String token}) r) async {
    _user = r.user;
    api.setToken(r.token);
    await _storage.write(key: _tokenKey, value: r.token);
    socket.connect(r.token);
    notifyListeners();
  }

  Future<void> login(String username, String password) async =>
      _accept(await api.login(username.trim().toLowerCase(), password));

  Future<void> register({
    required String name,
    required String username,
    required String email,
    required String password,
    required String role,
  }) async =>
      _accept(await api.register(
        name: name.trim(),
        username: username.trim().toLowerCase(),
        email: email.trim(),
        password: password,
        role: role,
      ));

  Future<void> logout() async {
    await _storage.delete(key: _tokenKey);
    api.setToken(null);
    socket.disconnect();
    _user = null;
    notifyListeners();
  }
}
