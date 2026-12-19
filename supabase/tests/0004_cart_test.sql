BEGIN;

SELECT plan(71);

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

-- anon cannot execute these functions, so the body never runs for that role.
-- A null auth.uid() is what raises NOT_AUTHENTICATED. Keep the authenticated
-- grant and clear the JWT claims.
CREATE FUNCTION pg_temp.assume_anon()
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
  EXECUTE 'RESET ROLE';
  PERFORM set_config('request.jwt.claim.sub', '', true);
  PERFORM set_config('request.jwt.claims', '', true);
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

-- A statement that does not throw returns nulls, so the hint assertion fails.
CREATE FUNCTION pg_temp.call_error(
  statement text,
  OUT err_state text,
  OUT err_hint text
)
RETURNS record
LANGUAGE plpgsql
AS $$
BEGIN
  EXECUTE statement;
  err_state := NULL;
  err_hint := NULL;
EXCEPTION WHEN OTHERS THEN
  GET STACKED DIAGNOSTICS
    err_state = RETURNED_SQLSTATE,
    err_hint = PG_EXCEPTION_HINT;
END;
$$;

CREATE FUNCTION pg_temp.project_line(elem jsonb)
RETURNS jsonb
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT jsonb_build_object(
    'id', elem->>'id',
    'created_at', to_char(
      (elem->>'created_at')::timestamptz AT TIME ZONE 'UTC',
      'YYYY-MM-DD"T"HH24:MI:SS"Z"'
    ),
    'variant_id', elem->>'variant_id',
    'product_id', elem->>'product_id',
    'quantity', (elem->>'quantity')::int,
    'unit_price_piasters', (elem->>'unit_price_piasters')::int,
    'name', elem->>'name',
    'color', elem->>'color',
    'storage_or_size', elem->>'storage_or_size',
    'thumbnail_path', elem->>'thumbnail_path',
    'stock', (elem->>'stock')::int,
    'is_available', (elem->>'is_available')::boolean,
    'is_short', (elem->>'is_short')::boolean
  );
$$;

CREATE FUNCTION pg_temp.project_cart(cart jsonb)
RETURNS jsonb
LANGUAGE sql
STABLE
AS $$
  SELECT coalesce(
    jsonb_agg(pg_temp.project_line(elem) ORDER BY ord),
    '[]'::jsonb
  )
  FROM jsonb_array_elements(cart) WITH ORDINALITY AS t(elem, ord);
$$;

CREATE FUNCTION pg_temp.stored_quantity(cart_user uuid, item_variant uuid)
RETURNS integer
LANGUAGE sql
STABLE
AS $$
  SELECT cart_items.quantity
  FROM public.cart_items
  JOIN public.carts ON carts.id = cart_items.cart_id
  WHERE carts.user_id = cart_user
    AND cart_items.variant_id = item_variant;
$$;

CREATE FUNCTION pg_temp.stored_count(cart_user uuid, item_variant uuid)
RETURNS integer
LANGUAGE sql
STABLE
AS $$
  SELECT count(*)::integer
  FROM public.cart_items
  JOIN public.carts ON carts.id = cart_items.cart_id
  WHERE carts.user_id = cart_user
    AND cart_items.variant_id = item_variant;
$$;

CREATE FUNCTION pg_temp.clear_items(cart_user uuid)
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
  EXECUTE 'RESET ROLE';
  DELETE FROM public.cart_items
  WHERE cart_id IN (
    SELECT id FROM public.carts WHERE user_id = cart_user
  );
END;
$$;

DO $$
BEGIN
  PERFORM pg_temp.insert_user(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    'cart-owner@example.com'
  );
  PERFORM pg_temp.insert_user(
    'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
    'cart-other@example.com'
  );
  PERFORM pg_temp.insert_user(
    'cccccccc-cccc-cccc-cccc-cccccccccccc',
    'cart-empty@example.com'
  );
END;
$$;

INSERT INTO public.categories (id, name, slug)
VALUES (
  'ca000000-0000-0000-0000-000000000001',
  'Cart tests',
  'cart-tests'
);

INSERT INTO public.products (id, category_id, name, is_active)
VALUES
  (
    '11000000-0000-0000-0000-000000000001',
    'ca000000-0000-0000-0000-000000000001',
    'Cart active',
    true
  ),
  (
    '11000000-0000-0000-0000-000000000002',
    'ca000000-0000-0000-0000-000000000001',
    'Cart inactive',
    false
  );

INSERT INTO public.product_variants (
  id, product_id, color, storage_or_size, price_piasters, stock,
  thumbnail_path, is_active
)
VALUES
  (
    'f1000000-0000-0000-0000-000000000001',
    '11000000-0000-0000-0000-000000000001',
    'Black', '128 GB', 10000, 20, 'cart/in.png', true
  ),
  (
    'f1000000-0000-0000-0000-000000000002',
    '11000000-0000-0000-0000-000000000001',
    'Blue', '256 GB', 20000, 5, 'cart/off.png', false
  ),
  (
    'f1000000-0000-0000-0000-000000000003',
    '11000000-0000-0000-0000-000000000002',
    'Red', '64 GB', 30000, 8, 'cart/poff.png', true
  ),
  (
    'f1000000-0000-0000-0000-000000000004',
    '11000000-0000-0000-0000-000000000001',
    'Green', '32 GB', 40000, 0, 'cart/zero.png', true
  ),
  (
    'f1000000-0000-0000-0000-000000000005',
    '11000000-0000-0000-0000-000000000001',
    'Gold', '512 GB', 50000, 2, 'cart/short.png', true
  ),
  (
    'f1000000-0000-0000-0000-000000000006',
    '11000000-0000-0000-0000-000000000001',
    'Silver', '1 TB', 60000, 20, 'cart/cap.png', true
  ),
  (
    'f1000000-0000-0000-0000-000000000007',
    '11000000-0000-0000-0000-000000000001',
    'White', '16 GB', 7000, 4, 'cart/early.png', true
  ),
  (
    'f1000000-0000-0000-0000-000000000008',
    '11000000-0000-0000-0000-000000000001',
    'Gray', '8 GB', 8000, 4, 'cart/late.png', true
  );

-- Earlier created_at has the higher id, so id order alone would be wrong.
INSERT INTO public.cart_items (id, cart_id, variant_id, quantity, created_at)
SELECT
  lines.id,
  carts.id,
  lines.variant_id,
  lines.quantity,
  lines.created_at
FROM public.carts
JOIN (
  VALUES
    (
      'a1000000-0000-0000-0000-000000000001'::uuid,
      'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid,
      'f1000000-0000-0000-0000-000000000001'::uuid,
      2,
      '2026-01-01 00:00:00+00'::timestamptz
    ),
    (
      'a1000000-0000-0000-0000-000000000002'::uuid,
      'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid,
      'f1000000-0000-0000-0000-000000000002'::uuid,
      1,
      '2026-01-02 00:00:00+00'::timestamptz
    ),
    (
      'a1000000-0000-0000-0000-000000000003'::uuid,
      'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid,
      'f1000000-0000-0000-0000-000000000003'::uuid,
      1,
      '2026-01-03 00:00:00+00'::timestamptz
    ),
    (
      'a1000000-0000-0000-0000-000000000004'::uuid,
      'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid,
      'f1000000-0000-0000-0000-000000000004'::uuid,
      1,
      '2026-01-04 00:00:00+00'::timestamptz
    ),
    (
      'a1000000-0000-0000-0000-000000000005'::uuid,
      'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid,
      'f1000000-0000-0000-0000-000000000005'::uuid,
      5,
      '2026-01-05 00:00:00+00'::timestamptz
    ),
    (
      'a0000000-0000-0000-0000-000000000002'::uuid,
      'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'::uuid,
      'f1000000-0000-0000-0000-000000000007'::uuid,
      1,
      '2026-02-01 00:00:00+00'::timestamptz
    ),
    (
      'a0000000-0000-0000-0000-000000000001'::uuid,
      'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'::uuid,
      'f1000000-0000-0000-0000-000000000008'::uuid,
      1,
      '2026-02-02 00:00:00+00'::timestamptz
    )
) AS lines (id, user_id, variant_id, quantity, created_at)
  ON carts.user_id = lines.user_id;

SELECT throws_ok(
  $$INSERT INTO public.cart_items (cart_id, variant_id, quantity)
    SELECT id, 'f1000000-0000-0000-0000-000000000001', 0
    FROM public.carts
    WHERE user_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'$$,
  '23514',
  NULL,
  'quantity 0 violates the cart_items check'
);

SELECT throws_ok(
  $$INSERT INTO public.cart_items (cart_id, variant_id, quantity)
    SELECT id, 'f1000000-0000-0000-0000-000000000001', 11
    FROM public.carts
    WHERE user_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'$$,
  '23514',
  NULL,
  'quantity 11 violates the cart_items check'
);

SELECT ok(
  (
    SELECT bool_and(proc.prosecdef)
    FROM pg_proc AS proc
    JOIN pg_namespace AS namespace ON namespace.oid = proc.pronamespace
    WHERE namespace.nspname = 'public'
      AND proc.proname IN (
        'get_cart',
        'set_cart_quantity',
        'remove_cart_item',
        'merge_guest_cart'
      )
  )
  AND (
    SELECT count(*)
    FROM pg_proc AS proc
    JOIN pg_namespace AS namespace ON namespace.oid = proc.pronamespace
    WHERE namespace.nspname = 'public'
      AND proc.proname IN (
        'get_cart',
        'set_cart_quantity',
        'remove_cart_item',
        'merge_guest_cart'
      )
  ) = 4,
  'the four cart functions are security definer'
);

SELECT is(
  (
    SELECT proc.proconfig
    FROM pg_proc AS proc
    JOIN pg_namespace AS namespace ON namespace.oid = proc.pronamespace
    WHERE namespace.nspname = 'public'
      AND proc.proname = 'get_cart'
  ),
  ARRAY['search_path=public, pg_temp']::text[],
  'get_cart search_path is public, pg_temp'
);

SELECT is(
  (
    SELECT proc.proconfig
    FROM pg_proc AS proc
    JOIN pg_namespace AS namespace ON namespace.oid = proc.pronamespace
    WHERE namespace.nspname = 'public'
      AND proc.proname = 'set_cart_quantity'
  ),
  ARRAY['search_path=public, pg_temp']::text[],
  'set_cart_quantity search_path is public, pg_temp'
);

SELECT is(
  (
    SELECT proc.proconfig
    FROM pg_proc AS proc
    JOIN pg_namespace AS namespace ON namespace.oid = proc.pronamespace
    WHERE namespace.nspname = 'public'
      AND proc.proname = 'remove_cart_item'
  ),
  ARRAY['search_path=public, pg_temp']::text[],
  'remove_cart_item search_path is public, pg_temp'
);

SELECT is(
  (
    SELECT proc.proconfig
    FROM pg_proc AS proc
    JOIN pg_namespace AS namespace ON namespace.oid = proc.pronamespace
    WHERE namespace.nspname = 'public'
      AND proc.proname = 'merge_guest_cart'
  ),
  ARRAY['search_path=public, pg_temp']::text[],
  'merge_guest_cart search_path is public, pg_temp'
);

SELECT ok(
  (
    SELECT count(*)
    FROM pg_proc AS proc
    JOIN pg_namespace AS namespace ON namespace.oid = proc.pronamespace
    WHERE namespace.nspname = 'public'
      AND has_function_privilege('authenticated', proc.oid, 'EXECUTE')
  ) = 7
  AND (
    SELECT count(*)
    FROM pg_proc AS proc
    JOIN pg_namespace AS namespace ON namespace.oid = proc.pronamespace
    WHERE namespace.nspname = 'public'
      AND proc.proname IN (
        'get_cart',
        'set_cart_quantity',
        'remove_cart_item',
        'merge_guest_cart',
        'get_cart_total',
        'create_order_from_cart',
        'cancel_order'
      )
      AND has_function_privilege('authenticated', proc.oid, 'EXECUTE')
  ) = 7,
  'authenticated can execute only the seven intended RPCs'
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

SELECT ok(
  NOT pg_temp.public_has_execute('public.get_cart()'::regprocedure)
  AND NOT pg_temp.public_has_execute(
    'public.set_cart_quantity(uuid, integer)'::regprocedure
  )
  AND NOT pg_temp.public_has_execute(
    'public.remove_cart_item(uuid)'::regprocedure
  )
  AND NOT pg_temp.public_has_execute(
    'public.merge_guest_cart(jsonb)'::regprocedure
  ),
  'PUBLIC has no EXECUTE on the four cart functions'
);

SELECT ok(
  NOT has_function_privilege(
    'authenticated',
    'private.cart_snapshot(uuid)',
    'EXECUTE'
  )
  AND NOT has_function_privilege(
    'anon',
    'private.cart_snapshot(uuid)',
    'EXECUTE'
  )
  AND NOT has_function_privilege(
    'authenticated',
    'private.cart_totals(uuid)',
    'EXECUTE'
  )
  AND NOT has_function_privilege(
    'anon',
    'private.cart_totals(uuid)',
    'EXECUTE'
  )
  AND NOT has_schema_privilege('authenticated', 'private', 'USAGE')
  AND NOT has_schema_privilege('anon', 'private', 'USAGE'),
  'anon and authenticated cannot use the private cart helpers'
);

SELECT ok(
  NOT has_table_privilege('anon', 'public.cart_items', 'SELECT')
  AND NOT has_table_privilege('anon', 'public.cart_items', 'INSERT')
  AND NOT has_table_privilege('anon', 'public.cart_items', 'UPDATE')
  AND NOT has_table_privilege('anon', 'public.cart_items', 'DELETE'),
  'anon has no privileges on cart_items'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
END;
$$;

SELECT throws_ok(
  $$SELECT * FROM public.cart_items$$,
  '42501',
  NULL,
  'authenticated cannot select cart_items'
);

SELECT throws_ok(
  $$INSERT INTO public.cart_items (cart_id, variant_id, quantity)
    SELECT id, 'f1000000-0000-0000-0000-000000000006', 1
    FROM public.carts
    WHERE user_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'$$,
  '42501',
  NULL,
  'authenticated cannot insert cart_items'
);

SELECT throws_ok(
  $$UPDATE public.cart_items SET quantity = 1
    WHERE variant_id = 'f1000000-0000-0000-0000-000000000001'$$,
  '42501',
  NULL,
  'authenticated cannot update cart_items'
);

SELECT throws_ok(
  $$DELETE FROM public.cart_items
    WHERE variant_id = 'f1000000-0000-0000-0000-000000000001'$$,
  '42501',
  NULL,
  'authenticated cannot delete cart_items'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('cccccccc-cccc-cccc-cccc-cccccccccccc');
END;
$$;

SELECT is(
  public.get_cart(),
  '[]'::jsonb,
  'get_cart returns an empty array for a new cart'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
  DELETE FROM public.carts
  WHERE user_id = 'cccccccc-cccc-cccc-cccc-cccccccccccc';
  PERFORM pg_temp.assume_user('cccccccc-cccc-cccc-cccc-cccccccccccc');
END;
$$;

SELECT is(
  public.get_cart(),
  '[]'::jsonb,
  'get_cart returns an empty array when the cart row is missing'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
END;
$$;

SELECT is(
  pg_temp.project_cart(public.get_cart())::text,
  jsonb_build_array(
    jsonb_build_object(
      'id', 'a1000000-0000-0000-0000-000000000001',
      'created_at', '2026-01-01T00:00:00Z',
      'variant_id', 'f1000000-0000-0000-0000-000000000001',
      'product_id', '11000000-0000-0000-0000-000000000001',
      'quantity', 2,
      'unit_price_piasters', 10000,
      'name', 'Cart active',
      'color', 'Black',
      'storage_or_size', '128 GB',
      'thumbnail_path', 'cart/in.png',
      'stock', 20,
      'is_available', true,
      'is_short', false
    ),
    jsonb_build_object(
      'id', 'a1000000-0000-0000-0000-000000000002',
      'created_at', '2026-01-02T00:00:00Z',
      'variant_id', 'f1000000-0000-0000-0000-000000000002',
      'product_id', '11000000-0000-0000-0000-000000000001',
      'quantity', 1,
      'unit_price_piasters', 20000,
      'name', 'Cart active',
      'color', 'Blue',
      'storage_or_size', '256 GB',
      'thumbnail_path', 'cart/off.png',
      'stock', 5,
      'is_available', false,
      'is_short', false
    ),
    jsonb_build_object(
      'id', 'a1000000-0000-0000-0000-000000000003',
      'created_at', '2026-01-03T00:00:00Z',
      'variant_id', 'f1000000-0000-0000-0000-000000000003',
      'product_id', '11000000-0000-0000-0000-000000000002',
      'quantity', 1,
      'unit_price_piasters', 30000,
      'name', 'Cart inactive',
      'color', 'Red',
      'storage_or_size', '64 GB',
      'thumbnail_path', 'cart/poff.png',
      'stock', 8,
      'is_available', false,
      'is_short', false
    ),
    jsonb_build_object(
      'id', 'a1000000-0000-0000-0000-000000000004',
      'created_at', '2026-01-04T00:00:00Z',
      'variant_id', 'f1000000-0000-0000-0000-000000000004',
      'product_id', '11000000-0000-0000-0000-000000000001',
      'quantity', 1,
      'unit_price_piasters', 40000,
      'name', 'Cart active',
      'color', 'Green',
      'storage_or_size', '32 GB',
      'thumbnail_path', 'cart/zero.png',
      'stock', 0,
      'is_available', true,
      'is_short', true
    ),
    jsonb_build_object(
      'id', 'a1000000-0000-0000-0000-000000000005',
      'created_at', '2026-01-05T00:00:00Z',
      'variant_id', 'f1000000-0000-0000-0000-000000000005',
      'product_id', '11000000-0000-0000-0000-000000000001',
      'quantity', 5,
      'unit_price_piasters', 50000,
      'name', 'Cart active',
      'color', 'Gold',
      'storage_or_size', '512 GB',
      'thumbnail_path', 'cart/short.png',
      'stock', 2,
      'is_available', true,
      'is_short', true
    )
  )::text,
  'get_cart returns every snapshot field for active, inactive, zero-stock, and short lines'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');
END;
$$;

SELECT is(
  (
    SELECT jsonb_agg(elem->>'id' ORDER BY ord)
    FROM jsonb_array_elements(public.get_cart()) WITH ORDINALITY AS t(elem, ord)
  ),
  jsonb_build_array(
    'a0000000-0000-0000-0000-000000000002',
    'a0000000-0000-0000-0000-000000000001'
  ),
  'get_cart orders lines by created_at, then id'
);

SELECT ok(
  NOT EXISTS (
    SELECT 1
    FROM jsonb_array_elements(public.get_cart()) AS elem
    WHERE elem->>'variant_id' = 'f1000000-0000-0000-0000-000000000001'
  ),
  'another user get_cart does not include the owner lines'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_anon();
END;
$$;

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'NOT_AUTHENTICATED'
    FROM pg_temp.call_error($$SELECT public.get_cart()$$)
  ),
  'a session with no user id raises NOT_AUTHENTICATED from get_cart'
);

DO $$
BEGIN
  PERFORM pg_temp.clear_items('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
  PERFORM pg_temp.assume_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
END;
$$;

SELECT is(
  (
    SELECT (elem->>'quantity')::int
    FROM jsonb_array_elements(
      public.set_cart_quantity('f1000000-0000-0000-0000-000000000001', 2)
    ) AS elem
    WHERE elem->>'variant_id' = 'f1000000-0000-0000-0000-000000000001'
  ),
  2,
  'set_cart_quantity inserts a new line at the requested quantity'
);

SELECT is(
  (
    SELECT (elem->>'quantity')::int
    FROM jsonb_array_elements(
      public.set_cart_quantity('f1000000-0000-0000-0000-000000000001', 4)
    ) AS elem
    WHERE elem->>'variant_id' = 'f1000000-0000-0000-0000-000000000001'
  ),
  4,
  'set_cart_quantity replaces a line with an absolute quantity'
);

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'INVALID_QUANTITY'
    FROM pg_temp.call_error(
      $$SELECT public.set_cart_quantity(
        'f1000000-0000-0000-0000-000000000001', NULL::integer
      )$$
    )
  ),
  'a null quantity raises INVALID_QUANTITY'
);

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'INVALID_QUANTITY'
    FROM pg_temp.call_error(
      $$SELECT public.set_cart_quantity(
        'f1000000-0000-0000-0000-000000000001', 0
      )$$
    )
  ),
  'quantity 0 raises INVALID_QUANTITY'
);

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'INVALID_QUANTITY'
    FROM pg_temp.call_error(
      $$SELECT public.set_cart_quantity(
        'f1000000-0000-0000-0000-000000000001', 11
      )$$
    )
  ),
  'quantity 11 raises INVALID_QUANTITY'
);

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'ITEM_UNAVAILABLE'
    FROM pg_temp.call_error(
      $$SELECT public.set_cart_quantity(
        'f1000000-0000-0000-0000-000000000002', 1
      )$$
    )
  ),
  'a new line for an inactive variant raises ITEM_UNAVAILABLE'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT is(
  pg_temp.stored_count(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    'f1000000-0000-0000-0000-000000000002'
  ),
  0,
  'a rejected new inactive variant does not insert a line'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
END;
$$;

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'ITEM_UNAVAILABLE'
    FROM pg_temp.call_error(
      $$SELECT public.set_cart_quantity(
        'f1000000-0000-0000-0000-000000000003', 1
      )$$
    )
  ),
  'a new line for an inactive product raises ITEM_UNAVAILABLE'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT is(
  pg_temp.stored_count(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    'f1000000-0000-0000-0000-000000000003'
  ),
  0,
  'a rejected new inactive product does not insert a line'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
END;
$$;

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'INSUFFICIENT_STOCK'
    FROM pg_temp.call_error(
      $$SELECT public.set_cart_quantity(
        'f1000000-0000-0000-0000-000000000005', 3
      )$$
    )
  ),
  'a new line above stock raises INSUFFICIENT_STOCK'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT is(
  pg_temp.stored_count(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    'f1000000-0000-0000-0000-000000000005'
  ),
  0,
  'a rejected new line above stock does not insert a row'
);

INSERT INTO public.cart_items (cart_id, variant_id, quantity)
SELECT carts.id, lines.variant_id, lines.quantity
FROM public.carts
JOIN (
  VALUES
    ('f1000000-0000-0000-0000-000000000002'::uuid, 3),
    ('f1000000-0000-0000-0000-000000000003'::uuid, 2),
    ('f1000000-0000-0000-0000-000000000005'::uuid, 5),
    ('f1000000-0000-0000-0000-000000000004'::uuid, 4)
) AS lines (variant_id, quantity)
  ON carts.user_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

DO $$
BEGIN
  PERFORM pg_temp.assume_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
END;
$$;

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'ITEM_UNAVAILABLE'
    FROM pg_temp.call_error(
      $$SELECT public.set_cart_quantity(
        'f1000000-0000-0000-0000-000000000002', 1
      )$$
    )
  ),
  'lowering an inactive variant raises ITEM_UNAVAILABLE'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT is(
  pg_temp.stored_quantity(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    'f1000000-0000-0000-0000-000000000002'
  ),
  3,
  'a rejected lower quantity on an inactive variant stays stored'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
END;
$$;

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'ITEM_UNAVAILABLE'
    FROM pg_temp.call_error(
      $$SELECT public.set_cart_quantity(
        'f1000000-0000-0000-0000-000000000003', 1
      )$$
    )
  ),
  'lowering an inactive product raises ITEM_UNAVAILABLE'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT is(
  pg_temp.stored_quantity(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    'f1000000-0000-0000-0000-000000000003'
  ),
  2,
  'a rejected lower quantity on an inactive product stays stored'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
END;
$$;

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'INSUFFICIENT_STOCK'
    FROM pg_temp.call_error(
      $$SELECT public.set_cart_quantity(
        'f1000000-0000-0000-0000-000000000005', 6
      )$$
    )
  ),
  'raising a short line above stock raises INSUFFICIENT_STOCK'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT is(
  pg_temp.stored_quantity(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    'f1000000-0000-0000-0000-000000000005'
  ),
  5,
  'a rejected raise leaves the short line quantity stored'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
END;
$$;

SELECT is(
  (
    SELECT (elem->>'quantity')::int
    FROM jsonb_array_elements(
      public.set_cart_quantity('f1000000-0000-0000-0000-000000000005', 3)
    ) AS elem
    WHERE elem->>'variant_id' = 'f1000000-0000-0000-0000-000000000005'
  ),
  3,
  'lowering a short line is allowed'
);

SELECT is(
  (
    SELECT (elem->>'quantity')::int
    FROM jsonb_array_elements(
      public.set_cart_quantity('f1000000-0000-0000-0000-000000000004', 1)
    ) AS elem
    WHERE elem->>'variant_id' = 'f1000000-0000-0000-0000-000000000004'
  ),
  1,
  'lowering a zero-stock line is allowed'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('cccccccc-cccc-cccc-cccc-cccccccccccc');
END;
$$;

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'CART_MISSING'
    FROM pg_temp.call_error(
      $$SELECT public.set_cart_quantity(
        'f1000000-0000-0000-0000-000000000001', 1
      )$$
    )
  ),
  'set_cart_quantity raises CART_MISSING when the cart row is gone'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_anon();
END;
$$;

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'NOT_AUTHENTICATED'
    FROM pg_temp.call_error(
      $$SELECT public.set_cart_quantity(
        'f1000000-0000-0000-0000-000000000001', 1
      )$$
    )
  ),
  'a session with no user id raises NOT_AUTHENTICATED from set_cart_quantity'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
END;
$$;

SELECT is(
  (
    SELECT count(*)::int
    FROM jsonb_array_elements(
      public.remove_cart_item('f1000000-0000-0000-0000-000000000001')
    ) AS elem
    WHERE elem->>'variant_id' = 'f1000000-0000-0000-0000-000000000001'
  ),
  0,
  'remove_cart_item drops the line'
);

SELECT is(
  public.remove_cart_item('f1000000-0000-0000-0000-000000000001'),
  public.get_cart(),
  'removing a missing line leaves the cart unchanged'
);

SELECT is(
  (
    SELECT count(*)::int
    FROM jsonb_array_elements(
      public.remove_cart_item('f1000000-0000-0000-0000-000000000002')
    ) AS elem
    WHERE elem->>'variant_id' = 'f1000000-0000-0000-0000-000000000002'
  ),
  0,
  'remove_cart_item removes an inactive variant'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('cccccccc-cccc-cccc-cccc-cccccccccccc');
END;
$$;

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'CART_MISSING'
    FROM pg_temp.call_error(
      $$SELECT public.remove_cart_item(
        'f1000000-0000-0000-0000-000000000001'
      )$$
    )
  ),
  'remove_cart_item raises CART_MISSING when the cart row is gone'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_anon();
END;
$$;

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'NOT_AUTHENTICATED'
    FROM pg_temp.call_error(
      $$SELECT public.remove_cart_item(
        'f1000000-0000-0000-0000-000000000001'
      )$$
    )
  ),
  'a session with no user id raises NOT_AUTHENTICATED from remove_cart_item'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');
  PERFORM public.remove_cart_item('f1000000-0000-0000-0000-000000000005');
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT is(
  pg_temp.stored_quantity(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    'f1000000-0000-0000-0000-000000000005'
  ),
  3,
  'another user cannot remove this cart line'
);

DO $$
BEGIN
  PERFORM pg_temp.clear_items('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
  PERFORM pg_temp.assume_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
END;
$$;

SELECT is(
  (
    SELECT (elem->>'quantity')::int
    FROM jsonb_array_elements((public.merge_guest_cart(
      '[
        {"variant_id":"f1000000-0000-0000-0000-000000000001","qty":2},
        {"variant_id":"f1000000-0000-0000-0000-000000000001","qty":9}
      ]'::jsonb
    ))->'cart') AS elem
    WHERE elem->>'variant_id' = 'f1000000-0000-0000-0000-000000000001'
  ),
  9,
  'merge_guest_cart collapses duplicate ids to the max quantity'
);

DO $$
BEGIN
  PERFORM pg_temp.clear_items('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
  PERFORM pg_temp.assume_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
END;
$$;

SELECT is(
  (
    SELECT (elem->>'quantity')::int
    FROM jsonb_array_elements((public.merge_guest_cart(
      '[
        {"variant_id":"F1000000-0000-0000-0000-000000000001","qty":3},
        {"variant_id":"f1000000-0000-0000-0000-000000000001","qty":4}
      ]'::jsonb
    ))->'cart') AS elem
    WHERE elem->>'variant_id' = 'f1000000-0000-0000-0000-000000000001'
  ),
  4,
  'merge_guest_cart collapses mixed-case ids to one line'
);

SELECT is(
  jsonb_array_length(public.get_cart()),
  1,
  'mixed-case ids do not leave a second line'
);

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'INVALID_QUANTITY'
    FROM pg_temp.call_error($$SELECT public.merge_guest_cart(NULL::jsonb)$$)
  ),
  'merge_guest_cart rejects null with INVALID_QUANTITY'
);

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'INVALID_QUANTITY'
    FROM pg_temp.call_error(
      $$SELECT public.merge_guest_cart(
        '{"variant_id":"f1000000-0000-0000-0000-000000000001","qty":1}'::jsonb
      )$$
    )
  ),
  'merge_guest_cart rejects a non-array with INVALID_QUANTITY'
);

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'INVALID_QUANTITY'
    FROM pg_temp.call_error(
      $$SELECT public.merge_guest_cart(
        '[{"variant_id":"f1000000-0000-0000-0000-000000000001","qty":"12345678901234567890"}]'::jsonb
      )$$
    )
  ),
  'merge_guest_cart rejects a 20-digit qty with INVALID_QUANTITY'
);

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'INVALID_QUANTITY'
    FROM pg_temp.call_error(
      $$SELECT public.merge_guest_cart(
        '[{"variant_id":"f1000000-0000-0000-0000-000000000001"}]'::jsonb
      )$$
    )
  ),
  'merge_guest_cart rejects a missing qty with INVALID_QUANTITY'
);

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'INVALID_QUANTITY'
    FROM pg_temp.call_error(
      $$SELECT public.merge_guest_cart('[{"qty":1}]'::jsonb)$$
    )
  ),
  'merge_guest_cart rejects a missing variant_id with INVALID_QUANTITY'
);

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'INVALID_QUANTITY'
    FROM pg_temp.call_error(
      $$SELECT public.merge_guest_cart('[1]'::jsonb)$$
    )
  ),
  'merge_guest_cart rejects a non-object element with INVALID_QUANTITY'
);

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'INVALID_QUANTITY'
    FROM pg_temp.call_error(
      $$SELECT public.merge_guest_cart(
        '[{"variant_id":"not-a-uuid","qty":1}]'::jsonb
      )$$
    )
  ),
  'merge_guest_cart rejects a malformed uuid with INVALID_QUANTITY'
);

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'INVALID_QUANTITY'
    FROM pg_temp.call_error(
      $$SELECT public.merge_guest_cart((
        SELECT jsonb_agg(jsonb_build_object(
          'variant_id', 'f1000000-0000-0000-0000-000000000001',
          'qty', 1
        ))
        FROM generate_series(1, 51)
      ))$$
    )
  ),
  'merge_guest_cart rejects more than 50 items with INVALID_QUANTITY'
);

DO $$
BEGIN
  PERFORM pg_temp.clear_items('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
END;
$$;

INSERT INTO public.cart_items (cart_id, variant_id, quantity)
SELECT id, 'f1000000-0000-0000-0000-000000000001', 8
FROM public.carts
WHERE user_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

DO $$
BEGIN
  PERFORM pg_temp.assume_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
  PERFORM set_config(
    'boson.merge_result',
    public.merge_guest_cart(
      '[
        {"variant_id":"f1000000-0000-0000-0000-000000000002","qty":2},
        {"variant_id":"f1000000-0000-0000-0000-000000000003","qty":2},
        {"variant_id":"f1000000-0000-0000-0000-000000000004","qty":2},
        {"variant_id":"f1000000-0000-0000-0000-000000000001","qty":3},
        {"variant_id":"f1000000-0000-0000-0000-000000000006","qty":15}
      ]'::jsonb
    )::text,
    true
  );
END;
$$;

SELECT ok(
  current_setting('boson.merge_result')::jsonb ? 'cart'
  AND current_setting('boson.merge_result')::jsonb ? 'adjusted'
  AND current_setting('boson.merge_result')::jsonb ? 'removed',
  'merge_guest_cart returns cart, adjusted, and removed'
);

SELECT ok(
  current_setting('boson.merge_result')::jsonb->'removed' @> jsonb_build_array(
    jsonb_build_object(
      'variant_id', 'f1000000-0000-0000-0000-000000000002'::uuid,
      'reason', 'unavailable'
    )
  ),
  'an inactive variant is removed as unavailable'
);

SELECT ok(
  current_setting('boson.merge_result')::jsonb->'removed' @> jsonb_build_array(
    jsonb_build_object(
      'variant_id', 'f1000000-0000-0000-0000-000000000003'::uuid,
      'reason', 'unavailable'
    )
  ),
  'an inactive product is removed as unavailable'
);

SELECT ok(
  current_setting('boson.merge_result')::jsonb->'removed' @> jsonb_build_array(
    jsonb_build_object(
      'variant_id', 'f1000000-0000-0000-0000-000000000004'::uuid,
      'reason', 'out_of_stock'
    )
  ),
  'zero stock is removed as out_of_stock'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT is(
  pg_temp.stored_count(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    'f1000000-0000-0000-0000-000000000002'
  )
  + pg_temp.stored_count(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    'f1000000-0000-0000-0000-000000000003'
  )
  + pg_temp.stored_count(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    'f1000000-0000-0000-0000-000000000004'
  ),
  0,
  'removed merge lines are not inserted'
);

SELECT is(
  pg_temp.stored_quantity(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    'f1000000-0000-0000-0000-000000000001'
  ),
  8,
  'merge_guest_cart does not lower an existing line'
);

SELECT is(
  pg_temp.stored_quantity(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    'f1000000-0000-0000-0000-000000000006'
  ),
  10,
  'a guest quantity above 10 is stored capped at 10'
);

SELECT ok(
  current_setting('boson.merge_result')::jsonb->'adjusted' @> jsonb_build_array(
    jsonb_build_object(
      'variant_id', 'f1000000-0000-0000-0000-000000000006'::uuid,
      'requested', 15,
      'applied', 10
    )
  ),
  'adjusted reports the requested and applied quantities'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
  PERFORM public.merge_guest_cart(
    '[
      {"variant_id":"f1000000-0000-0000-0000-000000000002","qty":2},
      {"variant_id":"f1000000-0000-0000-0000-000000000003","qty":2},
      {"variant_id":"f1000000-0000-0000-0000-000000000004","qty":2},
      {"variant_id":"f1000000-0000-0000-0000-000000000001","qty":3},
      {"variant_id":"f1000000-0000-0000-0000-000000000006","qty":15}
    ]'::jsonb
  );
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT ok(
  pg_temp.stored_quantity(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    'f1000000-0000-0000-0000-000000000001'
  ) = 8
  AND pg_temp.stored_quantity(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    'f1000000-0000-0000-0000-000000000006'
  ) = 10,
  'running merge_guest_cart twice leaves the same quantities'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('cccccccc-cccc-cccc-cccc-cccccccccccc');
END;
$$;

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'CART_MISSING'
    FROM pg_temp.call_error(
      $$SELECT public.merge_guest_cart('[]'::jsonb)$$
    )
  ),
  'merge_guest_cart raises CART_MISSING when the cart row is gone'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_anon();
END;
$$;

SELECT ok(
  (
    SELECT err_state = 'P0001' AND err_hint = 'NOT_AUTHENTICATED'
    FROM pg_temp.call_error(
      $$SELECT public.merge_guest_cart('[]'::jsonb)$$
    )
  ),
  'a session with no user id raises NOT_AUTHENTICATED from merge_guest_cart'
);

SELECT finish();

ROLLBACK;
