/// Pemformat tampilan. Semua satuan mengikuti konvensi Indonesia.
String formatClock(int seconds) {
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = seconds % 60;
  final mm = h > 0 ? m.toString().padLeft(2, '0') : m.toString();
  return '${h > 0 ? '$h:' : ''}$mm:${s.toString().padLeft(2, '0')}';
}

/// Pace ditampilkan menit:detik per kilometer.
String formatPace(double paceMinPerKm) {
  if (paceMinPerKm <= 0 || !paceMinPerKm.isFinite) return '--:--';
  final m = paceMinPerKm.floor();
  final s = ((paceMinPerKm - m) * 60).round();
  return s == 60 ? '${m + 1}:00' : '$m:${s.toString().padLeft(2, '0')}';
}

String formatKm(double meters) => (meters / 1000).toStringAsFixed(2);

String timeAgo(DateTime when) {
  final d = DateTime.now().difference(when);
  if (d.inMinutes < 1) return 'baru saja';
  if (d.inHours < 1) return '${d.inMinutes}m lalu';
  if (d.inDays < 1) return '${d.inHours}j lalu';
  if (d.inDays < 7) return '${d.inDays}h lalu';
  return '${when.day}/${when.month}';
}

const activityLabels = {'lari': 'Lari', 'jalan': 'Jalan', 'gym': 'Gym'};

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).take(2);
  return parts.map((p) => p.isEmpty ? '' : p[0].toUpperCase()).join();
}
