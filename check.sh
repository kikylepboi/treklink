#!/usr/bin/env bash
# Menjalankan seluruh pemeriksaan yang tersedia tanpa perangkat.
set -e
echo "=== Backend: uji validator ==="
(cd backend && npm test)
echo
echo "=== Backend: pemeriksaan sintaks ==="
(cd backend && for f in $(find src -name '*.js'); do node --check "$f"; done && echo "semua modul bersih")
echo
echo "=== Mobile: analisis statis dan uji ==="
if command -v flutter >/dev/null 2>&1; then
  (cd mobile && flutter pub get && flutter analyze && flutter test)
else
  echo "Flutter SDK tidak ditemukan. Lewati. Pasang dari https://docs.flutter.dev/get-started/install"
fi
