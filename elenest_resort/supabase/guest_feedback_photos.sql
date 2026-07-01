-- Optional patches for existing public.guest_feedback (website table already exists)
-- Run only the sections you need in Supabase Dashboard → SQL Editor

-- ---------------------------------------------------------------------------
-- 1. Photo storage bucket (for Feedback tab + logout photo uploads)
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('guest-feedback-photos', 'guest-feedback-photos', true)
on conflict (id) do nothing;

drop policy if exists "Guests upload feedback photos" on storage.objects;
create policy "Guests upload feedback photos" on storage.objects
  for insert
  with check (bucket_id = 'guest-feedback-photos' and auth.uid() is not null);

drop policy if exists "Public read feedback photos" on storage.objects;
create policy "Public read feedback photos" on storage.objects
  for select
  using (bucket_id = 'guest-feedback-photos');

-- ---------------------------------------------------------------------------
-- 2. RLS (if not already enabled on your table)
-- ---------------------------------------------------------------------------
alter table public.guest_feedback enable row level security;

drop policy if exists "guest_feedback_public_read" on public.guest_feedback;
create policy "guest_feedback_public_read" on public.guest_feedback
  for select using (true);

drop policy if exists "guest_feedback_insert_auth" on public.guest_feedback;
create policy "guest_feedback_insert_auth" on public.guest_feedback
  for insert with check (auth.uid() is not null);

-- ---------------------------------------------------------------------------
-- 3. Optional: track logout vs in-app reviews (not on website table today)
-- ---------------------------------------------------------------------------
-- alter table public.guest_feedback add column if not exists source text;
-- update public.guest_feedback set source = 'review' where source is null;
-- alter table public.guest_feedback alter column source set default 'review';
