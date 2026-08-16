import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'profile_screen.dart' show WeekBars, ActivityRow;

/// KF06 — progress performa dan papan peringkat mingguan.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});
  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  WeeklyStats? _stats;
  List<Activity> _activities = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = context.read<ApiClient>();
    try {
      final results = await Future.wait([api.weeklyStats(), api.myActivities()]);
      if (!mounted) return;
      setState(() {
        _stats = results[0] as WeeklyStats;
        _activities = results[1] as List<Activity>;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final meId = context.read<AuthService>().user!.id;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Progress Performa',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 19)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorNote(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: WeekBars(stats: _stats),
                        ),
                      ),
                      const SizedBox(height: 12),

                      Row(children: [
                        _StatBox('${_stats!.totalKm.toStringAsFixed(1)}', 'Km total'),
                        const SizedBox(width: 10),
                        _StatBox('${_stats!.totalMin.round()}', 'Menit aktif'),
                        const SizedBox(width: 10),
                        _StatBox(formatPace(_stats!.bestPace), 'Pace terbaik'),
                      ]),
                      const SizedBox(height: 12),

                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(children: [
                                Text('PAPAN PERINGKAT MINGGUAN', style: labelStyle),
                                const Spacer(),
                                const Chip2('7 hari terakhir'),
                              ]),
                              const SizedBox(height: 8),
                              const Text(
                                'Skor = 0,6 × jarak ternormalisasi + 0,4 × kecepatan '
                                'ternormalisasi. Hanya aktivitas tervalidasi yang dihitung.',
                                style: TextStyle(
                                    fontSize: 12, color: Palette.muted, height: 1.5),
                              ),
                              const SizedBox(height: 12),
                              if (_stats!.leaderboard.isEmpty)
                                const Text('Belum ada aktivitas tervalidasi minggu ini.',
                                    style: TextStyle(color: Palette.ink2))
                              else
                                for (var i = 0; i < _stats!.leaderboard.length; i++)
                                  _LeaderRowTile(
                                    rank: i + 1,
                                    row: _stats!.leaderboard[i],
                                    isMe: _stats!.leaderboard[i].userId == meId,
                                  ),
                            ],
                          ),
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
                                  child: Text('SEMUA RIWAYAT', style: labelStyle)),
                              const SizedBox(height: 4),
                              if (_activities.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 14),
                                  child: Text('Belum ada aktivitas.',
                                      style: TextStyle(color: Palette.ink2)),
                                )
                              else
                                for (final a in _activities) ActivityRow(activity: a),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox(this.value, this.label);
  final String value, label;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
            child: Column(children: [
              FittedBox(child: Text(value, style: metricSmall)),
              const SizedBox(height: 5),
              Text(label.toUpperCase(), textAlign: TextAlign.center, style: labelStyle),
            ]),
          ),
        ),
      );
}

class _LeaderRowTile extends StatelessWidget {
  const _LeaderRowTile({required this.rank, required this.row, required this.isMe});
  final int rank;
  final LeaderRow row;
  final bool isMe;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          SizedBox(
            width: 24,
            child: Text('$rank',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: rank == 1 ? Palette.gold : Palette.muted,
                )),
          ),
          const SizedBox(width: 8),
          Avatar(name: row.name, colorHex: row.avatarColor, size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isMe ? '${row.name} (kamu)' : row.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                Text('${row.totalKm.toStringAsFixed(1)} km · ${row.sessions} sesi',
                    style: const TextStyle(fontSize: 12, color: Palette.muted)),
              ],
            ),
          ),
          Text(row.score.toStringAsFixed(1),
              style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Palette.route)),
        ]),
      );
}
