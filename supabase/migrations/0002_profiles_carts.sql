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
