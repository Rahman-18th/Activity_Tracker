-- Activity Tracker — Initial Supabase Schema & Row Level Security (M2.1)
-- Jalankan script ini di Supabase Dashboard -> SQL Editor (atau via Supabase CLI).

create extension if not exists pgcrypto;

-- Helper: auto-update kolom updated_at
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = timezone('utc', now());
  return new;
end;
$$;

-- =============================================================================
-- 1. Tabel user_profiles
-- =============================================================================
create table if not exists public.user_profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text check (display_name is null or char_length(trim(display_name)) <= 100),
  energy_profile text not null default 'morning_lark'
    check (energy_profile in ('morning_lark', 'night_owl', 'custom')),
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

drop trigger if exists trg_user_profiles_updated_at on public.user_profiles;
create trigger trg_user_profiles_updated_at
  before update on public.user_profiles
  for each row execute function public.set_updated_at();

-- Auto-create user_profiles saat user baru mendaftar di auth.users
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.user_profiles (id, display_name)
  values (
    new.id,
    nullif(trim(coalesce(new.raw_user_meta_data ->> 'display_name', '')), '')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- =============================================================================
-- 2. Tabel activities (selaras dengan Drift v2 + siap untuk offline-first sync M2.2)
-- =============================================================================
create table if not exists public.activities (
  remote_id uuid primary key default gen_random_uuid(),
  local_id text not null check (char_length(trim(local_id)) > 0),
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null check (char_length(trim(name)) between 1 and 100),
  duration_minutes integer not null check (duration_minutes between 1 and 1440),
  actual_duration_minutes integer check (actual_duration_minutes is null or actual_duration_minutes >= 0),
  status text not null default 'planned'
    check (status in ('planned', 'inProgress', 'paused', 'done', 'cancelled')),
  is_done boolean not null default false,
  started_at timestamptz,
  elapsed_seconds integer not null default 0 check (elapsed_seconds >= 0),
  version integer not null default 1 check (version >= 1),
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  deleted_at timestamptz,
  constraint activities_user_local_id_unique unique (user_id, local_id)
);

create index if not exists idx_activities_user_updated_at
  on public.activities (user_id, updated_at desc);

create index if not exists idx_activities_user_status
  on public.activities (user_id, status);

drop trigger if exists trg_activities_updated_at on public.activities;
create trigger trg_activities_updated_at
  before update on public.activities
  for each row execute function public.set_updated_at();

-- =============================================================================
-- 3. Table Grants & Row Level Security (RLS)
-- =============================================================================
revoke all on public.user_profiles from anon;
revoke all on public.activities from anon;

grant usage on schema public to authenticated;
grant select, insert, update, delete on public.user_profiles to authenticated;
grant select, insert, update, delete on public.activities to authenticated;

alter table public.user_profiles enable row level security;
alter table public.activities enable row level security;

-- user_profiles: user hanya boleh membaca/mengubah/menghapus profil miliknya
drop policy if exists "user_profiles_select_own" on public.user_profiles;
create policy "user_profiles_select_own"
  on public.user_profiles
  for select
  to authenticated
  using (auth.uid() = id);

drop policy if exists "user_profiles_insert_own" on public.user_profiles;
create policy "user_profiles_insert_own"
  on public.user_profiles
  for insert
  to authenticated
  with check (auth.uid() = id);

drop policy if exists "user_profiles_update_own" on public.user_profiles;
create policy "user_profiles_update_own"
  on public.user_profiles
  for update
  to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);

drop policy if exists "user_profiles_delete_own" on public.user_profiles;
create policy "user_profiles_delete_own"
  on public.user_profiles
  for delete
  to authenticated
  using (auth.uid() = id);

-- activities: user hanya boleh CRUD aktivitas miliknya sendiri
drop policy if exists "activities_select_own" on public.activities;
create policy "activities_select_own"
  on public.activities
  for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "activities_insert_own" on public.activities;
create policy "activities_insert_own"
  on public.activities
  for insert
  to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "activities_update_own" on public.activities;
create policy "activities_update_own"
  on public.activities
  for update
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "activities_delete_own" on public.activities;
create policy "activities_delete_own"
  on public.activities
  for delete
  to authenticated
  using (auth.uid() = user_id);
