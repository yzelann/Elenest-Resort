-- Fix users table for Elenest app (uses fullname + role guest)
-- Paste ALL of this into Supabase SQL Editor and click Run.

update public.users
set fullname = split_part(email, '@', 1)
where fullname is null or fullname = '';

insert into public.users (id, email, fullname, role)
select
  au.id,
  coalesce(au.email, ''),
  coalesce(
    nullif(au.raw_user_meta_data ->> 'fullname', ''),
    nullif(au.raw_user_meta_data ->> 'full_name', ''),
    nullif(au.raw_user_meta_data ->> 'name', ''),
    split_part(coalesce(au.email, ''), '@', 1)
  ),
  coalesce(nullif(au.raw_user_meta_data ->> 'role', ''), 'guest')
from auth.users au
on conflict (id) do update
  set email = excluded.email,
      fullname = excluded.fullname,
      role = excluded.role,
      updated_at = now();

-- Set staff roles (change emails to yours):
-- update public.users set role = 'admin' where email = 'admin@example.com';
-- update public.users set role = 'manager' where email = 'manager@example.com';
-- update public.users set role = 'receptionist' where email = 'reception@example.com';
