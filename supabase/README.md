# Setup Supabase — Activity Tracker (M2.1)

## 1. Buat proyek & jalankan migrasi SQL
1. Buka [Supabase Dashboard](https://supabase.com/dashboard) dan buat proyek gratis baru.
2. Masuk ke **SQL Editor** → **New query**.
3. Salin seluruh isi [0001_initial_schema.sql](migrations/0001_initial_schema.sql) lalu klik **Run**.
4. Pastikan tabel `public.user_profiles` dan `public.activities` muncul di **Table Editor** dengan ikon gembok **RLS Enabled**.

## 2. Ambil kredensial client (hanya URL + Anon Key!)
1. Buka **Project Settings → API**.
2. Salin **Project URL** dan **publishable / anon public key**.
   > **Keamanan:** JANGAN pernah memasukkan `service_role` key ke kode Flutter atau repo Git!
3. Salin `.env.example` menjadi `.env` (file `.env` sudah di-ignore oleh Git) dan isi nilainya.

## 3. Jalankan aplikasi dengan Supabase
```powershell
flutter run --dart-define-from-file=.env
```
Atau langsung lewat `--dart-define`:
```powershell
flutter run `
  --dart-define=SUPABASE_URL=https://PROJECT_REF.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```
Jika `--dart-define` tidak diisi, aplikasi tetap berjalan normal dalam **Mode Offline / Tamu**.

## 4. Uji isolasi RLS (User A vs User B)
1. Buat dua akun uji (User A & User B) via aplikasi atau **Authentication → Users**.
2. Di **SQL Editor**, uji dengan simulasi JWT:
```sql
begin;
-- Masuk sebagai User A (ganti UUID dengan id User A)
set local role authenticated;
set local request.jwt.claims = '{"sub": "UUID_USER_A", "role": "authenticated"}';
insert into public.activities (local_id, user_id, name, duration_minutes)
values ('rls-test-1', 'UUID_USER_A', 'Rahasia User A', 30);

-- Pindah sebagai User B (ganti UUID dengan id User B)
set local request.jwt.claims = '{"sub": "UUID_USER_B", "role": "authenticated"}';
select * from public.activities where local_id = 'rls-test-1'; -- Harus 0 baris!
update public.activities set name = 'Dibajak' where local_id = 'rls-test-1'; -- Harus 0 baris!
delete from public.activities where local_id = 'rls-test-1'; -- Harus 0 baris!
rollback;
```
Hasilnya wajib **0 baris** untuk `select`, `update`, dan `delete` oleh User B.

## 5. Migrasi lanjutan (M3.1–M3.3 & M4.3)
Jalankan berurutan di **SQL Editor** sesuai kebutuhan fitur:
- [0002_energy_level.sql](migrations/0002_energy_level.sql)
- [0003_schedule_hourly_reminder.sql](migrations/0003_schedule_hourly_reminder.sql)
- [0004_tracking_sessions.sql](migrations/0004_tracking_sessions.sql)
- [0005_defer_count.sql](migrations/0005_defer_count.sql)
- [0006_ai_rate_limits.sql](migrations/0006_ai_rate_limits.sql)

## 6. Deploy Edge Function AI (M3.3 — Opsional)
API key AI **hanya** disimpan di Supabase Secrets (jangan pernah ditaruh di kode Flutter):
```powershell
supabase secrets set GEMINI_API_KEY=YOUR_GEMINI_FREE_TIER_KEY
supabase functions deploy ai-activity-assistant
```
Opsional: `GEMINI_MODEL` (default `gemini-2.0-flash`) dan `AI_RATE_LIMIT_PER_HOUR` (default `20`).
Jika Edge Function belum di-deploy atau perangkat offline, aplikasi otomatis memakai **parser lokal** dan **ringkasan mingguan lokal**.

## 7. Deploy Edge Function Hapus Akun (Wajib untuk Rilis Store)
Agar tombol **Hapus Akun** di halaman Pengaturan bisa menghapus akun dan seluruh data cloud (`ON DELETE CASCADE`):
```powershell
supabase functions deploy delete-account
```
