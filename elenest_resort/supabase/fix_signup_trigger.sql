-- FIX: "Database error saving new user" on signup
-- Paste ALL of this into Supabase Dashboard → SQL Editor → Run

-- 1) Ensure public.users matches the Flutter app (fullname + guest role)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'users' AND column_name = 'fullname'
  ) THEN
    IF EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name = 'users' AND column_name = 'name'
    ) THEN
      ALTER TABLE public.users RENAME COLUMN name TO fullname;
    ELSE
      ALTER TABLE public.users ADD COLUMN fullname text NOT NULL DEFAULT '';
    END IF;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'users' AND column_name = 'phone'
  ) THEN
    ALTER TABLE public.users ADD COLUMN phone text NOT NULL DEFAULT '';
  ELSE
    ALTER TABLE public.users ALTER COLUMN phone SET DEFAULT '';
    UPDATE public.users SET phone = '' WHERE phone IS NULL;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'users' AND column_name = 'updated_at'
  ) THEN
    ALTER TABLE public.users ADD COLUMN updated_at timestamptz NOT NULL DEFAULT now();
  END IF;
END $$;

-- 2) Remove old role checks that block "guest"
DO $$
DECLARE r record;
BEGIN
  FOR r IN
    SELECT con.conname
    FROM pg_constraint con
    JOIN pg_class rel ON rel.oid = con.conrelid
    JOIN pg_namespace nsp ON nsp.oid = rel.relnamespace
    WHERE nsp.nspname = 'public'
      AND rel.relname = 'users'
      AND con.contype = 'c'
      AND pg_get_constraintdef(con.oid) ILIKE '%role%'
  LOOP
    EXECUTE format('ALTER TABLE public.users DROP CONSTRAINT IF EXISTS %I', r.conname);
  END LOOP;
END $$;

ALTER TABLE public.users DROP CONSTRAINT IF EXISTS users_role_check;
ALTER TABLE public.users ADD CONSTRAINT users_role_check
  CHECK (role IN ('guest', 'customer', 'receptionist', 'manager', 'admin'));

UPDATE public.users SET role = 'guest' WHERE role = 'customer';

UPDATE public.users
SET fullname = split_part(email, '@', 1)
WHERE fullname IS NULL OR fullname = '';

-- 3) Auth trigger — creates profile when someone signs up (fixes signup error)
CREATE OR REPLACE FUNCTION public.handle_new_auth_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_fullname text;
  v_role text;
BEGIN
  v_fullname := coalesce(
    nullif(new.raw_user_meta_data ->> 'fullname', ''),
    nullif(new.raw_user_meta_data ->> 'full_name', ''),
    nullif(new.raw_user_meta_data ->> 'name', ''),
    split_part(coalesce(new.email, ''), '@', 1),
    'Guest'
  );

  v_role := coalesce(nullif(new.raw_user_meta_data ->> 'role', ''), 'guest');
  IF v_role = 'customer' THEN
    v_role := 'guest';
  END IF;

  INSERT INTO public.users (id, email, fullname, role, phone)
  VALUES (
    new.id,
    coalesce(new.email, ''),
    v_fullname,
    v_role,
    coalesce(new.raw_user_meta_data ->> 'phone', '')
  )
  ON CONFLICT (id) DO UPDATE
    SET email = excluded.email,
        fullname = excluded.fullname,
        role = excluded.role,
        phone = excluded.phone,
        updated_at = now();

  RETURN new;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_auth_user();

-- 4) RPC used by the app after login / signup
CREATE OR REPLACE FUNCTION public.upsert_user_profile(
  p_fullname text,
  p_email text,
  p_role text DEFAULT 'guest',
  p_phone text DEFAULT ''
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;

  v_role := coalesce(nullif(p_role, ''), 'guest');
  IF v_role = 'customer' THEN
    v_role := 'guest';
  END IF;

  INSERT INTO public.users (id, email, fullname, role, phone)
  VALUES (
    auth.uid(),
    coalesce(p_email, ''),
    coalesce(nullif(p_fullname, ''), split_part(coalesce(p_email, ''), '@', 1), 'Guest'),
    v_role,
    coalesce(p_phone, '')
  )
  ON CONFLICT (id) DO UPDATE
    SET email = excluded.email,
        fullname = excluded.fullname,
        role = excluded.role,
        phone = excluded.phone,
        updated_at = now();
END;
$$;

GRANT EXECUTE ON FUNCTION public.upsert_user_profile(text, text, text, text) TO authenticated;

-- 5) RLS (safe read/update own row)
CREATE OR REPLACE FUNCTION public.is_staff()
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.users
    WHERE id = auth.uid()
      AND role IN ('admin', 'manager', 'receptionist')
  );
$$;

GRANT EXECUTE ON FUNCTION public.is_staff() TO authenticated;

ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "users_select_own" ON public.users;
DROP POLICY IF EXISTS "users_update_own" ON public.users;
DROP POLICY IF EXISTS "users_insert_own" ON public.users;
DROP POLICY IF EXISTS "users_staff_read" ON public.users;
DROP POLICY IF EXISTS "users_staff_select" ON public.users;

CREATE POLICY "users_select_own"
  ON public.users FOR SELECT
  USING (auth.uid() = id);

CREATE POLICY "users_insert_own"
  ON public.users FOR INSERT
  WITH CHECK (auth.uid() = id);

CREATE POLICY "users_update_own"
  ON public.users FOR UPDATE
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

CREATE POLICY "users_staff_select"
  ON public.users FOR SELECT
  USING (public.is_staff());

-- 6) Sync any existing auth users into public.users
INSERT INTO public.users (id, email, fullname, role, phone)
SELECT
  au.id,
  coalesce(au.email, ''),
  coalesce(
    nullif(au.raw_user_meta_data ->> 'fullname', ''),
    nullif(au.raw_user_meta_data ->> 'full_name', ''),
    nullif(au.raw_user_meta_data ->> 'name', ''),
    split_part(coalesce(au.email, ''), '@', 1),
    'Guest'
  ),
  CASE
    WHEN coalesce(nullif(au.raw_user_meta_data ->> 'role', ''), 'guest') = 'customer'
      THEN 'guest'
    ELSE coalesce(nullif(au.raw_user_meta_data ->> 'role', ''), 'guest')
  END,
  coalesce(au.raw_user_meta_data ->> 'phone', '')
FROM auth.users au
ON CONFLICT (id) DO UPDATE
  SET email = excluded.email,
      fullname = excluded.fullname,
      role = excluded.role,
      phone = excluded.phone,
      updated_at = now();

-- Optional: set staff role after signup (uncomment and edit email):
-- UPDATE public.users SET role = 'admin' WHERE email = 'lhoyfloro@gmail.com';
