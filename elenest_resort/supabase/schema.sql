-- Elenest Resort — Supabase schema (uses public.users for all app logins)
-- Run in Supabase Dashboard → SQL Editor

create extension if not exists "pgcrypto";

-- App user records linked to Supabase Auth (auth.users)
create table if not exists public.users (
  id uuid primary key references auth.users (id) on delete cascade,
  email text not null unique,
  name text not null default '',
  phone text not null default '',
  role text not null default 'customer'
    check (role in ('customer', 'receptionist', 'manager', 'admin')),
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.rooms (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text not null default '',
  price numeric(10, 2) not null default 0,
  capacity int not null default 2,
  rating numeric(3, 1) not null default 5.0,
  created_at timestamptz not null default now()
);

create table if not exists public.reservations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.users (id) on delete set null,
  room_id uuid references public.rooms (id) on delete set null,
  room_name text not null,
  check_in timestamptz not null,
  check_out timestamptz not null,
  adults int not null default 1,
  children int not null default 0,
  total_price numeric(10, 2) not null default 0,
  status text not null default 'pending'
    check (status in ('pending', 'confirmed', 'cancelled')),
  notes text,
  created_at timestamptz not null default now()
);

create table if not exists public.reviews (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.users (id) on delete set null,
  user_name text not null default 'Guest',
  rating numeric(2, 1) not null check (rating >= 1 and rating <= 5),
  comment text not null default '',
  image_url text,
  created_at timestamptz not null default now()
);

-- Guest feedback (website table — same columns as Supabase production)
create table if not exists public.guest_feedback (
  id text primary key,
  user_id uuid references auth.users (id) on delete set null,
  guest_name text not null default 'Guest',
  guest_email text not null default '',
  booking_id text,
  stars int not null check (stars >= 1 and stars <= 5),
  comment text not null default '',
  photo_url text not null default '',
  created_at timestamptz not null default now()
);

create index if not exists guest_feedback_created_at_idx
  on public.guest_feedback (created_at desc);

create table if not exists public.customer_messages (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  email text not null,
  body text not null,
  reply text not null default '',
  created_at timestamptz not null default now()
);

create table if not exists public.resort_info (
  id int primary key default 1 check (id = 1),
  name text not null default 'Elenest Resort',
  location text not null default '',
  tagline text not null default '',
  description text not null default '',
  phone text not null default '',
  email text not null default ''
);

-- Auto-create a public.users row when someone registers via Supabase Auth
create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.users (id, email, name, role)
  values (
    new.id,
    coalesce(new.email, ''),
    coalesce(
      new.raw_user_meta_data ->> 'name',
      new.raw_user_meta_data ->> 'full_name',
      ''
    ),
    coalesce(new.raw_user_meta_data ->> 'role', 'customer')
  )
  on conflict (id) do update
    set email = excluded.email,
        name = excluded.name,
        updated_at = now();
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_auth_user();

-- Row level security
alter table public.users enable row level security;

create or replace function public.is_staff()
returns boolean
language sql
security definer
set search_path = public
stable
as $$
  select exists (
    select 1
    from public.users
    where id = auth.uid()
      and role in ('admin', 'manager', 'receptionist')
  );
$$;

grant execute on function public.is_staff() to authenticated;

alter table public.rooms enable row level security;
alter table public.reservations enable row level security;
alter table public.reviews enable row level security;
alter table public.guest_feedback enable row level security;
alter table public.customer_messages enable row level security;
alter table public.resort_info enable row level security;

drop policy if exists "users_select_own" on public.users;
create policy "users_select_own" on public.users
  for select using (auth.uid() = id);

drop policy if exists "users_update_own" on public.users;
create policy "users_update_own" on public.users
  for update using (auth.uid() = id);

drop policy if exists "users_insert_own" on public.users;
create policy "users_insert_own" on public.users
  for insert with check (auth.uid() = id);

drop policy if exists "users_staff_read" on public.users;
create policy "users_staff_read" on public.users
  for select using (public.is_staff());

drop policy if exists "rooms_public_read" on public.rooms;
create policy "rooms_public_read" on public.rooms
  for select using (true);

drop policy if exists "reservations_select_own" on public.reservations;
create policy "reservations_select_own" on public.reservations
  for select using (auth.uid() = user_id);

drop policy if exists "reservations_insert_own" on public.reservations;
create policy "reservations_insert_own" on public.reservations
  for insert with check (auth.uid() = user_id);

drop policy if exists "reservations_staff_read" on public.reservations;
create policy "reservations_staff_read" on public.reservations
  for select using (
    exists (
      select 1 from public.users staff
      where staff.id = auth.uid()
        and staff.role in ('admin', 'manager', 'receptionist')
    )
  );

drop policy if exists "reservations_staff_update" on public.reservations;
create policy "reservations_staff_update" on public.reservations
  for update using (
    exists (
      select 1 from public.users staff
      where staff.id = auth.uid()
        and staff.role in ('admin', 'manager', 'receptionist')
    )
  );

drop policy if exists "reviews_public_read" on public.reviews;
create policy "reviews_public_read" on public.reviews
  for select using (true);

drop policy if exists "reviews_insert_auth" on public.reviews;
create policy "reviews_insert_auth" on public.reviews
  for insert with check (auth.uid() is not null);

drop policy if exists "guest_feedback_public_read" on public.guest_feedback;
create policy "guest_feedback_public_read" on public.guest_feedback
  for select using (true);

drop policy if exists "guest_feedback_insert_auth" on public.guest_feedback;
create policy "guest_feedback_insert_auth" on public.guest_feedback
  for insert with check (auth.uid() is not null);

drop policy if exists "guest_feedback_staff_update" on public.guest_feedback;
create policy "guest_feedback_staff_update" on public.guest_feedback
  for update using (public.is_staff());

drop policy if exists "messages_public_read" on public.customer_messages;
create policy "messages_public_read" on public.customer_messages
  for select using (true);

drop policy if exists "messages_public_update" on public.customer_messages;
create policy "messages_public_update" on public.customer_messages
  for update using (true);

drop policy if exists "resort_info_public_read" on public.resort_info;
create policy "resort_info_public_read" on public.resort_info
  for select using (true);

insert into public.resort_info (id, name, location, tagline, description, phone, email)
values (
  1,
  'Elenest Resort',
  'Mataasnakahoy, Batangas',
  'Where happiness checks in and stress checks out.',
  'Elenest Resort is a serene getaway in Batangas featuring pools, event facilities, and warm hospitality.',
  '+63 912 345 6789',
  'info@elenestresort.com'
)
on conflict (id) do nothing;

insert into public.rooms (name, description, price, capacity, rating) values
  ('Deluxe Pool View', 'Spacious room with balcony overlooking the resort pool.', 4500, 2, 4.8),
  ('Family Suite', 'Two bedrooms and living area — ideal for families.', 7500, 6, 4.6),
  ('Garden Cottage', 'Cozy standalone cottage surrounded by tropical greenery.', 5500, 4, 4.9)
on conflict do nothing;

-- After creating accounts in Supabase Auth, sync them:
insert into public.users (id, email, name, role)
select
  id,
  coalesce(email, ''),
  coalesce(
    raw_user_meta_data ->> 'name',
    raw_user_meta_data ->> 'full_name',
    split_part(coalesce(email, ''), '@', 1)
  ),
  coalesce(raw_user_meta_data ->> 'role', 'customer')
from auth.users
on conflict (id) do update
  set email = excluded.email,
      name = excluded.name,
      role = excluded.role,
      updated_at = now();

-- Set staff roles in Dashboard → Table Editor → users, or run:
-- update public.users set role = 'admin' where email = 'your-admin@email.com';
