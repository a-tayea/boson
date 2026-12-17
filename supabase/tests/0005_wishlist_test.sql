BEGIN;

SELECT plan(14);

-- Only id is NOT NULL without a default on this GoTrue schema.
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

CREATE FUNCTION pg_temp.become_owner()
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
  EXECUTE 'RESET ROLE';
END;
$$;

DO $$
BEGIN
  PERFORM pg_temp.insert_user(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    'wish-owner@example.com'
  );
  PERFORM pg_temp.insert_user(
    'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
    'wish-other@example.com'
  );
  PERFORM pg_temp.insert_user(
    'dddddddd-dddd-dddd-dddd-dddddddddddd',
    'wish-cascade@example.com'
  );
END;
$$;

INSERT INTO public.categories (id, name, slug)
VALUES (
  'ca000000-0000-0000-0000-000000000002',
  'Wishlist tests',
  'wish-tests'
);

INSERT INTO public.products (id, category_id, name, is_active)
VALUES
  (
    '21000000-0000-0000-0000-000000000001',
    'ca000000-0000-0000-0000-000000000002',
    'Wishlist active',
    true
  ),
  (
    '21000000-0000-0000-0000-000000000002',
    'ca000000-0000-0000-0000-000000000002',
    'Wishlist inactive',
    false
  );

SELECT has_index(
  'public',
  'wishlist_items',
  'idx_wishlist_user_created',
  'wishlist_items has a user and created_at index'
);

SELECT ok(
  has_table_privilege('authenticated', 'public.wishlist_items', 'SELECT')
  AND has_table_privilege('authenticated', 'public.wishlist_items', 'INSERT')
  AND NOT has_table_privilege('authenticated', 'public.wishlist_items', 'UPDATE')
  AND has_table_privilege('authenticated', 'public.wishlist_items', 'DELETE'),
  'authenticated has select, insert, and delete on wishlist_items'
);

SELECT ok(
  NOT has_table_privilege('anon', 'public.wishlist_items', 'SELECT')
  AND NOT has_table_privilege('anon', 'public.wishlist_items', 'INSERT')
  AND NOT has_table_privilege('anon', 'public.wishlist_items', 'UPDATE')
  AND NOT has_table_privilege('anon', 'public.wishlist_items', 'DELETE'),
  'anon has no privileges on wishlist_items'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
END;
$$;

SELECT lives_ok(
  $$INSERT INTO public.wishlist_items (user_id, product_id)
    VALUES (
      'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
      '21000000-0000-0000-0000-000000000001'
    )$$,
  'a user inserts their own active product'
);

SELECT is(
  (SELECT count(*)::integer FROM public.wishlist_items),
  1,
  'a user reads their own wishlist row'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');
END;
$$;

SELECT lives_ok(
  $$INSERT INTO public.wishlist_items (user_id, product_id)
    VALUES (
      'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
      '21000000-0000-0000-0000-000000000001'
    )$$,
  'the other user inserts their own active product'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
END;
$$;

SELECT is(
  (
    SELECT count(*)::integer
    FROM public.wishlist_items
    WHERE user_id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'
  ),
  0,
  'a user cannot read another wishlist'
);

SELECT throws_ok(
  $$INSERT INTO public.wishlist_items (user_id, product_id)
    VALUES (
      'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
      '21000000-0000-0000-0000-000000000001'
    )$$,
  '42501',
  NULL,
  'a user cannot insert another user wishlist row'
);

CREATE FUNCTION pg_temp.deleted_other_count()
RETURNS integer
LANGUAGE sql
AS $$
  WITH deleted AS (
    DELETE FROM public.wishlist_items
    WHERE user_id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'
      AND product_id = '21000000-0000-0000-0000-000000000001'
    RETURNING 1
  )
  SELECT count(*)::integer FROM deleted;
$$;

SELECT is(
  pg_temp.deleted_other_count(),
  0,
  'a user delete does not remove another wishlist row'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT is(
  (
    SELECT count(*)::integer
    FROM public.wishlist_items
    WHERE user_id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'
  ),
  1,
  'the other wishlist row is still present'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
END;
$$;

SELECT throws_ok(
  $$INSERT INTO public.wishlist_items (user_id, product_id)
    VALUES (
      'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
      '21000000-0000-0000-0000-000000000002'
    )$$,
  '42501',
  NULL,
  'insert of an inactive product is rejected'
);

SELECT throws_ok(
  $$UPDATE public.wishlist_items
    SET created_at = now()
    WHERE user_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'$$,
  '42501',
  NULL,
  'authenticated cannot update a wishlist row'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('dddddddd-dddd-dddd-dddd-dddddddddddd');
END;
$$;

SELECT lives_ok(
  $$INSERT INTO public.wishlist_items (user_id, product_id)
    VALUES (
      'dddddddd-dddd-dddd-dddd-dddddddddddd',
      '21000000-0000-0000-0000-000000000001'
    )$$,
  'the cascade user inserts their own active product'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
  DELETE FROM auth.users
  WHERE id = 'dddddddd-dddd-dddd-dddd-dddddddddddd';
END;
$$;

SELECT is(
  (
    SELECT count(*)::integer
    FROM public.wishlist_items
    WHERE user_id = 'dddddddd-dddd-dddd-dddd-dddddddddddd'
  ),
  0,
  'deleting the user removes wishlist rows'
);

SELECT finish();

ROLLBACK;
