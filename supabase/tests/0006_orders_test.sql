BEGIN;

SELECT plan(101);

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

CREATE FUNCTION pg_temp.raised_hint(statement text)
RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
  v_state text;
  v_hint text;
BEGIN
  SELECT err_state, err_hint INTO v_state, v_hint FROM pg_temp.call_error(statement);
  IF v_state IS DISTINCT FROM 'P0001' THEN
    RETURN coalesce(v_state, 'no-error');
  END IF;
  RETURN coalesce(v_hint, '');
END;
$$;

CREATE FUNCTION pg_temp.clear_cart(cart_user uuid)
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
  EXECUTE 'RESET ROLE';
  DELETE FROM public.cart_items
  WHERE cart_id IN (SELECT id FROM public.carts WHERE user_id = cart_user);
END;
$$;

CREATE FUNCTION pg_temp.add_line(cart_user uuid, variant uuid, qty integer)
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
  EXECUTE 'RESET ROLE';
  INSERT INTO public.cart_items (cart_id, variant_id, quantity)
  SELECT id, variant, qty FROM public.carts WHERE user_id = cart_user;
END;
$$;

CREATE FUNCTION pg_temp.set_profile(
  profile_user uuid,
  profile_name text,
  profile_phone text,
  profile_line text,
  profile_city text,
  profile_area text
)
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
  EXECUTE 'RESET ROLE';
  UPDATE public.profiles
  SET full_name = profile_name,
      phone = profile_phone,
      address_line = profile_line,
      city = profile_city,
      area = profile_area
  WHERE id = profile_user;
END;
$$;

CREATE FUNCTION pg_temp.delete_cart(cart_user uuid)
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
  EXECUTE 'RESET ROLE';
  DELETE FROM public.carts WHERE user_id = cart_user;
END;
$$;

CREATE FUNCTION pg_temp.total_is(
  expected_subtotal integer,
  expected_shipping integer,
  expected_total integer
)
RETURNS boolean
LANGUAGE sql
AS $$
  SELECT subtotal = expected_subtotal
     AND shipping = expected_shipping
     AND total = expected_total
  FROM public.get_cart_total();
$$;

CREATE FUNCTION pg_temp.line_count(cart_user uuid)
RETURNS integer
LANGUAGE sql
STABLE
AS $$
  SELECT count(*)::integer
  FROM public.cart_items
  JOIN public.carts ON carts.id = cart_items.cart_id
  WHERE carts.user_id = cart_user;
$$;

CREATE FUNCTION pg_temp.order_count(order_user uuid)
RETURNS integer
LANGUAGE sql
STABLE
AS $$
  SELECT count(*)::integer
  FROM public.orders
  WHERE user_id = order_user;
$$;

CREATE FUNCTION pg_temp.variant_stock(variant uuid)
RETURNS integer
LANGUAGE sql
STABLE
AS $$
  SELECT stock FROM public.product_variants WHERE id = variant;
$$;

DO $$
BEGIN
  PERFORM pg_temp.insert_user(
    'd6000000-0000-0000-0000-000000000001',
    'order-buyer@example.com'
  );
  PERFORM pg_temp.insert_user(
    'd6000000-0000-0000-0000-000000000002',
    'order-other@example.com'
  );
  PERFORM pg_temp.insert_user(
    'd6000000-0000-0000-0000-000000000003',
    'order-nocart@example.com'
  );
END;
$$;

INSERT INTO public.categories (id, name, slug)
VALUES (
  'd6100000-0000-0000-0000-000000000001',
  'Order tests',
  'order-tests'
);

INSERT INTO public.products (id, category_id, name, is_active)
VALUES
  (
    'd6200000-0000-0000-0000-000000000001',
    'd6100000-0000-0000-0000-000000000001',
    'Order phone',
    true
  ),
  (
    'd6200000-0000-0000-0000-000000000002',
    'd6100000-0000-0000-0000-000000000001',
    'Order inactive',
    false
  );

INSERT INTO public.product_variants (
  id, product_id, color, storage_or_size, price_piasters, stock,
  thumbnail_path, is_active
)
VALUES
  (
    'd6300000-0000-0000-0000-000000000001',
    'd6200000-0000-0000-0000-000000000001',
    'Black', '128 GB', 10000, 10, 'orders/a.png', true
  ),
  (
    'd6300000-0000-0000-0000-000000000002',
    'd6200000-0000-0000-0000-000000000001',
    'Blue', '256 GB', 20000, 5, 'orders/b.png', true
  ),
  (
    'd6300000-0000-0000-0000-000000000003',
    'd6200000-0000-0000-0000-000000000001',
    'Gray', '64 GB', 30000, 4, 'orders/off.png', false
  ),
  (
    'd6300000-0000-0000-0000-000000000004',
    'd6200000-0000-0000-0000-000000000002',
    'Red', '32 GB', 40000, 4, 'orders/poff.png', true
  ),
  (
    'd6300000-0000-0000-0000-000000000005',
    'd6200000-0000-0000-0000-000000000001',
    'Green', '16 GB', 15000, 0, 'orders/zero.png', true
  ),
  (
    'd6300000-0000-0000-0000-000000000006',
    'd6200000-0000-0000-0000-000000000001',
    'Gold', '512 GB', 16000, 1, 'orders/short.png', true
  );

-- Address and phone are checked before stock, so the buyer profile is valid
-- until a test deliberately blanks it.
DO $$
BEGIN
  PERFORM pg_temp.set_profile(
    'd6000000-0000-0000-0000-000000000001',
    'Ada Lovelace',
    '+201012345678',
    '12 Nile St',
    'Cairo',
    '   '
  );
END;
$$;

SELECT has_index(
  'public',
  'orders',
  'idx_orders_user_created',
  'orders has a user and created_at index'
);

SELECT has_index(
  'public',
  'order_items',
  'idx_order_items_order',
  'order_items has an order index'
);

SELECT ok(
  (
    SELECT policyname = 'orders_select_own'
      AND cmd = 'SELECT'
      AND roles = ARRAY['authenticated']::name[]
    FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'orders'
  )
  AND (
    SELECT count(*)
    FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'orders'
  ) = 1,
  'orders_select_own is the only orders policy'
);

SELECT ok(
  (
    SELECT policyname = 'order_items_select_own'
      AND cmd = 'SELECT'
      AND roles = ARRAY['authenticated']::name[]
    FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'order_items'
  )
  AND (
    SELECT count(*)
    FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'order_items'
  ) = 1,
  'order_items_select_own is the only order_items policy'
);

SELECT ok(
  NOT has_table_privilege('anon', 'public.orders', 'SELECT')
  AND NOT has_table_privilege('anon', 'public.orders', 'INSERT')
  AND NOT has_table_privilege('anon', 'public.orders', 'UPDATE')
  AND NOT has_table_privilege('anon', 'public.orders', 'DELETE')
  AND NOT has_table_privilege('anon', 'public.order_items', 'SELECT')
  AND NOT has_table_privilege('anon', 'public.order_items', 'INSERT')
  AND NOT has_table_privilege('anon', 'public.order_items', 'UPDATE')
  AND NOT has_table_privilege('anon', 'public.order_items', 'DELETE'),
  'anon has no privileges on orders or order_items'
);

SELECT ok(
  has_table_privilege('authenticated', 'public.orders', 'SELECT')
  AND NOT has_table_privilege('authenticated', 'public.orders', 'INSERT')
  AND NOT has_table_privilege('authenticated', 'public.orders', 'UPDATE')
  AND NOT has_table_privilege('authenticated', 'public.orders', 'DELETE')
  AND has_table_privilege('authenticated', 'public.order_items', 'SELECT')
  AND NOT has_table_privilege('authenticated', 'public.order_items', 'INSERT')
  AND NOT has_table_privilege('authenticated', 'public.order_items', 'UPDATE')
  AND NOT has_table_privilege('authenticated', 'public.order_items', 'DELETE'),
  'authenticated has select-only on orders and order_items'
);

SELECT ok(
  (
    SELECT attidentity = 'a'
    FROM pg_attribute
    JOIN pg_class ON pg_class.oid = pg_attribute.attrelid
    JOIN pg_namespace ON pg_namespace.oid = pg_class.relnamespace
    WHERE pg_namespace.nspname = 'public'
      AND pg_class.relname = 'orders'
      AND pg_attribute.attname = 'order_number'
      AND NOT pg_attribute.attisdropped
  ),
  'order_number is generated always as identity'
);

SELECT ok(
  (
    SELECT confdeltype = 'a'
    FROM pg_constraint
    WHERE conrelid = 'public.orders'::regclass
      AND contype = 'f'
      AND confrelid = 'auth.users'::regclass
  ),
  'orders.user_id does not cascade when a user is deleted'
);

SELECT ok(
  (
    SELECT bool_and(proc.prosecdef)
    FROM pg_proc AS proc
    JOIN pg_namespace AS namespace ON namespace.oid = proc.pronamespace
    WHERE namespace.nspname = 'public'
      AND proc.proname IN (
        'get_cart_total',
        'create_order_from_cart',
        'cancel_order'
      )
  )
  AND (
    SELECT count(*)
    FROM pg_proc AS proc
    JOIN pg_namespace AS namespace ON namespace.oid = proc.pronamespace
    WHERE namespace.nspname = 'public'
      AND proc.proname IN (
        'get_cart_total',
        'create_order_from_cart',
        'cancel_order'
      )
  ) = 3,
  'the three order RPCs are security definer'
);

SELECT ok(
  NOT (
    SELECT proc.prosecdef
    FROM pg_proc AS proc
    JOIN pg_namespace AS namespace ON namespace.oid = proc.pronamespace
    WHERE namespace.nspname = 'public'
      AND proc.proname = 'guard_order_status'
  ),
  'guard_order_status is not security definer'
);

SELECT is(
  (
    SELECT proc.proconfig
    FROM pg_proc AS proc
    JOIN pg_namespace AS namespace ON namespace.oid = proc.pronamespace
    WHERE namespace.nspname = 'public'
      AND proc.proname = 'get_cart_total'
  ),
  ARRAY['search_path=public, pg_temp']::text[],
  'get_cart_total search_path is public, pg_temp'
);

SELECT is(
  (
    SELECT proc.proconfig
    FROM pg_proc AS proc
    JOIN pg_namespace AS namespace ON namespace.oid = proc.pronamespace
    WHERE namespace.nspname = 'public'
      AND proc.proname = 'create_order_from_cart'
  ),
  ARRAY['search_path=public, pg_temp']::text[],
  'create_order_from_cart search_path is public, pg_temp'
);

SELECT is(
  (
    SELECT proc.proconfig
    FROM pg_proc AS proc
    JOIN pg_namespace AS namespace ON namespace.oid = proc.pronamespace
    WHERE namespace.nspname = 'public'
      AND proc.proname = 'cancel_order'
  ),
  ARRAY['search_path=public, pg_temp']::text[],
  'cancel_order search_path is public, pg_temp'
);

SELECT is(
  (
    SELECT proc.proconfig
    FROM pg_proc AS proc
    JOIN pg_namespace AS namespace ON namespace.oid = proc.pronamespace
    WHERE namespace.nspname = 'public'
      AND proc.proname = 'guard_order_status'
  ),
  ARRAY['search_path=public, pg_temp']::text[],
  'guard_order_status search_path is public, pg_temp'
);

SELECT ok(
  has_function_privilege('authenticated', 'public.get_cart_total()', 'EXECUTE')
  AND has_function_privilege(
    'authenticated',
    'public.create_order_from_cart(integer, uuid)',
    'EXECUTE'
  )
  AND has_function_privilege('authenticated', 'public.cancel_order(uuid)', 'EXECUTE')
  AND NOT has_function_privilege(
    'authenticated',
    'public.guard_order_status()',
    'EXECUTE'
  ),
  'authenticated can execute the three order RPCs and not the status guard'
);

SELECT ok(
  NOT has_function_privilege('anon', 'public.get_cart_total()', 'EXECUTE')
  AND NOT has_function_privilege(
    'anon',
    'public.create_order_from_cart(integer, uuid)',
    'EXECUTE'
  )
  AND NOT has_function_privilege('anon', 'public.cancel_order(uuid)', 'EXECUTE')
  AND NOT has_function_privilege('anon', 'public.guard_order_status()', 'EXECUTE'),
  'anon cannot execute the order functions'
);

SELECT ok(
  NOT pg_temp.public_has_execute('public.get_cart_total()'::regprocedure)
  AND NOT pg_temp.public_has_execute(
    'public.create_order_from_cart(integer, uuid)'::regprocedure
  )
  AND NOT pg_temp.public_has_execute('public.cancel_order(uuid)'::regprocedure)
  AND NOT pg_temp.public_has_execute('public.guard_order_status()'::regprocedure),
  'PUBLIC has no EXECUTE on the order functions'
);

SELECT has_trigger(
  'public',
  'orders',
  'orders_status_guard',
  'orders has a status guard trigger'
);

SELECT ok(
  (
    SELECT pg_get_triggerdef(trigger_row.oid) ~* 'BEFORE UPDATE OF status'
    FROM pg_trigger AS trigger_row
    JOIN pg_class AS relation ON relation.oid = trigger_row.tgrelid
    JOIN pg_namespace AS namespace ON namespace.oid = relation.relnamespace
    WHERE trigger_row.tgname = 'orders_status_guard'
      AND namespace.nspname = 'public'
      AND relation.relname = 'orders'
  ),
  'orders_status_guard is BEFORE UPDATE OF status'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_anon();
END;
$$;

SELECT is(
  pg_temp.raised_hint($$SELECT * FROM public.get_cart_total()$$),
  'NOT_AUTHENTICATED',
  'get_cart_total raises NOT_AUTHENTICATED without a session'
);

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.create_order_from_cart(
      1,
      'd6400000-0000-0000-0000-000000000010'::uuid
    )$$
  ),
  'NOT_AUTHENTICATED',
  'create_order_from_cart raises NOT_AUTHENTICATED without a session'
);

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.cancel_order('d6500000-0000-0000-0000-000000000001'::uuid)$$
  ),
  'NOT_AUTHENTICATED',
  'cancel_order raises NOT_AUTHENTICATED without a session'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT ok(
  pg_temp.total_is(0, 0, 0),
  'an empty cart total is all zeros'
);

DO $$
BEGIN
  PERFORM pg_temp.delete_cart('d6000000-0000-0000-0000-000000000003');
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000003');
END;
$$;

SELECT ok(
  pg_temp.total_is(0, 0, 0),
  'a missing cart total is all zeros'
);

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.create_order_from_cart(
      1,
      'd6400000-0000-0000-0000-000000000014'::uuid
    )$$
  ),
  'CART_MISSING',
  'create_order_from_cart raises CART_MISSING when the cart row is gone'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT is(
  pg_temp.order_count('d6000000-0000-0000-0000-000000000003'),
  0,
  'a missing cart does not create an order'
);

DO $$
BEGIN
  PERFORM pg_temp.clear_cart('d6000000-0000-0000-0000-000000000001');
  PERFORM pg_temp.add_line(
    'd6000000-0000-0000-0000-000000000001',
    'd6300000-0000-0000-0000-000000000003',
    1
  );
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT ok(
  pg_temp.total_is(30000, 5000, 35000),
  'an inactive variant is still priced and does not raise'
);

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.create_order_from_cart(
      35000,
      'd6400000-0000-0000-0000-000000000010'::uuid
    )$$
  ),
  'ITEM_UNAVAILABLE',
  'an inactive variant raises ITEM_UNAVAILABLE'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT ok(
  pg_temp.variant_stock('d6300000-0000-0000-0000-000000000003') = 4
  AND pg_temp.line_count('d6000000-0000-0000-0000-000000000001') = 1
  AND pg_temp.order_count('d6000000-0000-0000-0000-000000000001') = 0,
  'an unavailable variant does not change stock or create an order'
);

DO $$
BEGIN
  PERFORM pg_temp.clear_cart('d6000000-0000-0000-0000-000000000001');
  PERFORM pg_temp.add_line(
    'd6000000-0000-0000-0000-000000000001',
    'd6300000-0000-0000-0000-000000000004',
    1
  );
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT ok(
  pg_temp.total_is(40000, 5000, 45000),
  'an inactive product is still priced and does not raise'
);

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.create_order_from_cart(
      45000,
      'd6400000-0000-0000-0000-000000000010'::uuid
    )$$
  ),
  'ITEM_UNAVAILABLE',
  'an inactive product raises ITEM_UNAVAILABLE'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT ok(
  pg_temp.variant_stock('d6300000-0000-0000-0000-000000000004') = 4
  AND pg_temp.line_count('d6000000-0000-0000-0000-000000000001') = 1
  AND pg_temp.order_count('d6000000-0000-0000-0000-000000000001') = 0,
  'an unavailable product does not change stock or create an order'
);

DO $$
BEGIN
  PERFORM pg_temp.clear_cart('d6000000-0000-0000-0000-000000000001');
  PERFORM pg_temp.add_line(
    'd6000000-0000-0000-0000-000000000001',
    'd6300000-0000-0000-0000-000000000005',
    1
  );
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.create_order_from_cart(
      20000,
      'd6400000-0000-0000-0000-000000000010'::uuid
    )$$
  ),
  'INSUFFICIENT_STOCK',
  'zero stock raises INSUFFICIENT_STOCK'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT ok(
  pg_temp.variant_stock('d6300000-0000-0000-0000-000000000005') = 0
  AND pg_temp.line_count('d6000000-0000-0000-0000-000000000001') = 1
  AND pg_temp.order_count('d6000000-0000-0000-0000-000000000001') = 0,
  'zero stock does not change stock or create an order'
);

DO $$
BEGIN
  PERFORM pg_temp.clear_cart('d6000000-0000-0000-0000-000000000001');
  PERFORM pg_temp.add_line(
    'd6000000-0000-0000-0000-000000000001',
    'd6300000-0000-0000-0000-000000000006',
    2
  );
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.create_order_from_cart(
      37000,
      'd6400000-0000-0000-0000-000000000010'::uuid
    )$$
  ),
  'INSUFFICIENT_STOCK',
  'a short line raises INSUFFICIENT_STOCK'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT ok(
  pg_temp.variant_stock('d6300000-0000-0000-0000-000000000006') = 1
  AND pg_temp.line_count('d6000000-0000-0000-0000-000000000001') = 1
  AND pg_temp.order_count('d6000000-0000-0000-0000-000000000001') = 0,
  'a short line does not change stock or create an order'
);

DO $$
BEGIN
  PERFORM pg_temp.clear_cart('d6000000-0000-0000-0000-000000000001');
  PERFORM pg_temp.add_line(
    'd6000000-0000-0000-0000-000000000001',
    'd6300000-0000-0000-0000-000000000001',
    2
  );
  PERFORM pg_temp.add_line(
    'd6000000-0000-0000-0000-000000000001',
    'd6300000-0000-0000-0000-000000000002',
    1
  );
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT ok(
  pg_temp.total_is(40000, 5000, 45000),
  'a valid cart total is subtotal plus shipping'
);

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.create_order_from_cart(
      1,
      'd6400000-0000-0000-0000-000000000010'::uuid
    )$$
  ),
  'TOTAL_CHANGED',
  'a wrong non-null total raises TOTAL_CHANGED'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT ok(
  pg_temp.variant_stock('d6300000-0000-0000-0000-000000000001') = 10
  AND pg_temp.variant_stock('d6300000-0000-0000-0000-000000000002') = 5
  AND pg_temp.line_count('d6000000-0000-0000-0000-000000000001') = 2
  AND pg_temp.order_count('d6000000-0000-0000-0000-000000000001') = 0,
  'a total mismatch does not change stock or create an order'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.create_order_from_cart(NULL::integer, NULL::uuid)$$
  ),
  'IDEMPOTENCY_KEY_REQUIRED',
  'a null key raises IDEMPOTENCY_KEY_REQUIRED even when the total is null'
);

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.create_order_from_cart(
      NULL::integer,
      'd6400000-0000-0000-0000-000000000011'::uuid
    )$$
  ),
  'TOTAL_CHANGED',
  'a null total raises TOTAL_CHANGED before the replay lookup'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT is(
  pg_temp.order_count('d6000000-0000-0000-0000-000000000001'),
  0,
  'null key and null total do not create an order'
);

DO $$
BEGIN
  PERFORM pg_temp.set_profile(
    'd6000000-0000-0000-0000-000000000001',
    'Ada Lovelace',
    NULL,
    NULL,
    NULL,
    NULL
  );
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.create_order_from_cart(
      45000,
      'd6400000-0000-0000-0000-000000000010'::uuid
    )$$
  ),
  'ADDRESS_REQUIRED',
  'a missing line and phone raises ADDRESS_REQUIRED'
);

DO $$
BEGIN
  PERFORM pg_temp.set_profile(
    'd6000000-0000-0000-0000-000000000001',
    'Ada Lovelace',
    '+201012345678',
    '   ',
    'Cairo',
    NULL
  );
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.create_order_from_cart(
      45000,
      'd6400000-0000-0000-0000-000000000010'::uuid
    )$$
  ),
  'ADDRESS_REQUIRED',
  'a whitespace address line raises ADDRESS_REQUIRED'
);

DO $$
BEGIN
  PERFORM pg_temp.set_profile(
    'd6000000-0000-0000-0000-000000000001',
    'Ada Lovelace',
    '+201012345678',
    '12 Nile St',
    NULL,
    NULL
  );
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.create_order_from_cart(
      45000,
      'd6400000-0000-0000-0000-000000000010'::uuid
    )$$
  ),
  'ADDRESS_REQUIRED',
  'a missing city raises ADDRESS_REQUIRED'
);

DO $$
BEGIN
  PERFORM pg_temp.set_profile(
    'd6000000-0000-0000-0000-000000000001',
    'Ada Lovelace',
    NULL,
    '12 Nile St',
    'Cairo',
    NULL
  );
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.create_order_from_cart(
      45000,
      'd6400000-0000-0000-0000-000000000010'::uuid
    )$$
  ),
  'PHONE_REQUIRED',
  'a null phone raises PHONE_REQUIRED'
);

DO $$
BEGIN
  PERFORM pg_temp.set_profile(
    'd6000000-0000-0000-0000-000000000001',
    'Ada Lovelace',
    '',
    '12 Nile St',
    'Cairo',
    NULL
  );
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.create_order_from_cart(
      45000,
      'd6400000-0000-0000-0000-000000000010'::uuid
    )$$
  ),
  'PHONE_REQUIRED',
  'an empty phone raises PHONE_REQUIRED'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT ok(
  pg_temp.variant_stock('d6300000-0000-0000-0000-000000000001') = 10
  AND pg_temp.variant_stock('d6300000-0000-0000-0000-000000000002') = 5
  AND pg_temp.line_count('d6000000-0000-0000-0000-000000000001') = 2
  AND pg_temp.order_count('d6000000-0000-0000-0000-000000000001') = 0,
  'address and phone failures leave the cart and stock unchanged'
);

DO $$
BEGIN
  PERFORM pg_temp.clear_cart('d6000000-0000-0000-0000-000000000001');
  PERFORM pg_temp.set_profile(
    'd6000000-0000-0000-0000-000000000001',
    'Ada Lovelace',
    '+201012345678',
    '12 Nile St',
    'Cairo',
    '   '
  );
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.create_order_from_cart(
      45000,
      'd6400000-0000-0000-0000-000000000012'::uuid
    )$$
  ),
  'CART_EMPTY',
  'a new key on an empty cart raises CART_EMPTY'
);

DO $$
DECLARE
  v_id uuid;
BEGIN
  PERFORM pg_temp.clear_cart('d6000000-0000-0000-0000-000000000001');
  PERFORM pg_temp.add_line(
    'd6000000-0000-0000-0000-000000000001',
    'd6300000-0000-0000-0000-000000000001',
    2
  );
  PERFORM pg_temp.add_line(
    'd6000000-0000-0000-0000-000000000001',
    'd6300000-0000-0000-0000-000000000002',
    1
  );
  PERFORM pg_temp.set_profile(
    'd6000000-0000-0000-0000-000000000001',
    'Ada Lovelace',
    '+201012345678',
    '12 Nile St',
    'Cairo',
    '   '
  );
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
  v_id := public.create_order_from_cart(
    45000,
    'd6400000-0000-0000-0000-000000000001'::uuid
  );
  PERFORM set_config('boson.success_order', v_id::text, true);
  EXECUTE 'RESET ROLE';
END;
$$;

SELECT ok(
  (
    SELECT status = 'pending'
      AND payment_method = 'cod'
      AND payment_status = 'pending'
      AND subtotal_piasters = 40000
      AND shipping_fee_piasters = 5000
      AND total_piasters = 45000
      AND full_name_snapshot = 'Ada Lovelace'
      AND phone_snapshot = '+201012345678'
      AND idempotency_key = 'd6400000-0000-0000-0000-000000000001'::uuid
      AND order_number IS NOT NULL
      AND user_id = 'd6000000-0000-0000-0000-000000000001'::uuid
    FROM public.orders
    WHERE id = current_setting('boson.success_order')::uuid
  ),
  'the placed order stores the server total, contact snapshots, and pending COD'
);

SELECT is(
  (
    SELECT address_snapshot
    FROM public.orders
    WHERE id = current_setting('boson.success_order')::uuid
  ),
  jsonb_build_object('line', '12 Nile St', 'city', 'Cairo', 'area', NULL),
  'address snapshot stores line, city, and a null area'
);

SELECT is(
  (
    SELECT jsonb_agg(
      jsonb_build_object(
        'variant_id', variant_id,
        'quantity', quantity,
        'unit_price_piasters', unit_price_piasters,
        'name_snapshot', name_snapshot,
        'color_snapshot', color_snapshot,
        'size_snapshot', size_snapshot,
        'image_snapshot', image_snapshot
      )
      ORDER BY variant_id
    )
    FROM public.order_items
    WHERE order_id = current_setting('boson.success_order')::uuid
  ),
  jsonb_build_array(
    jsonb_build_object(
      'variant_id', 'd6300000-0000-0000-0000-000000000001'::uuid,
      'quantity', 2,
      'unit_price_piasters', 10000,
      'name_snapshot', 'Order phone',
      'color_snapshot', 'Black',
      'size_snapshot', '128 GB',
      'image_snapshot', 'orders/a.png'
    ),
    jsonb_build_object(
      'variant_id', 'd6300000-0000-0000-0000-000000000002'::uuid,
      'quantity', 1,
      'unit_price_piasters', 20000,
      'name_snapshot', 'Order phone',
      'color_snapshot', 'Blue',
      'size_snapshot', '256 GB',
      'image_snapshot', 'orders/b.png'
    )
  ),
  'order item snapshots store the variant label, price, and thumbnail'
);

SELECT ok(
  pg_temp.variant_stock('d6300000-0000-0000-0000-000000000001') = 8
  AND pg_temp.variant_stock('d6300000-0000-0000-0000-000000000002') = 4
  AND pg_temp.line_count('d6000000-0000-0000-0000-000000000001') = 0
  AND (
    SELECT count(*)::integer
    FROM public.carts
    WHERE user_id = 'd6000000-0000-0000-0000-000000000001'
  ) = 1,
  'checkout decrements stock, clears lines, and keeps the cart row'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT is(
  public.create_order_from_cart(
    1,
    'd6400000-0000-0000-0000-000000000001'::uuid
  ),
  current_setting('boson.success_order')::uuid,
  'the same key returns the existing order after the cart is empty'
);

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.create_order_from_cart(
      NULL::integer,
      'd6400000-0000-0000-0000-000000000001'::uuid
    )$$
  ),
  'TOTAL_CHANGED',
  'a null total does not replay an existing key'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT ok(
  pg_temp.order_count('d6000000-0000-0000-0000-000000000001') = 1
  AND pg_temp.variant_stock('d6300000-0000-0000-0000-000000000001') = 8
  AND pg_temp.variant_stock('d6300000-0000-0000-0000-000000000002') = 4,
  'replay and a null total do not create another order or change stock'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000002');
END;
$$;

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.create_order_from_cart(
      1,
      'd6400000-0000-0000-0000-000000000001'::uuid
    )$$
  ),
  'CART_EMPTY',
  'another user with the same key does not receive the order'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT is(
  pg_temp.order_count('d6000000-0000-0000-0000-000000000002'),
  0,
  'the other user has no order'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.create_order_from_cart(
      1,
      'd6400000-0000-0000-0000-000000000013'::uuid
    )$$
  ),
  'CART_EMPTY',
  'a new key after checkout raises CART_EMPTY'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT is(
  pg_temp.order_count('d6000000-0000-0000-0000-000000000001'),
  1,
  'the empty-cart key does not create a second order'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT is(
  (SELECT count(*)::integer FROM public.orders),
  1,
  'the buyer can read their order'
);

SELECT is(
  (SELECT count(*)::integer FROM public.order_items),
  2,
  'the buyer can read their order items'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000002');
END;
$$;

SELECT is(
  (SELECT count(*)::integer FROM public.orders),
  0,
  'another user cannot read the order'
);

SELECT is(
  (SELECT count(*)::integer FROM public.order_items),
  0,
  'another user cannot read the order items'
);

SELECT is(
  pg_temp.raised_hint(format(
    'SELECT public.cancel_order(%L::uuid)',
    current_setting('boson.success_order')
  )),
  'CANNOT_CANCEL',
  'another user cannot cancel the order'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT is(
  pg_temp.raised_hint(
    $$SELECT public.cancel_order('d6500000-0000-0000-0000-000000000001'::uuid)$$
  ),
  'CANNOT_CANCEL',
  'an unknown order raises CANNOT_CANCEL'
);

SELECT throws_ok(
  format(
    $sql$INSERT INTO public.orders (
      user_id, shipping_fee_piasters, subtotal_piasters, total_piasters,
      address_snapshot, phone_snapshot, idempotency_key
    ) VALUES (
      'd6000000-0000-0000-0000-000000000001',
      5000, 10000, 15000, '{}'::jsonb, '+201012345678', %L::uuid
    )$sql$,
    'd6400000-0000-0000-0000-0000000000ff'
  ),
  '42501',
  NULL,
  'authenticated cannot insert an order'
);

SELECT throws_ok(
  format(
    'UPDATE public.orders SET phone_snapshot = %L WHERE id = %L::uuid',
    '+201112345678',
    current_setting('boson.success_order')
  ),
  '42501',
  NULL,
  'authenticated cannot update an order'
);

SELECT throws_ok(
  format(
    'DELETE FROM public.orders WHERE id = %L::uuid',
    current_setting('boson.success_order')
  ),
  '42501',
  NULL,
  'authenticated cannot delete an order'
);

SELECT throws_ok(
  format(
    $sql$INSERT INTO public.order_items (
      order_id, variant_id, quantity, unit_price_piasters, name_snapshot
    ) VALUES (%L::uuid, 'd6300000-0000-0000-0000-000000000001', 1, 10000, 'Nope')$sql$,
    current_setting('boson.success_order')
  ),
  '42501',
  NULL,
  'authenticated cannot insert an order item'
);

SELECT throws_ok(
  format(
    'UPDATE public.order_items SET quantity = 1 WHERE order_id = %L::uuid',
    current_setting('boson.success_order')
  ),
  '42501',
  NULL,
  'authenticated cannot update an order item'
);

SELECT throws_ok(
  format(
    'DELETE FROM public.order_items WHERE order_id = %L::uuid',
    current_setting('boson.success_order')
  ),
  '42501',
  NULL,
  'authenticated cannot delete an order item'
);

SET LOCAL ROLE anon;

SELECT throws_ok(
  'SELECT count(*) FROM public.orders',
  '42501',
  NULL,
  'anon cannot select orders'
);

SELECT throws_ok(
  'SELECT count(*) FROM public.order_items',
  '42501',
  NULL,
  'anon cannot select order items'
);

RESET ROLE;

SELECT ok(
  pg_temp.variant_stock('d6300000-0000-0000-0000-000000000001') = 8
  AND pg_temp.variant_stock('d6300000-0000-0000-0000-000000000002') = 4
  AND (
    SELECT status = 'pending'
    FROM public.orders
    WHERE id = current_setting('boson.success_order')::uuid
  ),
  'a rejected cancel leaves the pending order and its stock'
);

SELECT lives_ok(
  format(
    'UPDATE public.orders SET status = %L WHERE id = %L::uuid',
    'confirmed',
    current_setting('boson.success_order')
  ),
  'pending moves to confirmed'
);

SELECT lives_ok(
  format(
    'UPDATE public.orders SET status = %L WHERE id = %L::uuid',
    'shipped',
    current_setting('boson.success_order')
  ),
  'confirmed moves to shipped'
);

SELECT lives_ok(
  format(
    'UPDATE public.orders SET status = %L WHERE id = %L::uuid',
    'delivered',
    current_setting('boson.success_order')
  ),
  'shipped moves to delivered'
);

SELECT is(
  (
    SELECT status
    FROM public.orders
    WHERE id = current_setting('boson.success_order')::uuid
  ),
  'delivered',
  'the forward path reaches delivered'
);

SELECT is(
  pg_temp.raised_hint(format(
    'UPDATE public.orders SET status = %L WHERE id = %L::uuid',
    'shipped',
    current_setting('boson.success_order')
  )),
  'STATUS_LOCKED',
  'a backward move from delivered is blocked'
);

SELECT is(
  pg_temp.raised_hint(format(
    'UPDATE public.orders SET status = %L WHERE id = %L::uuid',
    'cancelled',
    current_setting('boson.success_order')
  )),
  'STATUS_LOCKED',
  'a direct cancel from delivered is blocked'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT is(
  pg_temp.raised_hint(format(
    'SELECT public.cancel_order(%L::uuid)',
    current_setting('boson.success_order')
  )),
  'CANNOT_CANCEL',
  'cancel_order rejects an order that is not pending'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT ok(
  pg_temp.variant_stock('d6300000-0000-0000-0000-000000000001') = 8
  AND pg_temp.variant_stock('d6300000-0000-0000-0000-000000000002') = 4,
  'a rejected cancel of a delivered order does not restore stock'
);

DO $$
DECLARE
  v_id uuid;
BEGIN
  PERFORM pg_temp.clear_cart('d6000000-0000-0000-0000-000000000001');
  PERFORM pg_temp.add_line(
    'd6000000-0000-0000-0000-000000000001',
    'd6300000-0000-0000-0000-000000000001',
    1
  );
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
  v_id := public.create_order_from_cart(
    15000,
    'd6400000-0000-0000-0000-000000000002'::uuid
  );
  PERFORM set_config('boson.order_two', v_id::text, true);
  EXECUTE 'RESET ROLE';
END;
$$;

SELECT ok(
  (
    SELECT status = 'pending'
    FROM public.orders
    WHERE id = current_setting('boson.order_two')::uuid
  )
  AND pg_temp.variant_stock('d6300000-0000-0000-0000-000000000001') = 7,
  'the second order is pending and decrements stock'
);

SELECT is(
  pg_temp.raised_hint(format(
    'UPDATE public.orders SET status = %L WHERE id = %L::uuid',
    'shipped',
    current_setting('boson.order_two')
  )),
  'STATUS_LOCKED',
  'pending to shipped is blocked'
);

SELECT is(
  (
    SELECT status
    FROM public.orders
    WHERE id = current_setting('boson.order_two')::uuid
  ),
  'pending',
  'a skipped status move leaves the order pending'
);

SELECT is(
  pg_temp.raised_hint(format(
    'UPDATE public.orders SET status = %L WHERE id = %L::uuid',
    'cancelled',
    current_setting('boson.order_two')
  )),
  'STATUS_LOCKED',
  'a dashboard cancel is blocked'
);

SELECT is(
  (
    SELECT status
    FROM public.orders
    WHERE id = current_setting('boson.order_two')::uuid
  ),
  'pending',
  'a blocked dashboard cancel leaves the order pending'
);

SELECT lives_ok(
  format(
    'UPDATE public.orders SET status = %L WHERE id = %L::uuid',
    'confirmed',
    current_setting('boson.order_two')
  ),
  'the second order moves to confirmed'
);

SELECT is(
  (
    SELECT status
    FROM public.orders
    WHERE id = current_setting('boson.order_two')::uuid
  ),
  'confirmed',
  'the second order is confirmed'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT is(
  pg_temp.raised_hint(format(
    'SELECT public.cancel_order(%L::uuid)',
    current_setting('boson.order_two')
  )),
  'CANNOT_CANCEL',
  'cancel_order rejects a confirmed order'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT is(
  pg_temp.variant_stock('d6300000-0000-0000-0000-000000000001'),
  7,
  'a rejected cancel of a confirmed order does not restore stock'
);

DO $$
DECLARE
  v_id uuid;
BEGIN
  PERFORM pg_temp.clear_cart('d6000000-0000-0000-0000-000000000001');
  PERFORM pg_temp.add_line(
    'd6000000-0000-0000-0000-000000000001',
    'd6300000-0000-0000-0000-000000000002',
    1
  );
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
  v_id := public.create_order_from_cart(
    25000,
    'd6400000-0000-0000-0000-000000000003'::uuid
  );
  PERFORM set_config('boson.order_three', v_id::text, true);

  PERFORM pg_temp.clear_cart('d6000000-0000-0000-0000-000000000001');
  PERFORM pg_temp.add_line(
    'd6000000-0000-0000-0000-000000000001',
    'd6300000-0000-0000-0000-000000000001',
    1
  );
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
  v_id := public.create_order_from_cart(
    15000,
    'd6400000-0000-0000-0000-000000000004'::uuid
  );
  PERFORM set_config('boson.order_four', v_id::text, true);
  EXECUTE 'RESET ROLE';
END;
$$;

SELECT ok(
  (
    SELECT status = 'pending'
    FROM public.orders
    WHERE id = current_setting('boson.order_three')::uuid
  )
  AND (
    SELECT status = 'pending'
    FROM public.orders
    WHERE id = current_setting('boson.order_four')::uuid
  )
  AND pg_temp.variant_stock('d6300000-0000-0000-0000-000000000001') = 6
  AND pg_temp.variant_stock('d6300000-0000-0000-0000-000000000002') = 3,
  'two further orders are pending with stock decremented'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT lives_ok(
  format(
    'SELECT public.cancel_order(%L::uuid)',
    current_setting('boson.order_three')
  ),
  'cancel_order cancels the caller pending order'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT ok(
  (
    SELECT status = 'cancelled'
    FROM public.orders
    WHERE id = current_setting('boson.order_three')::uuid
  )
  AND pg_temp.variant_stock('d6300000-0000-0000-0000-000000000002') = 4
  AND pg_temp.variant_stock('d6300000-0000-0000-0000-000000000001') = 6,
  'cancel_order restores only that order stock'
);

SELECT is(
  pg_temp.raised_hint(format(
    'UPDATE public.orders SET status = %L WHERE id = %L::uuid',
    'cancelled',
    current_setting('boson.order_four')
  )),
  'STATUS_LOCKED',
  'a later direct cancel in the same transaction is still blocked'
);

SELECT is(
  (
    SELECT status
    FROM public.orders
    WHERE id = current_setting('boson.order_four')::uuid
  ),
  'pending',
  'the second pending order stays pending'
);

DO $$
BEGIN
  PERFORM pg_temp.assume_user('d6000000-0000-0000-0000-000000000001');
END;
$$;

SELECT is(
  pg_temp.raised_hint(format(
    'SELECT public.cancel_order(%L::uuid)',
    current_setting('boson.order_three')
  )),
  'CANNOT_CANCEL',
  'a second cancel of the same order raises CANNOT_CANCEL'
);

DO $$
BEGIN
  PERFORM pg_temp.become_owner();
END;
$$;

SELECT is(
  pg_temp.variant_stock('d6300000-0000-0000-0000-000000000002'),
  4,
  'a second cancel does not restore stock again'
);

SELECT ok(
  (
    SELECT count(*) = 4
      AND count(DISTINCT order_number) = 4
      AND bool_and(order_number IS NOT NULL)
    FROM public.orders
  ),
  'order numbers are generated and distinct'
);

SELECT throws_ok(
  $$DELETE FROM auth.users WHERE id = 'd6000000-0000-0000-0000-000000000001'$$,
  '23503',
  NULL,
  'deleting a user who has an order fails'
);

SELECT finish();

ROLLBACK;
