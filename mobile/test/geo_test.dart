import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:treklink/utils/geo.dart';
import 'package:treklink/utils/format.dart';

/// Uji ini menyalin uji milik backend (backend/test/validation.test.js).
/// Kedua sisi harus menghasilkan angka yang sama untuk masukan yang sama,
/// karena klien memakai hasilnya sebagai umpan balik cepat sementara
/// server memakai hasilnya sebagai angka yang mengikat. Bila keduanya
/// berbeda, pengguna melihat "tervalidasi" lalu ditolak saat mengunggah.
const bandung = (lat: -6.9175, lng: 107.6191);

List<TrackPoint> route(int seed, double meters, {int? n}) {
  n ??= math.max(60, (meters / 12).round());
  var s = seed;
  double rnd() {
    s = (s * 1664525 + 1013904223) & 0xFFFFFFFF;
    return s / 4294967296;
  }

  final p1 = rnd() * 6.28, p2 = rnd() * 6.28;
  final shape = <List<double>>[];
  for (var i = 0; i <= n; i++) {
    final a = 2 * math.pi * i / n;
    final rad = 1 + 0.26 * math.sin(2 * a + p1) + 0.11 * math.sin(3 * a + p2);
    shape.add([math.cos(a) * rad, math.sin(a) * rad]);
  }
  var per = 0.0;
  for (var i = 1; i < shape.length; i++) {
    per += math.sqrt(math.pow(shape[i][0] - shape[i - 1][0], 2) +
        math.pow(shape[i][1] - shape[i - 1][1], 2));
  }
  final sc = meters / per;
  const kLat = 111320.0;
  final kLng = 111320.0 * math.cos(bandung.lat * math.pi / 180);
  final now = DateTime.now().millisecondsSinceEpoch;
  return [
    for (var i = 0; i < shape.length; i++)
      TrackPoint(
        bandung.lat + shape[i][1] * sc / kLat,
        bandung.lng + shape[i][0] * sc / kLng,
        now - (shape.length - i) * 4000,
      )
  ];
}

List<TrackPoint> jitter(List<TrackPoint> pts, double meters) {
  final rand = math.Random(42);
  final j = meters / 111320;
  return pts
      .map((p) => TrackPoint(
            p.lat + (rand.nextDouble() - 0.5) * 2 * j,
            p.lng + (rand.nextDouble() - 0.5) * 2 * j,
            p.t,
          ))
      .toList();
}

void main() {
  group('validasi aktivitas', () {
    test('rute bersih lolos dengan margin lebar', () {
      for (final meters in [4200.0, 6100.0, 8500.0, 12300.0]) {
        final v = validateActivity(route(7, meters), (meters / 2.8).round());
        expect(v.isValid, isTrue, reason: 'rute $meters m seharusnya valid');
        expect(v.deviation, lessThan(2));
        expect(v.reversal, equals(0));
      }
    });

    test('sesi pendek tidak ditolak karena artefak ujung penghalus', () {
      // Regresi: sebelum titik ujung dikunci, segmen 15 titik menghasilkan
      // deviasi 16,8% meski sinyalnya bersih.
      final base = route(99, 4200, n: 300);
      for (final n in [15, 35, 60, 150]) {
        final v = validateActivity(base.sublist(0, n), 600);
        expect(v.deviation, lessThan(2), reason: '$n titik');
      }
    });

    test('sinyal berderau ditolak', () {
      for (final m in [10.0, 15.0, 25.0]) {
        final v = validateActivity(jitter(route(7, 6000), m), 2100);
        expect(v.isValid, isFalse, reason: 'jitter $m m');
        expect(v.reason, isNotNull);
      }
    });

    test('lompatan posisi mustahil terdeteksi', () {
      final pts = route(7, 6000);
      pts[200] = TrackPoint(pts[200].lat + 0.02, pts[200].lng + 0.02, pts[200].t);
      final v = validateActivity(pts, 2100);
      expect(v.isValid, isFalse);
      expect(v.speedJumps, greaterThan(0));
      expect(v.reason, contains('lompatan posisi mustahil'));
    });

    test('pembalikan arah membedakan derau dari tikungan', () {
      expect(reversalRate(route(7, 6000)), equals(0));
      expect(reversalRate(jitter(route(7, 6000), 15)), greaterThan(20));
    });

    test('penghalus memperpendek lintasan, tidak memperpanjang', () {
      final pts = jitter(route(7, 6000), 10);
      expect(pathLength(smoothPath(pts)), lessThan(pathLength(pts)));
    });

    test('titik terlalu sedikit ditolak dengan alasan jelas', () {
      final v = validateActivity([const TrackPoint(0, 0, 1)], 60);
      expect(v.isValid, isFalse);
      expect(v.reason, contains('terlalu sedikit'));
    });
  });

  group('pemformatan', () {
    test('rumus pace 3.2 memakai menit per kilometer', () {
      expect(calcPace(1800, 5000).toStringAsFixed(2), '6.00'); // 30 menit / 5 km
      expect(calcPace(0, 10), 0); // jarak di bawah 20 m
    });

    test('pace ditampilkan menit:detik', () {
      expect(formatPace(6.0), '6:00');
      expect(formatPace(5.5), '5:30');
      expect(formatPace(0), '--:--');
      // Pembulatan 59,6 detik tidak boleh menghasilkan "5:60".
      expect(formatPace(5.9995), '6:00');
    });

    test('durasi diformat jam:menit:detik', () {
      expect(formatClock(65), '1:05');
      expect(formatClock(3665), '1:01:05');
      expect(formatClock(0), '0:00');
    });
  });
}
