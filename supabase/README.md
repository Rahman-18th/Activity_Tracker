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
