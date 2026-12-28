# Kebijakan Privasi - Activity Tracker

**Terakhir diperbarui:** 28 Desember 2026  
**Pengembang:** Rahman-18th  
**Kontak:** [GANTI_DENGAN_EMAIL_KONTAK]

> Catatan: dokumen ini adalah draf kebijakan privasi untuk di-host (misalnya lewat GitHub Pages) sebelum publikasi ke Google Play Store atau Apple App Store. Ganti alamat email kontak sebelum dipublikasikan.

## 1. Ringkasan Data yang Dikumpulkan
Activity Tracker dirancang *offline-first*. Secara default (Mode Tamu), data aktivitas dan riwayat tracking disimpan **hanya di perangkat kamu** (SQLite/Drift).

Data berikut hanya dikirim ke server jika kamu memilih **masuk akun Supabase** atau memakai fitur AI/cloud:
- **Akun:** alamat email dan nama tampilan (opsional) untuk autentikasi Supabase Auth.
- **Aktivitas & Pengaturan:** nama tugas, durasi, status, jadwal, tingkat energi, dan jumlah penundaan untuk sinkronisasi lintas perangkat.
- **Data Tracking (opsional saat kamu memakai fitur Tracking):** koordinat GPS, jarak, durasi, estimasi kenaikan elevasi, jumlah langkah, dan ringkasan rute terkompresi.
- **Input Suara / Teks AI (opsional):** transkrip singkat (maks. 500 karakter) atau ringkasan statistik 7 hari dikirim ke proxy **Supabase Edge Function** untuk diproses oleh layanan LLM (Gemini). Audio mentah tidak diunggah ke server aplikasi.
- **Log Rate Limit AI:** ID pengguna, jenis aksi AI, dan timestamp disimpan untuk membatasi penyalahgunaan kuota per jam.

## 2. Izin Perangkat
- **Lokasi (`ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` / `FOREGROUND_SERVICE_LOCATION`):** menampilkan posisimu di peta dan merekam rute selama sesi tracking aktif.
- **Aktivitas Fisik (`ACTIVITY_RECOGNITION`):** menghitung langkah selama sesi tracking.
- **Mikrofon (`RECORD_AUDIO`):** mengubah ucapan menjadi teks saat kamu menekan tombol mikrofon di form tambah aktivitas.
- **Notifikasi & Alarm (`POST_NOTIFICATIONS`, `SCHEDULE_EXACT_ALARM`):** menampilkan pengingat jadwal dan alarm selesai timer.

## 3. Keamanan & Penyimpanan
- Data cloud dilindungi oleh **Row Level Security (RLS)** Supabase berdasarkan `auth.uid() = user_id`.
- Backup tidak terenkripsi Android dinonaktifkan (`android:allowBackup="false"`).
- API key layanan AI hanya disimpan di server (Supabase Secrets), tidak di aplikasi client.
- Peta ditampilkan menggunakan layanan tile **OpenStreetMap** (`tile.openstreetmap.org`).

## 4. Berbagi Data ke Pihak Ketiga
Kami tidak menjual data pribadi pengguna. Layanan pihak ketiga yang mungkin menerima data teknis minimal sesuai fitur yang kamu aktifkan:
- **Supabase:** autentikasi, database cloud, dan Edge Functions.
- **Google Gemini API:** hanya saat kamu meminta parsing AI / retrospektif AI / pemecahan tugas AI.
- **OpenStreetMap:** permintaan tile peta berdasarkan area yang kamu lihat.

## 5. Penghapusan Akun & Data
- Kamu dapat menghapus data lokal kapan saja dari dalam aplikasi atau dengan menghapus data/aplikasi di pengaturan perangkat.
- Kamu dapat menghapus akun cloud dan seluruh data tersinkron secara permanen melalui menu **Pengaturan -> Hapus Akun** di dalam aplikasi (menghapus user Auth dan seluruh data terkait melalui `ON DELETE CASCADE`).

---

## English Summary
Activity Tracker is offline-first: in Guest Mode, activities and tracking logs remain locally on your device. Optional cloud sync (Supabase with RLS), live GPS/step tracking, microphone speech-to-text, and AI assistance (via Supabase Edge Function without storing AI keys on the client) only transmit data needed for features you invoke. You can permanently delete your cloud account and synced data in **Settings -> Hapus Akun**.
