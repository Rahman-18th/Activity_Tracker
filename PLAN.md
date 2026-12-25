# Development Plan & Milestones — Activity Tracker

**Referensi PRD:** `prd.md`  
**Workflow:** Eksekusi bertahap (1 task per sesi), wajib lolos `flutter analyze` dan `flutter test` sebelum mencentang milestone.

---

## Global Constraints
- **SDK:** Dart `^3.12.2`, Flutter Material Design.
- **Keamanan:** Jangan pernah commit `.env` atau `*.env`; API key AI tidak boleh disimpan di client; `android:allowBackup="false"` dan production keystore terpisah untuk rilis.
- **Kualitas:** `flutter analyze` wajib `No issues found!`; setiap task baru harus disertai unit/widget test.
- **Arsitektur:** Bertahap menuju Clean Architecture + Feature-First dengan state management Riverpod, Drift (SQLite lokal), GoRouter, dan Supabase (Fase 2+).

## Review Focus (Edge Cases Wajib Diuji)
1. Input nama kosong atau hanya spasi (`"   "`), dan batas panjang nama (> 100 karakter).
2. Input durasi `<= 0`, non-numerik, atau nilai ekstrem (misal > 1440 menit).
3. Data aktivitas tetap bertahan setelah aplikasi ditutup paksa dan dibuka kembali.
4. Akurasi timer saat aplikasi berpindah ke background atau layar terkunci (menggunakan `startedAt` timestamp, bukan tick memori).
5. Sinkronisasi offline-first saat koneksi putus-nyambung atau terjadi edit bersamaan di dua perangkat.

---

## Progress Ringkas

- [x] **M0 — Keamanan Dasar & Form Tambah MVP** (Selesai)
- [ ] **Fase 1 — Foundation & MVP Layak Rilis**
  - [x] **M1.1 — Model Immutable, Edit/Hapus, & Perbaikan Test**
  - [x] **M1.2 — Arsitektur Clean Architecture + Riverpod + GoRouter**
  - [x] **M1.3 — Penyimpanan Lokal Permanen (Drift / SQLite)**
  - [x] **M1.4 — Timer Aktivitas, Filter, & Pengaturan Dasar**
  - [ ] **M1.5 — Konfigurasi Rilis & Kualitas Produksi**
- [ ] **Fase 2 — Cloud Sync, Notifikasi & Engagement**
  - [x] **M2.1 — Autentikasi & Skema Supabase (PostgreSQL + RLS)**
  - [ ] **M2.2 — Offline-First Sync Engine**
  - [x] **M2.3 — Notifikasi Pintar, Streak & Analytics Dashboard**
- [ ] **Fase 3 — Inovasi AI & Penjadwalan Adaptif**
  - [x] **M3.1 — Energy-Level Sync**
  - [ ] **M3.2 — Anti-Procrastination Shrinker (Misi Mikro 2 Menit)**
  - [ ] **M3.3 — Voice-First AI Input & AI Coach (via Edge Functions)**

---

## Milestone 0: Keamanan Dasar & Form Tambah MVP (Selesai)
- [x] Tambahkan `.env` dan `*.env` ke `.gitignore`
- [x] Implementasikan dialog tambah aktivitas di `lib/main.dart` (validasi nama tidak kosong & durasi > 0)
- [x] Verifikasi `flutter analyze` lolos tanpa issue

---

## Fase 1: Foundation & MVP Layak Rilis

### M1.1 — Model Immutable, Edit/Hapus, & Perbaikan Test
**Target:** Aktivitas bisa ditambah, diubah, dihapus, ditandai selesai, dan widget test mencerminkan aplikasi nyata.  
**File terkait:** `lib/activity.dart`, `lib/main.dart`, `test/widget_test.dart`

- [x] **1.1.1** Perbaiki `test/widget_test.dart` agar menguji `ActivityListPage` (tampilan kosong, buka dialog `+`, validasi nama kosong & durasi `<= 0`, tambah aktivitas berhasil).
- [x] **1.1.2** Refactor `Activity` di `lib/activity.dart` menjadi immutable (`final` fields, `id`, `createdAt`, `copyWith`, validasi/assert, `==` dan `hashCode`).
- [x] **1.1.3** Tambahkan fitur **Edit** dan **Hapus** (dengan konfirmasi/undo `SnackBar`) pada item di `lib/main.dart`, serta `Key` stabil pada setiap item `ListView.builder`.
- [x] **1.1.4** Tulis unit test untuk `Activity` (`copyWith`, equality) dan widget test untuk edit/hapus/toggle selesai.
- [x] **Verifikasi M1.1:** Jalankan `flutter analyze` dan `flutter test` — semua lulus 100%.

### M1.2 — Arsitektur Clean Architecture + Riverpod + GoRouter
**Target:** Memisahkan UI, state, domain, dan data agar kode scalable dan mudah diuji.  
**File terkait:** `pubspec.yaml`, `lib/core/**`, `lib/domain/**`, `lib/data/**`, `lib/presentation/**`, `lib/main.dart`

- [x] **1.2.1** Tambahkan dependensi Riverpod, GoRouter, Freezed, build_runner, dan Mocktail ke `pubspec.yaml`.
- [x] **1.2.2 & 1.2.3** Buat struktur folder Clean Architecture dan domain entity `Activity` (`lib/domain/entities/activity.dart` yang export `lib/activity.dart`) + `ActivityRepository` contract (`lib/domain/repositories/activity_repository.dart`).
- [x] **1.2.4** Implementasikan `InMemoryActivityRepository` (`lib/data/repositories/in_memory_activity_repository.dart`) & Riverpod `ActivityNotifier` (`lib/presentation/features/activity/providers/activity_notifier.dart`).
- [x] **1.2.5** Buat `AppTheme` (`lib/core/theme/app_theme.dart`) dan `GoRouter` (`lib/core/router/app_router.dart`).
- [x] **1.2.6** Migrasi `lib/main.dart` memakai `ProviderScope` dan `MaterialApp.router` dengan `GoRouter`.
- [x] **Verifikasi M1.2:** Jalankan `dart run build_runner build`, `flutter analyze` (`No issues found!`), dan `flutter test` (9/9 lulus).

### M1.3 — Penyimpanan Lokal Permanen (Drift / SQLite)
**Target:** Data aktivitas tersimpan permanen di perangkat (offline-first).  
**File terkait:** `pubspec.yaml`, `lib/data/datasources/local/**`, `lib/data/repositories/**`, `test/data/**`

- [x] **1.3.1** Tambahkan dependensi `drift`, `sqlite3_flutter_libs`, `path_provider`, `path`, dan `drift_dev`.
- [x] **1.3.2** Buat skema tabel `Activities` dan `AppSettings` di `AppDatabase` (`lib/data/datasources/local/app_database.dart`).
- [x] **1.3.3** Buat `ActivityDao` dengan stream reaktif (`watchAllActivities`) serta operasi insert, update, delete.
- [x] **1.3.4** Implementasikan `DriftActivityRepository` yang mengimplementasikan `ActivityRepository` dan hubungkan ke Riverpod provider.
- [x] **1.3.5** Tulis unit test database menggunakan in-memory SQLite (`NativeDatabase.memory()`) untuk memastikan CRUD dan persistensi berjalan benar.
- [x] **Verifikasi M1.3:** Jalankan `build_runner`, `flutter analyze` (`No issues found!`), dan `flutter test` (19/19 lulus).

### M1.4 — Timer Aktivitas, Filter, & Pengaturan Dasar
**Target:** Fitur inti produktivitas harian lengkap untuk MVP.  
**File terkait:** `lib/domain/entities/**`, `lib/presentation/features/activity/**`, `lib/presentation/features/settings/**`

- [x] **1.4.1** Tambahkan field `status` (`planned`, `inProgress`, `paused`, `done`, `cancelled`), `actualDurationMinutes`, dan `startedAt` pada model & skema Drift (sertakan migrasi DB).
- [x] **1.4.2** Implementasikan halaman/modal **Timer Aktivitas** berbasis timestamp (`DateTime.now().difference(startedAt)`) agar tetap akurat jika aplikasi di-minimize.
- [x] **1.4.3** Tambahkan **Filter** status (Semua / Aktif / Selesai) dan pengelompokan tanggal harian di halaman utama.
- [x] **1.4.4** Buat halaman **Settings** (pilihan Tema Light/Dark/System tersimpan di Drift + Ekspor/Impor JSON).
- [x] **1.4.5** Tulis unit test logika timer (start, pause, resume, finish) dan widget test filter.
- [x] **Verifikasi M1.4:** Jalankan `flutter analyze` (`No issues found!`) dan `flutter test` (39/39 lulus).

### M1.5 — Konfigurasi Rilis & Kualitas Produksi
**Target:** Aplikasi siap build rilis untuk distribusi internal/store.  
**File terkait:** `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`, `analysis_options.yaml`, `.github/workflows/**`

- [x] **1.5.1** Ubah `applicationId` & `namespace` di `android/app/build.gradle.kts` (`com.rahman18th.activity_tracker`, plus pindah `MainActivity.kt`) dan `PRODUCT_BUNDLE_IDENTIFIER` iOS (`com.rahman18th.activityTracker`) dari `com.example.*`.
- [x] **1.5.2** Konfigurasikan release signing (`key.properties` di-ignore Git + `android/key.properties.example`), aktifkan `isMinifyEnabled = true`, `isShrinkResources = true`, dan tambahkan `android/app/proguard-rules.pro`. *(Buat keystore produksi lokal sebelum upload ke store)*
- [x] **1.5.3** Set `android:allowBackup="false"` dan `android:label="Activity Tracker"` di `AndroidManifest.xml`.
- [x] **1.5.4** Pasang ikon aplikasi & splash screen custom (aset native Android, iOS, Web dari `assets/branding/app_icon.png`).
- [x] **1.5.5** Perketat aturan lint di `analysis_options.yaml` (`avoid_print`, `prefer_const_constructors`, dll.) dan buat workflow GitHub Actions (`.github/workflows/ci.yml`: `flutter analyze` + `flutter test` + build check).
- [ ] **1.5.6** Uji `flutter build appbundle --release --obfuscate --split-debug-info=build/symbols` di perangkat fisik. *(Build lokal berhasil: `app-release.aab` 51.8 MB; tinggal uji perangkat fisik + keystore produksi)*
- [ ] **Verifikasi M1.5 (Gate Rilis Fase 1):** `flutter analyze` (`No issues found!`), `flutter test` (39/39 lulus), dan build release berhasil tanpa error *(menunggu verifikasi perangkat fisik dengan keystore produksi)*.

---

## Fase 2: Cloud Sync, Notifikasi & Engagement

### M2.1 — Autentikasi & Skema Supabase (PostgreSQL + RLS)
- [x] **2.1.1** Setup proyek Supabase (gratis), buat tabel `activities` dan `user_profiles` di PostgreSQL.
- [x] **2.1.2** Aktifkan Row Level Security (RLS) policy (`auth.uid() = user_id`) pada seluruh tabel (termasuk explicit `GRANT` untuk `authenticated` & `REVOKE` dari `anon`).
- [x] **2.1.3** Integrasikan `supabase_flutter` via `--dart-define` / `.env` aman (jangan commit kredensial).
- [x] **2.1.4** Bangun halaman Login/Register + Guard `GoRouter` (mode offline/guest tetap didukung).
- [x] **Verifikasi M2.1:** Auth flow & RLS teruji (user A tidak bisa akses data user B; unit/widget test 49/49 lulus).

### M2.2 — Offline-First Sync Engine
- [x] **2.2.1** Tambahkan kolom sinkronisasi di Drift (`remoteId`, `version`, `syncStatus`, `updatedAt`, `deletedAt` soft delete). *(Migrasi Drift v2→v3, soft delete di `DriftActivityRepository`, hard delete untuk item `pendingCreate`)*
- [x] **2.2.2** Implementasikan `SyncService` (push perubahan lokal pending -> pull delta dari Supabase berdasarkan `updatedAt`). *(Termasuk `SupabaseActivityDataSource`, cursor per user, UI tombol Sinkron di Settings)*
- [x] **2.2.3** Tangani resolusi konflik deterministik (Last-Write-Wins berbasis UTC server + `version`) dan retry saat offline. *(`resolveSyncConflict` + retry exponential backoff)*
- [x] **2.2.4** Tulis unit test untuk skenario offline create, edit konflik, dan soft delete sync. *(Termasuk migrasi v2→v3, retry, isolasi cursor per user)*
- [ ] **Verifikasi M2.2:** Jalankan `flutter analyze` (`No issues found!`), `flutter test` (61/61 lulus), dan uji sinkronisasi antar 2 emulator/perangkat *(menunggu uji live 2 perangkat dengan Supabase)*.

### M2.3 — Notifikasi Pintar, Streak & Analytics Dashboard
- [x] **2.3.1** Integrasikan `flutter_local_notifications` untuk pengingat jadwal aktivitas + aksi cepat (*Selesai* / *Tunda*). *(Plus permission `POST_NOTIFICATIONS` di AndroidManifest & tombol Pengingat di halaman Timer)*
- [x] **2.3.2** Bangun logika **Streak & Poin** (berbasis hari aktif penyelesaian tugas, tersimpan di Drift & diturunkan deterministik dari aktivitas tersinkronisasi agar konsisten antar perangkat).
- [x] **2.3.3** Bangun halaman **Analytics Dashboard** (total jam fokus, tingkat penyelesaian, streak, poin, heatmap 7 & 28 hari, dan lencana pencapaian).
- [x] **Verifikasi M2.3:** Unit test perhitungan streak, statistik & aksi notifikasi lulus (71/71); `flutter analyze` bersih (`No issues found!`).

---

## Fase 3: Inovasi AI & Penjadwalan Adaptif

### M3.1 — Energy-Level Sync
- [x] **3.1.1** Tambahkan pilihan profil kurva energi pengguna (Morning Lark / Night Owl / Custom) dan atribut `energyLevel` (`low`, `medium`, `high`) pada aktivitas. *(Drift v3→v4 + migrasi SQL Supabase `0002_energy_level.sql` + UI di Pengaturan, Form Tambah/Edit, & Kartu Aktivitas)*
- [x] **3.1.2** Implementasikan algoritma **Smart Reorder / Schedule Advisor** lokal yang mencocokkan `energyLevel` tugas dengan slot energi pengguna (tanpa butuh biaya AI API). *(Plus toggle `Smart Urut` langsung di beranda & Pengaturan)*
- [x] **3.1.3** Tulis unit test algoritma penjadwalan energi. *(`energy_sync_service_test.dart` + test migrasi Drift v3→v4)*
- [x] **Verifikasi M3.1:** `flutter analyze` (`No issues found!`) dan `flutter test` (86/86 lulus).

### M3.2 — Anti-Procrastination Shrinker (Misi Mikro 2 Menit)
- [ ] **3.2.1** Tambahkan pelacakan `deferCount` setiap kali aktivitas ditunda/melewati jadwal.
- [ ] **3.2.2** Buat fitur **"Mulai 2 Menit"** (otomatis memecah tugas menjadi langkah awal 2 menit; mendukung template lokal & bantuan AI opsional).
- [ ] **3.2.3** Hubungkan langsung misi 2 menit ke Timer Aktivitas.
- [ ] **Verifikasi M3.2:** Widget test & unit test trigger `deferCount` lulus.

### M3.3 — Voice-First AI Input & AI Coach (via Supabase Edge Functions)
- [ ] **3.3.1** Deploy Supabase Edge Function (Deno) sebagai proxy aman ke LLM (Gemini Free Tier) dengan rate-limiting per user.
- [ ] **3.3.2** Integrasikan input suara (`speech_to_text`) di client -> kirim transkrip ke Edge Function -> tampilkan preview aktivitas terstruktur untuk dikonfirmasi user sebelum disimpan.
- [ ] **3.3.3** Tambahkan ringkasan **AI Retrospective Mingguan** di Analytics Dashboard.
- [ ] **Verifikasi M3.3:** Test parsing fallback jika offline/rate-limit terlampaui; pastikan tidak ada API key AI di kode Flutter.

---

## Aturan Pengerjaan Bersama
1. Setiap kali kita akan memulai satu sub-task (misal `1.1.1`), fokus hanya pada task tersebut.
2. Setelah selesai dan lolos verifikasi (`flutter analyze` + `flutter test`), kita centang `[x]` pada file `PLAN.md` ini.
3. Jangan melompat ke milestone berikutnya sebelum verifikasi milestone aktif bersih.
