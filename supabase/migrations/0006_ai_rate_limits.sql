-- Activity Tracker — AI Proxy Rate Limiting (M3.3)
-- Jalankan di Supabase Dashboard -> SQL Editor setelah 0001-0005.
-- Tabel ini hanya diakses oleh Edge Function (service_role) dan pemilik baca saja.

create table if not exists public.ai_request_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  action text not null check (action in ('parse_activity', 'weekly_retrospective', 'shrink_activity')),
  created_at timestamptz not null default timezone('utc', now())
);

create index if not exists idx_ai_request_logs_user_created_at
  on public.ai_request_logs (user_id, created_at desc);

revoke all on public.ai_request_logs from anon;
revoke all on public.ai_request_logs from authenticated;
grant select on public.ai_request_logs to authenticated;

alter table public.ai_request_logs enable row level security;

drop policy if exists "ai_request_logs_select_own" on public.ai_request_logs;
create policy "ai_request_logs_select_own"
  on public.ai_request_logs
  for select
  to authenticated
  using (auth.uid() = user_id);
