import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/tracking_service.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/geo.dart';
import '../widgets/common.dart';
import '../widgets/route_thumbnail.dart';

/// KF03 — ringkasan sesi, hasil validasi, dan pilihan unggah.
class SummaryScreen extends StatefulWidget {
  const SummaryScreen({super.key});
  @override
  State<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends State<SummaryScreen> {
  final _caption = TextEditingController();
  bool _saving = false;
  Activity? _saved;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  /// Aktivitas selalu dikirim ke server. Yang dibedakan hanya apakah
  /// disusul pembuatan postingan. Data gagal validasi tetap tersimpan
  /// dengan penanda, supaya riwayat pribadi tidak berlubang.
  Future<void> _submit({required bool share}) async {
    final t = context.read<TrackingService>();
    final api = context.read<ApiClient>();
    setState(() => _saving = true);

    try {
      final activity = _saved ??
          await api.createActivity(
            activityType: t.activityType,
            durationSec: t.elapsedSeconds,
            steps: t.steps,
            points: t.isGym ? null : t.points,
          );
      _saved = activity;

      if (share) {
        if (!activity.isValid) {
          if (mounted) {
            showMessage(context,
                activity.invalidReason ?? 'Aktivitas gagal validasi.', isError: true);
          }
          return;
        }
        await api.sharePost(activityId: activity.id, text: _caption.text.trim());
      }

      if (!mounted) return;
      showMessage(context,
          share ? 'Aktivitas dibagikan ke feed.' : 'Tersimpan di riwayat pribadi.');
      t.reset();
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<TrackingService>();
    final v = t.result;
    if (v == null) return const SizedBox.shrink();

    final isGym = t.isGym;
    // Jarak yang dilaporkan adalah lintasan terfilter. Panjang mentah
    // selalu melebih-lebihkan karena derau menambah jarak semu.
    final distance = isGym ? 0.0 : v.distance;
    final pace = isGym ? 0.0 : calcPace(t.elapsedSeconds, distance);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ringkasan Sesi',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20)),
        automaticallyImplyLeading: false,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              AspectRatio(
                aspectRatio: 16 / 10,
                child: Container(
                  color: const Color(0xFFEDF3F4),
                  child: isGym
                      ? const Center(
                          child: Icon(Icons.fitness_center, size: 48, color: Palette.effort))
                      : RouteThumbnail(
                          points: t.points.map((p) => (lat: p.lat, lng: p.lng)).toList()),
                ),
              ),
              MetricRow(cells: [
                if (!isGym) MetricCell(value: formatKm(distance), label: 'Km'),
                MetricCell(value: formatClock(t.elapsedSeconds), label: 'Waktu'),
                if (isGym)
                  MetricCell(value: '${t.steps}', label: 'Langkah')
                else
                  MetricCell(value: formatPace(pace), label: 'Pace /km'),
              ]),
            ]),
          ),

          if (!isGym) ...[
            const SizedBox(height: 14),
            _ValidationPanel(result: v, pointCount: t.points.length),
          ],

          const SizedBox(height: 18),

          if (v.isValid) ...[
            Text('CERITAKAN SESIMU', style: labelStyle),
            const SizedBox(height: 8),
            TextField(
              controller: _caption,
              maxLines: 3,
              maxLength: 280,
              decoration: const InputDecoration(
                hintText: 'Rute baru, pace stabil, kaki masih kuat...',
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _saving ? null : () => _submit(share: true),
              child: _saving
                  ? const SizedBox(
                      width: 20, height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                  : const Text('Bagikan ke feed'),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: _saving ? null : () => _submit(share: false),
              child: const Text('Simpan pribadi saja'),
            ),
          ] else ...[
            OutlinedButton(
              onPressed: _saving ? null : () => _submit(share: false),
              child: const Text('Simpan sebagai tidak valid'),
            ),
            const SizedBox(height: 12),
            const Text(
              'Aktivitas yang gagal validasi tetap masuk riwayat pribadi dengan '
              'penanda, tetapi tidak bisa dibagikan ke feed dan tidak dihitung '
              'dalam skor mingguan.',
              style: TextStyle(fontSize: 12.5, color: Palette.muted, height: 1.5),
            ),
            const SizedBox(height: 14),
            TextButton(
              onPressed: () => context.read<TrackingService>().reset(),
              child: const Text('Buang sesi ini', style: TextStyle(color: Palette.warn)),
            ),
          ],
        ],
      ),
    );
  }
}

/// Menampilkan perhitungan apa adanya, bukan sekadar lulus atau gagal.
/// Pengguna yang ditolak berhak tahu angka mana yang menyebabkannya.
class _ValidationPanel extends StatelessWidget {
  const _ValidationPanel({required this.result, required this.pointCount});
  final ValidationResult result;
  final int pointCount;

  @override
  Widget build(BuildContext context) {
    final ok = result.isValid;
    final tone = ok ? Palette.valid : Palette.warn;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: tone.withValues(alpha: 0.10),
            padding: const EdgeInsets.all(13),
            child: Row(children: [
              Icon(ok ? Icons.check_circle : Icons.error_outline, color: tone, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ok ? 'Data tervalidasi' : 'Validasi gagal',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(
                      ok ? 'Deviasi di bawah ambang 5%' : result.reason!,
                      style: const TextStyle(fontSize: 12.5, color: Palette.ink2, height: 1.4),
                    ),
                  ],
                ),
              ),
            ]),
          ),
          Container(
            color: const Color(0xFFFAFCFC),
            padding: const EdgeInsets.all(13),
            child: DefaultTextStyle(
              style: monoStyle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Rumus (3.1)  Deviasi = |d_gps − d_ref| / d_ref × 100%'),
                  Text('d_gps   = ${result.rawDistance.toStringAsFixed(1)} m  (polyline mentah)'),
                  Text('d_ref   = ${result.distance.toStringAsFixed(1)} m  (terfilter — nilai dicatat)'),
                  Text('Deviasi = ${result.deviation.toStringAsFixed(2)}%  '
                      '${result.deviation <= 5 ? '≤ 5% → lolos' : '> 5% → ditolak'}'),
                  Text('Pembalikan arah = ${result.reversal.toStringAsFixed(1)}% (ambang 20%)'),
                  Text('Lompatan mustahil = ${result.speedJumps}  ·  Titik = $pointCount'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
