/// Konfigurasi lingkungan.
///
/// Jalankan dengan alamat berbeda tanpa mengubah kode:
///   flutter run --dart-define=API_BASE=http://192.168.1.10:4000
///
/// Emulator Android memetakan localhost host ke 10.0.2.2.
/// Simulator iOS bisa memakai localhost langsung.
class AppConfig {
  static const String apiBase = String.fromEnvironment(
    'API_BASE',
    defaultValue: 'http://10.0.2.2:4000',
  );

  static const String googleMapsKey = String.fromEnvironment('MAPS_KEY');

  /// Ambang validasi. Nilai yang mengikat tetap milik server;
  /// nilai di sini hanya untuk umpan balik cepat di layar.
  static const double maxDeviationPct = 5;
  static const double maxReversalPct = 20;
  static const double maxSpeedMps = 12;

  /// Titik GPS di bawah jarak ini dianggap diam dan dibuang.
  static const double minSegmentMeters = 1.5;

  /// Titik dengan akurasi lebih buruk dari ini diabaikan.
  static const double maxAccuracyMeters = 45;
}
