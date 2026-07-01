-- Enable Supabase Realtime for CMS content tables
-- Run in Supabase Dashboard → SQL Editor (after content_modules_schema.sql)

do $$
begin
  alter publication supabase_realtime add table public.content_about;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter publication supabase_realtime add table public.content_faqs;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter publication supabase_realtime add table public.content_activities;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter publication supabase_realtime add table public.policies;
exception
  when duplicate_object then null;
end $$;
