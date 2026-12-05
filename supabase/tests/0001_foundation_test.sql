BEGIN;

SELECT plan(12);

-- The CLI accepts Postgres 17 as well. This fails CI if the running
-- server is not the major pinned in config.toml.
SELECT ok(
  current_setting('server_version_num')::integer / 10000 = 15,
  'PostgreSQL major version is 15'
);

SELECT has_extension('pg_trgm', 'pg_trgm extension exists');

SELECT is(
  (
    SELECT namespace.nspname
    FROM pg_extension AS extension
    JOIN pg_namespace AS namespace ON namespace.oid = extension.extnamespace
    WHERE extension.extname = 'pg_trgm'
  ),
  'extensions',
  'pg_trgm is installed in the extensions schema'
);

SELECT has_function(
  'public',
  'set_updated_at',
  ARRAY[]::text[],
  'set_updated_at() exists'
);

SELECT has_function(
  'public',
  'shipping_fee_piasters',
  ARRAY[]::text[],
  'shipping_fee_piasters() exists'
);

SELECT is(
  public.shipping_fee_piasters(),
  5000,
  'shipping fee is 5000 piasters'
);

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

SELECT ok(
  NOT has_function_privilege('anon', 'public.set_updated_at()', 'EXECUTE'),
  'anon cannot execute set_updated_at()'
);

SELECT ok(
  NOT has_function_privilege(
    'authenticated',
    'public.set_updated_at()',
    'EXECUTE'
  ),
  'authenticated cannot execute set_updated_at()'
);

SELECT ok(
  NOT pg_temp.public_has_execute('public.set_updated_at()'::regprocedure),
  'PUBLIC has no EXECUTE on set_updated_at()'
);

SELECT ok(
  NOT has_function_privilege(
    'anon',
    'public.shipping_fee_piasters()',
    'EXECUTE'
  ),
  'anon cannot execute shipping_fee_piasters()'
);

SELECT ok(
  NOT has_function_privilege(
    'authenticated',
    'public.shipping_fee_piasters()',
    'EXECUTE'
  ),
  'authenticated cannot execute shipping_fee_piasters()'
);

SELECT ok(
  NOT pg_temp.public_has_execute('public.shipping_fee_piasters()'::regprocedure),
  'PUBLIC has no EXECUTE on shipping_fee_piasters()'
);

SELECT finish();

ROLLBACK;
