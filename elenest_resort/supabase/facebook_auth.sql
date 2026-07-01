-- Facebook Login setup for Elenest Resort (Supabase + mobile app)
-- Run in Supabase Dashboard → SQL Editor after enabling Facebook Auth provider.
--
-- Supabase Dashboard steps:
-- 1. Authentication → URL Configuration → Redirect URLs — add:
--      com.elenest.elenest_resort://login-callback/
--      (and your web app origin if testing on web)
-- 2. Authentication → Providers → Facebook → Enable
-- 3. Paste Meta App ID + App Secret from https://developers.facebook.com/apps/
-- 4. In Meta App → Facebook Login → Settings → Valid OAuth Redirect URIs — add:
--      https://wstgqfcdpfifkqyrclkx.supabase.co/auth/v1/callback
--
-- Optional: store linked Facebook ID on the profile row for admin visibility.
alter table if exists public.profiles
  add column if not exists facebook_id text;

alter table if exists public.users
  add column if not exists facebook_id text;

create index if not exists profiles_facebook_id_idx
  on public.profiles (facebook_id)
  where facebook_id is not null;

-- Auth trigger: persist facebook_id from sign-up metadata when present.
create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_fullname text;
  v_role text;
  v_facebook_id text;
begin
  v_fullname := coalesce(
    nullif(new.raw_user_meta_data ->> 'fullname', ''),
    nullif(new.raw_user_meta_data ->> 'full_name', ''),
    nullif(new.raw_user_meta_data ->> 'name', ''),
    split_part(coalesce(new.email, ''), '@', 1),
    'Guest'
  );

  v_role := coalesce(nullif(new.raw_user_meta_data ->> 'role', ''), 'guest');
  if v_role = 'customer' then
    v_role := 'guest';
  end if;

  v_facebook_id := nullif(new.raw_user_meta_data ->> 'facebook_id', '');

  insert into public.users (id, email, fullname, role, phone, facebook_id)
  values (
    new.id,
    coalesce(new.email, ''),
    v_fullname,
    v_role,
    coalesce(new.raw_user_meta_data ->> 'phone', ''),
    v_facebook_id
  )
  on conflict (id) do update
    set email = excluded.email,
        fullname = excluded.fullname,
        role = excluded.role,
        phone = excluded.phone,
        facebook_id = coalesce(excluded.facebook_id, public.users.facebook_id),
        updated_at = now();

  return new;
end;
$$;
