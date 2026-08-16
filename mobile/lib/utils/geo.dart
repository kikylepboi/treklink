import 'dart:math' as math;

/// Titik lintasan mentah dari sensor.
class TrackPoint {
  final double lat;
  final double lng;
  final int t; // milidetik sejak epoch
  final double? accuracy;

  const TrackPoint(this.lat, this.lng, this.t, {this.accuracy});

  Map<String, dynamic> toJson() => {
        'lat': lat,
        'lng': lng,
        't': t,
        if (accuracy != null) 'acc': accuracy,
      };
}

/// Hasil validasi satu sesi.
class ValidationResult {
  final double rawDistance;
  final double distance;
  final double deviation;
  final double reversal;
  final int speedJumps;
  final bool isValid;
  final String? reason;

  const ValidationResult({
    required this.rawDistance,
    required this.distance,
    required this.deviation,
    required this.reversal,
    required this.speedJumps,
    required this.isValid,
    this.reason,
  });
}

const double _earthRadius = 6371000;
double _rad(double deg) => deg * math.pi / 180;

/// Jarak lingkaran besar dalam meter.
double haversine(TrackPoint a, TrackPoint b) {
  final dLat = _rad(b.lat - a.lat);
  final dLng = _rad(b.lng - a.lng);
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(_rad(a.lat)) * math.cos(_rad(b.lat)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * _earthRadius * math.asin(math.min(1, math.sqrt(h)));
}

double pathLength(List<TrackPoint> pts) {
  var total = 0.0;
  for (var i = 1; i < pts.length; i++) {
    total += haversine(pts[i - 1], pts[i]);
  }
  return total;
}

/// Penghalus rata-rata bergerak.
///
/// Titik ujung sengaja dibiarkan apa adanya. Jendela asimetris di ujung
/// memangkas lintasan dengan jumlah tetap, dan pada sesi pendek pemangkasan
/// itu menghasilkan deviasi belasan persen meski sinyalnya bersih.
List<TrackPoint> smoothPath(List<TrackPoint> pts, {int w = 5}) {
  final h = (w - 1) ~/ 2;
  return List.generate(pts.length, (i) {
    if (i < h || i >= pts.length - h) return pts[i];
    var lat = 0.0, lng = 0.0;
    for (var j = i - h; j <= i + h; j++) {
      lat += pts[j].lat;
      lng += pts[j].lng;
    }
    return TrackPoint(lat / w, lng / w, pts[i].t);
  });
}

double _bearing(TrackPoint a, TrackPoint b) {
  const k = 111320.0;
  final kx = k * math.cos(_rad(a.lat));
  return math.atan2((b.lat - a.lat) * k, (b.lng - a.lng) * kx);
}

/// Persentase titik yang arahnya berbalik lebih dari 100 derajat.
///
/// Derau GPS menghasilkan zig-zag bolak-balik. Lari sungguhan membelok
/// bertahap dan konsisten arahnya. Metrik ini membedakan keduanya,
/// sesuatu yang tidak bisa dilakukan perbandingan panjang lintasan.
double reversalRate(List<TrackPoint> pts) {
  if (pts.length < 4) return 0;
  var sharp = 0, counted = 0;
  for (var i = 1; i < pts.length - 1; i++) {
    if (haversine(pts[i - 1], pts[i]) < 0.5) continue;
    if (haversine(pts[i], pts[i + 1]) < 0.5) continue;
    var d = _bearing(pts[i], pts[i + 1]) - _bearing(pts[i - 1], pts[i]);
    while (d > math.pi) {
      d -= 2 * math.pi;
    }
    while (d < -math.pi) {
      d += 2 * math.pi;
    }
    counted++;
    if (d.abs() > 1.75) sharp++;
  }
  return counted == 0 ? 0 : sharp / counted * 100;
}

/// Rumus 3.2 — pace dalam menit per kilometer.
double calcPace(int durationSec, double distanceMeters) {
  if (distanceMeters < 20) return 0;
  return durationSec / 60 / (distanceMeters / 1000);
}

/// Rumus 3.1 dengan pemeriksaan pendamping.
///
/// Hasil di sini hanya untuk umpan balik cepat di layar. Angka yang
/// mengikat adalah hitungan server, karena klien bisa dimanipulasi.
ValidationResult validateActivity(
  List<TrackPoint> points,
  int durationSec, {
  double maxDeviationPct = 5,
  double maxReversalPct = 20,
  double maxSpeedMps = 12,
  int minDurationSec = 10,
}) {
  if (points.length < 3) {
    return const ValidationResult(
      rawDistance: 0, distance: 0, deviation: 0, reversal: 0, speedJumps: 0,
      isValid: false, reason: 'Titik GPS terlalu sedikit untuk membentuk lintasan.',
    );
  }

  final raw = pathLength(points);
  final dist = pathLength(smoothPath(points));
  final deviation = dist > 0 ? (raw - dist).abs() / dist * 100 : 0.0;
  final reversal = reversalRate(points);

  var jumps = 0;
  for (var i = 1; i < points.length; i++) {
    final dt = math.max(1, (points[i].t - points[i - 1].t) / 1000);
    if (haversine(points[i - 1], points[i]) / dt > maxSpeedMps) jumps++;
  }

  String? reason;
  if (jumps > 0) {
    reason = '$jumps lompatan posisi mustahil terdeteksi (>${maxSpeedMps.toInt()} m/s).';
  } else if (reversal > maxReversalPct) {
    reason = 'Arah berbalik tajam pada ${reversal.toStringAsFixed(0)}% titik. Sinyal GPS berderau.';
  } else if (deviation > maxDeviationPct) {
    reason = 'Deviasi ${deviation.toStringAsFixed(2)}% melebihi ambang ${maxDeviationPct.toInt()}%.';
  } else if (durationSec < minDurationSec) {
    reason = 'Durasi sesi terlalu singkat untuk divalidasi.';
  }

  return ValidationResult(
    rawDistance: raw, distance: dist, deviation: deviation,
    reversal: reversal, speedJumps: jumps,
    isValid: reason == null, reason: reason,
  );
}
