-- Auto-cancel down-payment bookings when the 3-hour arrival window expires.
-- Run once in Supabase SQL Editor.

create or replace function public.expire_stale_payment_holds()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  cancelled_count integer := 0;
begin
  update public.bookings b
  set
    status = 'Cancelled',
    payment_status = 'rejected',
    payload = coalesce(b.payload, '{}'::jsonb)
      || jsonb_build_object(
        'workflow', 'cancelled',
        'hold_expires_at', null
      ),
    updated_at = now()
  where coalesce(b.payload ->> 'hold_expires_at', '') <> ''
    and (b.payload ->> 'hold_expires_at')::timestamptz <= now()
    and lower(coalesce(b.payload ->> 'payment_type', '')) like '%down%'
    and coalesce(b.payload ->> 'workflow', '') in ('confirmed', 'approved', 'payment_rejected')
    and lower(coalesce(b.status, '')) <> 'cancelled';

  get diagnostics cancelled_count = row_count;
  return cancelled_count;
end;
$$;

grant execute on function public.expire_stale_payment_holds() to authenticated;
