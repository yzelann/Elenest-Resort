-- OTP proxy for iProg SMS (fixes browser CORS on Flutter web).
-- Run in Supabase Dashboard → SQL Editor.
--
-- PostgREST only supports FUNCTIONS (not procedures). pg_net dispatches HTTP
-- after each transaction commits, so send/verify use two RPC calls:
--   1) queue_*  — posts to iProg and returns request_id
--   2) finish_* — waits on net._http_response (separate transaction)

create extension if not exists pg_net with schema extensions;

drop procedure if exists public.send_registration_otp(text);
drop procedure if exists public.verify_registration_otp(text, text);
drop function if exists public.send_registration_otp(text);
drop function if exists public.verify_registration_otp(text, text);
drop function if exists public.queue_send_registration_otp(text);
drop function if exists public.finish_send_registration_otp(bigint);
drop function if exists public.queue_verify_registration_otp(text, text);
drop function if exists public.finish_verify_registration_otp(bigint);

create or replace function public.queue_send_registration_otp(p_phone_number text)
returns bigint
language plpgsql
security definer
set search_path = public
set statement_timeout = '15s'
as $$
declare
  request_id bigint;
  api_token text := '9dcfa7584ef954fa531b3b87fa201d49db20b574';
begin
  if p_phone_number is null or p_phone_number !~ '^09[0-9]{9}$' then
    raise exception 'Enter a valid Philippine mobile number (09XXXXXXXXX).';
  end if;

  select net.http_post(
    url := 'https://www.iprogsms.com/api/v1/otp/send_otp',
    headers := jsonb_build_object('Content-Type', 'application/json'),
    body := jsonb_build_object(
      'api_token', api_token,
      'phone_number', p_phone_number,
      'message', 'Your Elenest Resort verification code is :otp. Valid for 5 minutes. Do not share this code.',
      'expires_in_minutes', 5
    ),
    timeout_milliseconds := 30000
  ) into request_id;

  return request_id;
end;
$$;

create or replace function public.finish_send_registration_otp(p_request_id bigint)
returns void
language plpgsql
security definer
set search_path = public
set statement_timeout = '60s'
as $$
declare
  http_status_code integer;
  http_content text;
  http_error_msg text;
  response_body jsonb;
  api_status text;
begin
  if p_request_id is null then
    raise exception 'Could not send verification code.';
  end if;

  perform net._await_response(p_request_id);

  select status_code, content, error_msg
  into http_status_code, http_content, http_error_msg
  from net._http_response
  where id = p_request_id;

  if http_error_msg is not null then
    raise exception 'Could not send verification code.';
  end if;

  if http_status_code is null
     or http_status_code < 200
     or http_status_code >= 300 then
    raise exception 'Could not send verification code.';
  end if;

  response_body := http_content::jsonb;
  api_status := response_body->>'status';

  if api_status is distinct from 'success'
     and api_status is distinct from '200' then
    raise exception '%', coalesce(
      nullif(trim(response_body->>'message'), ''),
      'Could not send verification code.'
    );
  end if;
end;
$$;

create or replace function public.queue_verify_registration_otp(
  p_phone_number text,
  p_otp_code text
)
returns bigint
language plpgsql
security definer
set search_path = public
set statement_timeout = '15s'
as $$
declare
  request_id bigint;
  api_token text := '9dcfa7584ef954fa531b3b87fa201d49db20b574';
begin
  if p_phone_number is null or p_phone_number !~ '^09[0-9]{9}$' then
    raise exception 'Enter a valid Philippine mobile number (09XXXXXXXXX).';
  end if;

  if p_otp_code is null or length(trim(p_otp_code)) = 0 then
    raise exception 'Enter the verification code from your SMS.';
  end if;

  select net.http_post(
    url := 'https://www.iprogsms.com/api/v1/otp/verify_otp',
    headers := jsonb_build_object('Content-Type', 'application/json'),
    body := jsonb_build_object(
      'api_token', api_token,
      'phone_number', p_phone_number,
      'otp', trim(p_otp_code)
    ),
    timeout_milliseconds := 30000
  ) into request_id;

  return request_id;
end;
$$;

create or replace function public.finish_verify_registration_otp(p_request_id bigint)
returns void
language plpgsql
security definer
set search_path = public
set statement_timeout = '60s'
as $$
declare
  http_status_code integer;
  http_content text;
  http_error_msg text;
  response_body jsonb;
  api_status text;
begin
  if p_request_id is null then
    raise exception 'Invalid or expired verification code.';
  end if;

  perform net._await_response(p_request_id);

  select status_code, content, error_msg
  into http_status_code, http_content, http_error_msg
  from net._http_response
  where id = p_request_id;

  if http_error_msg is not null then
    raise exception 'Invalid or expired verification code.';
  end if;

  if http_status_code is null
     or http_status_code < 200
     or http_status_code >= 300 then
    raise exception 'Invalid or expired verification code.';
  end if;

  response_body := http_content::jsonb;
  api_status := response_body->>'status';

  if api_status is distinct from 'success'
     and api_status is distinct from '200' then
    raise exception '%', coalesce(
      nullif(trim(response_body->>'message'), ''),
      'Invalid or expired verification code.'
    );
  end if;
end;
$$;

revoke all on function public.queue_send_registration_otp(text) from public;
revoke all on function public.finish_send_registration_otp(bigint) from public;
revoke all on function public.queue_verify_registration_otp(text, text) from public;
revoke all on function public.finish_verify_registration_otp(bigint) from public;

grant execute on function public.queue_send_registration_otp(text) to anon, authenticated;
grant execute on function public.finish_send_registration_otp(bigint) to anon, authenticated;
grant execute on function public.queue_verify_registration_otp(text, text) to anon, authenticated;
grant execute on function public.finish_verify_registration_otp(bigint) to anon, authenticated;

notify pgrst, 'reload schema';
