# Revisi Dokumen — Teks Siap Tempel

Dokumen ini melengkapi `AUDIT-DOKUMEN-CD.md`. Audit menjelaskan apa yang salah;
berkas ini menyediakan teks penggantinya. Salin langsung ke dokumen Anda, lalu
sesuaikan penomoran tabel dan gambar.

Urutan berikut disusun dari yang paling berisiko ditanyakan penguji.

---

## 1. KNF06 — Keamanan (ganti Tabel 2.13)

**Tabel 2.13 Software system attributes: Security**

| | |
|---|---|
| Kode | KNF06 |
| TAG | Security |
| SCALE | Kekuatan perlindungan kredensial dan data sensitif |
| MUST | Kata sandi disimpan sebagai hash satu arah ber-salt unik (Argon2id atau bcrypt cost ≥ 12). Data sensitif non-kredensial dienkripsi AES-256-GCM. Seluruh komunikasi melalui TLS 1.3. Query database memakai parameter terikat. |
| PLAN | Penguncian akun otomatis setelah 5 percobaan login gagal dalam 15 menit, ditambah pembatasan laju permintaan per alamat IP. |
| WISH | Deteksi anomali berbasis pola akses untuk mengenali pengambilalihan akun secara real-time. |

**Paragraf penjelas pengganti:**

> Kebutuhan ini menjamin kerahasiaan dan integritas data pengguna melalui dua
> mekanisme kriptografi yang berbeda peruntukannya. Kata sandi diperlakukan
> sebagai data yang tidak perlu dibaca kembali, sehingga disimpan dalam bentuk
> hash satu arah menggunakan Argon2id dengan salt unik per pengguna. Verifikasi
> dilakukan dengan menghitung ulang hash dari masukan pengguna, bukan dengan
> mendekripsi nilai tersimpan. Sebaliknya, isi pesan privat dan log lokasi
> memang harus dapat dibaca kembali oleh pemiliknya, sehingga data tersebut
> dienkripsi menggunakan AES-256-GCM yang bersifat dua arah. Pembedaan ini
> penting: algoritma enkripsi simetris tidak layak dipakai untuk kredensial,
> karena kebocoran kunci akan membuka seluruh kata sandi pengguna sekaligus.

**Yang harus diganti di seluruh dokumen:**

| Lokasi | Lama | Baru |
|---|---|---|
| ERD, Class Diagram | `password_aes : String` | `password_hash : String` |
| Gambar 3.6 (Sequence Registrasi) | `POST /register (AES-256)` | `POST /auth/register (HTTPS/TLS 1.3)` |
| Gambar 3.7 (Sequence Login) | `POST /login (AES-256)` | `POST /auth/login (HTTPS/TLS 1.3)` |
| Use Case UC1.1 | `Enkripsi AES-256` | `Hashing Argon2id` |
| Bagian 3.3 poin Keamanan Data | "kredensial pengguna wajib dienkripsi menggunakan AES-256" | "kredensial pengguna disimpan sebagai hash Argon2id, sedangkan activity log dan isi pesan dienkripsi AES-256-GCM" |
| Bagian 3.4 Pembagian Kerja | "enkripsi AES-256 pada data sensitif seperti kata sandi" | "hashing Argon2id untuk kata sandi dan enkripsi AES-256-GCM untuk isi pesan" |
| Gambar 3.15 (Activity Diagram) | "enkripsi data menggunakan standar AES-256" | "hashing kata sandi dengan Argon2id" |

---

## 2. Rumus 3.1 — Validasi akurasi (ganti seluruh bagian)

Masalahnya: dokumen menghitung `d_aktual` dengan `ST_Length` atas log GPS yang
sama dengan sumber `d_GPS`. Dua nilai dari satu sumber selalu menghasilkan
deviasi nol. Pisahkan menjadi dua konteks yang berbeda.

### 2a. Verifikasi akurasi saat pengujian (KNF05)

> Akurasi pelacakan diverifikasi terhadap rute referensi yang panjangnya telah
> diketahui secara pasti, bukan terhadap data sensor itu sendiri. Rute referensi
> menggunakan lintasan atletik standar sepanjang 400 meter atau jalur yang
> diukur dengan trundle wheel. Deviasi dihitung sebagai:

$$\text{Deviasi} = \left| \frac{d_{GPS} - d_{referensi}}{d_{referensi}} \right| \times 100\% \le 5\% \quad (3.1)$$

> dengan $d_{GPS}$ adalah jarak yang tercatat aplikasi dan $d_{referensi}$
> adalah panjang rute terukur. Pengujian dilakukan lima kali pada rute yang
> sama, dan nilai yang dilaporkan adalah rata-ratanya.

**Contoh perhitungan:**

Rute referensi sepanjang 2.000 m ditempuh lima kali. Jarak tercatat:
2.041 m, 1.968 m, 2.015 m, 1.989 m, dan 2.032 m. Rata-rata 2.009 m.

$$\text{Deviasi} = \left| \frac{2009 - 2000}{2000} \right| \times 100\% = 0{,}45\%$$

Karena 0,45% ≤ 5%, akurasi memenuhi KNF05.

### 2b. Validasi anti-manipulasi saat aplikasi berjalan

> Saat aplikasi berjalan, sistem tidak memiliki rute referensi untuk
> dibandingkan. Karena itu validasi runtime menggunakan tiga pemeriksaan yang
> tidak memerlukan nilai sebenarnya:

**Pemeriksaan 1 — Rasio panjang lintasan.** Lintasan mentah dibandingkan
terhadap lintasan yang sudah difilter. Derau GPS memperpanjang lintasan mentah
tanpa memperpanjang lintasan sebenarnya:

$$R_{panjang} = \left| \frac{d_{mentah} - d_{terfilter}}{d_{terfilter}} \right| \times 100\%$$

**Pemeriksaan 2 — Laju pembalikan arah.** Derau GPS menghasilkan pola zig-zag
dengan pembalikan arah tajam antar titik berurutan, sedangkan pergerakan
sebenarnya membelok secara bertahap dengan arah yang konsisten:

$$R_{balik} = \frac{|\{i : |\theta_i| > 100°\}|}{n - 2} \times 100\%$$

dengan $\theta_i$ adalah sudut belok pada titik ke-$i$.

**Pemeriksaan 3 — Kecepatan sesaat.** Perpindahan yang melebihi 12 m/s antar
titik berurutan menandakan manipulasi posisi.

> Aktivitas dinyatakan valid apabila $R_{panjang} \le 5\%$, $R_{balik} \le 20\%$,
> dan tidak ada perpindahan yang melebihi batas kecepatan.

**Justifikasi ambang** (cantumkan sebagai tabel, penguji akan menanyakan asal angkanya):

| Kondisi pengujian | $R_{panjang}$ | $R_{balik}$ | Putusan |
|---|---|---|---|
| Rute bersih | 0,2–0,5% | 0% | Valid |
| GPS ponsel wajar (galat ±5 m) | 4,7% | 1% | Valid |
| Sinyal buruk (galat ±10 m) | 19% | 15% | Ditolak |
| Sinyal sangat buruk (galat ±25 m) | 93% | 56% | Ditolak |
| Manipulasi teleport | — | — | Ditolak oleh Pemeriksaan 3 |

> Pemeriksaan 1 saja tidak memadai, karena lintasan dengan tikungan tajam juga
> menghasilkan rasio panjang yang tinggi meski sinyalnya bersih. Pemeriksaan 2
> ditambahkan justru untuk membedakan lengkungan asli dari derau.

**Perbaikan Gambar 3.9 (Sequence Diagram Validasi):** ganti label
`ST_Length validation` menjadi `Hitung R_panjang, R_balik, kecepatan sesaat`,
dan label `Check deviation ≤5%` menjadi `Evaluasi tiga pemeriksaan`.

**Perbaikan Gambar 3.3 (Flowchart Tracking):** cabang "tidak logis" saat ini
tetap mengalir ke `private activity log`. Ubah agar cabang gagal menuju simpul
`Simpan dengan is_valid = false` dan `Blokir opsi bagikan`, sehingga alurnya
sesuai dengan pernyataan pada Bagian 3.3.7.

---

## 3. Rumus 3.2 — Pace (ganti definisi)

> Pace menyatakan waktu yang dibutuhkan untuk menempuh satu kilometer:

$$Pace \; (\text{menit/km}) = \frac{t \; (\text{menit})}{d \; (\text{km})} \quad (3.2)$$

> dengan $t$ adalah durasi aktivitas dalam menit dan $d$ adalah jarak tempuh
> dalam kilometer. Satuan dinyatakan eksplisit karena hasil perhitungan akan
> berbeda enam puluh kali lipat apabila durasi dimasukkan dalam detik. Jarak
> yang dipakai adalah jarak terfilter, bukan panjang lintasan mentah, karena
> derau posisi selalu melebih-lebihkan jarak tempuh.

**Contoh perhitungan:**

$$Pace = \frac{30 \text{ menit}}{5 \text{ km}} = 6{,}00 \text{ menit/km}$$

Pengguna menempuh setiap satu kilometer dalam waktu 6 menit 0 detik.

---

## 4. Rumus 3.3 — Skor peringkat (ganti seluruh bagian)

Masalahnya: pada contoh perhitungan dokumen sendiri, komponen pace hanya
menyumbang 1,3% dari skor total, sehingga bobot 0,4 tidak pernah berlaku.

> Peringkat mingguan menggabungkan volume latihan dengan intensitasnya. Kedua
> komponen memiliki satuan dan rentang nilai yang sangat berbeda: jarak bernilai
> puluhan kilometer, sedangkan kebalikan pace bernilai sekitar 0,2 km/menit.
> Menjumlahkan keduanya secara langsung membuat komponen jarak mendominasi
> hampir seluruh skor, terlepas dari bobot yang ditetapkan. Karena itu kedua
> komponen dinormalisasi terlebih dahulu terhadap nilai tertinggi pada populasi
> pengguna minggu berjalan:

$$S_{total} = \sum_{i=1}^{n} \left[ w_d \cdot \frac{d_i}{d_{maks}} + w_p \cdot \frac{1/p_i}{1/p_{terbaik}} \right] \times 100 \quad (3.3)$$

**Keterangan:**

| Simbol | Arti |
|---|---|
| $S_{total}$ | Skor total untuk peringkat |
| $d_i$ | Jarak aktivitas ke-$i$ (km) |
| $p_i$ | Pace aktivitas ke-$i$ (menit/km) |
| $d_{maks}$ | Jarak aktivitas terjauh pada minggu berjalan |
| $p_{terbaik}$ | Pace tercepat pada minggu berjalan |
| $w_d, w_p$ | Bobot konstanta, $w_d = 0{,}6$ dan $w_p = 0{,}4$ |

> Hanya aktivitas dengan `is_valid = true` yang diperhitungkan. Normalisasi
> menyebabkan setiap komponen berada pada rentang 0 sampai 1, sehingga bobot
> yang ditetapkan benar-benar mencerminkan kontribusinya terhadap skor akhir.

**Contoh perhitungan:**

Pada minggu berjalan, jarak terjauh $d_{maks}$ = 12 km dan pace tercepat
$p_{terbaik}$ = 4,5 menit/km. Seorang pengguna menempuh 10 km dengan pace
5,0 menit/km:

$$S = \left[ 0{,}6 \cdot \frac{10}{12} + 0{,}4 \cdot \frac{1/5{,}0}{1/4{,}5} \right] \times 100 = \left[ 0{,}6 \cdot 0{,}833 + 0{,}4 \cdot 0{,}900 \right] \times 100 = 86{,}0 \text{ poin}$$

Komponen jarak menyumbang 50,0 poin dan komponen pace 36,0 poin, sesuai
proporsi bobot yang ditetapkan.

**Perbandingan dengan rumus sebelum normalisasi** (masukkan sebagai catatan
kaki, ini menunjukkan Anda menguji rumusnya sendiri):

| Pengguna | Jarak | Pace | Skor tanpa normalisasi | Kontribusi pace |
|---|---|---|---|---|
| A | 10 km | 5,0 | 6,080 | 1,3% |
| B | 4 km | 8,0 | 2,450 | 2,0% |
| C | 12 km | 4,5 | 7,289 | 1,2% |

---

## 5. ERD — Tabel dan kolom yang harus ditambahkan

Skema pada Gambar 3.13 tidak dapat menjalankan KF04, KF06, dan KF07. Berikut
entitas lengkapnya.

**Tabel yang sudah ada, dengan kolom tambahan:**

| Tabel | Kolom yang ditambahkan | Alasan |
|---|---|---|
| `users` | `role` (ENUM: pengguna, pelatih, admin) | KF01 login berbasis peran, KF07 admin |
| `users` | `suspended` (Boolean) | KF07 penangguhan akun |
| `users` | `created_at`, `updated_at` | Jejak waktu |
| `activities` | `activity_type` (ENUM: lari, jalan, gym) | Batasan sistem menyebut tiga aktivitas |
| `activities` | `duration_s` (Integer) | Pace dihitung dari waktu, tetapi durasi tidak disimpan |
| `activities` | `deviation_pct`, `reversal_pct`, `speed_jumps` | Metrik validasi Rumus 3.1 |
| `activities` | `invalid_reason` (String) | Alasan penolakan ditampilkan ke pengguna |
| `activities` | `created_at` | Progress mingguan KF06 |
| `posts` | `user_id` (FK) | Relasi "mengunggah" digambar tanpa foreign key |
| `posts` | `deleted_at` | Moderasi soft delete KF07 |
| `posts` | `created_at` | Urutan kronologis feed |
| `messages` | `created_at`, `read_at` | Urutan percakapan dan penanda belum dibaca |

**Perubahan sifat kolom:**

> Kolom `gps_logs` diubah menjadi opsional, karena aktivitas gym tidak
> menghasilkan koordinat. Konsistensi dijaga melalui dua batasan di tingkat
> basis data: aktivitas bertipe gym tidak boleh memiliki `gps_logs`, dan
> aktivitas selain gym wajib memilikinya.

**Tabel baru yang harus ditambahkan:**

| Tabel | Kolom | Kebutuhan yang didukung |
|---|---|---|
| `likes` | `id`, `post_id` (FK), `user_id` (FK), `created_at`, UNIQUE(post_id, user_id) | KF04 |
| `comments` | `id`, `post_id` (FK), `user_id` (FK), `text`, `deleted_at`, `created_at` | KF04 |
| `follows` | `follower_id` (FK), `following_id` (FK), `created_at`, PK gabungan | KF04 feed "pengguna yang diikuti" |
| `login_attempts` | `id`, `username`, `ip`, `success`, `created_at` | KNF06 penguncian brute force |

**Relasi yang harus digambar:**

| Relasi | Kardinalitas |
|---|---|
| users — likes | 1 ke banyak |
| posts — likes | 1 ke banyak |
| users — comments | 1 ke banyak |
| posts — comments | 1 ke banyak |
| users — follows (sebagai pengikut) | 1 ke banyak |
| users — follows (sebagai diikuti) | 1 ke banyak |
| users — posts | 1 ke banyak |

Skema SQL lengkapnya ada di `backend/db/schema.sql` pada paket implementasi,
dan sudah diverifikasi berjalan pada PostgreSQL 16 dengan PostGIS 3.4.

---

## 6. Kode KNF yang tertukar di Bab pengujian

Ganti seluruh rujukan berikut. Definisi acuan: KNF01 Response Time,
KNF02 Dependability, KNF03 Battery, KNF04 Scalability, KNF05 GPS Accuracy,
KNF06 Security, KNF07 Availability.

| Lokasi | Tertulis | Perbaikan |
|---|---|---|
| Judul 3.3.1 | Verifikasi KNF01 & KNF02 | Verifikasi KNF01 & KNF04 |
| Tabel 2.23 | KNF02 (Scalability) | KNF04 (Scalability) |
| Judul 3.3.2 | GPS Accuracy Testing (Verifikasi KNF06) | GPS Accuracy Testing (Verifikasi KNF05) |
| Tabel 2.25, 2.26 | KNF06 (GPS Accuracy) | KNF05 (GPS Accuracy) |
| Judul 3.3.3 | Security Testing (Verifikasi KNF05) | Security Testing (Verifikasi KNF06) |
| Tabel 2.27, 2.28, 2.29 | KNF Target KNF05 | KNF Target KNF06 |
| Paragraf 3.3.2 | "memverifikasi KNF06 (GPS Accuracy)" | "memverifikasi KNF05 (GPS Accuracy)" |

---

## 7. Nilai MUST, PLAN, dan WISH yang bermasalah

PLAN harus lebih ketat dari MUST, dan WISH lebih ketat dari PLAN.

**Tabel 2.9 KNF02 — System Dependability** (kolom PLAN kosong)

| | |
|---|---|
| MUST | Downtime tidak lebih dari 0,1% per bulan (setara 43 menit) |
| PLAN | Downtime tidak lebih dari 0,05% per bulan (setara 22 menit) |
| WISH | Downtime tidak lebih dari 0,01% per bulan (setara 4 menit) |

**Tabel 2.11 KNF04 — Scalability** (MUST dan PLAN identik)

| | |
|---|---|
| MUST | Sistem stabil hingga 5.000 pengguna bersamaan |
| PLAN | Sistem stabil hingga 8.000 pengguna bersamaan |
| WISH | Sistem stabil di atas 15.000 pengguna tanpa penurunan performa |

**Tabel 2.14 KNF07 — System Availability** (MUST dan PLAN identik)

| | |
|---|---|
| MUST | Ketersediaan di atas 98% dalam periode observasi 30 hari |
| PLAN | Ketersediaan di atas 99,5% dalam periode observasi 30 hari |
| WISH | Ketersediaan di atas 99,9% dalam periode observasi 30 hari |

**Tabel 2.10 KNF03 — Battery Efficiency** (PLAN berupa rentang)

| | |
|---|---|
| MUST | Konsumsi baterai pelacakan latar belakang tidak melebihi 5% per jam |
| PLAN | Konsumsi baterai tidak melebihi 3% per jam |
| WISH | Konsumsi baterai tidak melebihi 1% per jam |

**Justifikasi angka 5.000 pengguna bersamaan** (tambahkan sebagai catatan di
bawah Tabel 2.11, penguji hampir pasti menanyakan asalnya):

> Angka ini diturunkan dari asumsi 50.000 pengguna terdaftar pada tahun
> pertama, dengan rasio pengguna aktif bersamaan sebesar 10% pada jam puncak
> aktivitas olahraga, yaitu pukul 05.00 sampai 07.00 pagi.

---

## 8. Dua tabel pengujian yang hilang

KNF03 disebut sebagai fokus utama pada Bagian 2.2.2, tetapi tidak punya
rencana pengujian. KNF07 juga tidak diuji sama sekali.

**Tabel 2.30 Pengujian Konsumsi Baterai saat Pelacakan Latar Belakang**

| | |
|---|---|
| KNF Target | KNF03 (Battery/Resource Efficiency) |
| Skenario Uji | Menjalankan sesi pelacakan aktif selama 60 menit dengan layar mati, aplikasi berada di latar belakang, dan sensor GPS aktif kontinu. Diulang tiga kali pada perangkat yang sama dengan kondisi baterai awal 100%. |
| Indikator Keberhasilan | Penurunan daya rata-rata tidak melebihi 5% per jam |
| Alat | Android Battery Historian dan `adb shell dumpsys batterystats` |

Prosedur pengukuran:

```bash
adb shell dumpsys batterystats --reset
# jalankan sesi pelacakan selama 60 menit
adb shell dumpsys batterystats > stats.txt
adb shell dumpsys batterystats --charged id.ac.telkomuniversity.treklink
```

**Tabel 2.31 Pengujian Ketersediaan Sistem**

| | |
|---|---|
| KNF Target | KNF07 (System Availability) |
| Skenario Uji | Pemantauan endpoint `/health` setiap 60 detik selama periode observasi 30 hari, mencatat setiap respons di luar kode 200 sebagai waktu tidak tersedia. |
| Indikator Keberhasilan | Ketersediaan di atas 98% dari total waktu observasi |
| Alat | UptimeRobot atau Grafana dengan Prometheus Blackbox Exporter |

---

## 9. Perbaikan tabel pengujian yang keliru

**Tabel 2.23 — Scalability memakai metrik yang salah**

Downtime adalah metrik KNF02, dan pada uji beban berdurasi menit nilainya tidak
terukur bermakna. Ganti baris indikator:

| | |
|---|---|
| KNF Target | KNF04 (Scalability) |
| Indikator Keberhasilan | Tingkat galat di bawah 1% dan waktu respons persentil ke-95 tidak melebihi 2 detik pada beban 5.000 virtual user |
| Alat | Apache JMeter atau k6 |

**Tabel 2.24 — Alat pengujian salah pilih**

Selenium adalah alat automasi peramban untuk pengujian fungsional antarmuka
web, bukan alat uji beban, dan tidak dapat menguji aplikasi Flutter. Ganti:

| | |
|---|---|
| Alat | Apache JMeter |

Tambahkan catatan bahwa operasi unggah memiliki batas waktu respons berbeda:

> Operasi unggah memiliki ambang waktu respons tersendiri sebesar 3 detik,
> lebih longgar daripada KNF01 yang menetapkan 2 detik untuk operasi baca,
> karena unggah melibatkan penulisan data spasial dan berkas multimedia.

**Tabel 2.25 — Kriteria lulus memakai nilai PLAN**

| | |
|---|---|
| Indikator Keberhasilan | Deviasi rata-rata tidak melebihi 5% dari nilai aktual (nilai MUST). Nilai PLAN sebesar 4% dilaporkan sebagai capaian, bukan syarat lulus. |
| Alat | Rute referensi terukur (lintasan atletik 400 m) dengan pembanding trundle wheel |

**Tabel 2.29 — Indikator tersalin dari tabel lain**

| | |
|---|---|
| KNF Target | KNF06 (Security) |
| Skenario Uji | Memeriksa langsung isi basis data untuk memastikan data sensitif tidak tersimpan dalam bentuk teks biasa |
| Indikator Keberhasilan | Kolom `password_hash` berisi string Argon2id berformat `$argon2id$v=19$m=65536,t=3,p=4$...`, kolom `text_cipher` berisi ciphertext, dan tidak ditemukan teks biasa pada dump basis data |
| Alat | `psql` dan `pg_dump` |

**Bagian 3.2 — Target code coverage**

> KPI Utama: Cakupan kode (line coverage) mencapai minimal 80% pada modul
> logika bisnis, meliputi perhitungan metrik, validasi aktivitas, dan
> autentikasi. Kode antarmuka dan kode yang dihasilkan otomatis dikecualikan,
> karena keduanya sulit diuji secara terisolasi dan tidak memuat logika
> yang berisiko.

---

## 10. Daftar pustaka — penomoran ulang

Seluruh sembilan referensi duplikat berada pada rentang [21] sampai [29],
satu blok utuh tanpa sela. Ini menandakan daftar pustaka untuk CD-2
ditambahkan tanpa memeriksa daftar yang sudah ada di CD-1.

**Langkah perbaikan: hapus entri [21] sampai [29], lalu geser [30] sampai [44]
turun sembilan nomor.** Total menjadi 35 referensi unik.

**Pemetaan sitasi dalam teks:**

| Lama | Baru | | Lama | Baru | | Lama | Baru |
|---|---|---|---|---|---|---|---|
| [21] | [17] | | [29] | [13] | | [37] | [28] |
| [22] | [3] | | [30] | [21] | | [38] | [29] |
| [23] | [11] | | [31] | [22] | | [39] | [30] |
| [24] | [8] | | [32] | [23] | | [40] | [31] |
| [25] | [4] | | [33] | [24] | | [41] | [32] |
| [26] | [18] | | [34] | [25] | | [42] | [33] |
| [27] | [19] | | [35] | [26] | | [43] | [34] |
| [28] | [12] | | [36] | [27] | | [44] | [35] |

Nomor [1] sampai [20] tidak berubah.

**Sitasi yang keliru:** referensi [40] (Fatmariani et al., sistem puskesmas
berbasis web) dipakai untuk mendukung klaim tentang eksekusi kueri PostgreSQL
pada Bagian 3.2.3. Artikel tersebut tidak membahas query planner basis data.
Ganti dengan [39] Taipalus (2024) yang memang membahas perbandingan performa
sistem manajemen basis data, atau dengan dokumentasi resmi PostgreSQL.

---

## 11. Paragraf 1.2.3 — parafrase ulang

Paragraf tentang media sosial dan peluang bisnis memuat spasi rusak khas
salin-tempel dari PDF: "dalam wak tu empat tahun", "jarin gan orang-orang",
"saling ber bicara", "membuang jan ji-janji iklan". Pola ini akan ditandai
Turnitin. Selain itu prediksi e-Marketer yang dikutip berasal dari riset
sekitar tahun 2010, sudah usang untuk dokumen 2025.

**Teks pengganti:**

> Di sisi lain, teknologi menawarkan jalan keluar dari inefisiensi tersebut.
> Aplikasi pengelolaan pusat kebugaran mampu merampingkan operasional dengan
> menangani penjadwalan, pemesanan, dan keanggotaan secara otomatis, sehingga
> beban administratif pemilik berkurang. Fitur pelacakan performa dan interaksi
> sosial juga terbukti meningkatkan keterlibatan pengguna, yang pada akhirnya
> mendorong pertumbuhan bisnis.
>
> Relevansi media sosial sebagai kanal bisnis didukung tiga kondisi. Pertama,
> penetrasinya di Indonesia sudah sangat luas, sehingga biaya menjangkau calon
> pengguna jauh lebih rendah dibandingkan kanal konvensional. Kedua, pola
> pemasaran satu arah semakin kehilangan efektivitas karena pengguna cenderung
> mengabaikan pesan yang murni bersifat penjualan. Ketiga, kekuatan media sosial
> terletak pada komunitas yang terbentuk di dalamnya: rekomendasi antar pengguna
> memiliki daya persuasi yang lebih besar daripada iklan berbayar. Ketiga
> kondisi ini menjadikan integrasi fitur sosial dan administratif sebagai
> peluang untuk mengatasi persoalan ekonomi yang timbul dari sistem manual [15].

Perbarui data penetrasi media sosial dengan laporan DataReportal atau
We Are Social edisi terbaru, dan tambahkan sebagai referensi baru.

---

## 12. Peran Pelatih — dua pilihan

Bagian 2.2 mendefinisikan tiga peran, tetapi tidak ada satu pun KF01 sampai
KF07 yang memuat fungsi khusus Pelatih. Use Case Diagram juga hanya
menampilkan User/Athlete dan Admin. Ini gap yang akan langsung terlihat saat
penguji membandingkan bagian analisis dengan spesifikasi.

### Pilihan A — Hapus peran Pelatih

Ubah Bagian 2.2 menjadi dua peran saja, dan sesuaikan tiga tempat lain:

| Lokasi | Perubahan |
|---|---|
| Bagian 1.2.3 Aspek Ekonomi | Hapus kalimat tentang evaluasi manual oleh pelatih senior, atau posisikan sebagai konteks masalah, bukan sebagai peran yang akan diimplementasikan |
| Bagian 1.2.4 Aspek Kesehatan | Ubah "pelatih dan pengguna dapat mencegah cedera" menjadi "pengguna dapat mencegah cedera" |
| Tabel 2.1 KF01 | Ubah "berdasarkan peran: Pengguna, Pelatih, dan Admin" menjadi "berdasarkan peran: Pengguna dan Admin" |
| Tabel 2.15, 2.20 | Hapus rujukan ke Pelatih |

Pilihan ini paling aman apabila waktu implementasi terbatas.

### Pilihan B — Tambahkan KF08 dan KF09

**Tabel 2.8 Fitur Lihat Performa Atlet Binaan**

| | |
|---|---|
| Kode | KF08 |
| Fungsi | Lihat performa atlet binaan |
| Deskripsi | Pelatih dapat melihat riwayat aktivitas dan visualisasi progress dari pengguna yang telah menyetujui permintaan pembinaan |
| Input | Permintaan data performa atlet binaan |
| Output | Daftar aktivitas, grafik progress, dan indikator beban latihan |
| User | Pelatih |

**Tabel 2.9 Fitur Kirim Feedback Latihan**

| | |
|---|---|
| Kode | KF09 |
| Fungsi | Kirim feedback latihan |
| Deskripsi | Pelatih dapat mengirim catatan evaluasi yang terkait pada satu aktivitas tertentu milik atlet binaannya |
| Input | Teks feedback dan referensi aktivitas |
| Output | Feedback tersimpan dan notifikasi terkirim ke atlet |
| User | Pelatih |

**Skenario uji yang harus ditambahkan:**

| | |
|---|---|
| Kode | KF08 |
| Skenario uji | Pelatih membuka daftar atlet binaan lalu memilih satu atlet untuk melihat riwayat aktivitas dan grafik progressnya |
| Input yang diharapkan | Permintaan data performa atlet binaan |
| Indikator keberhasilan | Riwayat dan visualisasi progress atlet tampil lengkap, dan pelatih tidak dapat mengakses data pengguna yang bukan binaannya |

| | |
|---|---|
| Kode | KF09 |
| Skenario uji | Pelatih mengirim feedback pada satu aktivitas milik atlet binaannya |
| Input yang diharapkan | Teks feedback dan referensi aktivitas |
| Indikator keberhasilan | Feedback tersimpan, tampil pada detail aktivitas milik atlet, dan notifikasi diterima atlet |

**Tabel tambahan pada ERD:**

| Tabel | Kolom |
|---|---|
| `coaching` | `coach_id` (FK users), `athlete_id` (FK users), `status` (ENUM: menunggu, aktif, berakhir), `created_at`, PK gabungan |
| `feedback` | `id`, `coach_id` (FK), `activity_id` (FK), `text`, `created_at` |

**Use case yang harus ditambahkan ke Gambar 3.14:** aktor Pelatih dengan
UC9 Lihat Performa Atlet dan UC10 Kirim Feedback, keduanya `<<include>>`
UC1 Login & Registrasi.

Pilihan ini menambah sekitar dua minggu kerja implementasi. Sesuaikan
jadwal pada Gambar 3.23 apabila memilih jalur ini.

---

## 13. Perbaikan penomoran dan konsistensi

**Sub-bab yang melompat:**

| Tertulis | Seharusnya |
|---|---|
| 1.3 Analisis Kebutuhan Pengguna (setelah 2.1.1) | 2.1.2 |
| 2.3 Pengujian spesifikasi Non-Fungsional (setelah 3.2) | 3.3 |
| 2.3.1, 2.3.2, 2.3.3 | 3.3.1, 3.3.2, 3.3.3 |

Bab 3 muncul dua kali dengan isi berbeda karena tiga dokumen digabung dalam
satu berkas. Tambahkan halaman pembatas bertuliskan "DOKUMEN CD-2" dan
"DOKUMEN CD-3", lalu mulai penomoran bab dari 1 pada tiap dokumen. Ubah juga
sampul menjadi "Kompilasi Dokumen CD-1, CD-2, dan CD-3" agar sesuai isinya.

**Tabel dan gambar:**

| Tertulis | Seharusnya |
|---|---|
| "Table" (Inggris) di Tabel 1.1 sampai 2.16 | "Tabel" |
| Table 3 Batasan dan Spesifikasi | Tabel 2.1, dan penomoran setelahnya bergeser |
| Gambar 1.12 Class Diagram | Gambar 3.12 |
| Gambar 1.13 ERD | Gambar 3.13 |
| Gambar 3.9 "Sequemce Diagram Validasi" | "Sequence Diagram Validasi" |

**Pembagian kerja yang bertentangan** (Bagian 3.4): tabel jadwal menyatakan
Frontend dikerjakan Anggota A, sedangkan "Penjelasan detail peran" menyatakan
Frontend dikerjakan Anggota B. Tentukan satu versi dan samakan keduanya.

**Nilai skor yang tidak konsisten:**

| Lokasi | Tertulis | Seharusnya |
|---|---|---|
| Bagian 3.2 paragraf pertama | Solusi 3 dengan nilai 94% | 95%, sesuai Tabel 3.2 |
| Tabel 3.6 Spring Boot | 37/70 × 100 = 92,5% | 37/40 × 100 = 92,5% |

**Parameter penilaian yang tidak relevan:** Tabel 3.8 memakai parameter
"Bahasa Pemrograman" untuk membandingkan basis data. Ganti menjadi
"Kepatuhan terhadap SQL Standard" atau "Kematangan Ekosistem dan Dokumentasi",
lalu sesuaikan skornya beserta alasannya.

**Ejaan:** dokumen memakai "Analisa" dan "Analisis" secara bergantian. Bentuk
baku menurut KBBI adalah **analisis**. Perbaiki juga: Diskripsi → Deskripsi,
Tekik → Teknik, Permasalahn → Permasalahan, Meiliki → Memiliki, sepetri →
seperti, kompherensif → komprehensif, bencakup → mencakup, anlisis → analisis,
Berikit → Berikut, meninbulkan → menimbulkan, Fagmentasi → Fragmentasi,
waarna → warna, Requirment → Requirement, angkauan → jangkauan.

**Angka nyasar:** Tabel 2.20 berakhir dengan "ditampilkan secara komprehensif**10**".
Timeline revisi memuat "Menambahkan sitasi **711**" dengan kolom tanggal kosong.

**Lembar pengesahan:** Tanggal Pengesahan masih `dd/mm/yyyy`, Nomor Revisi
tertulis 5 sedangkan Timeline mencatat 6 baris perubahan, dan baris penulis
ketiga kosong tetapi tetap ditampilkan.

---

## 14. Istilah "Microservices-lite"

Istilah ini bukan terminologi baku, tidak pernah didefinisikan, namun dipakai
belasan kali sebagai dasar pemilihan arsitektur. Tambahkan definisi pada
kemunculan pertamanya:

> Yang dimaksud arsitektur Microservices-lite dalam dokumen ini adalah
> pemisahan Tracking API dan Social API menjadi dua layanan yang berjalan
> independen namun berbagi satu basis data, tanpa mengadopsi kompleksitas
> penuh microservices seperti service mesh, basis data terpisah per layanan,
> dan orkestrasi kontainer. Pendekatan ini memberikan isolasi beban kerja yang
> dibutuhkan untuk memenuhi KNF04, dengan biaya operasional yang masih wajar
> untuk lingkup proyek Capstone Design.

Alternatifnya, gunakan istilah baku **modular monolith** yang sudah dikenal
luas dalam literatur arsitektur perangkat lunak.

---

## Urutan pengerjaan yang disarankan

Apabila waktu terbatas, kerjakan dengan urutan ini:

1. Bagian 1 — Password hashing. Paling sulit dijawab bila tidak diperbaiki.
2. Bagian 10 — Daftar pustaka. Perbaikannya mekanis dan cepat.
3. Bagian 11 — Parafrase paragraf 1.2.3. Risiko Turnitin.
4. Bagian 6 — Kode KNF tertukar. Mekanis, sekitar tujuh tempat.
5. Bagian 2, 3, 4 — Ketiga rumus.
6. Bagian 5 — ERD.
7. Bagian 12 — Keputusan peran Pelatih.
8. Sisanya sesuai waktu yang tersedia.
