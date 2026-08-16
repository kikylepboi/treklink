import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';
import '../models/models.dart';
import '../utils/geo.dart';

/// Galat yang sudah punya pesan siap tampil ke pengguna.
class ApiException implements Exception {
  final int status;
  final String message;
  final String? detail;
  ApiException(this.status, this.message, {this.detail});
  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;
  String? _token;

  void setToken(String? token) => _token = token;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  Uri _uri(String path, [Map<String, dynamic>? q]) =>
      Uri.parse('${AppConfig.apiBase}$path').replace(
        queryParameters: q?.map((k, v) => MapEntry(k, '$v')),
      );

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Object? body,
    Map<String, dynamic>? query,
  }) async {
    late http.Response res;
    try {
      final uri = _uri(path, query);
      final encoded = body == null ? null : jsonEncode(body);
      final Future<http.Response> request = switch (method) {
        'GET' => _http.get(uri, headers: _headers),
        'POST' => _http.post(uri, headers: _headers, body: encoded),
        'PATCH' => _http.patch(uri, headers: _headers, body: encoded),
        'DELETE' => _http.delete(uri, headers: _headers, body: encoded),
        _ => throw ArgumentError('Metode $method tidak didukung'),
      };
      res = await request.timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw ApiException(0, 'Server tidak merespons. Periksa koneksi kamu.');
    } catch (_) {
      throw ApiException(0, 'Tidak bisa terhubung ke server.');
    }

    final decoded = res.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(res.body) as Map<String, dynamic>;

    if (res.statusCode >= 400) {
      throw ApiException(
        res.statusCode,
        decoded['error'] ?? 'Terjadi kesalahan (${res.statusCode}).',
        detail: decoded['reason'],
      );
    }
    return decoded;
  }

  // ---------------------------------------------------------- KF01 auth ----
  Future<({AppUser user, String token})> login(String username, String password) async {
    final d = await _send('POST', '/api/auth/login',
        body: {'username': username, 'password': password});
    return (user: AppUser.fromJson(d['user']), token: d['token'] as String);
  }

  Future<({AppUser user, String token})> register({
    required String name,
    required String username,
    required String email,
    required String password,
    required String role,
  }) async {
    final d = await _send('POST', '/api/auth/register', body: {
      'name': name, 'username': username, 'email': email,
      'password': password, 'role': role,
    });
    return (user: AppUser.fromJson(d['user']), token: d['token'] as String);
  }

  Future<AppUser> me() async =>
      AppUser.fromJson((await _send('GET', '/api/auth/me'))['user']);

  // ------------------------------------------------ KF02/KF03 activities ----
  Future<Activity> createActivity({
    required String activityType,
    required int durationSec,
    required int steps,
    List<TrackPoint>? points,
  }) async {
    final d = await _send('POST', '/api/activities', body: {
      'activityType': activityType,
      'durationSec': durationSec,
      'steps': steps,
      if (points != null) 'points': points.map((p) => p.toJson()).toList(),
    });
    return Activity.fromJson(d['activity']);
  }

  Future<List<Activity>> myActivities() async {
    final d = await _send('GET', '/api/activities');
    return (d['activities'] as List).map((a) => Activity.fromJson(a)).toList();
  }

  Future<WeeklyStats> weeklyStats() async =>
      WeeklyStats.fromJson(await _send('GET', '/api/activities/stats/weekly'));

  // ------------------------------------------------------- KF04 social ----
  Future<List<Post>> feed({String scope = 'following', String? before}) async {
    final d = await _send('GET', '/api/social/feed',
        query: {'scope': scope, 'limit': 20, if (before != null) 'before': before});
    return (d['posts'] as List).map((p) => Post.fromJson(p)).toList();
  }

  Future<void> sharePost({required String activityId, required String text}) =>
      _send('POST', '/api/social/posts',
          body: {'activityId': activityId, 'contentText': text});

  Future<void> setLike(String postId, bool liked) => _send(
      liked ? 'POST' : 'DELETE', '/api/social/posts/$postId/like');

  Future<List<Comment>> comments(String postId) async {
    final d = await _send('GET', '/api/social/posts/$postId/comments');
    return (d['comments'] as List).map((c) => Comment.fromJson(c)).toList();
  }

  Future<void> addComment(String postId, String text) =>
      _send('POST', '/api/social/posts/$postId/comments', body: {'text': text});

  Future<Map<String, dynamic>> profile(String userId) async =>
      (await _send('GET', '/api/social/users/$userId/profile'))['profile'];

  Future<void> setFollow(String userId, bool follow) => _send(
      follow ? 'POST' : 'DELETE', '/api/social/users/$userId/follow');

  // ----------------------------------------------------- KF05 messages ----
  Future<List<ChatThread>> threads() async {
    final d = await _send('GET', '/api/messages/threads');
    return (d['threads'] as List).map((t) => ChatThread.fromJson(t)).toList();
  }

  Future<List<ChatMessage>> messages(String threadId) async {
    final d = await _send('GET', '/api/messages/threads/$threadId/messages');
    return (d['messages'] as List).map((m) => ChatMessage.fromJson(m)).toList();
  }

  Future<String> openThread(String userId) async =>
      (await _send('POST', '/api/messages/threads', body: {'userId': userId}))['threadId'];

  // -------------------------------------------------------- KF07 admin ----
  Future<Map<String, dynamic>> adminOverview() async =>
      (await _send('GET', '/api/admin/overview'))['overview'];

  Future<List<Map<String, dynamic>>> adminUsers() async =>
      ((await _send('GET', '/api/admin/users'))['users'] as List).cast<Map<String, dynamic>>();

  Future<void> adminSetSuspended(String userId, bool suspended) =>
      _send('PATCH', '/api/admin/users/$userId', body: {'suspended': suspended});

  Future<List<Post>> adminPosts() async {
    final raw = (await _send('GET', '/api/admin/posts'))['posts'] as List;
    return raw.map((p) {
      // View v_feed tidak menyertakan liked_by_me karena admin melihat
      // seluruh konten, bukan linimasa pribadinya.
      final map = Map<String, dynamic>.from(p as Map);
      map['liked_by_me'] = false;
      return Post.fromJson(map);
    }).toList();
  }

  Future<void> adminDeletePost(String postId) =>
      _send('DELETE', '/api/admin/posts/$postId');
}
