BEGIN;

SELECT plan(44);

-- anon and authenticated are real roles. PUBLIC is a pseudo-role, so
-- has_function_privilege() cannot name it. Grantee 0 in the function ACL is PUBLIC.
-- A null proacl means the default ACL, which grants EXECUTE to PUBLIC.
CREATE FUNCTION pg_temp.public_has_execute(function_id regprocedure)
RETURNS boolean
LANGUAGE sql
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM pg_proc AS proc
    CROSS JOIN LATERAL aclexplode(
      COALESCE(proc.proacl, acldefault('f', proc.proowner))
    ) AS acl
    WHERE proc.oid = function_id
      AND acl.grantee = 0
      AND acl.privilege_type = 'EXECUTE'
  );
$$;

-- Only id is NOT NULL without a default on this GoTrue schema.
-- Metadata is present so the test can prove the trigger ignores it.
CREATE FUNCTION pg_temp.insert_user(user_id uuid, user_email text)
RETURNS void
LANGUAGE sql
AS $$
  INSERT INTO auth.users (id, email, raw_user_meta_data)
  VALUES (user_id, user_email, '{"full_name":"Ada"}'::jsonb);
$$;

-- auth.uid() prefers request.jwt.claim.sub and falls back to request.jwt.claims.
-- SET ROLE persists after this function; SET LOCAL would be discarded on return.
CREATE FUNCTION pg_temp.assume_user(user_id uuid)
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
  EXECUTE 'RESET ROLE';
  PERFORM set_config('request.jwt.claim.sub', user_id::text, true);
  PERFORM set_config(
    'request.jwt.claims',
    json_build_object('sub', user_id)::text,
    true
  );
  EXECUTE 'SET ROLE authenticated';
END;
$$;

DO $$
BEGIN
  PERFORM pg_temp.insert_user(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    'owner@example.com'
  );
  PERFORM pg_temp.insert_user(
    'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
    'other@example.com'
  );
END;
$$;

SELECT is(
  (SELECT count(*)::integer FROM public.profiles WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
  1,
  'signup creates one profile'
);

SELECT is(
  (SELECT count(*)::integer FROM public.carts WHERE user_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
  1,
  'signup creates one cart'
);

SELECT ok(
  (
    SELECT
      full_name IS NULL
      AND phone IS NULL
      AND address_line IS NULL
      AND city IS NULL
      AND area IS NULL
    FROM public.profiles
    WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
  ),
  'signup leaves profile fields null when metadata contains a name'
);

DO $$
BEGIN
  PERFORM pg_temp.insert_user(
    'cccccccc-cccc-cccc-cccc-cccccccccccc',
    'cascade@example.com'
  );
END;
$$;

SELECT ok(
  EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = 'cccccccc-cccc-cccc-cccc-cccccccccccc'
  )
  AND EXISTS (
    SELECT 1
    FROM public.carts
    WHERE user_id = 'cccccccc-cccc-cccc-cccc-cccccccccccc'
  ),
  'cascade fixture has a profile and a cart'
);

DO $$
BEGIN
  DELETE FROM auth.users WHERE id = 'cccccccc-cccc-cccc-cccc-cccccccccccc';
END;
$$;

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = 'cccccccc-cccc-cccc-cccc-cccccccccccc'
  )
  AND NOT EXISTS (
    SELECT 1
    FROM public.carts
    WHERE user_id = 'cccccccc-cccc-cccc-cccc-cccccccccccc'
  ),
  'deleting the user removes the profile and the cart'
);

SELECT ok(
  has_column_privilege('authenticated', 'public.profiles', 'full_name', 'UPDATE'),
  'authenticated can update profiles.full_name'
);

SELECT ok(
  has_column_privilege('authenticated', 'public.profiles', 'phone', 'UPDATE'),
  'authenticated can update profiles.phone'
);

SELECT ok(
  has_column_privilege('authenticated', 'public.profiles', 'address_line', 'UPDATE'),
  'authenticated can update profiles.address_line'
);

SELECT ok(
  has_column_privilege('authenticated', 'public.profiles', 'city', 'UPDATE'),
  'authenticated can update profiles.city'
);

SELECT ok(
  has_column_privilege('authenticated', 'public.profiles', 'area', 'UPDATE'),
  'authenticated can update profiles.area'
);

SELECT ok(
  NOT has_column_privilege('authenticated', 'public.profiles', 'id', 'UPDATE'),
  'authenticated cannot update profiles.id'
);

SELECT ok(
  NOT has_column_privilege(
    'authenticated',
    'public.profiles',
    'updated_at',
    'UPDATE'
  ),
  'authenticated cannot update profiles.updated_at'
);

SELECT ok(
  NOT has_table_privilege('authenticated', 'public.profiles', 'INSERT'),
  'authenticated cannot insert profiles'
);

SELECT ok(
  NOT has_table_privilege('authenticated', 'public.profiles', 'DELETE'),
  'authenticated cannot delete profiles'
);

SELECT ok(
  has_table_privilege('authenticated', 'public.carts', 'SELECT'),
  'authenticated can select carts'
);

SELECT ok(
  NOT has_table_privilege('authenticated', 'public.carts', 'INSERT'),
  'authenticated cannot insert carts'
);

SELECT ok(
  NOT has_table_privilege('authenticated', 'public.carts', 'UPDATE'),
  'authenticated cannot update carts'
);

SELECT ok(
  NOT has_table_privilege('authenticated', 'public.carts', 'DELETE'),
  'authenticated cannot delete carts'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
END;
$$;

SELECT is(
  (SELECT count(*)::integer FROM public.profiles),
  1,
  'owner selects only their profile'
);

SELECT is(
  (
    SELECT count(*)::integer
    FROM public.profiles
    WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'
  ),
  0,
  'owner cannot select another profile'
);

DO $$
BEGIN
  UPDATE public.profiles
  SET full_name = 'Ada'
  WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
END;
$$;

SELECT is(
  (
    SELECT full_name
    FROM public.profiles
    WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
  ),
  'Ada',
  'owner update of full_name is stored'
);

-- A data-modifying WITH has to be a top-level statement, not a subquery of is().
DO $$
DECLARE
  updated_count integer;
BEGIN
  WITH updated AS (
    UPDATE public.profiles
    SET full_name = 'nope'
    WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'
    RETURNING 1
  )
  SELECT count(*)::integer INTO updated_count FROM updated;

  PERFORM set_config('boson.owner_update_count', updated_count::text, true);
END;
$$;

SELECT is(
  current_setting('boson.owner_update_count')::integer,
  0,
  'owner update does not change another profile'
);

SELECT throws_ok(
  $$INSERT INTO public.profiles (id) VALUES ('dddddddd-dddd-dddd-dddd-dddddddddddd')$$,
  '42501',
  NULL,
  'authenticated cannot insert a profile'
);

SELECT throws_ok(
  $$DELETE FROM public.profiles WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'$$,
  '42501',
  NULL,
  'authenticated cannot delete a profile'
);

SELECT throws_ok(
  $$UPDATE public.profiles SET id = 'dddddddd-dddd-dddd-dddd-dddddddddddd' WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'$$,
  '42501',
  NULL,
  'authenticated cannot update profiles.id'
);

SELECT throws_ok(
  $$UPDATE public.profiles SET updated_at = now() WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'$$,
  '42501',
  NULL,
  'authenticated cannot update profiles.updated_at'
);

DO $$
BEGIN
  UPDATE public.profiles
  SET phone = NULL
  WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
END;
$$;

SELECT is(
  (
    SELECT phone
    FROM public.profiles
    WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
  ),
  NULL::text,
  'null phone is stored'
);

DO $$
BEGIN
  UPDATE public.profiles
  SET phone = ''
  WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
END;
$$;

SELECT is(
  (
    SELECT phone
    FROM public.profiles
    WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
  ),
  ''::text,
  'empty phone is stored'
);

DO $$
BEGIN
  UPDATE public.profiles
  SET phone = '+201012345678'
  WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
END;
$$;

SELECT is(
  (
    SELECT phone
    FROM public.profiles
    WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
  ),
  '+201012345678',
  'canonical Egyptian mobile is stored'
);

SELECT throws_ok(
  $$UPDATE public.profiles SET phone = '01012345678' WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'$$,
  '23514',
  NULL,
  'local 01 phone is rejected'
);

-- now() is frozen for this transaction, so the trigger can be seen only if a
-- past timestamp is planted while the trigger is off.
DO $$
BEGIN
  EXECUTE 'RESET ROLE';
  ALTER TABLE public.profiles DISABLE TRIGGER profiles_updated_at;
  UPDATE public.profiles
  SET updated_at = '2000-01-01T00:00:00Z'
  WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
  ALTER TABLE public.profiles ENABLE TRIGGER profiles_updated_at;
  PERFORM pg_temp.assume_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
  UPDATE public.profiles
  SET full_name = 'Ada Again'
  WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
END;
$$;

SELECT is(
  (
    SELECT updated_at
    FROM public.profiles
    WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
  ),
  now(),
  'owner update sets profiles.updated_at through the trigger'
);

SELECT is(
  (SELECT count(*)::integer FROM public.carts),
  1,
  'owner selects only their cart'
);

SELECT is(
  (
    SELECT count(*)::integer
    FROM public.carts
    WHERE user_id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'
  ),
  0,
  'owner cannot select another cart'
);

SELECT throws_ok(
  $$INSERT INTO public.carts (user_id) VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa')$$,
  '42501',
  NULL,
  'authenticated cannot insert a cart'
);

SELECT throws_ok(
  $$UPDATE public.carts SET updated_at = now() WHERE user_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'$$,
  '42501',
  NULL,
  'authenticated cannot update a cart'
);

SELECT throws_ok(
  $$DELETE FROM public.carts WHERE user_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'$$,
  '42501',
  NULL,
  'authenticated cannot delete a cart'
);

RESET ROLE;

SET LOCAL ROLE anon;

SELECT throws_ok(
  'SELECT count(*) FROM public.profiles',
  '42501',
  NULL,
  'anon cannot select profiles'
);

SELECT throws_ok(
  'SELECT count(*) FROM public.carts',
  '42501',
  NULL,
  'anon cannot select carts'
);

RESET ROLE;

SELECT ok(
  (
    SELECT proc.prosecdef
    FROM pg_proc AS proc
    JOIN pg_namespace AS namespace ON namespace.oid = proc.pronamespace
    WHERE namespace.nspname = 'public'
      AND proc.proname = 'handle_new_user'
  ),
  'handle_new_user is security definer'
);

SELECT is(
  (
    SELECT proc.proconfig
    FROM pg_proc AS proc
    JOIN pg_namespace AS namespace ON namespace.oid = proc.pronamespace
    WHERE namespace.nspname = 'public'
      AND proc.proname = 'handle_new_user'
  ),
  ARRAY['search_path=public, pg_temp']::text[],
  'handle_new_user search_path is public, pg_temp'
);

SELECT ok(
  NOT has_function_privilege('anon', 'public.handle_new_user()', 'EXECUTE'),
  'anon cannot execute handle_new_user()'
);

SELECT ok(
  NOT has_function_privilege(
    'authenticated',
    'public.handle_new_user()',
    'EXECUTE'
  ),
  'authenticated cannot execute handle_new_user()'
);

SELECT ok(
  NOT pg_temp.public_has_execute('public.handle_new_user()'::regprocedure),
  'PUBLIC has no EXECUTE on handle_new_user()'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM pg_proc AS proc
    JOIN pg_namespace AS namespace ON namespace.oid = proc.pronamespace
    WHERE namespace.nspname = 'public'
      AND has_function_privilege('anon', proc.oid, 'EXECUTE')
  ),
  'anon cannot execute any function in public'
);

SELECT finish();

ROLLBACK;
