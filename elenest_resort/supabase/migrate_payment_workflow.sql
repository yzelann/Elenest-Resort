-- Payment workflow columns for centralized receipt verification.
-- Run in Supabase Dashboard → SQL Editor after schema.sql.

alter table public.reservations
  add column if not exists workflow text not null default 'pending',
  add column if not exists payment_status text not null default 'none',
  add column if not exists payment_method text,
  add column if not exists payment_type text,
  add column if not exists amount_paid numeric(10, 2),
  add column if not exists proof_storage_path text,
  add column if not exists hold_expires_at timestamptz,
  add column if not exists verified_at timestamptz,
  add column if not exists verified_by text,
  add column if not exists guest_name text,
  add column if not exists guest_phone text,
  add column if not exists guest_email text;

-- Ensure reservations stay on realtime publication.
alter publication supabase_realtime add table public.reservations;
