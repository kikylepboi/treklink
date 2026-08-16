import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/tracking_service.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import '../widgets/route_thumbnail.dart';
import 'summary_screen.dart';

/// KF02 — layar perekaman sesi.
class TrackingScreen extends StatelessWidget {
  const TrackingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.watch<TrackingService>();

    if (t.state == TrackState.finished) return const SummaryScreen();

    final running = t.state == TrackState.running;
    final distance = t.distanceMeters;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lacak Aktivitas',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20)),
        actions: [
          if (running)
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Center(
                child: Chip2(
                  t.isGym ? 'Timer aktif' : (t.gpsReady ? 'GPS terkunci' : 'Mencari sinyal'),
                  tone: t.gpsReady || t.isGym ? Palette.valid : Palette.effort,
                ),
              ),
            ),
        ],
      ),
      body: ListView(
        children: [
          // Panggung rute
          Container(
            height: 280,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [Color(0xFF0F3F45), Color(0xFF082C31)],
              ),
            ),
            child: Stack(
              children: [
                if (t.points.length > 1)
                  Positioned.fill(child: RouteThumbnail.fromTrack(t.points))
                else
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            t.isGym ? Icons.fitness_center : Icons.my_location,
                            size: 38, color: Colors.white24,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            t.isGym
                                ? 'Sesi gym tidak memakai GPS.\nTimer dan pencacah langkah tetap berjalan.'
                                : running
                                    ? 'Menunggu titik GPS pertama...'
                                    : 'Tekan mulai untuk merekam rute.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white60, height: 1.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (t.lastPoint != null && !t.isGym)
                  Positioned(
                    top: 12, right: 14,
                    child: Text(
                      '${t.lastPoint!.lat.toStringAsFixed(5)}\n'
                      '${t.lastPoint!.lng.toStringAsFixed(5)}\n'
                      '${t.points.length} titik',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                          fontFamily: 'monospace', fontSize: 10.5,
                          color: Colors.white54, height: 1.6),
                    ),
                  ),
              ],
            ),
          ),

          // Metrik utama
          Container(
            color: Palette.card,
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
            child: Column(
              children: [
                Text(
                  t.isGym ? formatClock(t.elapsedSeconds) : formatKm(distance),
                  style: metricStyle,
                ),
                const SizedBox(height: 6),
                Text(t.isGym ? 'DURASI SESI' : 'KILOMETER', style: labelStyle),
              ],
            ),
          ),
          const Divider(height: 1),
          Container(
            color: Palette.card,
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(child: MetricCell(
                      value: formatClock(t.elapsedSeconds), label: 'Waktu')),
                  const VerticalDivider(width: 1),
                  Expanded(child: MetricCell(
                      value: t.isGym ? '--' : formatPace(t.paceMinPerKm), label: 'Pace /km')),
                  const VerticalDivider(width: 1),
                  Expanded(child: MetricCell(value: '${t.steps}', label: 'Langkah')),
                ],
              ),
            ),
          ),
          const Divider(height: 1),

          Padding(
            padding: const EdgeInsets.all(16),
            child: running ? _RunningControls(t) : _IdleControls(t),
          ),
        ],
      ),
    );
  }
}

class _IdleControls extends StatelessWidget {
  const _IdleControls(this.t);
  final TrackingService t;

  static const _types = [
    ('lari', Icons.directions_run, 'Lari'),
    ('jalan', Icons.directions_walk, 'Jalan'),
    ('gym', Icons.fitness_center, 'Gym'),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('PILIH AKTIVITAS', style: labelStyle),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final (key, icon, label) in _types)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    onTap: () => t.selectType(key),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: t.activityType == key
                            ? Palette.route.withValues(alpha: 0.08)
                            : Palette.card,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: t.activityType == key ? Palette.route : Palette.line,
                          width: 1.5,
                        ),
                      ),
                      child: Column(children: [
                        Icon(icon,
                            color: t.activityType == key ? Palette.route : Palette.ink2),
                        const SizedBox(height: 6),
                        Text(label,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: t.activityType == key ? Palette.route : Palette.ink2,
                            )),
                      ]),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),

        if (t.permissionError != null) ...[
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: Palette.warn.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Palette.warn.withValues(alpha: 0.3)),
            ),
            child: Text(t.permissionError!,
                style: const TextStyle(color: Palette.warn, height: 1.45)),
          ),
          const SizedBox(height: 14),
        ],

        FilledButton.icon(
          onPressed: () async {
            final started = await t.start();
            if (!started && context.mounted) {
              showMessage(context, t.permissionError ?? 'Sesi gagal dimulai.', isError: true);
            }
          },
          icon: const Icon(Icons.play_arrow),
          label: Text('Mulai ${t.isGym ? 'sesi gym' : t.activityType}'),
        ),
        const SizedBox(height: 12),
        const Text(
          'Aplikasi meminta izin lokasi saat sesi dimulai. Titik dengan akurasi '
          'lebih buruk dari 45 meter diabaikan agar jarak tidak menggelembung.',
          style: TextStyle(fontSize: 12, color: Palette.muted, height: 1.5),
        ),
      ],
    );
  }
}

class _RunningControls extends StatelessWidget {
  const _RunningControls(this.t);
  final TrackingService t;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: Palette.warn),
          onPressed: () => t.finish(),
          icon: const Icon(Icons.stop),
          label: const Text('Akhiri sesi'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: () async {
            final sure = await showDialog<bool>(
              context: context,
              builder: (_) => AlertDialog(
                title: const Text('Batalkan sesi?'),
                content: const Text('Data yang sudah terekam akan dibuang dan tidak bisa dikembalikan.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Lanjut merekam')),
                  FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: Palette.warn),
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Buang')),
                ],
              ),
            );
            if (sure == true) t.reset();
          },
          child: const Text('Batalkan'),
        ),
      ],
    );
  }
}
