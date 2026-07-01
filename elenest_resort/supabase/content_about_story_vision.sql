-- Story card: Vision — run AFTER content_about_schema.sql
-- Supabase Dashboard → SQL Editor → paste and run this file only

insert into public.content_about (
  id, kind, title, body, image, sort_order
) values (
  'about-story-vision',
  'story',
  'Our Vision',
  'To be Batangas'' trusted destination for restful stays, memorable celebrations, and lasting family memories.',
  '',
  3
)
on conflict (id) do update set
  kind = excluded.kind,
  title = excluded.title,
  body = excluded.body,
  image = excluded.image,
  sort_order = excluded.sort_order,
  updated_at = now();
