-- Real-time sync: blocked dates table + enable Realtime on reservations
-- Run in Supabase Dashboard → SQL Editor

create table if not exists public.blocked_dates (
  id uuid primary key default gen_random_uuid(),
  blocked_date date not null unique,
  created_at timestamptz not null default now()
);

alter table public.blocked_dates enable row level security;

drop policy if exists "blocked_dates_public_read" on public.blocked_dates;
create policy "blocked_dates_public_read" on public.blocked_dates
  for select using (true);

drop policy if exists "blocked_dates_staff_write" on public.blocked_dates;
create policy "blocked_dates_staff_write" on public.blocked_dates
  for all using (
    exists (
      select 1 from public.users staff
      where staff.id = auth.uid()
        and staff.role in ('admin', 'manager')
    )
  );

-- Enable Supabase Realtime for live sync across all roles
alter publication supabase_realtime add table public.reservations;
alter publication supabase_realtime add table public.blocked_dates;
