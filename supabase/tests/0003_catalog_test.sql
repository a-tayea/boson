BEGIN;

SELECT plan(84);

-- Constraint failures run as the table owner. anon has no INSERT, so the
-- same statements would raise 42501 instead of 23514 or 23505.
-- Probe rows are removed before the listing fixtures: they are active
-- products with active variants, and would change every view result.
-- supabase start loads seed.sql before this file. These checks expect an
-- empty catalog, so the demo rows are removed here. ROLLBACK restores them.

DELETE FROM public.products;
DELETE FROM public.categories;

SELECT has_index(
  'public',
  'products',
  'idx_products_category',
  'products has a category index'
);

SELECT has_index(
  'public',
  'products',
  'idx_products_name_trgm',
  'products has a trigram index on name'
);

SELECT ok(
  EXISTS (
    SELECT 1
    FROM pg_class AS rel
    JOIN pg_namespace AS namespace ON namespace.oid = rel.relnamespace
    WHERE namespace.nspname = 'public'
      AND rel.relname = 'product_listing'
      AND 'security_invoker=true' = ANY (rel.reloptions)
  ),
  'product_listing is security_invoker'
);

SELECT ok(
  (
    SELECT
      "public"
      AND file_size_limit = 5242880
      AND allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp']::text[]
    FROM storage.buckets
    WHERE id = 'product-images'
  ),
  'product-images bucket is public with a 5 MiB jpeg/png/webp limit'
);

SELECT ok(
  EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'storage'
      AND tablename = 'objects'
      AND policyname = 'product_images_public_read'
      AND cmd = 'SELECT'
      AND roles @> ARRAY['anon', 'authenticated']::name[]
      AND array_length(roles, 1) = 2
  ),
  'product_images_public_read is SELECT for anon and authenticated only'
);

SELECT ok(
  has_table_privilege('anon', 'public.categories', 'SELECT')
  AND NOT has_table_privilege('anon', 'public.categories', 'INSERT')
  AND NOT has_table_privilege('anon', 'public.categories', 'UPDATE')
  AND NOT has_table_privilege('anon', 'public.categories', 'DELETE'),
  'anon has select-only on categories'
);

SELECT ok(
  has_table_privilege('anon', 'public.products', 'SELECT')
  AND NOT has_table_privilege('anon', 'public.products', 'INSERT')
  AND NOT has_table_privilege('anon', 'public.products', 'UPDATE')
  AND NOT has_table_privilege('anon', 'public.products', 'DELETE'),
  'anon has select-only on products'
);

SELECT ok(
  has_table_privilege('anon', 'public.product_variants', 'SELECT')
  AND NOT has_table_privilege('anon', 'public.product_variants', 'INSERT')
  AND NOT has_table_privilege('anon', 'public.product_variants', 'UPDATE')
  AND NOT has_table_privilege('anon', 'public.product_variants', 'DELETE'),
  'anon has select-only on product_variants'
);

SELECT ok(
  has_table_privilege('anon', 'public.product_listing', 'SELECT')
  AND NOT has_table_privilege('anon', 'public.product_listing', 'INSERT')
  AND NOT has_table_privilege('anon', 'public.product_listing', 'UPDATE')
  AND NOT has_table_privilege('anon', 'public.product_listing', 'DELETE'),
  'anon has select-only on product_listing'
);

SELECT ok(
  has_table_privilege('authenticated', 'public.categories', 'SELECT')
  AND NOT has_table_privilege('authenticated', 'public.categories', 'INSERT')
  AND NOT has_table_privilege('authenticated', 'public.categories', 'UPDATE')
  AND NOT has_table_privilege('authenticated', 'public.categories', 'DELETE'),
  'authenticated has select-only on categories'
);

SELECT ok(
  has_table_privilege('authenticated', 'public.products', 'SELECT')
  AND NOT has_table_privilege('authenticated', 'public.products', 'INSERT')
  AND NOT has_table_privilege('authenticated', 'public.products', 'UPDATE')
  AND NOT has_table_privilege('authenticated', 'public.products', 'DELETE'),
  'authenticated has select-only on products'
);

SELECT ok(
  has_table_privilege('authenticated', 'public.product_variants', 'SELECT')
  AND NOT has_table_privilege('authenticated', 'public.product_variants', 'INSERT')
  AND NOT has_table_privilege('authenticated', 'public.product_variants', 'UPDATE')
  AND NOT has_table_privilege('authenticated', 'public.product_variants', 'DELETE'),
  'authenticated has select-only on product_variants'
);

SELECT ok(
  has_table_privilege('authenticated', 'public.product_listing', 'SELECT')
  AND NOT has_table_privilege('authenticated', 'public.product_listing', 'INSERT')
  AND NOT has_table_privilege('authenticated', 'public.product_listing', 'UPDATE')
  AND NOT has_table_privilege('authenticated', 'public.product_listing', 'DELETE'),
  'authenticated has select-only on product_listing'
);

INSERT INTO public.categories (id, name, slug)
VALUES (
  'c1000000-0000-0000-0000-000000000001',
  'Constraints',
  'constraints'
);

INSERT INTO public.products (id, category_id, name)
VALUES (
  'c2000000-0000-0000-0000-000000000001',
  'c1000000-0000-0000-0000-000000000001',
  'Unrated'
);

INSERT INTO public.products (id, category_id, name, rating_avg, rating_count)
VALUES
  (
    'c2000000-0000-0000-0000-000000000002',
    'c1000000-0000-0000-0000-000000000001',
    'Zero',
    0.0,
    1
  ),
  (
    'c2000000-0000-0000-0000-000000000003',
    'c1000000-0000-0000-0000-000000000001',
    'Five',
    5.0,
    2
  ),
  (
    'c2000000-0000-0000-0000-000000000004',
    'c1000000-0000-0000-0000-000000000001',
    'Variants',
    NULL,
    0
  );

INSERT INTO public.product_variants (id, product_id, price_piasters)
VALUES
  (
    'c3000000-0000-0000-0000-000000000001',
    'c2000000-0000-0000-0000-000000000001',
    100
  ),
  (
    'c3000000-0000-0000-0000-000000000002',
    'c2000000-0000-0000-0000-000000000002',
    100
  );

INSERT INTO public.product_variants (id, product_id, color, storage_or_size, price_piasters)
VALUES
  (
    'c3000000-0000-0000-0000-000000000003',
    'c2000000-0000-0000-0000-000000000004',
    'Black',
    NULL,
    100
  ),
  (
    'c3000000-0000-0000-0000-000000000004',
    'c2000000-0000-0000-0000-000000000004',
    'Blue',
    NULL,
    100
  ),
  (
    'c3000000-0000-0000-0000-000000000005',
    'c2000000-0000-0000-0000-000000000004',
    'Black',
    '128GB',
    100
  );

INSERT INTO public.product_variants (
  id,
  product_id,
  color,
  storage_or_size,
  price_piasters
)
VALUES (
  'c3000000-0000-0000-0000-000000000006',
  'c2000000-0000-0000-0000-000000000004',
  repeat('n', 50),
  repeat('s', 50),
  100
);

INSERT INTO public.product_variants (id, product_id, color, price_piasters, image_paths)
VALUES (
  'c3000000-0000-0000-0000-000000000007',
  'c2000000-0000-0000-0000-000000000004',
  'Green',
  100,
  ARRAY['hero.webp', 'side.webp']
);

SELECT ok(
  (
    SELECT rating_count = 0 AND rating_avg IS NULL
    FROM public.products
    WHERE id = 'c2000000-0000-0000-0000-000000000001'
  ),
  'rating count 0 stores a null average'
);

SELECT ok(
  (
    SELECT rating_avg = 0.0 AND rating_count = 1
    FROM public.products
    WHERE id = 'c2000000-0000-0000-0000-000000000002'
  ),
  'rating 0.0 with a positive count is stored'
);

SELECT ok(
  (
    SELECT rating_avg = 5.0 AND rating_count = 2
    FROM public.products
    WHERE id = 'c2000000-0000-0000-0000-000000000003'
  ),
  'rating 5.0 with a positive count is stored'
);

SELECT ok(
  (
    SELECT
      color IS NULL
      AND storage_or_size IS NULL
      AND thumbnail_path IS NULL
      AND stock = 0
      AND price_piasters = 100
    FROM public.product_variants
    WHERE id = 'c3000000-0000-0000-0000-000000000001'
  ),
  'null color, size, and thumbnail are stored with price and zero stock'
);

SELECT is(
  (
    SELECT image_paths
    FROM public.product_variants
    WHERE id = 'c3000000-0000-0000-0000-000000000001'
  ),
  '{}'::text[],
  'empty image_paths is stored'
);

SELECT ok(
  (
    SELECT length(color) = 50 AND length(storage_or_size) = 50
    FROM public.product_variants
    WHERE id = 'c3000000-0000-0000-0000-000000000006'
  ),
  'color and size of length 50 are stored'
);

SELECT is(
  (
    SELECT image_paths
    FROM public.product_variants
    WHERE id = 'c3000000-0000-0000-0000-000000000007'
  ),
  ARRAY['hero.webp', 'side.webp']::text[],
  'a non-empty image_paths array is stored'
);

SELECT is(
  (
    SELECT count(*)::integer
    FROM public.product_variants
    WHERE color IS NULL
      AND storage_or_size IS NULL
      AND product_id IN (
        'c2000000-0000-0000-0000-000000000001',
        'c2000000-0000-0000-0000-000000000002'
      )
  ),
  2,
  'two products can each store one null color and size'
);

SELECT is(
  (
    SELECT count(*)::integer
    FROM public.product_variants
    WHERE product_id = 'c2000000-0000-0000-0000-000000000004'
      AND storage_or_size IS NULL
      AND color IN ('Black', 'Blue')
  ),
  2,
  'one product can store different colors with null size'
);

SELECT throws_ok(
  $$INSERT INTO public.products (category_id, name, rating_count, rating_avg)
    VALUES ('c1000000-0000-0000-0000-000000000001', 'Rated Empty', 0, 1.0)$$,
  '23514',
  NULL,
  'rating count 0 with an average is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.products (category_id, name, rating_count, rating_avg)
    VALUES ('c1000000-0000-0000-0000-000000000001', 'Unrated Count', 3, NULL)$$,
  '23514',
  NULL,
  'a positive rating count with a null average is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.products (category_id, name, rating_count, rating_avg)
    VALUES ('c1000000-0000-0000-0000-000000000001', 'Too High', 1, 5.1)$$,
  '23514',
  NULL,
  'rating average above 5 is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.products (category_id, name, rating_count, rating_avg)
    VALUES ('c1000000-0000-0000-0000-000000000001', 'Too Low', 1, -0.1)$$,
  '23514',
  NULL,
  'rating average below 0 is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.product_variants (product_id, color, price_piasters)
    VALUES ('c2000000-0000-0000-0000-000000000004', '', 100)$$,
  '23514',
  NULL,
  'blank color is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.product_variants (product_id, color, price_piasters)
    VALUES ('c2000000-0000-0000-0000-000000000004', '   ', 100)$$,
  '23514',
  NULL,
  'whitespace color is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.product_variants (product_id, color, storage_or_size, price_piasters)
    VALUES ('c2000000-0000-0000-0000-000000000004', 'Orange', '', 100)$$,
  '23514',
  NULL,
  'blank size is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.product_variants (product_id, color, storage_or_size, price_piasters)
    VALUES ('c2000000-0000-0000-0000-000000000004', 'Purple', '   ', 100)$$,
  '23514',
  NULL,
  'whitespace size is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.product_variants (product_id, color, price_piasters, thumbnail_path)
    VALUES ('c2000000-0000-0000-0000-000000000004', 'Teal', 100, '')$$,
  '23514',
  NULL,
  'blank thumbnail path is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.product_variants (product_id, color, price_piasters, thumbnail_path)
    VALUES ('c2000000-0000-0000-0000-000000000004', 'Cyan', 100, '   ')$$,
  '23514',
  NULL,
  'whitespace thumbnail path is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.product_variants (product_id, color, price_piasters)
    VALUES ('c2000000-0000-0000-0000-000000000004', repeat('a', 51), 100)$$,
  '23514',
  NULL,
  'color longer than 50 characters is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.product_variants (product_id, color, storage_or_size, price_piasters)
    VALUES ('c2000000-0000-0000-0000-000000000004', 'Yellow', repeat('b', 51), 100)$$,
  '23514',
  NULL,
  'size longer than 50 characters is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.product_variants (product_id, color, price_piasters)
    VALUES ('c2000000-0000-0000-0000-000000000004', 'Gold', 0)$$,
  '23514',
  NULL,
  'zero price is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.product_variants (product_id, color, price_piasters)
    VALUES ('c2000000-0000-0000-0000-000000000004', 'Silver', -1)$$,
  '23514',
  NULL,
  'negative price is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.product_variants (product_id, color, price_piasters, stock)
    VALUES ('c2000000-0000-0000-0000-000000000004', 'Bronze', 100, -1)$$,
  '23514',
  NULL,
  'negative stock is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.product_variants (product_id, color, price_piasters, image_paths)
    VALUES ('c2000000-0000-0000-0000-000000000004', 'Red', 100, NULL)$$,
  '23502',
  NULL,
  'null image_paths is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.product_variants (product_id, price_piasters)
    VALUES ('c2000000-0000-0000-0000-000000000001', 100)$$,
  '23505',
  NULL,
  'a second null color and size on one product is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.product_variants (product_id, color, price_piasters)
    VALUES ('c2000000-0000-0000-0000-000000000004', 'Black', 100)$$,
  '23505',
  NULL,
  'a second color with null size on one product is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.product_variants (product_id, color, storage_or_size, price_piasters)
    VALUES ('c2000000-0000-0000-0000-000000000004', 'Black', '128GB', 100)$$,
  '23505',
  NULL,
  'a duplicate color and size on one product is rejected'
);

SELECT throws_ok(
  $$INSERT INTO public.categories (name, slug) VALUES ('Other', 'constraints')$$,
  '23505',
  NULL,
  'duplicate category slug is rejected'
);

DELETE FROM public.products
WHERE category_id = 'c1000000-0000-0000-0000-000000000001';

DELETE FROM public.categories
WHERE id = 'c1000000-0000-0000-0000-000000000001';

-- Visible listings are ...0001 through ...0005. ...0006 is an inactive
-- product, ...0007 has only an inactive variant, and ...0008 has no variants.
-- ...0001's inactive variant is cheaper and in stock; the view must ignore it.
-- Those two variants use different colors: NULLS NOT DISTINCT allows one
-- (null, null) row per product, which the probe above already rejects.
-- Tie-break is id ascending on every sort, including DESC.

INSERT INTO public.categories (id, name, slug)
VALUES
  ('10000000-0000-0000-0000-000000000001', 'Phones', 'phones'),
  ('10000000-0000-0000-0000-000000000002', 'Tablets', 'tablets');

INSERT INTO public.products (
  id,
  category_id,
  name,
  is_active,
  rating_avg,
  rating_count,
  created_at
)
VALUES
  (
    '00000000-0000-0000-0000-000000000001',
    '10000000-0000-0000-0000-000000000001',
    'Alpha Phone',
    true,
    5.0,
    1,
    '2024-01-01T00:00:00Z'
  ),
  (
    '00000000-0000-0000-0000-000000000002',
    '10000000-0000-0000-0000-000000000002',
    'Beta Tablet',
    true,
    NULL,
    0,
    '2024-01-02T00:00:00Z'
  ),
  (
    '00000000-0000-0000-0000-000000000003',
    '10000000-0000-0000-0000-000000000002',
    'Gamma Tablet',
    true,
    3.0,
    4,
    '2024-01-03T00:00:00Z'
  ),
  (
    '00000000-0000-0000-0000-000000000004',
    '10000000-0000-0000-0000-000000000001',
    'Delta Phone',
    true,
    4.5,
    2,
    '2024-01-04T00:00:00Z'
  ),
  (
    '00000000-0000-0000-0000-000000000005',
    '10000000-0000-0000-0000-000000000001',
    'Epsilon Phone',
    true,
    4.5,
    8,
    '2024-01-04T00:00:00Z'
  ),
  (
    '00000000-0000-0000-0000-000000000006',
    '10000000-0000-0000-0000-000000000001',
    'Inactive Phone',
    false,
    NULL,
    0,
    '2024-01-05T00:00:00Z'
  ),
  (
    '00000000-0000-0000-0000-000000000007',
    '10000000-0000-0000-0000-000000000001',
    'Dormant Phone',
    true,
    NULL,
    0,
    '2024-01-05T00:00:00Z'
  ),
  (
    '00000000-0000-0000-0000-000000000008',
    '10000000-0000-0000-0000-000000000001',
    'Bare Phone',
    true,
    NULL,
    0,
    '2024-01-05T00:00:00Z'
  );

INSERT INTO public.product_variants (
  id,
  product_id,
  color,
  price_piasters,
  stock,
  thumbnail_path,
  image_paths,
  is_active
)
VALUES
  (
    '30000000-0000-0000-0000-000000000011',
    '00000000-0000-0000-0000-000000000001',
    'Black',
    500,
    99,
    'cheap.webp',
    ARRAY['cheap.webp'],
    false
  ),
  (
    '30000000-0000-0000-0000-000000000012',
    '00000000-0000-0000-0000-000000000001',
    'Blue',
    150000,
    0,
    'real.webp',
    ARRAY['real.webp'],
    true
  ),
  (
    '30000000-0000-0000-0000-000000000022',
    '00000000-0000-0000-0000-000000000002',
    NULL,
    200000,
    3,
    'beta.webp',
    '{}',
    true
  ),
  (
    '30000000-0000-0000-0000-000000000032',
    '00000000-0000-0000-0000-000000000003',
    NULL,
    200000,
    3,
    'gamma.webp',
    '{}',
    true
  ),
  (
    '30000000-0000-0000-0000-000000000042',
    '00000000-0000-0000-0000-000000000004',
    NULL,
    100000,
    3,
    'delta.webp',
    '{}',
    true
  ),
  (
    '30000000-0000-0000-0000-000000000052',
    '00000000-0000-0000-0000-000000000005',
    NULL,
    300000,
    3,
    'epsilon.webp',
    '{}',
    true
  ),
  (
    '30000000-0000-0000-0000-000000000062',
    '00000000-0000-0000-0000-000000000006',
    NULL,
    1000,
    4,
    'hidden.webp',
    '{}',
    true
  ),
  (
    '30000000-0000-0000-0000-000000000072',
    '00000000-0000-0000-0000-000000000007',
    NULL,
    1000,
    4,
    'dormant.webp',
    '{}',
    false
  );

SELECT is(
  ARRAY(
    SELECT id
    FROM public.product_listing
    ORDER BY created_at DESC, id
  ),
  ARRAY[
    '00000000-0000-0000-0000-000000000004',
    '00000000-0000-0000-0000-000000000005',
    '00000000-0000-0000-0000-000000000003',
    '00000000-0000-0000-0000-000000000002',
    '00000000-0000-0000-0000-000000000001'
  ]::uuid[],
  'newest is created_at DESC, id'
);

SELECT is(
  ARRAY(
    SELECT id
    FROM public.product_listing
    ORDER BY min_price_piasters ASC, id
  ),
  ARRAY[
    '00000000-0000-0000-0000-000000000004',
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000002',
    '00000000-0000-0000-0000-000000000003',
    '00000000-0000-0000-0000-000000000005'
  ]::uuid[],
  'price ascending is min_price_piasters ASC, id'
);

SELECT is(
  ARRAY(
    SELECT id
    FROM public.product_listing
    ORDER BY min_price_piasters DESC, id
  ),
  ARRAY[
    '00000000-0000-0000-0000-000000000005',
    '00000000-0000-0000-0000-000000000002',
    '00000000-0000-0000-0000-000000000003',
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000004'
  ]::uuid[],
  'price descending is min_price_piasters DESC, id'
);

SELECT is(
  ARRAY(
    SELECT id
    FROM public.product_listing
    ORDER BY rating_avg DESC NULLS LAST, id
  ),
  ARRAY[
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000004',
    '00000000-0000-0000-0000-000000000005',
    '00000000-0000-0000-0000-000000000003',
    '00000000-0000-0000-0000-000000000002'
  ]::uuid[],
  'rating descending puts unrated products last'
);

SELECT is(
  (
    SELECT min_price_piasters
    FROM public.product_listing
    WHERE id = '00000000-0000-0000-0000-000000000001'
  ),
  150000,
  'min price ignores the inactive cheaper variant'
);

SELECT is(
  (
    SELECT thumbnail_path
    FROM public.product_listing
    WHERE id = '00000000-0000-0000-0000-000000000001'
  ),
  'real.webp',
  'thumbnail comes from the cheapest active variant'
);

SELECT is(
  (
    SELECT in_stock
    FROM public.product_listing
    WHERE id = '00000000-0000-0000-0000-000000000001'
  ),
  false,
  'in_stock ignores stock on the inactive variant'
);

SELECT is(
  ARRAY(
    SELECT id
    FROM public.product_listing
    WHERE min_price_piasters <= 1000
  ),
  ARRAY[]::uuid[],
  'an inactive cheap variant does not become min_price_piasters'
);

SELECT is(
  ARRAY(
    SELECT id
    FROM public.product_listing
    WHERE min_price_piasters >= 150000
      AND min_price_piasters <= 200000
    ORDER BY id
  ),
  ARRAY[
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000002',
    '00000000-0000-0000-0000-000000000003'
  ]::uuid[],
  'price filter applies both bounds to min_price_piasters'
);

SELECT is(
  ARRAY(
    SELECT id
    FROM public.product_listing
    WHERE rating_avg >= 4.5
    ORDER BY id
  ),
  ARRAY[
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000004',
    '00000000-0000-0000-0000-000000000005'
  ]::uuid[],
  'minimum rating excludes unrated products'
);

SELECT is(
  ARRAY(
    SELECT id
    FROM public.product_listing
    WHERE in_stock
    ORDER BY id
  ),
  ARRAY[
    '00000000-0000-0000-0000-000000000002',
    '00000000-0000-0000-0000-000000000003',
    '00000000-0000-0000-0000-000000000004',
    '00000000-0000-0000-0000-000000000005'
  ]::uuid[],
  'in_stock filter excludes the out-of-stock product'
);

SELECT is(
  ARRAY(
    SELECT id
    FROM public.product_listing
    WHERE NOT in_stock
    ORDER BY id
  ),
  ARRAY['00000000-0000-0000-0000-000000000001']::uuid[],
  'not in_stock returns only the out-of-stock product'
);

SELECT is(
  ARRAY(
    SELECT id
    FROM public.product_listing
    WHERE category_id = '10000000-0000-0000-0000-000000000001'
    ORDER BY id
  ),
  ARRAY[
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000004',
    '00000000-0000-0000-0000-000000000005'
  ]::uuid[],
  'category filter returns phones'
);

SELECT is(
  ARRAY(
    SELECT id
    FROM public.product_listing
    WHERE category_id = '10000000-0000-0000-0000-000000000002'
    ORDER BY id
  ),
  ARRAY[
    '00000000-0000-0000-0000-000000000002',
    '00000000-0000-0000-0000-000000000003'
  ]::uuid[],
  'category filter returns tablets'
);

SELECT is(
  ARRAY(
    SELECT id
    FROM public.product_listing
    WHERE name ILIKE '%alpha%'
    ORDER BY id
  ),
  ARRAY['00000000-0000-0000-0000-000000000001']::uuid[],
  'name filter matches a case-insensitive substring'
);

SELECT is(
  ARRAY(
    SELECT id
    FROM public.product_listing
    WHERE name ILIKE '%nomatch%'
    ORDER BY id
  ),
  ARRAY[]::uuid[],
  'name filter matches nothing when the substring is absent'
);

-- Catalog policies do not use auth.uid(), so no auth.users row is required.
-- The view filter and RLS agree on active products; base-table reads are what
-- show that RLS, not only the view WHERE, hides inactive rows.

RESET ROLE;

SET LOCAL ROLE anon;

SELECT is(
  ARRAY(
    SELECT id
    FROM public.product_listing
    ORDER BY id
  ),
  ARRAY[
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000002',
    '00000000-0000-0000-0000-000000000003',
    '00000000-0000-0000-0000-000000000004',
    '00000000-0000-0000-0000-000000000005'
  ]::uuid[],
  'anon reads only the five visible listings'
);

SELECT is(
  ARRAY(
    SELECT slug
    FROM public.categories
    ORDER BY slug
  ),
  ARRAY['phones', 'tablets']::text[],
  'anon reads categories'
);

SELECT is(
  ARRAY(
    SELECT id
    FROM public.products
    ORDER BY id
  ),
  ARRAY[
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000002',
    '00000000-0000-0000-0000-000000000003',
    '00000000-0000-0000-0000-000000000004',
    '00000000-0000-0000-0000-000000000005',
    '00000000-0000-0000-0000-000000000007',
    '00000000-0000-0000-0000-000000000008'
  ]::uuid[],
  'anon reads active products only'
);

SELECT is(
  ARRAY(
    SELECT id
    FROM public.product_variants
    ORDER BY id
  ),
  ARRAY[
    '30000000-0000-0000-0000-000000000012',
    '30000000-0000-0000-0000-000000000022',
    '30000000-0000-0000-0000-000000000032',
    '30000000-0000-0000-0000-000000000042',
    '30000000-0000-0000-0000-000000000052'
  ]::uuid[],
  'anon reads only active variants of active products'
);

SELECT throws_ok(
  $$INSERT INTO public.categories (name, slug) VALUES ('Nope', 'nope')$$,
  '42501',
  NULL,
  'anon cannot insert a category'
);

SELECT throws_ok(
  $$UPDATE public.categories SET name = 'Nope' WHERE id = '10000000-0000-0000-0000-000000000001'$$,
  '42501',
  NULL,
  'anon cannot update a category'
);

SELECT throws_ok(
  $$DELETE FROM public.categories WHERE id = '10000000-0000-0000-0000-000000000001'$$,
  '42501',
  NULL,
  'anon cannot delete a category'
);

SELECT throws_ok(
  $$INSERT INTO public.products (category_id, name)
    VALUES ('10000000-0000-0000-0000-000000000001', 'Nope')$$,
  '42501',
  NULL,
  'anon cannot insert a product'
);

SELECT throws_ok(
  $$UPDATE public.products SET name = 'Nope' WHERE id = '00000000-0000-0000-0000-000000000001'$$,
  '42501',
  NULL,
  'anon cannot update a product'
);

SELECT throws_ok(
  $$DELETE FROM public.products WHERE id = '00000000-0000-0000-0000-000000000001'$$,
  '42501',
  NULL,
  'anon cannot delete a product'
);

SELECT throws_ok(
  $$INSERT INTO public.product_variants (product_id, price_piasters)
    VALUES ('00000000-0000-0000-0000-000000000001', 100)$$,
  '42501',
  NULL,
  'anon cannot insert a variant'
);

SELECT throws_ok(
  $$UPDATE public.product_variants SET price_piasters = 100 WHERE id = '30000000-0000-0000-0000-000000000012'$$,
  '42501',
  NULL,
  'anon cannot update a variant'
);

SELECT throws_ok(
  $$DELETE FROM public.product_variants WHERE id = '30000000-0000-0000-0000-000000000012'$$,
  '42501',
  NULL,
  'anon cannot delete a variant'
);

RESET ROLE;

SET LOCAL ROLE authenticated;

SELECT is(
  ARRAY(
    SELECT id
    FROM public.product_listing
    ORDER BY id
  ),
  ARRAY[
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000002',
    '00000000-0000-0000-0000-000000000003',
    '00000000-0000-0000-0000-000000000004',
    '00000000-0000-0000-0000-000000000005'
  ]::uuid[],
  'authenticated reads only the five visible listings'
);

SELECT is(
  ARRAY(
    SELECT slug
    FROM public.categories
    ORDER BY slug
  ),
  ARRAY['phones', 'tablets']::text[],
  'authenticated reads categories'
);

SELECT is(
  ARRAY(
    SELECT id
    FROM public.products
    ORDER BY id
  ),
  ARRAY[
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000002',
    '00000000-0000-0000-0000-000000000003',
    '00000000-0000-0000-0000-000000000004',
    '00000000-0000-0000-0000-000000000005',
    '00000000-0000-0000-0000-000000000007',
    '00000000-0000-0000-0000-000000000008'
  ]::uuid[],
  'authenticated reads active products only'
);

SELECT is(
  ARRAY(
    SELECT id
    FROM public.product_variants
    ORDER BY id
  ),
  ARRAY[
    '30000000-0000-0000-0000-000000000012',
    '30000000-0000-0000-0000-000000000022',
    '30000000-0000-0000-0000-000000000032',
    '30000000-0000-0000-0000-000000000042',
    '30000000-0000-0000-0000-000000000052'
  ]::uuid[],
  'authenticated reads only active variants of active products'
);

SELECT throws_ok(
  $$INSERT INTO public.categories (name, slug) VALUES ('Nope', 'nope')$$,
  '42501',
  NULL,
  'authenticated cannot insert a category'
);

SELECT throws_ok(
  $$UPDATE public.categories SET name = 'Nope' WHERE id = '10000000-0000-0000-0000-000000000001'$$,
  '42501',
  NULL,
  'authenticated cannot update a category'
);

SELECT throws_ok(
  $$DELETE FROM public.categories WHERE id = '10000000-0000-0000-0000-000000000001'$$,
  '42501',
  NULL,
  'authenticated cannot delete a category'
);

SELECT throws_ok(
  $$INSERT INTO public.products (category_id, name)
    VALUES ('10000000-0000-0000-0000-000000000001', 'Nope')$$,
  '42501',
  NULL,
  'authenticated cannot insert a product'
);

SELECT throws_ok(
  $$UPDATE public.products SET name = 'Nope' WHERE id = '00000000-0000-0000-0000-000000000001'$$,
  '42501',
  NULL,
  'authenticated cannot update a product'
);

SELECT throws_ok(
  $$DELETE FROM public.products WHERE id = '00000000-0000-0000-0000-000000000001'$$,
  '42501',
  NULL,
  'authenticated cannot delete a product'
);

SELECT throws_ok(
  $$INSERT INTO public.product_variants (product_id, price_piasters)
    VALUES ('00000000-0000-0000-0000-000000000001', 100)$$,
  '42501',
  NULL,
  'authenticated cannot insert a variant'
);

SELECT throws_ok(
  $$UPDATE public.product_variants SET price_piasters = 100 WHERE id = '30000000-0000-0000-0000-000000000012'$$,
  '42501',
  NULL,
  'authenticated cannot update a variant'
);

SELECT throws_ok(
  $$DELETE FROM public.product_variants WHERE id = '30000000-0000-0000-0000-000000000012'$$,
  '42501',
  NULL,
  'authenticated cannot delete a variant'
);

RESET ROLE;

SELECT finish();

ROLLBACK;
