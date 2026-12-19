CREATE TABLE orders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_number bigint GENERATED ALWAYS AS IDENTITY UNIQUE, -- display only: prefix BOS- plus this decimal value, unpadded
  user_id uuid NOT NULL REFERENCES auth.users(id), -- no ON DELETE: order history is kept
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'confirmed', 'shipped', 'delivered', 'cancelled')),
  payment_method text NOT NULL DEFAULT 'cod'
    CHECK (payment_method IN ('cod')),
  payment_status text NOT NULL DEFAULT 'pending'
    CHECK (payment_status IN ('pending', 'paid', 'failed')),
  shipping_fee_piasters integer NOT NULL CHECK (shipping_fee_piasters >= 0),
  subtotal_piasters integer NOT NULL CHECK (subtotal_piasters > 0),
  total_piasters integer NOT NULL,
  address_snapshot jsonb NOT NULL,
  phone_snapshot text NOT NULL,
  full_name_snapshot text, -- optional; settled: stored, no error code
  idempotency_key uuid NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (total_piasters = subtotal_piasters + shipping_fee_piasters),
  UNIQUE (user_id, idempotency_key)
);
-- user_id has no ON DELETE. Deleting a user in the dashboard fails. This is intentional:
-- order history is kept. Deactivate variants; never delete them.
-- Customer-facing label is `BOS-` plus the decimal order_number, with no zero-padding
-- (`BOS-1` for the first order). `id` is the uuid used by routes and GetOrderDetails.
-- The prefix is not stored.

CREATE TABLE order_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id uuid NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  variant_id uuid NOT NULL REFERENCES product_variants(id),
  quantity integer NOT NULL CHECK (quantity > 0),
  unit_price_piasters integer NOT NULL CHECK (unit_price_piasters > 0),
  name_snapshot text NOT NULL,
  color_snapshot text,
  size_snapshot text,
  image_snapshot text -- thumbnail path
);

CREATE INDEX idx_orders_user_created ON orders(user_id, created_at DESC);
CREATE INDEX idx_order_items_order ON order_items(order_id);

ALTER TABLE orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE order_items ENABLE ROW LEVEL SECURITY;

CREATE POLICY orders_select_own ON orders FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()));
CREATE POLICY order_items_select_own ON order_items FOR SELECT TO authenticated
  USING (order_id IN (SELECT id FROM orders WHERE user_id = (SELECT auth.uid())));
-- No INSERT/UPDATE/DELETE policies: orders change only through the functions below.

REVOKE ALL ON orders, order_items FROM anon, authenticated;
GRANT SELECT ON orders, order_items TO authenticated;

-- shipping_fee_piasters() is created in 0001_foundation.

-- Read-only breakdown for the checkout screen.
-- Prices every cart line at the current price, including unavailable lines.
-- Never raises for unavailable lines. Empty cart returns all zeros.
-- Field names: subtotal, shipping, total.
CREATE OR REPLACE FUNCTION get_cart_total()
RETURNS TABLE (subtotal integer, shipping integer, total integer)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING HINT = 'NOT_AUTHENTICATED';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM carts c JOIN cart_items ci ON ci.cart_id = c.id WHERE c.user_id = v_user_id
  ) THEN
    subtotal := 0; shipping := 0; total := 0;
    RETURN NEXT;
    RETURN;
  END IF;

  RETURN QUERY SELECT * FROM private.cart_totals(v_user_id);
END;
$$;

CREATE OR REPLACE FUNCTION create_order_from_cart(
  p_expected_total_piasters integer,
  p_idempotency_key uuid
)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE
  v_user_id  uuid := auth.uid();
  v_cart_id  uuid;
  v_shipping integer;
  v_subtotal integer;
  v_total    integer;
  v_order_id uuid;
  v_line text; v_city text; v_area text; v_phone text; v_name text;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING HINT = 'NOT_AUTHENTICATED';
  END IF;

  IF p_idempotency_key IS NULL THEN
    RAISE EXCEPTION 'Idempotency key required' USING HINT = 'IDEMPOTENCY_KEY_REQUIRED';
  END IF;

  IF p_expected_total_piasters IS NULL THEN
    RAISE EXCEPTION 'Total changed' USING HINT = 'TOTAL_CHANGED';
  END IF;

  SELECT id INTO v_order_id
    FROM orders
   WHERE user_id = v_user_id AND idempotency_key = p_idempotency_key;
  IF FOUND THEN
    RETURN v_order_id;
  END IF;

  -- Lock order: carts row first.
  -- The pre-lock lookup above is the fast path. This recheck runs after the
  -- lock so a concurrent call that committed while we waited is returned
  -- instead of raising CART_EMPTY on an already-emptied cart.
  SELECT id INTO v_cart_id FROM carts WHERE user_id = v_user_id FOR UPDATE;
  IF v_cart_id IS NULL THEN
    RAISE EXCEPTION 'Cart missing' USING HINT = 'CART_MISSING';
  END IF;

  SELECT id INTO v_order_id
    FROM orders
   WHERE user_id = v_user_id AND idempotency_key = p_idempotency_key;
  IF FOUND THEN
    RETURN v_order_id;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM cart_items WHERE cart_id = v_cart_id) THEN
    RAISE EXCEPTION 'Cart is empty' USING HINT = 'CART_EMPTY';
  END IF;

  SELECT NULLIF(btrim(address_line), ''), NULLIF(btrim(city), ''),
         NULLIF(btrim(area), ''), NULLIF(btrim(phone), ''),
         NULLIF(btrim(full_name), '')
    INTO v_line, v_city, v_area, v_phone, v_name
    FROM profiles WHERE id = v_user_id;

  IF v_line IS NULL OR v_city IS NULL THEN
    RAISE EXCEPTION 'Address required' USING HINT = 'ADDRESS_REQUIRED';
  END IF;
  IF v_phone IS NULL THEN
    RAISE EXCEPTION 'Phone required' USING HINT = 'PHONE_REQUIRED';
  END IF;

  -- Lock cart_items by id, then variants by id.
  PERFORM 1 FROM cart_items WHERE cart_id = v_cart_id ORDER BY id FOR UPDATE;

  PERFORM 1 FROM product_variants
   WHERE id IN (SELECT variant_id FROM cart_items WHERE cart_id = v_cart_id)
   ORDER BY id
   FOR UPDATE;

  IF EXISTS (
    SELECT 1 FROM cart_items ci
    JOIN product_variants v ON v.id = ci.variant_id
    JOIN products p ON p.id = v.product_id
    WHERE ci.cart_id = v_cart_id AND (NOT v.is_active OR NOT p.is_active)
  ) THEN
    RAISE EXCEPTION 'Item unavailable' USING HINT = 'ITEM_UNAVAILABLE';
  END IF;

  IF EXISTS (
    SELECT 1 FROM cart_items ci
    JOIN product_variants v ON v.id = ci.variant_id
    WHERE ci.cart_id = v_cart_id AND v.stock < ci.quantity
  ) THEN
    RAISE EXCEPTION 'Insufficient stock' USING HINT = 'INSUFFICIENT_STOCK';
  END IF;

  SELECT t.subtotal, t.shipping, t.total
    INTO v_subtotal, v_shipping, v_total
    FROM private.cart_totals(v_user_id) t;

  IF v_total <> p_expected_total_piasters THEN
    RAISE EXCEPTION 'Total changed' USING HINT = 'TOTAL_CHANGED';
  END IF;

  UPDATE product_variants v
     SET stock = v.stock - ci.quantity
    FROM cart_items ci
   WHERE ci.cart_id = v_cart_id AND v.id = ci.variant_id;

  INSERT INTO orders (user_id, shipping_fee_piasters, subtotal_piasters, total_piasters,
                      address_snapshot, phone_snapshot, full_name_snapshot, idempotency_key)
  VALUES (v_user_id, v_shipping, v_subtotal, v_total,
          jsonb_build_object('line', v_line, 'city', v_city, 'area', v_area),
          v_phone, v_name, p_idempotency_key)
  RETURNING id INTO v_order_id;

  INSERT INTO order_items (order_id, variant_id, quantity, unit_price_piasters,
                           name_snapshot, color_snapshot, size_snapshot, image_snapshot)
  SELECT v_order_id, v.id, ci.quantity, v.price_piasters,
         p.name, v.color, v.storage_or_size, v.thumbnail_path
    FROM cart_items ci
    JOIN product_variants v ON v.id = ci.variant_id
    JOIN products p ON p.id = v.product_id
   WHERE ci.cart_id = v_cart_id;

  DELETE FROM cart_items WHERE cart_id = v_cart_id;

  RETURN v_order_id;
END;
$$;
-- All-or-nothing. Unavailable raises ITEM_UNAVAILABLE. Short raises INSUFFICIENT_STOCK.
-- Neither creates an order or changes stock.
-- Compares only the total, using private.cart_totals.
-- Same (user_id, idempotency_key) returns the existing order, even if the cart is empty
-- or the expected total differs. That lookup is this function, not an orders-list read.
-- A client retry after a lost response calls this function again with the same key.
-- Normal Place order stays disabled on an empty cart. The separate retry action may
-- still call this function. A new checkout attempt uses a new key.

CREATE OR REPLACE FUNCTION cancel_order(p_order_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Not authenticated' USING HINT = 'NOT_AUTHENTICATED';
  END IF;

  PERFORM 1 FROM orders
   WHERE id = p_order_id AND user_id = v_user_id AND status = 'pending'
   FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Cannot cancel' USING HINT = 'CANNOT_CANCEL';
  END IF;

  PERFORM 1 FROM product_variants
   WHERE id IN (SELECT variant_id FROM order_items WHERE order_id = p_order_id)
   ORDER BY id
   FOR UPDATE;

  UPDATE product_variants v
     SET stock = v.stock + oi.quantity
    FROM order_items oi
   WHERE oi.order_id = p_order_id AND v.id = oi.variant_id;

  PERFORM set_config('app.order_cancel', 'on', true);
  UPDATE orders SET status = 'cancelled' WHERE id = p_order_id;
  PERFORM set_config('app.order_cancel', 'off', true);
END;
$$;

REVOKE EXECUTE ON FUNCTION get_cart_total() FROM public, anon;
REVOKE EXECUTE ON FUNCTION create_order_from_cart(integer, uuid) FROM public, anon;
REVOKE EXECUTE ON FUNCTION cancel_order(uuid) FROM public, anon;

GRANT EXECUTE ON FUNCTION get_cart_total() TO authenticated;
GRANT EXECUTE ON FUNCTION create_order_from_cart(integer, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION cancel_order(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION guard_order_status()
RETURNS trigger LANGUAGE plpgsql SET search_path = public, pg_temp AS $$
BEGIN
  IF NEW.status = OLD.status THEN
    RETURN NEW;
  END IF;

  IF OLD.status IN ('cancelled', 'delivered') THEN
    RAISE EXCEPTION 'Terminal status' USING HINT = 'STATUS_LOCKED';
  END IF;

  IF NEW.status = 'cancelled' THEN
    IF current_setting('app.order_cancel', true) = 'on' THEN
      RETURN NEW;
    END IF;
    RAISE EXCEPTION 'Cancel only via cancel_order' USING HINT = 'STATUS_LOCKED';
  END IF;

  IF NOT (
    (OLD.status = 'pending' AND NEW.status = 'confirmed') OR
    (OLD.status = 'confirmed' AND NEW.status = 'shipped') OR
    (OLD.status = 'shipped' AND NEW.status = 'delivered')
  ) THEN
    RAISE EXCEPTION 'Invalid status move' USING HINT = 'STATUS_LOCKED';
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER orders_status_guard
  BEFORE UPDATE OF status ON orders
  FOR EACH ROW EXECUTE FUNCTION guard_order_status();

REVOKE EXECUTE ON FUNCTION guard_order_status() FROM public, anon, authenticated;
