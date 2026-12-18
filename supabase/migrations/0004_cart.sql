CREATE TABLE cart_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  cart_id uuid NOT NULL REFERENCES carts(id) ON DELETE CASCADE,
  variant_id uuid NOT NULL REFERENCES product_variants(id),
  quantity integer NOT NULL CHECK (quantity BETWEEN 1 AND 10),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (cart_id, variant_id)
);

ALTER TABLE cart_items ENABLE ROW LEVEL SECURITY;
-- No SELECT, INSERT, UPDATE, or DELETE policies.
-- get_cart() is the only read path. Mutations go through the functions below.
REVOKE ALL ON cart_items FROM anon, authenticated;

CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM public, anon, authenticated;

CREATE OR REPLACE FUNCTION private.cart_snapshot(p_user_id uuid)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp AS $$
  SELECT COALESCE(jsonb_agg(line ORDER BY created_at, id), '[]'::jsonb)
  FROM (
    SELECT
      ci.id,
      ci.created_at,
      ci.variant_id,
      v.product_id,
      ci.quantity,
      v.price_piasters AS unit_price_piasters,
      p.name,
      v.color,
      v.storage_or_size,
      v.thumbnail_path,
      v.stock,
      (v.is_active AND p.is_active) AS is_available,
      (v.stock < ci.quantity) AS is_short
    FROM carts c
    JOIN cart_items ci ON ci.cart_id = c.id
    JOIN product_variants v ON v.id = ci.variant_id
    JOIN products p ON p.id = v.product_id
    WHERE c.user_id = p_user_id
  ) line;
$$;

CREATE OR REPLACE FUNCTION private.cart_totals(p_user_id uuid)
RETURNS TABLE (subtotal integer, shipping integer, total integer)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE
  v_subtotal bigint;
  v_shipping integer := shipping_fee_piasters();
  v_total bigint;
BEGIN
  SELECT COALESCE(SUM(v.price_piasters::bigint * ci.quantity), 0)
    INTO v_subtotal
    FROM carts c
    JOIN cart_items ci ON ci.cart_id = c.id
    JOIN product_variants v ON v.id = ci.variant_id
   WHERE c.user_id = p_user_id;

  v_total := v_subtotal + v_shipping;
  IF v_subtotal > 2147483647 OR v_total > 2147483647 THEN
    RAISE EXCEPTION 'Total overflow' USING HINT = 'TOTAL_CHANGED';
  END IF;

  subtotal := v_subtotal::integer;
  shipping := v_shipping;
  total := v_total::integer;
  RETURN NEXT;
END;
$$;

REVOKE ALL ON FUNCTION private.cart_snapshot(uuid) FROM public, anon, authenticated;
REVOKE ALL ON FUNCTION private.cart_totals(uuid) FROM public, anon, authenticated;

CREATE OR REPLACE FUNCTION get_cart()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING HINT = 'NOT_AUTHENTICATED';
  END IF;
  -- Missing cart returns an empty array. Mutations raise CART_MISSING.
  RETURN private.cart_snapshot(v_user_id);
END;
$$;
-- Returns every cart line in a stable order (created_at, id), including inactive,
-- out-of-stock, and short-stock variants.
-- Fields per line: id, created_at, variant_id, product_id, quantity, unit_price_piasters, name,
-- color, storage_or_size, thumbnail_path, stock, is_available, is_short.

CREATE OR REPLACE FUNCTION set_cart_quantity(p_variant_id uuid, p_quantity int)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_cart_id uuid;
  v_active boolean;
  v_stock integer;
  v_current integer := 0;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING HINT = 'NOT_AUTHENTICATED';
  END IF;
  IF p_quantity IS NULL OR p_quantity < 1 OR p_quantity > 10 THEN
    RAISE EXCEPTION 'Invalid quantity' USING HINT = 'INVALID_QUANTITY';
  END IF;

  SELECT id INTO v_cart_id FROM carts WHERE user_id = v_user_id FOR UPDATE;
  IF v_cart_id IS NULL THEN
    RAISE EXCEPTION 'Cart missing' USING HINT = 'CART_MISSING';
  END IF;

  SELECT (v.is_active AND p.is_active), v.stock
    INTO v_active, v_stock
    FROM product_variants v
    JOIN products p ON p.id = v.product_id
   WHERE v.id = p_variant_id;

  IF NOT FOUND OR NOT COALESCE(v_active, false) THEN
    RAISE EXCEPTION 'Item unavailable' USING HINT = 'ITEM_UNAVAILABLE';
  END IF;

  SELECT quantity INTO v_current
    FROM cart_items WHERE cart_id = v_cart_id AND variant_id = p_variant_id;
  IF NOT FOUND THEN v_current := 0; END IF;

  -- Stock is checked only when raising. A new line counts as 0.
  -- Lowering an existing line is always allowed, including a short or out-of-stock line.
  IF p_quantity > v_current AND v_stock < p_quantity THEN
    RAISE EXCEPTION 'Insufficient stock' USING HINT = 'INSUFFICIENT_STOCK';
  END IF;

  INSERT INTO cart_items (cart_id, variant_id, quantity)
  VALUES (v_cart_id, p_variant_id, p_quantity)
  ON CONFLICT (cart_id, variant_id) DO UPDATE SET quantity = EXCLUDED.quantity;

  RETURN private.cart_snapshot(v_user_id);
END;
$$;
-- Absolute set. Inactive variant or product raises ITEM_UNAVAILABLE on any set.
-- Stock is checked only when the requested quantity is greater than the current
-- quantity (a new line counts as 0). Lowering is always allowed.

CREATE OR REPLACE FUNCTION remove_cart_item(p_variant_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_cart_id uuid;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING HINT = 'NOT_AUTHENTICATED';
  END IF;

  SELECT id INTO v_cart_id FROM carts WHERE user_id = v_user_id FOR UPDATE;
  IF v_cart_id IS NULL THEN
    RAISE EXCEPTION 'Cart missing' USING HINT = 'CART_MISSING';
  END IF;

  DELETE FROM cart_items WHERE cart_id = v_cart_id AND variant_id = p_variant_id;
  -- Idempotent. Missing lines are not an error. Works for unavailable lines.

  RETURN private.cart_snapshot(v_user_id);
END;
$$;

CREATE OR REPLACE FUNCTION merge_guest_cart(p_items jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_cart_id uuid;
  v_item jsonb;
  v_variant_id uuid;
  v_qty int;
  v_applied int;
  v_existing int;
  v_active boolean;
  v_stock integer;
  v_adjusted jsonb := '[]'::jsonb;
  v_removed jsonb := '[]'::jsonb;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING HINT = 'NOT_AUTHENTICATED';
  END IF;
  IF p_items IS NULL THEN
    RAISE EXCEPTION 'Invalid quantity' USING HINT = 'INVALID_QUANTITY';
  END IF;
  IF jsonb_typeof(p_items) <> 'array' THEN
    RAISE EXCEPTION 'Invalid quantity' USING HINT = 'INVALID_QUANTITY';
  END IF;
  IF jsonb_array_length(p_items) > 50 THEN
    RAISE EXCEPTION 'Invalid quantity' USING HINT = 'INVALID_QUANTITY';
  END IF;

  -- Validation pre-pass. No cast can raise a raw error. Null-safe.
  IF EXISTS (
    SELECT 1
      FROM jsonb_array_elements(p_items) AS elem
     WHERE jsonb_typeof(elem) <> 'object'
        OR NOT COALESCE((elem->>'variant_id') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', false)
        OR NOT COALESCE((elem->>'qty') ~ '^([1-9][0-9]{0,2}|1000)$', false)
  ) THEN
    RAISE EXCEPTION 'Invalid quantity' USING HINT = 'INVALID_QUANTITY';
  END IF;

  SELECT id INTO v_cart_id FROM carts WHERE user_id = v_user_id FOR UPDATE;
  IF v_cart_id IS NULL THEN
    RAISE EXCEPTION 'Cart missing' USING HINT = 'CART_MISSING';
  END IF;

  -- Collapse duplicate variant ids by max quantity before the loop.
  FOR v_item IN
    SELECT jsonb_build_object(
             'variant_id', lower(elem->>'variant_id'),
             'qty', MAX((elem->>'qty')::int)
           ) AS value
      FROM jsonb_array_elements(p_items) AS elem
     GROUP BY lower(elem->>'variant_id')
  LOOP
    BEGIN
      v_variant_id := (v_item->>'variant_id')::uuid;
      v_qty := (v_item->>'qty')::int;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'Invalid quantity' USING HINT = 'INVALID_QUANTITY';
    END;
    IF v_variant_id IS NULL OR v_qty IS NULL OR v_qty < 1 THEN
      RAISE EXCEPTION 'Invalid quantity' USING HINT = 'INVALID_QUANTITY';
    END IF;

    SELECT (v.is_active AND p.is_active), v.stock
      INTO v_active, v_stock
      FROM product_variants v
      JOIN products p ON p.id = v.product_id
     WHERE v.id = v_variant_id;

    IF NOT FOUND OR NOT COALESCE(v_active, false) THEN
      v_removed := v_removed || jsonb_build_array(jsonb_build_object(
        'variant_id', v_variant_id, 'reason', 'unavailable'));
      CONTINUE;
    END IF;
    IF COALESCE(v_stock, 0) = 0 THEN
      v_removed := v_removed || jsonb_build_array(jsonb_build_object(
        'variant_id', v_variant_id, 'reason', 'out_of_stock'));
      CONTINUE;
    END IF;

    SELECT quantity INTO v_existing
      FROM cart_items WHERE cart_id = v_cart_id AND variant_id = v_variant_id;

    v_applied := GREATEST(COALESCE(v_existing, 0), LEAST(v_qty, 10, v_stock));

    INSERT INTO cart_items (cart_id, variant_id, quantity)
    VALUES (v_cart_id, v_variant_id, v_applied)
    ON CONFLICT (cart_id, variant_id) DO UPDATE SET quantity = EXCLUDED.quantity;

    IF v_applied < v_qty THEN
      v_adjusted := v_adjusted || jsonb_build_array(jsonb_build_object(
        'variant_id', v_variant_id, 'requested', v_qty, 'applied', v_applied));
    END IF;
  END LOOP;

  RETURN jsonb_build_object(
    'cart', private.cart_snapshot(v_user_id),
    'adjusted', v_adjusted,
    'removed', v_removed
  );
END;
$$;
-- Input is [{variant_id, qty}]. Duplicates are collapsed by max quantity before the loop.
-- NULL or non-array raises INVALID_QUANTITY. Missing cart raises CART_MISSING.
-- applied = GREATEST(existing, LEAST(guest_qty, 10, stock)). Never reduces an existing line.
-- Idempotent on repeat. Inactive → removed reason 'unavailable'. Zero stock → 'out_of_stock'.

REVOKE EXECUTE ON FUNCTION get_cart() FROM public, anon;
REVOKE EXECUTE ON FUNCTION set_cart_quantity(uuid, int) FROM public, anon;
REVOKE EXECUTE ON FUNCTION remove_cart_item(uuid) FROM public, anon;
REVOKE EXECUTE ON FUNCTION merge_guest_cart(jsonb) FROM public, anon;

GRANT EXECUTE ON FUNCTION get_cart() TO authenticated;
GRANT EXECUTE ON FUNCTION set_cart_quantity(uuid, int) TO authenticated;
GRANT EXECUTE ON FUNCTION remove_cart_item(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION merge_guest_cart(jsonb) TO authenticated;
