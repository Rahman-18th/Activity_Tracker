-- Activity Tracker — Tracking Sessions & RLS (M4.3)
-- Jalankan di Supabase Dashboard -> SQL Editor setelah 0001-0003.

create table if not exists public.tracking_sessions (
  remote_id uuid primary key default gen_random_uuid(),
  local_id text not null check (char_length(trim(local_id)) > 0),
  user_id uuid not null references auth.users (id) on delete cascade,
  title text not null check (char_length(trim(title)) between 1 and 100),
  status text not null default 'completed'
    check (status in ('active', 'paused', 'completed')),
  started_at timestamptz not null,
  ended_at timestamptz,
  elapsed_seconds integer not null default 0 check (elapsed_seconds >= 0),
  distance_meters double precision not null default 0 check (distance_meters >= 0),
  steps integer not null default 0 check (steps >= 0),
  elevation_gain_meters double precision not null default 0 check (elevation_gain_meters >= 0),
  current_elevation_meters double precision,
  encoded_polyline text not null default '',
  updated_at timestamptz not null default timezone('utc', now()),
  constraint tracking_sessions_user_local_id_unique unique (user_id, local_id)
);

create index if not exists idx_tracking_sessions_user_updated_at
  on public.tracking_sessions (user_id, updated_at desc);

create index if not exists idx_tracking_sessions_user_started_at
  on public.tracking_sessions (user_id, started_at desc);

drop trigger if exists trg_tracking_sessions_updated_at on public.tracking_sessions;
create trigger trg_tracking_sessions_updated_at
  before update on public.tracking_sessions
  for each row execute function public.set_updated_at();

-- Grants & Row Level Security
revoke all on public.tracking_sessions from anon;

grant usage on schema public to authenticated;
grant select, insert, update, delete on public.tracking_sessions to authenticated;

alter table public.tracking_sessions enable row level security;

drop policy if exists "tracking_sessions_select_own" on public.tracking_sessions;
create policy "tracking_sessions_select_own"
  on public.tracking_sessions
  for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "tracking_sessions_insert_own" on public.tracking_sessions;
create policy "tracking_sessions_insert_own"
  on public.tracking_sessions
  for insert
  to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "tracking_sessions_update_own" on public.tracking_sessions;
create policy "tracking_sessions_update_own"
  on public.tracking_sessions
  for update
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "tracking_sessions_delete_own" on public.tracking_sessions;
create policy "tracking_sessions_delete_own"
  on public.tracking_sessions
  for delete
  to authenticated
  using (auth.uid() = user_id);
