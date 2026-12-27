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
  - [x] **M3.1b — Jadwal (`scheduledAt` + Pengingat per Jam) & Nada Dering Lokal**
  - [x] **M3.2 — Anti-Procrastination Shrinker (Misi Mikro 2 Menit)**
  - [ ] **M3.3 — Voice-First AI Input & AI Coach (via Edge Functions)**
- [ ] **Fase 4 — Live Route Tracking & Multi-Range Analytics**
  - [x] **M4.1 — Upgrade Chart Interaktif (`1D / 3D / 7D / Lifetime`)**
  - [ ] **M4.2 — Live Tracking MVP (Peta, Rute, Jarak, Step Counter)**
  - [x] **M4.3 — Elevation Gain Akurat, Elevation Chart & Cloud Sync**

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

### M3.1b — Jadwal (`scheduledAt` + Pengingat per Jam) & Nada Dering Lokal (Offline)
- [x] Tambahkan `scheduledAt` (tanggal & jam) dan `hourlyReminder` pada `Activity`, Drift **v4→v5**, migrasi SQL Supabase (`0003_schedule_hourly_reminder.sql`), serta kelompok tanggal berdasarkan `scheduledAt ?? createdAt` (plus label `'Besok'`).
- [x] Tambahkan pilihan nada dering offline (`Default OS` / `Bawaan Aplikasi` chime WAV 1.6 dtk / `Upload` 1–15 dtk, maks 2 MB, MP3/WAV/M4A/OGG) lewat `file_picker` + `FileProvider` + `MethodChannel` (`MediaMetadataRetriever` & uji suara) + Notification Channel dinamis Android 8+.
- [x] Tambahkan pengingat otomatis per jam (`hourlyReminderNotificationId`) saat aktivitas terjadwal & batal otomatis saat selesai/batal/hapus.
- [x] **Verifikasi M3.1b:** `flutter analyze` (`No issues found!`) dan `flutter test` (93/93 lulus).

### M3.2 — Anti-Procrastination Shrinker (Misi Mikro 2 Menit)
- [x] **3.2.1** Tambahkan pelacakan `deferCount` setiap kali aktivitas ditunda/melewati jadwal. *(Drift v6→v7, `0005_defer_count.sql`, increment saat aksi *Tunda* notifikasi, menu `Tunda (+1 jam)`, dan edit jadwal lebih mundur; status lewat jadwal dihitung dinamis lewat `MicroMissionService.isOverdue`)*
- [x] **3.2.2** Buat fitur **"Mulai 2 Menit"** (otomatis memecah tugas menjadi langkah awal 2 menit; mendukung template lokal & bantuan AI opsional). *(`MicroMissionService.buildLocalPlan`, `showMicroMissionSheet`, dan hook `microMissionAiGeneratorProvider` siap untuk Edge Function M3.3)*
- [x] **3.2.3** Hubungkan langsung misi 2 menit ke Timer Aktivitas. *(Route `/timer/:id?micro=1&step=...`, countdown override 2 menit berbasis `startedAt`, dan tombol `Lanjut Sesi Penuh` tanpa memutus timer)*
- [x] **Verifikasi M3.2:** Unit test & widget test trigger `deferCount`, template 2 menit, dan migrasi Drift v6→v7 lulus; `flutter analyze --no-pub` (`No issues found!`) dan `flutter test --no-pub` (124/124 lulus).

### M3.3 — Voice-First AI Input & AI Coach (via Supabase Edge Functions)
- [ ] **3.3.1** Deploy Supabase Edge Function (Deno) sebagai proxy aman ke LLM (Gemini Free Tier) dengan rate-limiting per user. *(Kode siap di `supabase/functions/ai-activity-assistant/index.ts` + migrasi `0006_ai_rate_limits.sql`; menunggu `0006` dijalankan, `GEMINI_API_KEY` diset di Supabase Secrets, dan `supabase functions deploy ai-activity-assistant`)*
- [x] **3.3.2** Integrasikan input suara (`speech_to_text`) di client -> kirim transkrip ke Edge Function -> tampilkan preview aktivitas terstruktur untuk dikonfirmasi user sebelum disimpan. *(`DeviceSpeechInputService`, `VoiceActivityParser` fallback lokal, `showVoiceInputSheet`, tombol mikrofon di form tambah aktivitas, izin Android `RECORD_AUDIO` + `<queries>` & iOS `Info.plist`)*
- [x] **3.3.3** Tambahkan ringkasan **AI Retrospective Mingguan** di Analytics Dashboard. *(`AiCoachService`, `AiAssistantCoordinator`, `_WeeklyRetrospectiveCard` di `AnalyticsPage` dengan fallback ringkasan lokal jujur; ikut menghubungkan `microMissionAiGeneratorProvider` M3.2 saat user login)*
- [x] **Verifikasi M3.3:** Test parsing fallback offline/rate-limit (429) & widget test lulus; tidak ada API key AI di `lib/`; `flutter analyze --no-pub` (`No issues found!`) dan `flutter test --no-pub` (134/134 lulus).

---

## Fase 4: Live Route Tracking & Multi-Range Analytics

### M4.1 — Upgrade Chart Interaktif (`fl_chart`)
- [x] **4.1.1** Tambahkan dependensi `fl_chart` dan buat `AnalyticsService.buildSeries` (`1D` per jam, `3D` per 6 jam, `7D` per hari, `Lifetime` per bulan).
- [x] **4.1.2** Rebuild `AnalyticsPage` dengan range selector `1D / 3D / 7D / Lifetime`, toggle metrik `Fokus / Selesai`, tooltip interaktif, serta state loading/error/empty lengkap.
- [x] **4.1.3** Tulis unit test bucketing `1D / 3D / 7D / Lifetime` dan widget test perpindahan rentang & metrik.
- [x] **Verifikasi M4.1:** `flutter analyze --no-pub` (`No issues found!`) dan `flutter test --no-pub` (99/99 lulus).

### M4.2 — Live Tracking MVP (Peta, Rute, Jarak & Step Counter)
- [x] **4.2.1** Tambahkan `flutter_map`, `latlong2`, `geolocator`, `pedometer`, serta izin Android (`ACCESS_FINE_LOCATION`, `ACTIVITY_RECOGNITION`, Foreground Service location).
- [x] **4.2.2** Tambahkan tabel Drift v6 (`TrackingSessions` dan `RoutePoints`) beserta migrasi DB.
- [x] **4.2.3** Bangun halaman **Tracking** (tab terpisah di floating navbar `/tracking`) menampilkan peta OpenStreetMap, polyline rute realtime, jarak tempuh, dan langkah berbasis baseline sensor.
- [ ] **Verifikasi M4.2:** Unit test perhitungan jarak, baseline langkah, migrasi v5→v6 & widget test lulus (107/107); `flutter analyze` bersih (`No issues found!`) *(menunggu uji rute GPS & sensor langkah di perangkat fisik)*.

### M4.3 — Elevation Gain Akurat, Elevation Chart & Cloud Sync
- [x] **4.3.1** Implementasikan kalkulasi **elevation gain** dengan barometer (jika tersedia) atau smoothing + threshold minimal 3-5 m pada fallback GPS altitude. *(`ElevationGainTracker` memakai moving-average window 5, hysteresis deadband 4.0 m, spike filter 60.0 m, dan helper `barometricAltitudeFromHpa` siap dihubungkan ke sensor barometer nanti)*
- [x] **4.3.2** Tambahkan elevation profile chart (`fl_chart`) dan metrik *Jarak / Langkah / Elevation* di `AnalyticsPage`. *(Termasuk `_ElevationProfileCard` di `TrackingPage` dan panel telemetri 2×2)*
- [x] **4.3.3** Tambahkan tabel Supabase `tracking_sessions` (+ RLS `auth.uid() = user_id`) dan sinkronisasi ringkasan sesi + compressed polyline. *(`0004_tracking_sessions.sql`, `PolylineCodec`, `TrackingSyncService`, terhubung ke `SyncController.syncNow()`; jalankan migrasi SQL di Supabase Dashboard untuk uji sinkronisasi live)*
- [x] **Verifikasi M4.3:** Unit test filter noise elevasi, polyline, & tracking sync lulus; `flutter analyze --no-pub` (`No issues found!`) dan `flutter test --no-pub` (115/115 lulus).

---

## Aturan Pengerjaan Bersama
1. Setiap kali kita akan memulai satu sub-task (misal `1.1.1`), fokus hanya pada task tersebut.
2. Setelah selesai dan lolos verifikasi (`flutter analyze` + `flutter test`), kita centang `[x]` pada file `PLAN.md` ini.
3. Jangan melompat ke milestone berikutnya sebelum verifikasi milestone aktif bersih.
