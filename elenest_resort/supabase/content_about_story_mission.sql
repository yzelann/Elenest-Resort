-- Story card: Mission — run AFTER content_about_schema.sql
-- Supabase Dashboard → SQL Editor → paste and run this file only

insert into public.content_about (
  id, kind, title, body, image, sort_order
) values (
  'about-story-mission',
  'story',
  'Our Mission',
  'To create a welcoming retreat where guests feel at home, surrounded by nature, comfort, and heartfelt service.',
  '',
  2
)
on conflict (id) do update set
  kind = excluded.kind,
  title = excluded.title,
  body = excluded.body,
  image = excluded.image,
  sort_order = excluded.sort_order,
  updated_at = now();
