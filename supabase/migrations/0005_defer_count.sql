-- Activity Tracker — Anti-Procrastination Shrinker (defer_count) (M3.2)
-- Jalankan di Supabase Dashboard -> SQL Editor setelah 0001-0004.

alter table public.activities
  add column if not exists defer_count integer not null default 0
    check (defer_count >= 0);
