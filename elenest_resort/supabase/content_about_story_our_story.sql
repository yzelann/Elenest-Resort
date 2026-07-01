-- Story card: Our Story — run AFTER content_about_schema.sql
-- Supabase Dashboard → SQL Editor → paste and run this file only

insert into public.content_about (
  id, kind, title, body, image, sort_order
) values (
  'about-story-our-story',
  'story',
  'Born in Mataasnakahoy, Batangas',
  'Today, Elenest welcomes families, barkada groups, and celebration planners looking for a peaceful escape with modern comforts and genuine Filipino hospitality.',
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
