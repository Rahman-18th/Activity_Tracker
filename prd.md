# Product Requirements Document (PRD)

**Nama Produk:** Activity Tracker  
**Versi Dokumen:** 1.0  
**Tanggal:** 23 Desember 2026  
**Status:** Draft  

---

## 1. Ringkasan Eksekutif

**Activity Tracker** adalah aplikasi pelacak dan pengelola jadwal aktivitas harian lintas platform berbasis Flutter. Proyek ini berkembang dari prototipe MVP sederhana (daftar aktivitas lokal di memori) menuju aplikasi produktivitas *offline-first* yang siap rilis (*production-ready*) dengan diferensiasi berbasis AI dan ritme energi biologis pengguna.

### Visi Produk
Membantu pengguna menyelesaikan aktivitas harian secara konsisten tanpa *burnout* dengan menggabungkan pencatatan tugas yang ringan, penyimpanan *offline-first*, sinkronisasi cloud, serta penjadwalan adaptif berbasis tingkat energi dan pemecahan tugas otomatis.

---

## 2. Latar Belakang & Masalah

1. **Ketidaksinkronan Energi vs Jadwal:** Aplikasi to-do list konvensional memperlakukan seluruh jam kerja secara seragam, padahal fokus dan energi pengguna berfluktuasi sepanjang hari.
2. **Hambatan Memulai (Prokrastinasi):** Tugas berdurasi panjang atau kompleks sering memicu penundaan karena terasa berat di awal.
3. **Friksi Pencatatan:** Mengetik detail aktivitas secara manual (nama, durasi, kategori, waktu) memakan waktu saat pengguna sedang sibuk.
4. **Kesiapan Produksi Saat Ini:** Kode saat ini (`lib/main.dart`, `lib/activity.dart`) masih menyimpan data di memori (hilang saat aplikasi ditutup), belum memiliki edit/hapus/filter, test masih menggunakan template default, dan konfigurasi rilis Android masih memakai debug signing serta `com.example.activity_tracker`.

---

## 3. Target Pengguna (User Personas)

| Persona | Karakteristik | Kebutuhan Utama |
| :--- | :--- | :--- |
| **Pekerja Pengetahuan / Developer** | Memiliki blok *deep work* dan banyak tugas ad-hoc | Manajemen fokus, penjadwalan sesuai jam energi puncak, sinkronisasi desktop & mobile |
| **Mahasiswa / Pelajar** | Jadwal dinamis, tugas bertumpuk mendekati tenggat | Pemecah tugas besar menjadi langkah kecil, pengingat tepat waktu, tracking durasi |
| **Freelancer / Solo Builder** | Mengelola banyak peran sekaligus | Input cepat (suara/teks), analitik penggunaan waktu, konsistensi harian (*streak*) |

---

## 4. Proposisi Nilai & Fitur Diferensiasi

1. **Voice-First AI Input:** Pengguna cukup berbicara secara natural (mis. *"Belajar Flutter 45 menit nanti malam"*), sistem mem-parsing nama, durasi, kategori, dan waktu otomatis.
2. **Energy-Level Sync:** Penjadwalan menyesuaikan ritme energi pengguna (tugas berat di jam fokus tinggi, tugas ringan di jam energi rendah).
3. **Anti-Procrastination Shrinker:** Tugas yang berulang kali ditunda atau berdurasi panjang dapat dipecah otomatis menjadi misi mikro 2 menit agar mudah dimulai.

---

## 5. Ruang Lingkup Fitur (Functional Requirements)

### 5.1 Fase 1 — MVP Layak Rilis (Foundation & Core Loop)

| ID | Fitur | Deskripsi & Kriteria Penerimaan | Prioritas |
| :--- | :--- | :--- | :--- |
| **FR-01** | **Tambah Aktivitas** | Form tambah aktivitas (nama wajib tidak kosong, durasi wajib integer > 0 menit, opsional kategori & catatan). *(Sudah ada dasar dialog di `lib/main.dart`)* | P0 |
| **FR-02** | **Edit, Hapus & Tandai Selesai** | Pengguna dapat mengubah detail aktivitas, menghapus (dengan konfirmasi/undo), dan menandai selesai (`isDone`). | P0 |
| **FR-03** | **Penyimpanan Lokal Permanen** | Data tersimpan di database lokal (Drift/SQLite) sehingga tidak hilang saat aplikasi ditutup. | P0 |
| **FR-04** | **Timer Aktivitas** | Pengguna dapat menjalankan timer hitung mundur berdasarkan durasi aktivitas serta mencatat durasi aktual. | P1 |
| **FR-05** | **Filter & Pengelompokan** | Filter berdasarkan status (Semua, Aktif, Selesai) dan tanggal harian. | P1 |
| **FR-06** | **Pengaturan Dasar** | Tema (Light/Dark/System) dan ekspor/impor cadangan data lokal (JSON). | P2 |

### 5.2 Fase 2 — Cloud Sync, Notifikasi & Gamifikasi

| ID | Fitur | Deskripsi | Prioritas |
| :--- | :--- | :--- | :--- |
| **FR-07** | **Autentikasi Pengguna** | Login/registrasi aman via Supabase Auth (Email/Magic Link/OAuth). | P0 |
| **FR-08** | **Cloud Sync Multi-Device** | Sinkronisasi *offline-first* antara Drift (lokal) dan Supabase PostgreSQL (cloud) dengan resolusi konflik berbasis timestamp/versi. | P0 |
| **FR-09** | **Notifikasi Pintar** | Pengingat jadwal lokal/push dengan aksi cepat (*Selesai* / *Tunda*) dari panel notifikasi. | P1 |
| **FR-10** | **Gamification & Streak** | Penghitungan *streak* harian, poin penyelesaian, dan lencana pencapaian. | P2 |
| **FR-11** | **Analytics Dashboard** | Grafik mingguan/bulanan (heatmap konsistensi, distribusi kategori, total waktu produktif). | P2 |

### 5.3 Fase 3 — Inovasi AI & Penjadwalan Adaptif

| ID | Fitur | Deskripsi | Prioritas |
| :--- | :--- | :--- | :--- |
| **FR-12** | **Energy-Level Sync** | Profil kurva energi harian pengguna + rekomendasi/penjadwalan ulang otomatis berdasarkan tingkat energi & prioritas. | P0 |
| **FR-13** | **Anti-Procrastination Shrinker** | Deteksi aktivitas tertunda berulang & tombol pemecah menjadi sub-tugas mikro berdurasi 2 menit. | P0 |
| **FR-14** | **Voice-First AI Input** | Input suara (*speech-to-text*) yang dikirim ke proxy serverless untuk ekstraksi terstruktur ke objek aktivitas. | P1 |
| **FR-15** | **AI Coach / Retrospektif** | Ringkasan pola produktivitas mingguan dan saran optimasi jadwal. | P2 |

### 5.4 Fase 4 — Live Route Tracking & Multi-Range Analytics

| ID | Fitur | Deskripsi | Prioritas |
| :--- | :--- | :--- | :--- |
| **FR-16** | **Interactive Multi-Range Chart** | Grafik interaktif (`fl_chart`) pada halaman Analitik dengan rentang `1D` (per jam), `3D` (per 6 jam), `7D` (per hari), dan `Lifetime` (per bulan). | P0 |
| **FR-17** | **Live Route Tracking (Peta & Rute)** | Peta `flutter_map` (OpenStreetMap) dengan polyline rute realtime dan jarak tempuh, berjalan dengan Android Foreground Service. | P0 |
| **FR-18** | **Step Counter** | Penghitungan langkah harian dan per sesi menggunakan hardware step counter sensor (`pedometer`) berbasis baseline awal sesi. | P1 |
| **FR-19** | **Elevation Gain Realtime** | Perhitungan kenaikan elevasi (barometer jika tersedia, fallback GPS dengan smoothing dan threshold minimal 3-5 m) serta grafik profil elevasi. | P1 |
| **FR-20** | **Cloud Sync Sesi Tracking** | Penyimpanan detail `route_points` di Drift lokal dan sinkronisasi ringkasan + polyline terkompresi ke Supabase (RLS per `user_id`). | P2 |

---

## 6. Non-Functional Requirements (NFR)

1. **Performa:** Cold start < 1,5 detik pada perangkat Android menengah ke bawah; scroll daftar aktivitas tetap 60 fps menggunakan `ListView.builder` dengan `Key` stabil.
2. **Keandalan & Offline-First:** Seluruh fitur inti (CRUD, timer, riwayat lokal) wajib berjalan tanpa koneksi internet; integritas data dijamin dengan transaksi SQLite.
3. **Keamanan & Privasi:**
   - Tidak menyimpan API key AI atau rahasia server di sisi klien; pemanggilan AI dilakukan melalui Supabase Edge Functions.
   - File `.env` dan `*.env` dikecualikan di `.gitignore` (sudah diterapkan) serta tidak boleh dibundel ke aset publik rilis.
   - Akses data cloud dilindungi dengan *Row Level Security* (RLS) Supabase per `user_id`.
   - Konfigurasi Android menonaktifkan backup tidak terenkripsi (`android:allowBackup="false"`) serta memakai keystore produksi terpisah (tidak memakai debug signing).
4. **Kualitas Kode & Pengujian:**
   - `flutter analyze` bebas error/warning (`flutter_lints` strict).
   - Cakupan unit & widget test minimal 80% pada layer domain dan data; widget test disesuaikan dari template default (`test/widget_test.dart`).
5. **Aksesibilitas & UI:** Kontras memenuhi standar WCAG AA, mendukung ukuran teks dinamis sistem, dan menyediakan label semantik untuk pembaca layar.
6. **Kompatibilitas Platform:** Android (minSdk sesuai standar Flutter terbaru), iOS 13+, Web (PWA), Windows, Linux, macOS.

---

## 7. Arsitektur & Tech Stack

### 7.1 Tech Stack Target
- **Framework & Bahasa:** Flutter, Dart SDK `^3.12.2`
- **State Management & DI:** `hooks_riverpod` + `riverpod_generator`
- **Navigasi / Routing:** `go_router` + `go_router_builder`
- **Database Lokal:** `drift` + `sqlite3_flutter_libs`
- **Serialisasi & Model:** `freezed` + `json_serializable`
- **Networking:** `dio` + `retrofit`
- **Backend & Cloud Sync:** `supabase_flutter` (PostgreSQL, Auth, Realtime, Edge Functions)
- **AI Proxy:** Supabase Edge Functions (Deno) terhubung ke Gemini / LLM API
- **Testing & CI/CD:** `flutter_test`, `mocktail`, `patrol`, GitHub Actions, Fastlane

### 7.2 Struktur Arsitektur (Clean Architecture + Feature-First)
```text
lib/
├── core/               # Konfigurasi env, tema, router, error handling, utilitas
├── data/               # Drift DB, DAO, Supabase client, DTO, implementasi repository
├── domain/             # Entity immutable, kontrak repository, use cases (pure Dart)
├── presentation/       # Fitur UI (activity, auth, analytics, settings) & provider Riverpod
└── main.dart           # Entry point dengan ProviderScope & MaterialApp.router
```

---

## 8. Model Data Utama

### Entitas `Activity` (Evolusi dari `lib/activity.dart`)
| Field | Tipe | Keterangan |
| :--- | :--- | :--- |
| `id` | `String` / `int` | Identitas unik lokal & UUID remote |
| `name` | `String` | Wajib, tidak kosong (maks. 100 karakter) |
| `durationMinutes` | `int` | Wajib, > 0 |
| `actualDurationMinutes` | `int?` | Durasi aktual hasil timer |
| `energyLevel` | `enum` | `low`, `medium`, `high` (untuk Energy-Level Sync) |
| `categoryId` | `String?` | Referensi kategori/tag |
| `status` | `enum` | `planned`, `inProgress`, `paused`, `done`, `cancelled` |
| `deferCount` | `int` | Jumlah penundaan (pemicu Anti-Procrastination Shrinker) |
| `scheduledAt` | `DateTime?` | Waktu jadwal aktivitas |
| `createdAt` / `updatedAt` | `DateTime` | Timestamp untuk audit & resolusi konflik sinkronisasi |
| `syncStatus` | `enum` | `synced`, `pendingCreate`, `pendingUpdate`, `pendingDelete` |

---

## 9. Persyaratan Kesiapan Rilis (Release Readiness Checklist)

Sebelum dipublikasikan ke Google Play Store, Apple App Store, atau distribusi produksi lainnya, proyek wajib memenuhi poin berikut:
- [ ] Mengganti `applicationId` / `namespace` (`android/app/build.gradle.kts`) dan `PRODUCT_BUNDLE_IDENTIFIER` (`ios/Runner/Info.plist`) dari `com.example.activity_tracker` ke domain unik milik pengembang.
- [ ] Mengganti `signingConfigs` build `release` dari `debug` ke keystore produksi yang aman (`key.properties` dikecualikan dari Git).
- [ ] Mengaktifkan obfuscation & minifikasi (`--obfuscate --split-debug-info`, `minifyEnabled true`, `shrinkResources true`).
- [ ] Menambahkan penyimpanan permanen (Drift) dan aksi edit/hapus aktivitas.
- [ ] Memperbarui `test/widget_test.dart` serta menambahkan unit/widget test yang lulus 100%.
- [ ] Mengganti ikon aplikasi dan splash screen default Flutter dengan aset branding resmi.
- [ ] Menyediakan URL Kebijakan Privasi (Privacy Policy) dan meninjau ulang izin platform seminimal mungkin.
- [ ] Menyiapkan pipeline CI/CD untuk menjalankan `flutter analyze`, `flutter test`, dan build artifact rilis (`.aab`, `.ipa`, web bundle).

---

## 10. Roadmap Pengembangan

| Fase | Fokus Utama | Target Hasil |
| :--- | :--- | :--- |
| **Fase 1: Foundation** | Refactor ke Clean Architecture + Riverpod, Drift DB, CRUD lengkap, Timer dasar, Perbaikan test & konfigurasi rilis | Aplikasi offline-first siap uji internal / rilis MVP |
| **Fase 2: Sync & Engagement** | Supabase Auth & Sync, Notifikasi Pintar, Gamification/Streak, Analytics Dashboard | Aplikasi multi-device dengan retensi pengguna kuat |
| **Fase 3: AI Differentiation** | Energy-Level Sync, Anti-Procrastination 2-Min Shrinker, Voice-First Input via Edge Functions | Produk unggulan dengan penjadwalan adaptif berbasis AI |

---

## 11. Metrik Keberhasilan (KPI)

- **Fase 1:** Crash-free rate >= 99,5%, `flutter analyze` 0 issues, waktu startup < 1,5 detik.
- **Fase 2:** Retensi Mingguan (Week-2 Retention) >= 40%, tingkat keberhasilan sinkronisasi >= 99,5%.
- **Fase 3:** Tingkat penyelesaian aktivitas (*Task Completion Rate*) >= 65%, adopsi fitur AI (Energy Sync / Shrinker / Voice) >= 30% pengguna aktif harian.

---

## 12. Risiko & Mitigasi

| Risiko | Dampak | Mitigasi |
| :--- | :--- | :--- |
| **Biaya & Rate Limit AI API** | Membengkak saat pengguna tumbuh | Gunakan free tier/kuota terkontrol di Edge Functions, batasi panjang prompt, terapkan caching & rate limiting per user. |
| **Timer Akurat di Background (Android/iOS)** | Timer berhenti oleh penghemat baterai OS | Simpan timestamp mulai (*start timestamp*) secara persisten alih-alih mengandalkan tick di memori; gunakan notifikasi terjadwal/foreground service. |
| **Konflik Sinkronisasi Offline-First** | Data tertimpa saat edit dari dua perangkat | Gunakan `updatedAt` UTC + kolom `version` dengan strategi resolusi konflik deterministik. |
| **Kebocoran Kredensial** | API key terekspos di repo atau biner | Pertahankan `.env` di `.gitignore`, simpan secret hanya di environment server/CI, dan gunakan Edge Functions sebagai proxy AI. |
