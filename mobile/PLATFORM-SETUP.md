# Konfigurasi Izin Platform

Pelacakan GPS dan akselerometer memerlukan deklarasi izin di tiap platform.
Tanpa ini, aplikasi akan terpasang tetapi `Geolocator` langsung menolak.

## Android

`android/app/src/main/AndroidManifest.xml`, di dalam `<manifest>` sebelum `<application>`:

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />

<!-- Diperlukan agar perekaman tetap jalan saat layar mati.
     Tanpa ini, Android menghentikan aliran lokasi beberapa detik
     setelah aplikasi masuk latar belakang, dan rute akan terpotong. -->
<uses-permission android:name="android.permission.ACCESS_BACKGROUND_LOCATION" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION" />

<uses-feature android:name="android.hardware.location.gps" android:required="true" />
```

Di dalam `<application>` untuk Google Maps:

```xml
<meta-data
    android:name="com.google.android.geo.API_KEY"
    android:value="MASUKKAN_API_KEY_DI_SINI" />
```

`android/app/build.gradle`:

```gradle
android {
    compileSdk 34
    defaultConfig {
        minSdk 21          // google_maps_flutter mensyaratkan minimal 21
        targetSdk 34
    }
}
```

### Lalu lintas HTTP saat pengembangan

Android 9 ke atas memblokir HTTP polos. Selama backend berjalan di
`http://10.0.2.2:4000`, tambahkan `android:usesCleartextTraffic="true"`
pada `<application>` **hanya untuk varian debug**. Jangan bawa ke rilis:
produksi wajib HTTPS agar token JWT tidak bisa disadap.

## iOS

`ios/Runner/Info.plist`:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>TrekLink memakai lokasi untuk merekam rute lari dan jalanmu.</string>

<key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
<string>TrekLink merekam rute meski layar mati agar sesimu tidak terpotong.</string>

<key>NSMotionUsageDescription</key>
<string>TrekLink membaca sensor gerak untuk menghitung langkah.</string>

<key>UIBackgroundModes</key>
<array>
  <string>location</string>
</array>
```

`ios/Runner/AppDelegate.swift`:

```swift
import GoogleMaps

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GMSServices.provideAPIKey("MASUKKAN_API_KEY_DI_SINI")
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
```

`ios/Podfile` minimal iOS 14 untuk `google_maps_flutter`.

## Catatan untuk pengujian KNF03 (efisiensi baterai)

Dokumen menargetkan konsumsi di bawah 5% per jam saat pelacakan latar belakang,
tetapi tidak memuat rencana pengujiannya. Ukur dengan:

```bash
adb shell dumpsys batterystats --reset
# jalankan sesi 60 menit
adb shell dumpsys batterystats > stats.txt
adb shell dumpsys batterystats --charged com.example.treklink
```

Atau unggah `stats.txt` ke Battery Historian untuk grafik per komponen.
Faktor terbesar biasanya frekuensi pembaruan lokasi: `LocationAccuracy.best`
tanpa `distanceFilter` memaksa GPS aktif terus. Bila hasil pengukuran
melebihi target, turunkan ke `LocationAccuracy.high` dengan
`distanceFilter: 5` dan ukur ulang deviasinya.
