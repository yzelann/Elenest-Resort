-- Customer notifications — triggered by admin / manager / receptionist actions
-- Run in Supabase Dashboard → SQL Editor

create table if not exists public.customer_notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.users (id) on delete cascade,
  user_email text not null default '',
  booking_id uuid,
  type text not null default 'booking_updated'
    check (type in (
      'booking_confirmed',
      'booking_reminder',
      'booking_updated',
      'special_offer',
      'review_request'
    )),
  title text not null,
  body text not null,
  metadata jsonb not null default '{}'::jsonb,
  read_at timestamptz,
  staff_role text,
  staff_name text,
  created_at timestamptz not null default now()
);

create index if not exists customer_notifications_user_id_idx
  on public.customer_notifications (user_id);

create index if not exists customer_notifications_user_email_idx
  on public.customer_notifications (lower(user_email));

create index if not exists customer_notifications_created_at_idx
  on public.customer_notifications (created_at desc);

alter table public.customer_notifications enable row level security;

drop policy if exists "notifications_select_own" on public.customer_notifications;
create policy "notifications_select_own" on public.customer_notifications
  for select using (
    auth.uid() = user_id
    or lower(user_email) = lower(coalesce(
      (select u.email from public.users u where u.id = auth.uid()),
      ''
    ))
  );

drop policy if exists "notifications_staff_insert" on public.customer_notifications;
create policy "notifications_staff_insert" on public.customer_notifications
  for insert with check (public.is_staff());

drop policy if exists "notifications_update_own" on public.customer_notifications;
create policy "notifications_update_own" on public.customer_notifications
  for update using (
    auth.uid() = user_id
    or lower(user_email) = lower(coalesce(
      (select u.email from public.users u where u.id = auth.uid()),
      ''
    ))
  );

-- Realtime (optional — enables live notification badge updates)
alter publication supabase_realtime add table public.customer_notifications;
