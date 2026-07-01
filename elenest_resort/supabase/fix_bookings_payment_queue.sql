-- Fix mobile booking → Payment Management queue (run once in Supabase SQL Editor)
-- Bookings require sign-in (existing "Guests insert own bookings" RLS policy).

-- ---------------------------------------------------------------------------
-- 1. Remove anonymous booking insert if it was added earlier
-- ---------------------------------------------------------------------------
drop policy if exists "Public submit booking" on public.bookings;

-- ---------------------------------------------------------------------------
-- 2. Staff helpers (profiles + legacy users) and booking read/update access
-- ---------------------------------------------------------------------------
create or replace function public.is_staff()
returns boolean
language sql
security definer
set search_path = public
stable
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = auth.uid()
      and p.role in ('admin', 'manager', 'receptionist')
  )
  or exists (
    select 1
    from public.users u
    where u.id = auth.uid()
      and u.role in ('admin', 'manager', 'receptionist')
  );
$$;

grant execute on function public.is_staff() to authenticated;

create or replace function public.get_staff_bookings()
returns setof public.bookings
language sql
security definer
set search_path = public
stable
as $$
  select b.*
  from public.bookings b
  where public.is_staff()
  order by b.submitted_at desc nulls last;
$$;

grant execute on function public.get_staff_bookings() to authenticated;

drop policy if exists "Staff update bookings" on public.bookings;
create policy "Staff update bookings" on public.bookings
  for update
  using (public.is_staff())
  with check (public.is_staff());

create or replace function public.update_staff_booking(
  p_booking_id uuid,
  p_updates jsonb
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  merged_payload jsonb;
begin
  if not public.is_staff() then
    raise exception 'Not authorized';
  end if;

  if not exists (select 1 from public.bookings where id = p_booking_id) then
    raise exception 'Booking not found';
  end if;

  if p_updates ? 'payload' then
    select coalesce(payload, '{}'::jsonb)
    into merged_payload
    from public.bookings
    where id = p_booking_id;

    p_updates := (p_updates - 'payload')
      || jsonb_build_object('payload', merged_payload || (p_updates -> 'payload'));
  end if;

  update public.bookings b
  set
    status = coalesce(p_updates ->> 'status', b.status),
    payment_status = coalesce(p_updates ->> 'payment_status', b.payment_status),
    payment_verified_by = case
      when p_updates ? 'payment_verified_by' then p_updates ->> 'payment_verified_by'
      else b.payment_verified_by
    end,
    payment_verified_at = case
      when p_updates ? 'payment_verified_at' then nullif(p_updates ->> 'payment_verified_at', '')::timestamptz
      else b.payment_verified_at
    end,
    manager_approved_by = case
      when p_updates ? 'manager_approved_by' then p_updates ->> 'manager_approved_by'
      else b.manager_approved_by
    end,
    manager_approved_at = case
      when p_updates ? 'manager_approved_at' then nullif(p_updates ->> 'manager_approved_at', '')::timestamptz
      else b.manager_approved_at
    end,
    payload = coalesce(p_updates -> 'payload', b.payload),
    updated_at = coalesce(
      nullif(p_updates ->> 'updated_at', '')::timestamptz,
      now()
    )
  where b.id = p_booking_id;
end;
$$;

grant execute on function public.update_staff_booking(uuid, jsonb) to authenticated;

-- ---------------------------------------------------------------------------
-- 3. Realtime on bookings so Payment Management refreshes when receipts arrive
-- ---------------------------------------------------------------------------
do $$
begin
  alter publication supabase_realtime add table public.bookings;
exception
  when duplicate_object then null;
  when others then null;
end $$;

-- ---------------------------------------------------------------------------
-- 4. Optional: payment proof storage bucket (receipt images, not base64 in JSON)
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('payment-proofs', 'payment-proofs', false)
on conflict (id) do nothing;

drop policy if exists "Guests upload payment proofs" on storage.objects;
create policy "Guests upload payment proofs" on storage.objects
  for insert
  with check (bucket_id = 'payment-proofs' and auth.uid() is not null);

drop policy if exists "Staff read payment proofs" on storage.objects;
create policy "Staff read payment proofs" on storage.objects
  for select
  using (bucket_id = 'payment-proofs' and public.is_staff());

drop policy if exists "Guests read own payment proofs" on storage.objects;
create policy "Guests read own payment proofs" on storage.objects
  for select
  using (bucket_id = 'payment-proofs' and auth.uid() is not null);
