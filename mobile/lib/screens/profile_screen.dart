import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/route_thumbnail.dart';
import 'progress_screen.dart';

/// KF06 — profil dan ringkasan pencapaian.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  List<Activity> _activities = [];
  Map<String, dynamic>? _profile;
  WeeklyStats? _stats;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = context.read<ApiClient>();
    final me = context.read<AuthService>().user!;
    try {
      final results = await Future.wait([
        api.myActivities(),
        api.profile(me.id),
        api.weeklyStats(),
      ]);
      if (!mounted) return;
      setState(() {
        _activities = results[0] as List<Activity>;
        _profile = results[1] as Map<String, dynamic>;
        _stats = results[2] as WeeklyStats;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthService>().user!;
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(body: ErrorNote(message: _error!, onRetry: _load));
    }

    final totalKm = _stats?.totalKm ?? 0;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              padding: EdgeInsets.fromLTRB(
                  18, MediaQuery.of(context).padding.top + 18, 18, 20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                  colors: [Palette.route, Palette.routeDark],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    // Avatar di header dibuat manual agar kontras dengan
                    // latar gradien, bukan memakai warna avatar biasa.
                    Container(
                      width: 54, height: 54,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white38, width: 2),
                      ),
                      child: Text(initials(me.name),
                          style: const TextStyle(
                              color: Colors.white, fontSize: 21, fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(me.name,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700)),
                          Text('@${me.username} · ${me.role}',
                              style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Keluar',
                      icon: const Icon(Icons.power_settings_new, color: Colors.white),
                      onPressed: () async {
                        final sure = await showDialog<bool>(
                          context: context,
                          builder: (_) => AlertDialog(
                            title: const Text('Keluar dari akun?'),
                            content: const Text('Kamu perlu masuk lagi untuk merekam sesi.'),
                            actions: [
                              TextButton(
                                  onPressed: () => Navigator.pop(context, false),
                                  child: const Text('Batal')),
                              FilledButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: const Text('Keluar')),
                            ],
                          ),
                        );
                        if (sure == true && context.mounted) {
                          await context.read<AuthService>().logout();
                        }
                      },
                    ),
                  ]),
                  if (me.bio.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(me.bio,
                        style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4)),
                  ],
                  const SizedBox(height: 18),
                  Row(children: [
                    _HeroStat('${_profile?['activities'] ?? 0}', 'Aktivitas'),
                    _HeroStat('${_profile?['followers'] ?? 0}', 'Pengikut'),
                    _HeroStat('${_profile?['following'] ?? 0}', 'Mengikuti'),
                  ]),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(children: [
                      Row(children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('TOTAL JARAK TERVALIDASI', style: labelStyle),
                              const SizedBox(height: 4),
                              Text('${totalKm.toStringAsFixed(1)} km', style: metricSmall),
                            ],
                          ),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 38),
                              padding: const EdgeInsets.symmetric(horizontal: 14)),
                          onPressed: () => Navigator.push(context,
                              MaterialPageRoute(builder: (_) => const ProgressScreen())),
                          child: const Text('Lihat progress'),
                        ),
                      ]),
                      const SizedBox(height: 16),
                      WeekBars(stats: _stats),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                            alignment: Alignment.centerLeft,
                            child: Text('RIWAYAT TERBARU', style: labelStyle)),
                        const SizedBox(height: 6),
                        if (_activities.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Text(
                                'Belum ada aktivitas. Mulai dari tab Lacak.',
                                style: TextStyle(color: Palette.ink2)),
                          )
                        else
                          for (final a in _activities.take(6)) ActivityRow(activity: a),
                      ],
                    ),
                  ),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat(this.value, this.label);
  final String value, label;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(value,
              style: const TextStyle(
                  color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(label.toUpperCase(),
              style: const TextStyle(
                  color: Colors.white60, fontSize: 9.5, letterSpacing: 1.2)),
        ]),
      );
}

class ActivityRow extends StatelessWidget {
  const ActivityRow({super.key, required this.activity});
  final Activity activity;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(children: [
        Container(
          width: 54, height: 40,
          decoration: BoxDecoration(
              color: const Color(0xFFEDF3F4), borderRadius: BorderRadius.circular(8)),
          clipBehavior: Clip.antiAlias,
          child: activity.route != null
              ? RouteThumbnail(
                  points: activity.route!.points,
                  strokeWidth: 2, showGrid: false, showEndpoints: false, padding: 5)
              : const Icon(Icons.fitness_center, size: 18, color: Palette.effort),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Text(activityLabels[activity.activityType] ?? activity.activityType,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                if (!activity.isValid) ...[
                  const SizedBox(width: 6),
                  const Chip2('Tidak valid', tone: Palette.warn),
                ],
              ]),
              const SizedBox(height: 2),
              Text(
                '${timeAgo(activity.createdAt)} · ${formatClock(activity.durationS)}'
                '${activity.distanceM > 0 ? ' · ${formatKm(activity.distanceM)} km' : ''}',
                style: const TextStyle(fontSize: 12, color: Palette.muted),
              ),
            ],
          ),
        ),
        if (activity.paceMinKm > 0)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(formatPace(activity.paceMinKm),
                  style: const TextStyle(
                      fontFamily: 'monospace', fontSize: 13, fontWeight: FontWeight.w600)),
              const Text('/km', style: TextStyle(fontSize: 10.5, color: Palette.muted)),
            ],
          ),
      ]),
    );
  }
}

/// Batang jarak per hari untuk minggu berjalan.
class WeekBars extends StatelessWidget {
  const WeekBars({super.key, required this.stats});
  final WeeklyStats? stats;

  static const _days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

  @override
  Widget build(BuildContext context) {
    final buckets = List<double>.filled(7, 0);
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: (now.weekday - 1)));

    for (final d in stats?.daily ?? const <({DateTime day, double km})>[]) {
      final idx = d.day.difference(monday).inDays;
      if (idx >= 0 && idx < 7) buckets[idx] += d.km;
    }
    final max = buckets.fold<double>(1, (m, v) => v > m ? v : m);
    final total = buckets.fold<double>(0, (a, b) => a + b);

    return Column(children: [
      Row(children: [
        Text('MINGGU INI', style: labelStyle),
        const Spacer(),
        Text('${total.toStringAsFixed(1)} km',
            style: const TextStyle(
                fontFamily: 'monospace', fontSize: 13,
                color: Palette.route, fontWeight: FontWeight.w600)),
      ]),
      const SizedBox(height: 10),
      SizedBox(
        height: 104,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 400),
                        curve: Curves.easeOutCubic,
                        height: (buckets[i] / max * 82).clamp(3, 82),
                        decoration: BoxDecoration(
                          gradient: buckets[i] > 0
                              ? const LinearGradient(
                                  begin: Alignment.topCenter, end: Alignment.bottomCenter,
                                  colors: [Palette.signal, Palette.route])
                              : null,
                          color: buckets[i] > 0 ? null : const Color(0xFFDCE5E8),
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(5), bottom: Radius.circular(2)),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(_days[i],
                          style: TextStyle(
                            fontSize: 10,
                            color: i == now.weekday - 1 ? Palette.route : Palette.muted,
                            fontWeight:
                                i == now.weekday - 1 ? FontWeight.w700 : FontWeight.w400,
                          )),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    ]);
  }
}
