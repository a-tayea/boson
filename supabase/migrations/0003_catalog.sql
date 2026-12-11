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
