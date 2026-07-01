-- About page table, legacy migration, indexes, and RLS
-- Run FIRST in Supabase Dashboard → SQL Editor
--
-- Then run data files (one at a time):
--   content_about_profile.sql
--   content_about_story_*.sql
--   content_about_credential_*.sql
--
-- Each row has:
--   id   — unique text identifier (primary key)
--   kind — profile | story | credential
--
-- Identifier scheme:
--   profile    → id = 'profile' (singleton)
--   story      → id = 'about-story-<slug>'
--   credential → id = 'about-credential-<slug>'

create table if not exists public.content_about (
  id text primary key,
  kind text not null
    check (kind in ('profile', 'story', 'credential')),
  name text,
  location text,
  tagline text,
  phone text,
  email text,
  title text not null default '',
  body text not null default '',
  image text not null default '',
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint content_about_profile_id check (kind <> 'profile' or id = 'profile')
);

-- Upgrade legacy single-row JSON blob (id = 1, column "data") → row-per-card schema
do $$
declare
  legacy jsonb;
  card jsonb;
  card_id text;
  card_kind text;
  card_sort int := 0;
  id_udt name;
  constraint_row record;
begin
  if not exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'content_about'
      and column_name = 'data'
  ) then
    return;
  end if;

  alter table public.content_about add column if not exists kind text;
  alter table public.content_about add column if not exists name text;
  alter table public.content_about add column if not exists location text;
  alter table public.content_about add column if not exists tagline text;
  alter table public.content_about add column if not exists phone text;
  alter table public.content_about add column if not exists email text;
  alter table public.content_about add column if not exists title text not null default '';
  alter table public.content_about add column if not exists body text not null default '';
  alter table public.content_about add column if not exists image text not null default '';
  alter table public.content_about add column if not exists sort_order int not null default 0;
  alter table public.content_about add column if not exists created_at timestamptz not null default now();
  alter table public.content_about add column if not exists updated_at timestamptz not null default now();

  select c.udt_name
  into id_udt
  from information_schema.columns c
  where c.table_schema = 'public'
    and c.table_name = 'content_about'
    and c.column_name = 'id';

  if id_udt = 'text' then
    select data into legacy
    from public.content_about
    where id = '1'
    limit 1;
  elsif id_udt = 'int4' then
    select data into legacy
    from public.content_about
    where id = 1
    limit 1;
  else
    select data into legacy
    from public.content_about
    where id::text = '1'
    limit 1;
  end if;

  -- Drop every check constraint before changing id type; profile check compares id to 'profile' (text).
  for constraint_row in
    select c.conname
    from pg_constraint c
    join pg_class t on t.oid = c.conrelid
    join pg_namespace n on n.oid = t.relnamespace
    where n.nspname = 'public'
      and t.relname = 'content_about'
      and c.contype = 'c'
  loop
    execute format(
      'alter table public.content_about drop constraint %I',
      constraint_row.conname
    );
  end loop;

  if id_udt is distinct from 'text' then
    alter table public.content_about drop constraint if exists content_about_pkey;
    alter table public.content_about alter column id type text using id::text;
    alter table public.content_about add constraint content_about_pkey primary key (id);
  end if;

  if legacy is not null then
    insert into public.content_about (
      id, kind, name, location, tagline, body, phone, email, sort_order, updated_at
    ) values (
      'profile',
      'profile',
      coalesce(legacy ->> 'name', legacy ->> 'resortName', 'Elenest Resort'),
      coalesce(legacy ->> 'location', ''),
      coalesce(legacy ->> 'tagline', ''),
      coalesce(legacy ->> 'description', legacy ->> 'story', ''),
      coalesce(legacy ->> 'phone', ''),
      coalesce(legacy ->> 'email', ''),
      0,
      now()
    )
    on conflict (id) do update set
      kind = excluded.kind,
      name = excluded.name,
      location = excluded.location,
      tagline = excluded.tagline,
      body = excluded.body,
      phone = excluded.phone,
      email = excluded.email,
      updated_at = excluded.updated_at;

    if jsonb_typeof(legacy -> 'cards') = 'array' then
      for card in select * from jsonb_array_elements(legacy -> 'cards')
      loop
        card_id := coalesce(card ->> 'id', 'about-' || gen_random_uuid()::text);
        card_kind := case
          when coalesce(card ->> 'type', 'story') = 'credential' then 'credential'
          else 'story'
        end;
        card_sort := card_sort + 1;

        insert into public.content_about (
          id, kind, title, body, image, sort_order, updated_at
        ) values (
          card_id,
          card_kind,
          coalesce(card ->> 'title', ''),
          coalesce(card ->> 'body', ''),
          coalesce(card ->> 'image_path', card ->> 'image', ''),
          card_sort,
          now()
        )
        on conflict (id) do update set
          kind = excluded.kind,
          title = excluded.title,
          body = excluded.body,
          image = excluded.image,
          sort_order = excluded.sort_order,
          updated_at = excluded.updated_at;
      end loop;
    end if;
  end if;

  delete from public.content_about where id = '1';

  alter table public.content_about drop column if exists data;
end $$;

alter table public.content_about add column if not exists kind text;
alter table public.content_about add column if not exists name text;
alter table public.content_about add column if not exists location text;
alter table public.content_about add column if not exists tagline text;
alter table public.content_about add column if not exists phone text;
alter table public.content_about add column if not exists email text;
alter table public.content_about add column if not exists title text not null default '';
alter table public.content_about add column if not exists body text not null default '';
alter table public.content_about add column if not exists image text not null default '';
alter table public.content_about add column if not exists sort_order int not null default 0;
alter table public.content_about add column if not exists created_at timestamptz not null default now();
alter table public.content_about add column if not exists updated_at timestamptz not null default now();

alter table public.content_about drop constraint if exists content_about_profile_id;

do $$
begin
  if exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'content_about'
      and column_name = 'id'
      and udt_name = 'text'
  ) and not exists (
    select 1
    from pg_constraint
    where conname = 'content_about_profile_id'
      and conrelid = 'public.content_about'::regclass
  ) then
    alter table public.content_about add constraint content_about_profile_id
      check (kind <> 'profile' or id = 'profile');
  end if;
end $$;

create unique index if not exists content_about_one_profile_idx
  on public.content_about (kind)
  where kind = 'profile';

create index if not exists content_about_kind_sort_idx
  on public.content_about (kind, sort_order, updated_at desc);

alter table public.content_about enable row level security;

drop policy if exists "content_about_public_read" on public.content_about;
create policy "content_about_public_read" on public.content_about
  for select using (true);

drop policy if exists "content_about_staff_write" on public.content_about;
create policy "content_about_staff_write" on public.content_about
  for all using (public.is_staff())
  with check (public.is_staff());
