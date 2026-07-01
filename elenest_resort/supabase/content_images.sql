-- Website content image uploads (manager content management)
-- Run in Supabase Dashboard → SQL Editor (fixes "Bucket not found" on upload)

insert into storage.buckets (id, name, public)
values ('content-images', 'content-images', true)
on conflict (id) do update set public = excluded.public;

drop policy if exists "Staff upload content images" on storage.objects;
create policy "Staff upload content images" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'content-images' and public.is_staff());

drop policy if exists "Staff update content images" on storage.objects;
create policy "Staff update content images" on storage.objects
  for update to authenticated
  using (bucket_id = 'content-images' and public.is_staff())
  with check (bucket_id = 'content-images' and public.is_staff());

drop policy if exists "Staff delete content images" on storage.objects;
create policy "Staff delete content images" on storage.objects
  for delete to authenticated
  using (bucket_id = 'content-images' and public.is_staff());

drop policy if exists "Public read content images" on storage.objects;
create policy "Public read content images" on storage.objects
  for select to public
  using (bucket_id = 'content-images');
