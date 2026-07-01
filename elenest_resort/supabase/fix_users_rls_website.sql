-- Fix "permission denied for table users" (website + mobile share this schema)
-- Run once in Supabase Dashboard → SQL Editor

-- Staff check without RLS recursion on public.users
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

alter table public.users enable row level security;

drop policy if exists "users_select_own" on public.users;
drop policy if exists "users_update_own" on public.users;
drop policy if exists "users_insert_own" on public.users;
drop policy if exists "users_staff_read" on public.users;
drop policy if exists "users_staff_select" on public.users;

create policy "users_select_own"
  on public.users for select
  using (auth.uid() = id);

create policy "users_insert_own"
  on public.users for insert
  with check (auth.uid() = id);

create policy "users_update_own"
  on public.users for update
  using (auth.uid() = id)
  with check (auth.uid() = id);

create policy "users_staff_select"
  on public.users for select
  using (public.is_staff());
