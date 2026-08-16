double _d(dynamic v) => v == null ? 0 : (v is num ? v.toDouble() : double.tryParse('$v') ?? 0);
int _i(dynamic v) => v == null ? 0 : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);
DateTime _t(dynamic v) => v == null ? DateTime.now() : DateTime.parse('$v').toLocal();

class AppUser {
  final String id, name, username, role;
  final String bio, avatarColor;
  final bool suspended;

  AppUser({
    required this.id, required this.name, required this.username,
    required this.role, this.bio = '', this.avatarColor = '#0B6E75',
    this.suspended = false,
  });

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'], name: j['name'], username: j['username'],
        role: j['role'] ?? 'pengguna', bio: j['bio'] ?? '',
        avatarColor: j['avatar_color'] ?? '#0B6E75',
        suspended: j['suspended'] ?? false,
      );

  bool get isAdmin => role == 'admin';
  bool get isCoach => role == 'pelatih';
}

/// Rute dikirim server sebagai GeoJSON LineString: [lng, lat].
/// Urutan koordinat GeoJSON adalah bujur dulu, mudah tertukar.
class RoutePath {
  final List<({double lat, double lng})> points;
  const RoutePath(this.points);

  static RoutePath? fromGeoJson(dynamic geo) {
    if (geo == null) return null;
    final coords = geo['coordinates'];
    if (coords is! List || coords.isEmpty) return null;
    return RoutePath(coords
        .map<({double lat, double lng})>((c) => (lat: _d(c[1]), lng: _d(c[0])))
        .toList());
  }
}

class Activity {
  final String id, activityType;
  final double distanceM, paceMinKm, deviationPct;
  final int durationS, steps;
  final bool isValid;
  final String? invalidReason;
  final DateTime createdAt;
  final RoutePath? route;

  Activity({
    required this.id, required this.activityType, required this.distanceM,
    required this.paceMinKm, required this.deviationPct, required this.durationS,
    required this.steps, required this.isValid, this.invalidReason,
    required this.createdAt, this.route,
  });

  factory Activity.fromJson(Map<String, dynamic> j) => Activity(
        id: j['id'], activityType: j['activity_type'],
        distanceM: _d(j['distance_m']), paceMinKm: _d(j['pace_min_km']),
        deviationPct: _d(j['deviation_pct']), durationS: _i(j['duration_s']),
        steps: _i(j['steps']), isValid: j['is_valid'] ?? false,
        invalidReason: j['invalid_reason'], createdAt: _t(j['created_at']),
        route: RoutePath.fromGeoJson(j['route']),
      );

  bool get isGym => activityType == 'gym';
}

class Post {
  final String postId, activityId, userId, name, username, avatarColor, role;
  final String contentText, activityType;
  final double distanceM, paceMinKm, deviationPct;
  final int durationS, likeCount, commentCount;
  final bool isValid, likedByMe;
  final DateTime createdAt;
  final RoutePath? route;

  Post({
    required this.postId, required this.activityId, required this.userId,
    required this.name, required this.username, required this.avatarColor,
    required this.role, required this.contentText, required this.activityType,
    required this.distanceM, required this.paceMinKm, required this.deviationPct,
    required this.durationS, required this.likeCount, required this.commentCount,
    required this.isValid, required this.likedByMe, required this.createdAt,
    this.route,
  });

  factory Post.fromJson(Map<String, dynamic> j) => Post(
        postId: j['post_id'], activityId: j['activity_id'], userId: j['user_id'],
        name: j['name'], username: j['username'],
        avatarColor: j['avatar_color'] ?? '#0B6E75', role: j['role'] ?? 'pengguna',
        contentText: j['content_text'] ?? '', activityType: j['activity_type'],
        distanceM: _d(j['distance_m']), paceMinKm: _d(j['pace_min_km']),
        deviationPct: _d(j['deviation_pct']), durationS: _i(j['duration_s']),
        likeCount: _i(j['like_count']), commentCount: _i(j['comment_count']),
        isValid: j['is_valid'] ?? false, likedByMe: j['liked_by_me'] ?? false,
        createdAt: _t(j['created_at']), route: RoutePath.fromGeoJson(j['route']),
      );

  bool get isGym => activityType == 'gym';

  Post copyWith({int? likeCount, bool? likedByMe, int? commentCount}) => Post(
        postId: postId, activityId: activityId, userId: userId, name: name,
        username: username, avatarColor: avatarColor, role: role,
        contentText: contentText, activityType: activityType, distanceM: distanceM,
        paceMinKm: paceMinKm, deviationPct: deviationPct, durationS: durationS,
        likeCount: likeCount ?? this.likeCount,
        commentCount: commentCount ?? this.commentCount,
        isValid: isValid, likedByMe: likedByMe ?? this.likedByMe,
        createdAt: createdAt, route: route,
      );
}

class Comment {
  final String id, text, userId, name, avatarColor;
  final DateTime createdAt;
  Comment({required this.id, required this.text, required this.userId,
    required this.name, required this.avatarColor, required this.createdAt});
  factory Comment.fromJson(Map<String, dynamic> j) => Comment(
        id: j['id'], text: j['text'], userId: j['user_id'],
        name: j['name'] ?? 'Pengguna', avatarColor: j['avatar_color'] ?? '#0B6E75',
        createdAt: _t(j['created_at']),
      );
}

class ChatThread {
  final String threadId, otherId, name, username, avatarColor, role;
  final String? lastMessage;
  final int unread;
  final DateTime? lastAt;
  ChatThread({required this.threadId, required this.otherId, required this.name,
    required this.username, required this.avatarColor, required this.role,
    this.lastMessage, required this.unread, this.lastAt});
  factory ChatThread.fromJson(Map<String, dynamic> j) => ChatThread(
        threadId: j['thread_id'], otherId: j['other_id'], name: j['name'],
        username: j['username'], avatarColor: j['avatar_color'] ?? '#0B6E75',
        role: j['role'] ?? 'pengguna', lastMessage: j['last_message'],
        unread: _i(j['unread']),
        lastAt: j['last_at'] == null ? null : _t(j['last_at']),
      );
}

class ChatMessage {
  final String id, senderId, text;
  final DateTime createdAt;
  ChatMessage({required this.id, required this.senderId, required this.text,
    required this.createdAt});
  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id: j['id'], senderId: j['senderId'] ?? j['sender_id'],
        text: j['text'], createdAt: _t(j['createdAt'] ?? j['created_at']),
      );
}

class WeeklyStats {
  final List<({DateTime day, double km})> daily;
  final double totalKm, totalMin, bestPace;
  final int totalSessions;
  final List<LeaderRow> leaderboard;
  WeeklyStats({required this.daily, required this.totalKm, required this.totalMin,
    required this.bestPace, required this.totalSessions, required this.leaderboard});

  factory WeeklyStats.fromJson(Map<String, dynamic> j) {
    final t = j['totals'] ?? {};
    return WeeklyStats(
      daily: (j['daily'] as List? ?? [])
          .map<({DateTime day, double km})>((d) => (day: _t(d['day']), km: _d(d['km'])))
          .toList(),
      totalKm: _d(t['total_km']), totalMin: _d(t['total_min']),
      bestPace: _d(t['best_pace']), totalSessions: _i(t['total_sessions']),
      leaderboard: (j['leaderboard'] as List? ?? []).map((r) => LeaderRow.fromJson(r)).toList(),
    );
  }
}

class LeaderRow {
  final String userId, name, username, avatarColor;
  final double totalKm, score;
  final int sessions;
  LeaderRow({required this.userId, required this.name, required this.username,
    required this.avatarColor, required this.totalKm, required this.score,
    required this.sessions});
  factory LeaderRow.fromJson(Map<String, dynamic> j) => LeaderRow(
        userId: j['user_id'], name: j['name'], username: j['username'],
        avatarColor: j['avatar_color'] ?? '#0B6E75', totalKm: _d(j['total_km']),
        score: _d(j['score']), sessions: _i(j['sessions']),
      );
}
