# Database

All money in integer piasters (1 EGP = 100 piasters).

`architecture.md` is frozen and is the source of truth for app behaviour. This file defines the schema, RLS, and functions that the architecture requires.

## Product rules

- Shipping fee: 5000 piasters (50 EGP) is the approved development and demo value. It lives only in `shipping_fee_piasters()`. V1 has no settings table.
- Max quantity per cart line: 10. The CHECK constraint and the client cap both use 10.
- Phone is required to place a COD order (delivery contact). Address line and city are required at checkout; area is optional. Edit profile may save a partial profile. `full_name` is optional, maximum 100 characters. Address line is maximum 200 characters. City and area are maximum 100 characters. Those limits match the CHECK constraints below (`length()` is character length).
- Phone format (exact stored form): `^\+20(10|11|12|15)[0-9]{8}$`. NULL and empty string are allowed so the signup trigger can insert an empty profile. The client strips spaces and dashes, accepts `01012345678` or `+201012345678`, and stores the canonical `+20` form. Checkout requires that normalized value. Users should not see a raw constraint error.
- Requires Postgres 15+ (`NULLS NOT DISTINCT`, `security_invoker` views). Set `major_version = 15` (or higher) in `supabase/config.toml`. Verify the version of your local and hosted Supabase projects.
- Recipient name is settled: optional `full_name_snapshot` is stored on the order. No new error code.
- Status guard is settled: a `BEFORE UPDATE OF status` trigger allows only the forward moves and blocks `→ cancelled` unless `cancel_order` set the transaction-local flag.

## Migration plan

All v1 schema lands in these migrations. The milestone that applies each one is in `milestones.md`.

| Migration | Contents |
|-----------|----------|
| 0001_foundation | `pg_trgm`, `set_updated_at()`, `shipping_fee_piasters()` |
| 0002_profiles_carts | `profiles`, `carts`, signup trigger, RLS |
| 0003_catalog | `categories`, `products` (with `rating_avg`, `rating_count`), `product_variants` (`image_paths`), indexes, `product_listing`, RLS, storage bucket |
| 0004_cart | `cart_items` (`created_at`), private helpers `cart_snapshot` and `cart_totals`, `get_cart`, `set_cart_quantity`, `remove_cart_item`, `merge_guest_cart`, and their REVOKE/GRANT. No client write or select policies on `cart_items`. |
| 0005_wishlist | `wishlist_items`, own-rows RLS (SELECT, INSERT, DELETE). No UPDATE. |
| 0006_orders | `orders` (with `idempotency_key` and optional `full_name_snapshot`), `order_items`, `get_cart_total` (uses `cart_totals`), `create_order_from_cart`, `cancel_order`, status-guard trigger, RLS, permissions |

Seed data lives in `supabase/seed.sql` (runs on `supabase db reset` locally; run once manually against the hosted project). Schema never goes in seed.sql.

## Lock-order rule

Every function that locks rows uses this order:

1. `carts` row (`FOR UPDATE`)
2. `cart_items` (`ORDER BY id`)
3. `product_variants` (`ORDER BY id`)

`cancel_order` locks `orders` then variants. Cart mutation functions lock the cart row first and need not lock variants, because checkout re-validates stock. This prevents deadlocks with `create_order_from_cart`.

## 0001_foundation

```sql
CREATE EXTENSION IF NOT EXISTS pg_trgm WITH SCHEMA extensions;

CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS trigger LANGUAGE plpgsql SET search_path = public, pg_temp AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

REVOKE EXECUTE ON FUNCTION set_updated_at() FROM public, anon, authenticated;

CREATE OR REPLACE FUNCTION shipping_fee_piasters()
RETURNS integer LANGUAGE sql IMMUTABLE SET search_path = public, pg_temp AS $$
  SELECT 5000
$$;

REVOKE EXECUTE ON FUNCTION shipping_fee_piasters() FROM public, anon, authenticated;
```

## 0002_profiles_carts

```sql
CREATE TABLE profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name text CHECK (full_name IS NULL OR length(full_name) <= 100),
  phone text CHECK (phone IS NULL OR phone = '' OR phone ~ '^\+20(10|11|12|15)[0-9]{8}$'),
  address_line text CHECK (address_line IS NULL OR length(address_line) <= 200),
  city text CHECK (city IS NULL OR length(city) <= 100),
  area text CHECK (area IS NULL OR length(area) <= 100),
  updated_at timestamptz NOT NULL DEFAULT now()
);
-- Phone stores NULL, empty, or canonical +20 Egyptian mobile so the signup trigger can insert an empty profile.
-- Checkout still requires a non-blank normalized phone (PHONE_REQUIRED).

CREATE TRIGGER profiles_updated_at
  BEFORE UPDATE ON profiles
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TABLE carts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TRIGGER carts_updated_at
  BEFORE UPDATE ON carts
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();
-- carts.updated_at changes only when the carts row itself is updated.
-- cart_items insert/update/delete do not touch it. Nothing in v1 reads it.

-- Signup trigger: profile + empty cart. Must never fail, or signups fail.
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
  INSERT INTO profiles (id) VALUES (NEW.id) ON CONFLICT DO NOTHING;
  INSERT INTO carts (user_id) VALUES (NEW.id) ON CONFLICT DO NOTHING;
  RETURN NEW;
END;
$$;

REVOKE EXECUTE ON FUNCTION handle_new_user() FROM public, anon, authenticated;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION handle_new_user();

ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE carts ENABLE ROW LEVEL SECURITY;

CREATE POLICY profiles_select_own ON profiles FOR SELECT TO authenticated
  USING (id = (SELECT auth.uid()));
CREATE POLICY profiles_update_own ON profiles FOR UPDATE TO authenticated
  USING (id = (SELECT auth.uid()))
  WITH CHECK (id = (SELECT auth.uid()));

CREATE POLICY carts_select_own ON carts FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()));
-- No INSERT/UPDATE/DELETE policies on carts: created by trigger only.

REVOKE ALL ON profiles, carts FROM anon, authenticated;
GRANT SELECT, UPDATE (full_name, phone, address_line, city, area) ON profiles TO authenticated;
GRANT SELECT ON carts TO authenticated;
```

## 0003_catalog

```sql
CREATE TABLE categories (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  slug text NOT NULL UNIQUE,
  parent_id uuid REFERENCES categories(id), -- future-proof, unused in v1
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE products (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  category_id uuid NOT NULL REFERENCES categories(id),
  name text NOT NULL,
  description text,
  specs jsonb,
  is_active boolean NOT NULL DEFAULT true,
  rating_avg numeric(2,1),
  rating_count integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (rating_avg IS NULL OR (rating_avg >= 0 AND rating_avg <= 5)),
  CHECK ((rating_count = 0 AND rating_avg IS NULL) OR (rating_count > 0 AND rating_avg IS NOT NULL))
);
-- rating_avg is NULL exactly when rating_count = 0. Seeded. Display and filter only.
-- A future reviews table can feed these via trigger.

CREATE TABLE product_variants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id uuid NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  color text CHECK (color IS NULL OR (length(btrim(color)) > 0 AND length(color) <= 50)),
  storage_or_size text CHECK (storage_or_size IS NULL OR (length(btrim(storage_or_size)) > 0 AND length(storage_or_size) <= 50)),
  price_piasters integer NOT NULL CHECK (price_piasters > 0),
  stock integer NOT NULL DEFAULT 0 CHECK (stock >= 0),
  thumbnail_path text CHECK (thumbnail_path IS NULL OR length(btrim(thumbnail_path)) > 0),
  image_paths text[] NOT NULL DEFAULT '{}',
  is_active boolean NOT NULL DEFAULT true,
  UNIQUE NULLS NOT DISTINCT (product_id, color, storage_or_size)
);
-- image_paths is ordered; first element is the hero. Empty array is allowed.
-- Empty strings are rejected so they cannot undermine NULLS NOT DISTINCT.
-- The unique constraint already indexes product_id (leading column).
-- Deactivate variants; never delete them (order history references them).

CREATE INDEX idx_products_category ON products(category_id);
CREATE INDEX idx_products_name_trgm ON products USING gin (name extensions.gin_trgm_ops);
```

### View: product_listing

One source of truth for list, search and filters. Only active variants count; products with no active variant do not appear.

```sql
CREATE VIEW product_listing WITH (security_invoker = true) AS
SELECT
  p.id,
  p.category_id,
  p.name,
  p.description,
  p.created_at,
  p.rating_avg,
  p.rating_count,
  MIN(v.price_piasters) AS min_price_piasters,
  BOOL_OR(v.stock > 0)  AS in_stock,
  (SELECT v2.thumbnail_path
     FROM product_variants v2
    WHERE v2.product_id = p.id AND v2.is_active
    ORDER BY v2.price_piasters, v2.id
    LIMIT 1) AS thumbnail_path
FROM products p
JOIN product_variants v ON v.product_id = p.id AND v.is_active
WHERE p.is_active
GROUP BY p.id;

REVOKE ALL ON product_listing FROM anon, authenticated;
GRANT SELECT ON product_listing TO anon, authenticated;
```

Query rules. Every ordering ends with `, id` as the tie-breaker:

- Newest: `ORDER BY created_at DESC, id`
- Price asc: `ORDER BY min_price_piasters ASC, id`
- Price desc: `ORDER BY min_price_piasters DESC, id`
- Rating desc: `ORDER BY rating_avg DESC NULLS LAST, id`

Filters:

- From-price range: both bounds against `min_price_piasters`. There is no `max_price` column.
- Minimum rating: `rating_avg >= N`. This excludes unrated products (`rating_avg` is NULL).
- Availability: `in_stock`.
- Single category: `category_id = $id`.
- Name search: `name ILIKE '%' || escaped_query || '%'`. The client escapes `%`, `_` and `\`. Search starts at 2 characters. Trigram indexes need at least 3 characters, so 1 to 2 character searches fall back to a scan. This is fine at seed size.

The app stores only relative paths and builds the URL as `<SUPABASE_URL>/storage/v1/object/public/product-images/<path>`, so the same seed works locally and on the hosted project.

### RLS and storage

```sql
ALTER TABLE categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE products ENABLE ROW LEVEL SECURITY;
ALTER TABLE product_variants ENABLE ROW LEVEL SECURITY;

CREATE POLICY categories_read ON categories FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY products_read ON products FOR SELECT TO anon, authenticated USING (is_active);
CREATE POLICY variants_read ON product_variants FOR SELECT TO anon, authenticated
  USING (is_active AND EXISTS (
    SELECT 1 FROM products p WHERE p.id = product_variants.product_id AND p.is_active));

-- Required for security_invoker view: caller must have SELECT on base tables.
REVOKE ALL ON categories, products, product_variants FROM anon, authenticated;
GRANT SELECT ON categories, products, product_variants TO anon, authenticated;

-- Public-read bucket. Uploads happen via dashboard or service-role script only.
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'product-images',
  'product-images',
  true,
  5242880,
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE
  SET file_size_limit = EXCLUDED.file_size_limit,
      allowed_mime_types = EXCLUDED.allowed_mime_types;

-- Optional. Public-URL reads do not need this policy.
-- Kept so the Storage API can list objects. No INSERT/UPDATE/DELETE for anon or authenticated.
CREATE POLICY product_images_public_read ON storage.objects
  FOR SELECT TO anon, authenticated
  USING (bucket_id = 'product-images');
```

## 0004_cart

```sql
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
```

### Private helpers

`cart_snapshot` and `cart_totals` take a user id. They live in a non-exposed `private` schema so they cannot be called by clients and cannot leak other users' carts.

```sql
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
```

### Public cart functions

All are `SECURITY DEFINER`, authenticated only, and raise `NOT_AUTHENTICATED` when `auth.uid()` is null.

```sql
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
```

## 0005_wishlist

```sql
CREATE TABLE wishlist_items (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  product_id uuid NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, product_id)
);

CREATE INDEX idx_wishlist_user_created ON wishlist_items (user_id, created_at DESC);

ALTER TABLE wishlist_items ENABLE ROW LEVEL SECURITY;

CREATE POLICY wishlist_select_own ON wishlist_items FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()));
CREATE POLICY wishlist_insert_own ON wishlist_items FOR INSERT TO authenticated
  WITH CHECK (
    user_id = (SELECT auth.uid())
    AND EXISTS (SELECT 1 FROM products p WHERE p.id = wishlist_items.product_id AND p.is_active)
  );
CREATE POLICY wishlist_delete_own ON wishlist_items FOR DELETE TO authenticated
  USING (user_id = (SELECT auth.uid()));
-- No UPDATE policy.

REVOKE ALL ON wishlist_items FROM anon, authenticated;
GRANT SELECT, INSERT, DELETE ON wishlist_items TO authenticated;
```

Wishlist screen read path: select `product_id` from `wishlist_items` ordered by `created_at DESC`, then load `product_listing` filtered by those ids. The client keeps the `created_at` order.

Direct client writes are `profiles` UPDATE of `full_name`, `phone`, `address_line`, `city`, and `area`, and `wishlist_items` SELECT, INSERT, and DELETE. `carts`, `cart_items`, `orders`, `order_items`, catalog tables, and storage uploads have no client write path.

## 0006_orders

```sql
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
```

### Error codes

Functions raise with `HINT` set to the bare code. The message is human text only and is never matched by the client. Example:

```sql
RAISE EXCEPTION 'Cart is empty' USING HINT = 'CART_EMPTY';
```

Codes: `NOT_AUTHENTICATED`, `CART_EMPTY`, `CART_MISSING`, `ADDRESS_REQUIRED`, `PHONE_REQUIRED`, `ITEM_UNAVAILABLE`, `INSUFFICIENT_STOCK`, `TOTAL_CHANGED`, `CANNOT_CANCEL`, `IDEMPOTENCY_KEY_REQUIRED`, `INVALID_QUANTITY`.

`CART_MISSING` is raised when an authenticated user has no `carts` row. It is not `NOT_AUTHENTICATED`, because the session is valid; the cart row is missing. It is not in the frozen architecture's code table, so it falls under the frozen rule "other `PostgrestException` → `ServerFailure`". No change to `architecture.md` is needed. Failure-type mapping for the other codes is in `architecture.md`. Do not duplicate it here.

`get_cart` returns an empty array for a missing cart. Mutations raise `CART_MISSING`.

Every function raises `NOT_AUTHENTICATED` when `auth.uid()` is null.

### Functions

```sql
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
```

### Permissions

```sql
REVOKE EXECUTE ON FUNCTION get_cart_total() FROM public, anon;
REVOKE EXECUTE ON FUNCTION create_order_from_cart(integer, uuid) FROM public, anon;
REVOKE EXECUTE ON FUNCTION cancel_order(uuid) FROM public, anon;

GRANT EXECUTE ON FUNCTION get_cart_total() TO authenticated;
GRANT EXECUTE ON FUNCTION create_order_from_cart(integer, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION cancel_order(uuid) TO authenticated;
```

Cart-function grants live in 0004. Shipping-fee revoke lives in 0001.

No client write path exists for prices, totals, stock, order status, order rows, or cart items. Direct client writes are profile column updates and wishlist SELECT, INSERT, and DELETE, as granted above.

### Status guard

```sql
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
```

This guards against dashboard mistakes. It is not a security boundary: clients cannot update orders. The `STATUS_LOCKED` HINT is not part of the client mapping.

### Order status rules in v1

Users can only cancel (while pending), via `cancel_order`. `cancel_order` sets `app.order_cancel` for the transaction, then updates status. The trigger allows that path.

Forward moves only: `pending → confirmed → shipped → delivered`. `cancelled` and `delivered` are terminal. A dashboard cancel, a backward move, or any other transition is blocked by the trigger.

## Seed

`supabase/seed.sql`: 15 to 20 products, 2 to 4 variants each.

Coverage:

- At least 3 categories.
- Enough products to span at least two pages at page size 8.
- At least one no-option product (null color and size).
- One color-only product.
- One product that is entirely out of stock.
- One variant with stock of 5 or less (“Only N left”).
- Varied prices for the price filter.
- Seeded ratings, including several unrated products (`rating_count = 0`, `rating_avg` NULL).
- Two or more images per variant in `image_paths`, shared across sizes of the same color.

The Supabase CLI manages the bucket. In `supabase/config.toml`:

```toml
[storage.buckets.product-images]
public = true
file_size_limit = "5MiB"
allowed_mime_types = ["image/jpeg", "image/png", "image/webp"]
objects_path = "./buckets/product-images"
```

`objects_path` is relative to the `supabase` directory. Commit the seed images under `supabase/buckets/product-images/`.

Official docs (`Local database migrations`): `supabase start` and `supabase db reset` create the buckets declared in config in the local stack. They do not document re-uploading objects on `db reset`. On CLI 3.5.0, both commands upload the objects configured by `objects_path` when Storage is running. Run `supabase seed buckets` only when that Storage seeding was skipped, or when the image files changed without a reset or start. For the hosted project, `supabase seed buckets --remote` creates the bucket and uploads the files.

The migration's idempotent `INSERT ... ON CONFLICT` keeps the bucket present even before images are uploaded. It coexists with the config entry: the migration creates the row; the config entry drives the CLI seed. Keep both.

`supabase/README.md` documents: put images in `supabase/buckets/product-images/`, run `supabase seed buckets` locally only when Storage seeding was skipped or the image files changed without a reset or start, and `supabase seed buckets --remote` for the hosted project. Official CLI reference (v3): the flag is `--remote` (or `--remote=<ref|branch>`). `--linked` is the v2 name and is deprecated. The v3 `--remote` flag was verified against CLI 3.5.0.

## Function contracts

| Function | Arguments | Return | HINT codes |
|----------|-----------|--------|------------|
| `get_cart` | none | jsonb array of lines. Fields: `id`, `created_at`, `variant_id`, `product_id`, `quantity`, `unit_price_piasters`, `name`, `color`, `storage_or_size`, `thumbnail_path`, `stock`, `is_available`, `is_short`. Empty array for a missing cart. | `NOT_AUTHENTICATED` |
| `set_cart_quantity` | `p_variant_id uuid`, `p_quantity int` | same jsonb array as `get_cart` | `NOT_AUTHENTICATED`, `CART_MISSING`, `INVALID_QUANTITY`, `ITEM_UNAVAILABLE`, `INSUFFICIENT_STOCK` |
| `remove_cart_item` | `p_variant_id uuid` | same jsonb array as `get_cart` | `NOT_AUTHENTICATED`, `CART_MISSING` |
| `merge_guest_cart` | `p_items jsonb` | `{cart, adjusted, removed}`. `cart` is the `get_cart` array. `adjusted` is `[{variant_id, requested, applied}]`. `removed` is `[{variant_id, reason}]` | `NOT_AUTHENTICATED`, `CART_MISSING`, `INVALID_QUANTITY` |
| `get_cart_total` | none | TABLE function. PostgREST returns an array with one object: `subtotal`, `shipping`, `total` | `NOT_AUTHENTICATED`, `TOTAL_CHANGED` |
| `create_order_from_cart` | `p_expected_total_piasters integer`, `p_idempotency_key uuid` | order uuid | `NOT_AUTHENTICATED`, `IDEMPOTENCY_KEY_REQUIRED`, `TOTAL_CHANGED`, `CART_MISSING`, `CART_EMPTY`, `ADDRESS_REQUIRED`, `PHONE_REQUIRED`, `ITEM_UNAVAILABLE`, `INSUFFICIENT_STOCK` |
| `cancel_order` | `p_order_id uuid` | void | `NOT_AUTHENTICATED`, `CANNOT_CANCEL` |

## DB testing (`supabase/tests/`, run with `supabase test db`)

Test users are created by inserting into `auth.users`, so the signup trigger runs and creates the profile and empty cart. `concurrency.sh` uses committed users. Cleanup runs in FK order: `orders` (which cascades to `order_items`), then variants and users.

Simulate a logged-in user inside pgTAP with `SET LOCAL ROLE authenticated` and `SELECT set_config('request.jwt.claims', '{"sub":"<user-uuid>"}', true)`. Tests assert `HINT`, not only the message.

- `get_cart`: returns inactive, out-of-stock, and short-stock lines with `is_available` and `is_short`. Stable order by `created_at, id`.
- `set_cart_quantity`: absolute set, 1–10 cap (`INVALID_QUANTITY`), inactive raises `ITEM_UNAVAILABLE` on any set. Stock is checked only when raising (a new line counts as 0). Lowering an existing line is allowed, including a short or out-of-stock line. Missing cart raises `CART_MISSING`.
- `remove_cart_item`: idempotent for missing lines; works for unavailable lines. Missing cart raises `CART_MISSING`.
- `merge_guest_cart`: duplicate ids resolve to the max quantity. `NULL` and non-array inputs raise `INVALID_QUANTITY`. A 20-digit `qty`, a missing `qty` key, a missing `variant_id` key, a non-object element, and a malformed uuid each raise `INVALID_QUANTITY` and never a raw error. The same uuid in mixed case collapses to one line. Inactive goes to `removed` with reason `unavailable`; zero stock with reason `out_of_stock`. Quantities capped. Running it twice gives the same cart. Never reduces an existing line.
- `private.cart_snapshot` and `private.cart_totals`: `authenticated` cannot execute them.
- `get_cart_total`: returns `subtotal`, `shipping`, `total`. Empty cart is all zeros. Unavailable lines are still priced. Never raises for them.
- `create_order_from_cart`: success stores `full_name_snapshot`, correct total, stock decremented, cart cleared, snapshots stored, key stored. Same key again returns the same order id, even after the first call emptied the cart (pgTAP). A new key after the cart is empty fails with `CART_EMPTY`. Fails with the right HINT for empty cart, missing address, missing phone, inactive variant, insufficient stock, total mismatch, null key, null expected total.
- `cancel_order`: restores stock for own pending order only; fails for other users' orders and non-pending orders. Status-guard tests: dashboard cancel is blocked (`STATUS_LOCKED`), backward moves are blocked, `cancel_order` still works. After `cancel_order` on one order in the same transaction, a direct status change to `cancelled` on another order is still blocked with `STATUS_LOCKED`.
- `product_listing`: each of the four orderings (rating desc with unrated last). Each filter, and minimum rating excluding unrated products. A product with no active variants is hidden. `anon` can read. Inactive products are hidden.
- CHECK constraints: blank color, size and path rejected. `NULLS NOT DISTINCT` duplicates rejected. Rating and count consistency. Phone format: accepted stored values match `^\+20(10|11|12|15)[0-9]{8}$`; the loose 7–15 digit pattern is rejected. NULL and empty phone are accepted. Local `01…` input is normalized by the client before insert.
- RLS: a user cannot read another user's cart/orders/profile/wishlist. No direct writes to `cart_items` or `orders`. Wishlist is own-rows only. Wishlist INSERT of an inactive product is rejected. Enumerate every function in `public` through `pg_proc` and assert `has_function_privilege('anon', oid, 'EXECUTE')` is false for all of them. Assert that `authenticated` can execute only the seven intended RPCs (`get_cart`, `set_cart_quantity`, `remove_cart_item`, `merge_guest_cart`, `get_cart_total`, `create_order_from_cart`, `cancel_order`).

Concurrency (`concurrency.sh`, two real `psql` sessions; pgTAP cannot do this):

- Last-unit race with different keys. Exactly one succeeds.
- Same key fired twice concurrently gives exactly one order and the same id.
- Double cancel restores stock only once.
- Cleanup runs in FK order: `orders` (cascades to `order_items`), then variants and users.
