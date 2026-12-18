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
