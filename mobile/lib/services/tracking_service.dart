import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'dart:math' as math;
import '../config.dart';
import '../utils/geo.dart';

enum TrackState { idle, running, finished }

/// KF02 — perekaman sesi olahraga.
///
/// Penyaringan dilakukan saat titik masuk, bukan setelah sesi selesai:
///   · akurasi lebih buruk dari 45 m dibuang
///   · perpindahan di bawah 1,5 m dianggap diam (mencegah lintasan
///     menggelembung saat pengguna berhenti di lampu merah)
///   · kecepatan di atas 12 m/s dibuang sebagai lompatan mustahil
///
/// Tanpa penyaring pertama dan kedua, sesi yang berhenti sebentar bisa
/// menambah ratusan meter palsu dari derau posisi.
class TrackingService extends ChangeNotifier {
  TrackState state = TrackState.idle;
  String activityType = 'lari';

  final List<TrackPoint> points = [];
  int elapsedSeconds = 0;
  int steps = 0;
  bool gpsReady = false;
  String? permissionError;
  ValidationResult? result;

  Timer? _ticker;
  DateTime? _startedAt;
  StreamSubscription<Position>? _positionSub;
  StreamSubscription<AccelerometerEvent>? _accelSub;
  DateTime _lastStepAt = DateTime.fromMillisecondsSinceEpoch(0);

  double get distanceMeters => pathLength(points);
  double get paceMinPerKm => calcPace(elapsedSeconds, distanceMeters);
  TrackPoint? get lastPoint => points.isEmpty ? null : points.last;
  bool get isGym => activityType == 'gym';

  void selectType(String type) {
    if (state != TrackState.idle) return;
    activityType = type;
    notifyListeners();
  }

  Future<bool> _ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      permissionError = 'Layanan lokasi perangkat sedang mati. Nyalakan dulu untuk merekam rute.';
      return false;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied) {
      permissionError = 'Izin lokasi ditolak. Rute tidak bisa direkam tanpa izin ini.';
      return false;
    }
    if (perm == LocationPermission.deniedForever) {
      permissionError = 'Izin lokasi diblokir permanen. Ubah lewat Pengaturan aplikasi.';
      return false;
    }
    return true;
  }

  Future<bool> start() async {
    points.clear();
    elapsedSeconds = 0;
    steps = 0;
    result = null;
    permissionError = null;
    gpsReady = false;
    _startedAt = DateTime.now();

    if (!isGym && !await _ensurePermission()) {
      notifyListeners();
      return false;
    }

    state = TrackState.running;

    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      elapsedSeconds = DateTime.now().difference(_startedAt!).inSeconds;
      notifyListeners();
    });

    // UC2.1 — pencacah langkah dari akselerometer. Selain menjadi metrik,
    // angka ini menyilangkan data GPS: jarak besar dengan langkah nol
    // menandakan perangkat bergerak tanpa pengguna melangkah.
    _accelSub = accelerometerEventStream().listen((e) {
      final magnitude = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
      final now = DateTime.now();
      if (magnitude > 13.5 && now.difference(_lastStepAt).inMilliseconds > 300) {
        steps++;
        _lastStepAt = now;
      }
    });

    if (!isGym) {
      _positionSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          distanceFilter: 0,
        ),
      ).listen(_onPosition);
    }

    notifyListeners();
    return true;
  }

  void _onPosition(Position pos) {
    if (pos.accuracy > AppConfig.maxAccuracyMeters) return;

    final p = TrackPoint(
      pos.latitude,
      pos.longitude,
      DateTime.now().millisecondsSinceEpoch,
      accuracy: pos.accuracy,
    );

    if (points.isNotEmpty) {
      final prev = points.last;
      final d = haversine(prev, p);
      final dt = math.max(1, (p.t - prev.t) / 1000);
      if (d < AppConfig.minSegmentMeters) return;
      if (d / dt > AppConfig.maxSpeedMps) return;
    }

    points.add(p);
    gpsReady = true;
    notifyListeners();
  }

  void _stopStreams() {
    _ticker?.cancel();
    _positionSub?.cancel();
    _accelSub?.cancel();
    _ticker = null;
    _positionSub = null;
    _accelSub = null;
  }

  /// Menutup sesi dan menjalankan validasi lokal untuk umpan balik cepat.
  /// Angka yang mengikat tetap hasil hitungan server.
  ValidationResult finish() {
    _stopStreams();
    result = isGym
        ? const ValidationResult(
            rawDistance: 0, distance: 0, deviation: 0, reversal: 0,
            speedJumps: 0, isValid: true)
        : validateActivity(points, elapsedSeconds,
            maxDeviationPct: AppConfig.maxDeviationPct,
            maxReversalPct: AppConfig.maxReversalPct,
            maxSpeedMps: AppConfig.maxSpeedMps);
    state = TrackState.finished;
    notifyListeners();
    return result!;
  }

  void reset() {
    _stopStreams();
    state = TrackState.idle;
    points.clear();
    elapsedSeconds = 0;
    steps = 0;
    result = null;
    gpsReady = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _stopStreams();
    super.dispose();
  }
}
