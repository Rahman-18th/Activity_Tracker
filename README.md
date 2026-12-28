# Activity Tracker

Aplikasi pelacak dan pengelola jadwal aktivitas harian berbasis Flutter dengan arsitektur *offline-first* (Drift/SQLite), sinkronisasi cloud opsional (Supabase + RLS), live route tracking, grafik analitik multi-rentang, dan asisten AI melalui Supabase Edge Functions.

## Fitur Utama
- **CRUD & Timer Aktivitas:** kelola tugas harian, timer berbasis timestamp (`startedAt`), alarm selesai berulang (`FLAG_INSISTENT`, auto-stop 30 menit, tombol *Matikan*), pengingat per jam, filter status, dan nada dering lokal.
- **Energy-Level Sync & Anti-Procrastination Shrinker:** profil kurva energi (*Morning Lark / Night Owl / Kustom*), *Smart Urut* lokal, pelacakan `deferCount`, dan alur *Mulai 2 Menit* langsung ke timer.
- **Live Route Tracking & Story Share:** peta OpenStreetMap (`flutter_map`) dengan atribusi, polyline GPS, counter langkah (`pedometer`), elevasi tersaring, halaman **Hasil Aktivitas** (`/tracking/:id`), dan export PNG **Story** transparan/gelap/terang (`/tracking/:id/share`).
- **Analitik & Gamifikasi:** grafik interaktif `fl_chart` (`1D / 3D / 7D / Lifetime`), metrik fokus/selesai/jarak/langkah/elevasi, streak, heatmap 4 minggu, lencana pencapaian, dan retrospektif mingguan.
- **Input Suara & AI (Opsional):** `speech_to_text` + proxy Gemini via Supabase Edge Function (`ai-activity-assistant`) dengan fallback parser dan ringkasan lokal saat offline, mode tamu, atau kena rate-limit.
- **Akun & Sinkronisasi:** login/register Supabase, mode tamu offline, sync offline-first (Last-Write-Wins UTC + `version`), serta tombol **Hapus Akun** (`delete-account` Edge Function).

## Setup Lokal
1. Pasang dependensi:
   ```powershell
   flutter pub get
   ```
2. (Opsional untuk mode cloud) salin `.env.example` menjadi `.env` lalu isi `SUPABASE_URL` dan `SUPABASE_PUBLISHABLE_KEY`. Jangan pernah commit `.env` atau memasukkan `service_role` / API key AI ke client Flutter.
3. Jalankan aplikasi:
   ```powershell
   flutter run --dart-define-from-file=.env
   ```
   Tanpa `.env`, aplikasi tetap berjalan penuh dalam **Mode Offline / Tamu**.

## Backend Supabase
Panduan migrasi SQL (`0001`–`0006`) dan deploy Edge Functions (`ai-activity-assistant`, `delete-account`) tersedia di [supabase/README.md](supabase/README.md).

## Build & Pengujian
```powershell
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols --dart-define-from-file=.env
```
Untuk rilis Play Store, salin `android/key.properties.example` menjadi `android/key.properties` dan gunakan keystore produksi lokal (sudah di-ignore Git).

## Dokumentasi Terkait
- Spesifikasi produk: [prd.md](prd.md)
- Draf kebijakan privasi: [PRIVACY_POLICY.md](PRIVACY_POLICY.md)
