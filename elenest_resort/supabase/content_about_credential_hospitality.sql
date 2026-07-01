-- Credential card — run AFTER content_about_schema.sql
-- Supabase Dashboard → SQL Editor → paste and run this file only
-- Optional: set image to a path in the content-images bucket after upload

insert into public.content_about (
  id, kind, title, body, image, sort_order
) values (
  'about-credential-hospitality',
  'credential',
  'Warm Filipino Hospitality',
  'Our team is dedicated to making every guest feel welcome from check-in to checkout.',
  '',
  1
)
on conflict (id) do update set
  kind = excluded.kind,
  title = excluded.title,
  body = excluded.body,
  image = excluded.image,
  sort_order = excluded.sort_order,
  updated_at = now();
