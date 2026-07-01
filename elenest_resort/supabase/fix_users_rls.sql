-- Fix RLS on public.users for Elenest app
-- Paste ALL of this into Supabase SQL Editor and click Run.

-- 1) Auth trigger creates users row (bypasses RLS via security definer)
create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.users (id, email, fullname, role)
  values (
    new.id,
    coalesce(new.email, ''),
    coalesce(
      nullif(new.raw_user_meta_data ->> 'fullname', ''),
      nullif(new.raw_user_meta_data ->> 'full_name', ''),
      nullif(new.raw_user_meta_data ->> 'name', ''),
      split_part(coalesce(new.email, ''), '@', 1)
    ),
    coalesce(nullif(new.raw_user_meta_data ->> 'role', ''), 'guest')
  )
  on conflict (id) do update
    set email = excluded.email,
        fullname = excluded.fullname,
        role = excluded.role,
        updated_at = now();
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_auth_user();

-- 2) RPC used by the app (bypasses RLS safely)
create or replace function public.upsert_user_profile(
  p_fullname text,
  p_email text,
  p_role text default 'guest',
  p_phone text default ''
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'Not authenticated';
  end if;

  insert into public.users (id, email, fullname, role, phone)
  values (
    auth.uid(),
    coalesce(p_email, ''),
    coalesce(nullif(p_fullname, ''), split_part(coalesce(p_email, ''), '@', 1)),
    coalesce(nullif(p_role, ''), 'guest'),
    coalesce(p_phone, '')
  )
  on conflict (id) do update
    set email = excluded.email,
        fullname = excluded.fullname,
        role = excluded.role,
        phone = excluded.phone,
        updated_at = now();
end;
$$;

grant execute on function public.upsert_user_profile(text, text, text, text) to authenticated;

-- 3) Staff check without RLS recursion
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

-- 4) Reset RLS policies on users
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

-- 5) Backfill missing fullname
update public.users
set fullname = split_part(email, '@', 1)
where fullname is null or fullname = '';
