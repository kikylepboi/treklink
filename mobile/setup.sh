#!/usr/bin/env bash
# Menyiapkan proyek Flutter agar siap dijalankan.
#
# Repositori ini hanya menyimpan lib/, test/, dan pubspec.yaml. Folder
# platform (android/, ios/) tidak disertakan karena isinya dihasilkan
# otomatis dan berbeda-beda menurut versi Flutter yang dipakai.
# Skrip ini membuatnya, lalu menambal berkas konfigurasi izin.

set -e
cd "$(dirname "$0")"

if ! command -v flutter >/dev/null 2>&1; then
  echo "Flutter SDK tidak ditemukan."
  echo "Pasang dari https://docs.flutter.dev/get-started/install lalu jalankan ulang."
  exit 1
fi

echo "→ Membuat folder platform (lib/ dan test/ tidak akan tertimpa)"
flutter create --org id.ac.telkomuniversity --project-name treklink \
               --platforms=android,ios .

echo "→ Mengunduh dependensi"
flutter pub get

MANIFEST=android/app/src/main/AndroidManifest.xml
if [ -f "$MANIFEST" ] && ! grep -q ACCESS_FINE_LOCATION "$MANIFEST"; then
  echo "→ Menambahkan izin lokasi ke AndroidManifest.xml"
  python3 - "$MANIFEST" <<'PY'
import sys, re
path = sys.argv[1]
s = open(path).read()
perms = '''    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
    <uses-permission android:name="android.permission.ACCESS_BACKGROUND_LOCATION" />
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION" />
    <uses-feature android:name="android.hardware.location.gps" android:required="true" />

'''
s = re.sub(r'(<application)', perms + r'\1', s, count=1)
open(path, 'w').write(s)
print("   izin lokasi ditambahkan")
PY
fi

PLIST=ios/Runner/Info.plist
if [ -f "$PLIST" ] && ! grep -q NSLocationWhenInUseUsageDescription "$PLIST"; then
  echo "→ Menambahkan deskripsi izin ke Info.plist"
  python3 - "$PLIST" <<'PY'
import sys
path = sys.argv[1]
s = open(path).read()
keys = '''	<key>NSLocationWhenInUseUsageDescription</key>
	<string>TrekLink memakai lokasi untuk merekam rute lari dan jalanmu.</string>
	<key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
	<string>TrekLink merekam rute meski layar mati agar sesimu tidak terpotong.</string>
	<key>NSMotionUsageDescription</key>
	<string>TrekLink membaca sensor gerak untuk menghitung langkah.</string>
	<key>UIBackgroundModes</key>
	<array>
		<string>location</string>
	</array>
'''
s = s.replace('</dict>\n</plist>', keys + '</dict>\n</plist>', 1)
open(path, 'w').write(s)
print("   deskripsi izin ditambahkan")
PY
fi

echo
echo "Selesai. Sisa yang harus dilakukan manual:"
echo "  1. Masukkan Google Maps API key — lihat PLATFORM-SETUP.md"
echo "  2. Pastikan minSdk 21 di android/app/build.gradle"
echo "  3. Jalankan: flutter run --dart-define=API_BASE=http://10.0.2.2:4000"
