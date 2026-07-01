-- CMS tables for FAQs, Activities/Events, and Policies
-- Run in Supabase Dashboard → SQL Editor (after content_about_schema.sql)

create table if not exists public.content_faqs (
  id text primary key,
  question text not null default '',
  answer text not null default '',
  sort_order int not null default 0,
  cta_label text not null default '',
  cta_href text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.content_activities (
  id text primary key,
  type text not null default 'Event',
  title text not null default '',
  date text not null default '',
  description text not null default '',
  badge text not null default '',
  category text not null default 'promo'
    check (category in ('promo', 'past')),
  image text not null default '',
  image_alt text not null default '',
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.policies (
  id text primary key,
  kind text not null default 'general'
    check (kind in ('general', 'pool')),
  title text not null default '',
  description text not null default '',
  image text not null default '',
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists content_faqs_sort_idx
  on public.content_faqs (sort_order, updated_at desc);

create index if not exists content_activities_category_idx
  on public.content_activities (category, updated_at desc);

create index if not exists policies_sort_idx
  on public.policies (sort_order, updated_at desc);

alter table public.content_faqs enable row level security;
alter table public.content_activities enable row level security;
alter table public.policies enable row level security;

drop policy if exists "content_faqs_public_read" on public.content_faqs;
create policy "content_faqs_public_read" on public.content_faqs
  for select using (true);

drop policy if exists "content_faqs_staff_write" on public.content_faqs;
create policy "content_faqs_staff_write" on public.content_faqs
  for all using (public.is_staff())
  with check (public.is_staff());

drop policy if exists "content_activities_public_read" on public.content_activities;
create policy "content_activities_public_read" on public.content_activities
  for select using (true);

drop policy if exists "content_activities_staff_write" on public.content_activities;
create policy "content_activities_staff_write" on public.content_activities
  for all using (public.is_staff())
  with check (public.is_staff());

drop policy if exists "policies_public_read" on public.policies;
create policy "policies_public_read" on public.policies
  for select using (true);

drop policy if exists "policies_staff_write" on public.policies;
create policy "policies_staff_write" on public.policies
  for all using (public.is_staff())
  with check (public.is_staff());

-- Seed default FAQs
insert into public.content_faqs (id, question, answer, sort_order) values
  ('faq-checkin', 'What are check-in and check-out times?', 'Check-in from 2:00 PM. Check-out by 12:00 NN unless late checkout is arranged.', 1),
  ('faq-outside-food', 'Can we bring outside food?', 'Outside food may be limited for certain packages — contact reservations when booking.', 2),
  ('faq-pool', 'Is the pool open for day tours?', 'Yes. Pool hours are 8:00 AM to 10:00 PM daily for guests and day-use visitors.', 3),
  ('faq-event-hall', 'How do I book an event hall?', 'Use Book Now or Contact Us with your event date, headcount, and setup needs.', 4),
  ('faq-walkins', 'Do you accept walk-ins?', 'Walk-ins are welcome subject to availability. Booking ahead is recommended on weekends.', 5)
on conflict (id) do nothing;

-- Seed default policies
insert into public.policies (id, kind, title, description, sort_order) values
  ('pol-outside-food', 'general', 'Outside Food Policy', 'Outside food and beverages may be limited in certain venues or packages—ask reservations when booking events or catered stays.', 1),
  ('pol-pool', 'pool', 'Pool Safety Rules', 'Swimming pool hours: 8:00 AM to 10:00 PM only. Children under 12 must have an adult present at the pool deck.', 2),
  ('pol-checkin', 'general', 'Check-in & Check-out', 'Present a valid government ID at reception. Late checkout may be arranged subject to availability and a modest fee.', 3),
  ('pol-conduct', 'general', 'Cleanliness & Conduct', 'Quiet hours: typically 10:00 PM–7:00 AM. Keep music and gatherings at considerate levels.', 4)
on conflict (id) do nothing;

-- Seed default activities
insert into public.content_activities (id, type, title, date, description, category, sort_order) values
  ('act-swimming', 'Activity', 'Swimming', 'Daily 8 AM – 10 PM', 'Enjoy the resort pool with family and friends.', 'promo', 1),
  ('act-events', 'Event', 'Events & Parties', 'Year-round', 'Birthdays, reunions, and corporate gatherings in our event hall.', 'promo', 2),
  ('act-photos', 'Activity', 'Photo Spots', 'Anytime', 'Scenic gardens, pool deck, and sunset views perfect for memories.', 'promo', 3),
  ('act-dining', 'Activity', 'Group Dining', 'On request', 'Shared meals and barkada setups available with advance notice.', 'promo', 4),
  ('act-nature', 'Activity', 'Nature Walks', 'Daytime', 'Explore Mataasnakahoy surroundings and fresh mountain air.', 'promo', 5),
  ('act-weekend', 'Activity', 'Weekend Stays', 'Fri – Sun', 'Overnight rooms for couples, families, and solo travelers.', 'promo', 6)
on conflict (id) do nothing;
