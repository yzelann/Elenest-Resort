-- Bookable facilities catalog (rooms, cottages, event halls)
-- Shared by guest booking, manager calendar, and Content Management → Facilities.
-- Run in Supabase Dashboard → SQL Editor
-- For facility image uploads also run: supabase/content_images.sql

create table if not exists public.room_catalog (
  id text primary key,
  type text not null default 'room'
    check (type in ('room', 'cottage', 'hall')),
  room_kind text
    check (room_kind is null or room_kind in ('small', 'big', 'couple')),
  name text not null,
  description text not null default '',
  price numeric(10, 2) not null default 0,
  price_unit text not null default 'night'
    check (price_unit in ('night', 'day', 'event')),
  image text not null default '',
  active boolean not null default true,
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists room_catalog_active_sort_idx
  on public.room_catalog (active, sort_order, name);

alter table public.room_catalog enable row level security;

drop policy if exists "room_catalog_public_read" on public.room_catalog;
create policy "room_catalog_public_read" on public.room_catalog
  for select using (active = true);

drop policy if exists "room_catalog_staff_read" on public.room_catalog;
create policy "room_catalog_staff_read" on public.room_catalog
  for select using (public.is_staff());

drop policy if exists "room_catalog_staff_write" on public.room_catalog;
create policy "room_catalog_staff_write" on public.room_catalog
  for all using (public.is_staff())
  with check (public.is_staff());

-- Default bookable units (same as guest booking picker)
insert into public.room_catalog (id, type, room_kind, name, description, price, price_unit, sort_order, active) values
  ('small-room-1', 'room', 'small', 'Small Room 1', 'Cozy room ideal for couples or solo guests.', 2500, 'night', 1, true),
  ('small-room-2', 'room', 'small', 'Small Room 2', 'Cozy room ideal for couples or solo guests.', 2500, 'night', 2, true),
  ('small-room-3', 'room', 'small', 'Small Room 3', 'Cozy room ideal for couples or solo guests.', 2500, 'night', 3, true),
  ('small-room-4', 'room', 'small', 'Small Room 4', 'Cozy room ideal for couples or solo guests.', 2500, 'night', 4, true),
  ('small-room-5', 'room', 'small', 'Small Room 5', 'Cozy room ideal for couples or solo guests.', 2500, 'night', 5, true),
  ('small-room-6', 'room', 'small', 'Small Room 6', 'Cozy room ideal for couples or solo guests.', 2500, 'night', 6, true),
  ('small-room-7', 'room', 'small', 'Small Room 7', 'Cozy room ideal for couples or solo guests.', 2500, 'night', 7, true),
  ('small-room-8', 'room', 'small', 'Small Room 8', 'Cozy room ideal for couples or solo guests.', 2500, 'night', 8, true),
  ('big-room-1', 'room', 'big', 'Big Room 1', 'Spacious room with lounge area for families.', 7500, 'night', 9, true),
  ('big-room-2', 'room', 'big', 'Big Room 2', 'Spacious room with lounge area for families.', 7500, 'night', 10, true),
  ('cottage-1', 'cottage', null, 'Cottage 1', 'Shaded open-air cottage near the pool area.', 1000, 'day', 11, true),
  ('cottage-2', 'cottage', null, 'Cottage 2', 'Shaded open-air cottage near the pool area.', 1000, 'day', 12, true),
  ('cottage-3', 'cottage', null, 'Cottage 3', 'Shaded open-air cottage near the pool area.', 1000, 'day', 13, true),
  ('cottage-4', 'cottage', null, 'Cottage 4', 'Shaded open-air cottage near the pool area.', 1000, 'day', 14, true),
  ('cottage-5', 'cottage', null, 'Cottage 5', 'Shaded open-air cottage near the pool area.', 1000, 'day', 15, true),
  ('cottage-6', 'cottage', null, 'Cottage 6', 'Shaded open-air cottage near the pool area.', 1000, 'day', 16, true),
  ('cottage-7', 'cottage', null, 'Cottage 7', 'Shaded open-air cottage near the pool area.', 1000, 'day', 17, true),
  ('cottage-8', 'cottage', null, 'Cottage 8', 'Shaded open-air cottage near the pool area.', 1000, 'day', 18, true),
  ('cottage-9', 'cottage', null, 'Cottage 9', 'Shaded open-air cottage near the pool area.', 1000, 'day', 19, true),
  ('cottage-10', 'cottage', null, 'Cottage 10', 'Shaded open-air cottage near the pool area.', 1000, 'day', 20, true),
  ('event-hall-1', 'hall', null, 'Event Hall 1', 'Elegant hall for celebrations and gatherings.', 10000, 'event', 21, true),
  ('event-hall-2', 'hall', null, 'Event Hall 2', 'Elegant hall for celebrations and gatherings.', 10000, 'event', 22, true),
  ('event-hall-3', 'hall', null, 'Event Hall 3', 'Elegant hall for celebrations and gatherings.', 10000, 'event', 23, true),
  ('event-hall-4', 'hall', null, 'Event Hall 4', 'Elegant hall for celebrations and gatherings.', 10000, 'event', 24, true)
on conflict (id) do nothing;
