# TrekLink

Aplikasi social fitness networking berbasis mobile dengan integrasi pelacakan aktivitas olahraga.

Implementasi dari Dokumen CD-1, CD-2, dan CD-3 — Capstone Design, S1 Teknik Komputer, Universitas Telkom.
Stack mengikuti hasil pemilihan solusi pada Bagian 3.2 dokumen: Flutter, Node.js (Express), PostgreSQL + PostGIS.

```
treklink-project/
├── backend/          Tracking API + Social API (Node.js, Express, Socket.io)
│   ├── db/schema.sql Skema PostgreSQL + PostGIS
│   ├── src/          Rute, layanan, middleware
│   └── test/         Uji validator (9 kasus, semuanya lolos)
├── mobile/           Aplikasi Flutter
│   ├── lib/          Model, layanan, layar, widget
│   └── test/         Uji unit yang mencerminkan uji backend
└── check.sh          Jalankan seluruh pemeriksaan sekaligus
```

---

## Menjalankan

### 1. Database

Cara tercepat, memakai Docker:

```bash
cd backend
docker compose up -d          # PostGIS 16-3.4, skema otomatis diterapkan
```

Tanpa Docker, siapkan PostgreSQL 15+ dengan ekstensi PostGIS lalu:

```bash
createdb treklink
psql -d treklink -f db/schema.sql
```

### 2. Backend

```bash
cd backend
npm install
cp .env.example .env

# Isi dua kunci berikut di .env. Jangan pakai nilai contoh.
openssl rand -hex 40   # → JWT_SECRET
openssl rand -hex 32   # → MESSAGE_KEY (wajib tepat 32 byte)

npm run seed           # data contoh: 6 akun, 8 aktivitas, 4 percakapan
npm start              # http://localhost:4000
```

Periksa dengan `curl http://localhost:4000/health`. Responsnya memuat versi PostGIS,
jadi kalau muncul berarti database dan ekstensi spasialnya sudah terpasang benar.

Akun contoh, semuanya berkata sandi `treklink123`:

| Username | Peran    | Untuk menguji             |
|----------|----------|---------------------------|
| `alex`   | pengguna | Alur utama KF02–KF06      |
| `coach`  | pelatih  | Interaksi dengan atlet    |
| `admin`  | admin    | Konsol moderasi KF07      |

### 3. Aplikasi mobile

```bash
cd mobile
./setup.sh                    # WAJIB dijalankan sekali di awal
flutter run --dart-define=API_BASE=http://10.0.2.2:4000
```

`setup.sh` membuat folder `android/` dan `ios/` lalu menambal berkas izin.
Folder itu tidak disertakan dalam paket ini karena isinya dihasilkan otomatis
dan berbeda menurut versi Flutter yang terpasang. Tanpa langkah ini,
`flutter run` gagal sebelum sempat menyentuh kode aplikasi. Skrip tidak
menimpa `lib/` maupun `test/`.

`10.0.2.2` adalah alamat host dilihat dari emulator Android. Untuk perangkat
fisik, ganti dengan alamat IP komputermu di jaringan yang sama, misalnya
`--dart-define=API_BASE=http://192.168.1.10:4000`.

Sebelum menjalankan di perangkat, baca `mobile/PLATFORM-SETUP.md` untuk deklarasi
izin lokasi dan kunci Google Maps. Tanpa itu, pelacakan langsung ditolak sistem.

---

## Pemetaan ke Kebutuhan Fungsional

| Kode | Kebutuhan            | Backend                              | Mobile                     |
|------|----------------------|--------------------------------------|----------------------------|
| KF01 | Login/Registrasi     | `routes/auth.js`                     | `screens/auth_screen.dart` |
| KF02 | Pelacakan aktivitas  | `routes/activities.js`               | `services/tracking_service.dart` |
| KF03 | Unggah aktivitas     | `routes/social.js` → `POST /posts`   | `screens/summary_screen.dart` |
| KF04 | Social feed          | `routes/social.js`, view `v_feed`    | `screens/feed_screen.dart` |
| KF05 | Messaging            | `sockets.js`, `routes/messages.js`   | `screens/chat_room_screen.dart` |
| KF06 | Lihat progress       | `GET /activities/stats/weekly`       | `screens/progress_screen.dart` |
| KF07 | Kelola data pengguna | `routes/admin.js`                    | `screens/admin_screen.dart` |

## Pemetaan ke Kebutuhan Non-Fungsional

| Kode  | Kebutuhan            | Penerapan |
|-------|----------------------|-----------|
| KNF01 | Response time        | Indeks pada `(user_id, created_at DESC)`, kompresi gzip, koneksi pool 20 |
| KNF02 | Dependability        | Transaksi eksplisit, penanganan galat terpusat, shutdown yang rapi |
| KNF03 | Efisiensi baterai    | WebSocket menggantikan polling, penyaringan titik saat masuk, `distanceFilter` dapat disetel |
| KNF04 | Skalabilitas         | Tracking API dan Social API terpisah, GiST index pada kolom geografi |
| KNF05 | Akurasi GPS          | Validator di `services/validation.js`, deviasi tersimpan per aktivitas |
| KNF06 | Keamanan             | Argon2id, AES-256-GCM, JWT, rate limit, penguncian akun, Zod |
| KNF07 | Ketersediaan         | Endpoint `/health` untuk uptime monitor |

---

## Perbedaan terhadap dokumen

Beberapa hal sengaja diterapkan berbeda dari spesifikasi. Semua perbedaan
berikut sebaiknya ikut diperbaiki di dokumen sebelum sidang, karena penguji
akan membandingkan dokumen dengan kode.

### Password di-hash, bukan dienkripsi

Dokumen menetapkan password dienkripsi AES-256 dan menamai kolomnya
`password_aes`. AES bersifat dua arah, sehingga kebocoran kunci membuka
seluruh kredensial sekaligus. Di sini password di-hash dengan Argon2id
(memory 64 MB, 3 iterasi, paralelisme 4) dan kolomnya bernama `password_hash`.

AES-256-GCM tetap dipakai untuk isi pesan chat, karena pesan memang harus
bisa dibaca kembali. Di situ enkripsi dua arah adalah pilihan yang benar.

Dokumen sendiri sudah kontradiktif di titik ini: Sequence Diagram Login
menulis "verifikasi komparatif dengan **hash password**", sedangkan ERD
menyimpan `password_aes`.

### Validasi deviasi dibandingkan terhadap lintasan terfilter

Dokumen mendefinisikan `Deviasi = |d_GPS − d_aktual| / d_aktual`, lalu pada
Sequence Diagram menghitung `d_aktual` dengan `ST_Length` atas log GPS yang
sama dengan sumber `d_GPS`. Dua nilai dari satu sumber selalu menghasilkan
deviasi nol, sehingga validasinya tidak menyaring apa pun.

Di sini `d_ref` adalah panjang lintasan setelah dihaluskan. Derau GPS
memperpanjang lintasan mentah tanpa memperpanjang lintasan sebenarnya,
jadi selisih keduanya benar-benar mengukur kualitas sinyal.

Perbandingan panjang lintasan saja ternyata belum cukup: lengkungan tajam
juga menghasilkan selisih. Karena itu ditambahkan **laju pembalikan arah**,
yang membedakan derau (zig-zag bolak-balik) dari tikungan asli (belok
bertahap, arahnya konsisten). Hasil pengukuran terhadap lintasan uji:

| Kondisi                        | Deviasi | Pembalikan | Putusan  |
|--------------------------------|---------|-----------|----------|
| Rute bersih                    | 0,2–0,5% | 0%       | lolos    |
| GPS ponsel wajar (±5 m)        | 4,7%     | 1%       | lolos    |
| Sinyal buruk (±10 m)           | 19%      | 15%      | ditolak  |
| Sinyal sangat buruk (±25 m)    | 93%      | 56%      | ditolak  |
| Manipulasi teleport            | —        | —        | ditolak (cek kecepatan) |

Ambang 5% pada KNF05 sebaiknya diposisikan ulang di dokumen sebagai metrik
**verifikasi saat pengujian** terhadap rute referensi terukur, bukan sebagai
gerbang runtime. Saat runtime, aplikasi tidak punya ground truth.

### Skor peringkat dinormalisasi

Rumus 3.3 memberi bobot 0,4 pada pace, tetapi pada contoh perhitungan
dokumen sendiri komponen pace hanya menyumbang 1,3% dari total. Penyebabnya
jarak bersatuan puluhan kilometer sedangkan `1/pace` bernilai sekitar 0,2.
Bobot 40% tidak pernah benar-benar berlaku.

Di sini kedua komponen dinormalisasi terhadap populasi minggu berjalan
sebelum dibobot, sehingga 0,6 dan 0,4 berlaku sebagaimana dimaksud.
Lihat view `v_weekly_leaderboard`.

### Skema database dilengkapi

ERD pada dokumen tidak memuat: `posts.user_id` (relasinya digambar tanpa
foreign key), tabel `likes`, tabel `comments`, tabel `follows`, kolom
`users.role`, kolom `created_at` di semua tabel, dan `activities.activity_type`.
Tanpa itu, KF04, KF06, dan KF07 tidak bisa dijalankan.

Selain itu `gps_logs` dibuat nullable, karena sesi gym tidak menghasilkan
koordinat. Constraint `gym_has_no_track` dan `gps_required` menegakkan ini
di level database, bukan hanya di kode aplikasi.

### Peran Pelatih

Dokumen mendefinisikan tiga peran, tetapi tidak ada satu pun KF01–KF07 yang
memuat fungsi khusus Pelatih, dan Use Case Diagram tidak menampilkannya.
Di sini peran `pelatih` ada di skema dan bisa masuk, tetapi belum punya
layar khusus. Tentukan dulu di dokumen: hapus perannya, atau tambahkan
KF08 dan KF09 beserta skenario ujinya.

---

## Pengujian

```bash
./check.sh
```

Atau terpisah:

```bash
cd backend && npm test      # 9 kasus uji validator
cd mobile  && flutter test  # uji unit yang mencerminkan uji backend
```

Uji Dart dan uji Node sengaja dibuat sepadan. Kedua sisi harus menghasilkan
angka yang sama untuk masukan yang sama, karena klien menampilkan hasil
validasi lokal sementara server menyimpan hasil hitungannya sendiri. Kalau
keduanya berbeda, pengguna akan melihat "tervalidasi" lalu ditolak saat
mengunggah.

### Yang sudah diverifikasi berjalan

Backend dijalankan penuh terhadap PostgreSQL 16 + PostGIS 3.4:

- Skema diterapkan tanpa galat, 9 tabel dan 2 view terbentuk
- Seed mengisi 6 akun, 8 aktivitas, 6 postingan, 4 percakapan
- Login menolak kata sandi salah, menerima yang benar, tidak mengirim hash ke klien
- Aktivitas berderau ditolak dengan alasan spesifik, dan usaha membagikannya dijawab 422
- Sesi gym tersimpan tanpa `gps_logs`
- Papan peringkat menghasilkan skor ternormalisasi
- Akun `pengguna` ditolak 403 saat mengakses `/api/admin`, akun `admin` diterima
- Brute force mengunci akun setelah 5 percobaan gagal, akun lain tidak terpengaruh
- Kolom `text_cipher` berisi ciphertext, `password_hash` berisi string Argon2id

### Yang belum diverifikasi

Kode Flutter belum dikompilasi. Lingkungan pengembangan tempat proyek ini
disusun tidak punya Dart SDK dan tidak bisa mengunduh Flutter. Jalankan
`flutter analyze` sebelum demo — kemungkinan masih ada galat tipe kecil
yang hanya muncul saat kompilasi.

---

## Catatan produksi

Beberapa hal sengaja disederhanakan untuk lingkup Capstone. Sebutkan
keterbatasan berikut di bab kesimpulan agar tidak dianggap kelalaian:

- `MESSAGE_KEY` disimpan sebagai variabel lingkungan. Produksi sebaiknya
  memakai KMS dengan rotasi kunci berkala.
- Rate limit disimpan di memori proses. Bila server diskalakan ke beberapa
  instance, pindahkan ke Redis agar batasnya berlaku menyeluruh.
- `map_snapshot_url` sudah ada di skema tetapi belum diisi. Pembuatan
  gambar peta memerlukan Static Maps API atau perenderan sisi server.
- Feed memakai paginasi berbasis kursor waktu, cukup untuk skala uji.
  Untuk 5.000 pengguna bersamaan seperti target KNF04, lakukan uji beban
  dengan k6 atau JMeter dan ukur ulang.
