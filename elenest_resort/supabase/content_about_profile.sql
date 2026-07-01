-- Resort profile (singleton row) — run AFTER content_about_schema.sql
-- Supabase Dashboard → SQL Editor → paste and run this file only

insert into public.content_about (
  id, kind, name, location, tagline, body, phone, email, sort_order
) values (
  'profile',
  'profile',
  'Elenest Resort',
  'Mataasnakahoy, Batangas',
  'Where happiness checks in and stress checks out.',
  'Leave behind the pressures of daily life and step into a destination where comfort and nature come together. At Elenest Resort, we provide a calm atmosphere, modern facilities, and genuine hospitality to make every stay relaxing and unforgettable. Whether you''re visiting for rest, quality time with loved ones, or a special occasion, Elenest is the perfect place to be.',
  '(043) 461 3457',
  'info@elenestresort.com',
  0
)
on conflict (id) do update set
  kind = excluded.kind,
  name = excluded.name,
  location = excluded.location,
  tagline = excluded.tagline,
  body = excluded.body,
  phone = excluded.phone,
  email = excluded.email,
  sort_order = excluded.sort_order,
  updated_at = now();
