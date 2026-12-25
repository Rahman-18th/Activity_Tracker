-- Activity Tracker — M3.1 Energy-Level Sync Migration
-- Tambahkan kolom energy_level pada tabel activities.
-- (Kolom user_profiles.energy_profile sudah dibuat pada 0001_initial_schema.sql)

alter table public.activities
  add column if not exists energy_level text not null default 'medium'
    check (energy_level in ('low', 'medium', 'high'));

create index if not exists idx_activities_user_energy_level
  on public.activities (user_id, energy_level);
