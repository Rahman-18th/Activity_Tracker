-- Activity Tracker — Jadwal Aktivitas (scheduled_at & hourly_reminder)
alter table public.activities
  add column if not exists scheduled_at timestamptz,
  add column if not exists hourly_reminder boolean not null default false;

create index if not exists idx_activities_user_scheduled_at
  on public.activities (user_id, scheduled_at);
