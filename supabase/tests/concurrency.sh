#!/usr/bin/env bash
# Committed two-session races for create_order_from_cart and cancel_order.
# pgTAP runs in one transaction, so it cannot cover these.
# Double-cancel uses the same hold_variant / release_barrier helpers.

set -euo pipefail

CONTAINER=supabase_db_boson

LAST_USER_A=c6000000-0000-0000-0000-000000000001
LAST_USER_B=c6000000-0000-0000-0000-000000000002
SAME_USER=c6000000-0000-0000-0000-000000000003
LAST_CATEGORY=c6100000-0000-0000-0000-000000000001
SAME_CATEGORY=c6100000-0000-0000-0000-000000000002
LAST_PRODUCT=c6200000-0000-0000-0000-000000000001
SAME_PRODUCT=c6200000-0000-0000-0000-000000000002
LAST_VARIANT=c6300000-0000-0000-0000-000000000001
SAME_VARIANT=c6300000-0000-0000-0000-000000000002
LAST_KEY_A=c6400000-0000-0000-0000-000000000001
LAST_KEY_B=c6400000-0000-0000-0000-000000000002
SAME_KEY=c6400000-0000-0000-0000-000000000003
CANCEL_USER=c6000000-0000-0000-0000-000000000004
CANCEL_CATEGORY=c6100000-0000-0000-0000-000000000003
CANCEL_PRODUCT=c6200000-0000-0000-0000-000000000003
CANCEL_VARIANT=c6300000-0000-0000-0000-000000000003
CANCEL_KEY=c6400000-0000-0000-0000-000000000004

worker_pids=()
barrier_docker_pid=""
barrier_pid=""
tmp=""
code_a=0
code_b=0

die() {
  echo "concurrency.sh: $*" >&2
  exit 1
}

require_container() {
  if ! docker ps --format '{{.Names}}' | grep -qx "$CONTAINER"; then
    die "${CONTAINER} is not running. Start the local stack first."
  fi
}

docker_psql() {
  local appname="$1"
  shift
  docker exec -e PGPASSWORD=postgres -e "PGAPPNAME=${appname}" -i "$CONTAINER" \
    psql -U postgres -d postgres -X -q -v ON_ERROR_STOP=1 "$@"
}

psql_sql() {
  printf '%s\n' "$1" | docker_psql psql -tA
}

sql_value() {
  psql_sql "$1" | tr -d '[:space:]'
}

is_uuid() {
  [[ "$1" =~ ^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$ ]]
}

show_worker_output() {
  local label path
  for pair in \
    "worker A stdout:$tmp/a.out" \
    "worker A stderr:$tmp/a.err" \
    "worker B stdout:$tmp/b.out" \
    "worker B stderr:$tmp/b.err" \
    "barrier stderr:$tmp/barrier.err" \
    "wait stderr:$tmp/wait.err"
  do
    label="${pair%%:*}"
    path="${pair#*:}"
    echo "--- ${label} ---" >&2
    if [[ -f "$path" ]]; then
      cat "$path" >&2
    fi
  done
}

dump_activity() {
  docker exec -e PGPASSWORD=postgres -i "$CONTAINER" \
    psql -U postgres -d postgres -X -c "
      SELECT pid, application_name, state, wait_event_type, wait_event,
             left(query, 180) AS query
      FROM pg_stat_activity
      WHERE datname = current_database()
        AND (
          application_name LIKE 'boson_%'
          OR query ILIKE '%create_order_from_cart%'
          OR query ILIKE '%cancel_order%'
          OR query ILIKE '%pg_sleep%'
        )
      ORDER BY pid;
      SELECT l.pid, a.application_name, l.locktype, l.mode, l.granted, c.relname
      FROM pg_locks AS l
      LEFT JOIN pg_stat_activity AS a ON a.pid = l.pid
      LEFT JOIN pg_class AS c ON c.oid = l.relation
      WHERE a.application_name LIKE 'boson_%'
         OR c.relname IN ('product_variants', 'carts', 'cart_items')
      ORDER BY l.pid, c.relname;
    " >&2 || true
  show_worker_output
}

# Short connections, not one session that stays open for the whole wait.
# A long docker exec on this host kept the worker sessions from starting.
wait_until() {
  local seconds="$1"
  local condition="$2"
  local deadline=$((SECONDS + seconds))
  local got
  : >"$tmp/wait.err"
  while (( SECONDS < deadline )); do
    got="$(psql_sql "SELECT (${condition});" 2>>"$tmp/wait.err" || true)"
    got="${got//[[:space:]]/}"
    if [[ "$got" == "t" ]]; then
      return 0
    fi
    sleep 0.3
  done
  echo "concurrency.sh: timed out after ${seconds}s" >>"$tmp/wait.err"
  return 1
}

cleanup_fixtures() {
  psql_sql "
BEGIN;
SET LOCAL lock_timeout = '5s';
DELETE FROM public.orders
WHERE user_id IN (
  '${LAST_USER_A}',
  '${LAST_USER_B}',
  '${SAME_USER}',
  '${CANCEL_USER}'
);
DELETE FROM auth.users
WHERE id IN (
  '${LAST_USER_A}',
  '${LAST_USER_B}',
  '${SAME_USER}',
  '${CANCEL_USER}'
);
DELETE FROM public.product_variants
WHERE id IN ('${LAST_VARIANT}', '${SAME_VARIANT}', '${CANCEL_VARIANT}');
DELETE FROM public.products
WHERE id IN ('${LAST_PRODUCT}', '${SAME_PRODUCT}', '${CANCEL_PRODUCT}');
DELETE FROM public.categories
WHERE id IN ('${LAST_CATEGORY}', '${SAME_CATEGORY}', '${CANCEL_CATEGORY}');
COMMIT;
"
}

# Closing the barrier connection rolls its transaction back. Cancelling
# pg_sleep would leave that transaction aborted and still holding the lock.
release_barrier() {
  if ! psql_sql "
SELECT pg_terminate_backend(pid)
FROM pg_stat_activity
WHERE application_name = 'boson_barrier'
  AND datname = current_database()
  AND pid <> pg_backend_pid();
" >/dev/null; then
    echo "concurrency.sh: failed to terminate the barrier session" >&2
  fi

  local gone="NOT EXISTS (
    SELECT 1
    FROM pg_stat_activity
    WHERE application_name = 'boson_barrier'
      AND datname = current_database()
  )"
  if [[ -n "$barrier_pid" ]]; then
    gone="NOT EXISTS (
      SELECT 1 FROM pg_stat_activity WHERE pid = ${barrier_pid}
    ) AND ${gone}"
  fi

  local released=0
  if ! wait_until 5 "${gone} AND NOT EXISTS (
    SELECT 1
    FROM pg_locks AS l
    JOIN pg_class AS c ON c.oid = l.relation
    JOIN pg_stat_activity AS a ON a.pid = l.pid
    WHERE a.application_name = 'boson_barrier'
      AND a.datname = current_database()
      AND c.relname = 'product_variants'
      AND c.relnamespace = 'public'::regnamespace
      AND l.granted
  )"; then
    echo "concurrency.sh: barrier session did not release the variant lock" >&2
    released=1
  fi

  barrier_pid=""
  if [[ -n "$barrier_docker_pid" ]]; then
    wait "$barrier_docker_pid" || true
    barrier_docker_pid=""
  fi
  return "$released"
}

# Only this script's session names. Other connections are left alone.
clear_test_sessions() {
  if ! psql_sql "
SELECT pg_terminate_backend(pid)
FROM pg_stat_activity
WHERE datname = current_database()
  AND pid <> pg_backend_pid()
  AND application_name IN ('boson_barrier', 'boson_race_a', 'boson_race_b');
" >/dev/null; then
    echo "concurrency.sh: failed to terminate leftover test sessions" >&2
    return 1
  fi

  if ! wait_until 5 "NOT EXISTS (
    SELECT 1
    FROM pg_stat_activity
    WHERE datname = current_database()
      AND application_name IN ('boson_barrier', 'boson_race_a', 'boson_race_b')
  ) AND NOT EXISTS (
    SELECT 1
    FROM pg_locks AS l
    JOIN pg_class AS c ON c.oid = l.relation
    JOIN pg_stat_activity AS a ON a.pid = l.pid
    WHERE a.datname = current_database()
      AND a.application_name IN ('boson_barrier', 'boson_race_a', 'boson_race_b')
      AND c.relname = 'product_variants'
      AND c.relnamespace = 'public'::regnamespace
      AND l.granted
  )"; then
    echo "concurrency.sh: leftover test sessions are still connected" >&2
    return 1
  fi
}

require_race_sessions_gone() {
  if ! wait_until 5 "NOT EXISTS (
    SELECT 1
    FROM pg_stat_activity
    WHERE datname = current_database()
      AND application_name IN ('boson_race_a', 'boson_race_b')
  )"; then
    dump_activity
    die "leftover race sessions are still connected"
  fi
}

hold_variant() {
  local variant_id="$1"
  cat >"$tmp/barrier.sql" <<SQL
BEGIN;
SELECT id
FROM public.product_variants
WHERE id = '${variant_id}'::uuid
FOR UPDATE;
SELECT pg_sleep(120);
ROLLBACK;
SQL
  docker_psql boson_barrier -f - \
    <"$tmp/barrier.sql" >"$tmp/barrier.out" 2>"$tmp/barrier.err" &
  barrier_docker_pid=$!

  if ! wait_until 10 "EXISTS (
    SELECT 1
    FROM pg_stat_activity
    WHERE application_name = 'boson_barrier'
      AND datname = current_database()
      AND wait_event = 'PgSleep'
  ) AND EXISTS (
    SELECT 1
    FROM pg_locks AS l
    JOIN pg_stat_activity AS a ON a.pid = l.pid
    JOIN pg_class AS c ON c.oid = l.relation
    WHERE a.application_name = 'boson_barrier'
      AND a.datname = current_database()
      AND c.relname = 'product_variants'
      AND c.relnamespace = 'public'::regnamespace
      AND l.granted
  )"; then
    dump_activity
    die "barrier did not lock variant ${variant_id}"
  fi

  barrier_pid="$(sql_value "
    SELECT pid
    FROM pg_stat_activity
    WHERE application_name = 'boson_barrier'
      AND datname = current_database()
    LIMIT 1;
  ")"
  if [[ ! "$barrier_pid" =~ ^[0-9]+$ ]]; then
    dump_activity
    die "barrier pid was '${barrier_pid}'"
  fi
}

write_worker_sql() {
  cat >"$tmp/order_worker.sql" <<'SQL'
BEGIN;
SET LOCAL statement_timeout = '90s';
SELECT set_config('request.jwt.claim.sub', :'user_id', true) \gset
SELECT set_config('request.jwt.claims', json_build_object('sub', :'user_id')::text, true) \gset
SET LOCAL ROLE authenticated;
SELECT public.create_order_from_cart(:expected, :'idem_key'::uuid);
COMMIT;
SQL
}

start_order_worker() {
  local appname="$1"
  local user_id="$2"
  local idem_key="$3"
  local expected="$4"
  local outfile="$5"
  local errfile="$6"
  docker_psql "$appname" -tA \
    -v "user_id=${user_id}" \
    -v "idem_key=${idem_key}" \
    -v "expected=${expected}" \
    -f - <"$tmp/order_worker.sql" >"$outfile" 2>"$errfile" &
  worker_pids+=("$!")
}

write_cancel_worker_sql() {
  cat >"$tmp/cancel_worker.sql" <<'SQL'
BEGIN;
SET LOCAL statement_timeout = '90s';
SELECT set_config('request.jwt.claim.sub', :'user_id', true) \gset
SELECT set_config('request.jwt.claims', json_build_object('sub', :'user_id')::text, true) \gset
SET LOCAL ROLE authenticated;
SELECT public.cancel_order(:'order_id'::uuid);
COMMIT;
SQL
}

start_cancel_worker() {
  local appname="$1"
  local user_id="$2"
  local order_id="$3"
  local outfile="$4"
  local errfile="$5"
  docker_psql "$appname" -tA \
    -v "user_id=${user_id}" \
    -v "order_id=${order_id}" \
    -f - <"$tmp/cancel_worker.sql" >"$outfile" 2>"$errfile" &
  worker_pids+=("$!")
}

# Both sessions must be blocked before the barrier connection is closed.
# A sequential pair still returns one order, so it would not prove the race.
run_overlapped_pair() {
  local variant_id="$1"
  local user_a="$2"
  local key_a="$3"
  local user_b="$4"
  local key_b="$5"
  local expected="$6"

  : >"$tmp/a.out"
  : >"$tmp/a.err"
  : >"$tmp/b.out"
  : >"$tmp/b.err"
  worker_pids=()

  hold_variant "$variant_id"
  require_race_sessions_gone
  start_order_worker boson_race_a "$user_a" "$key_a" "$expected" "$tmp/a.out" "$tmp/a.err"
  start_order_worker boson_race_b "$user_b" "$key_b" "$expected" "$tmp/b.out" "$tmp/b.err"

  # Success returns as soon as both are waiting. The limit only bounds a session
  # that never reaches the lock. It stays below statement_timeout.
  if ! wait_until 45 "(
    SELECT count(*)
    FROM pg_stat_activity
    WHERE application_name IN ('boson_race_a', 'boson_race_b')
      AND datname = current_database()
      AND wait_event_type = 'Lock'
  ) = 2"; then
    dump_activity
    if ! release_barrier; then
      die "workers were not both blocked on a lock, and the barrier was not released"
    fi
    die "workers were not both blocked on a lock"
  fi

  if ! release_barrier; then
    dump_activity
    die "failed to release the barrier after both workers were waiting"
  fi

  code_a=0
  code_b=0
  wait "${worker_pids[0]}" || code_a=$?
  wait "${worker_pids[1]}" || code_b=$?
  worker_pids=()
}

# Both cancel sessions must be blocked before the variant lock is released.
# A sequential pair still restores stock once, so it would not prove the race.
run_overlapped_cancel_pair() {
  local variant_id="$1"
  local user_id="$2"
  local order_id="$3"

  : >"$tmp/a.out"
  : >"$tmp/a.err"
  : >"$tmp/b.out"
  : >"$tmp/b.err"
  worker_pids=()

  hold_variant "$variant_id"
  require_race_sessions_gone
  start_cancel_worker boson_race_a "$user_id" "$order_id" "$tmp/a.out" "$tmp/a.err"
  start_cancel_worker boson_race_b "$user_id" "$order_id" "$tmp/b.out" "$tmp/b.err"

  if ! wait_until 45 "(
    SELECT count(*)
    FROM pg_stat_activity
    WHERE application_name IN ('boson_race_a', 'boson_race_b')
      AND datname = current_database()
      AND wait_event_type = 'Lock'
  ) = 2"; then
    dump_activity
    if ! release_barrier; then
      die "cancel workers were not both blocked on a lock, and the barrier was not released"
    fi
    die "cancel workers were not both blocked on a lock"
  fi

  if ! release_barrier; then
    dump_activity
    die "failed to release the barrier after both cancel workers were waiting"
  fi

  code_a=0
  code_b=0
  wait "${worker_pids[0]}" || code_a=$?
  wait "${worker_pids[1]}" || code_b=$?
  worker_pids=()
}

insert_buyer() {
  local user_id="$1"
  local email="$2"
  local variant_id="$3"
  psql_sql "
INSERT INTO auth.users (id, email, raw_user_meta_data)
VALUES ('${user_id}', '${email}', '{\"full_name\":\"Ada\"}'::jsonb);
UPDATE public.profiles
SET full_name = 'Ada Lovelace',
    phone = '+201012345678',
    address_line = '12 Nile St',
    city = 'Cairo',
    area = NULL
WHERE id = '${user_id}';
INSERT INTO public.cart_items (cart_id, variant_id, quantity)
SELECT id, '${variant_id}'::uuid, 1
FROM public.carts
WHERE user_id = '${user_id}';
"
}

setup_variant() {
  local category_id="$1"
  local slug="$2"
  local product_id="$3"
  local product_name="$4"
  local variant_id="$5"
  local stock="$6"
  psql_sql "
INSERT INTO public.categories (id, name, slug)
VALUES ('${category_id}', 'Concurrency tests', '${slug}');
INSERT INTO public.products (id, category_id, name, is_active)
VALUES ('${product_id}', '${category_id}', '${product_name}', true);
INSERT INTO public.product_variants (
  id, product_id, color, storage_or_size, price_piasters, stock,
  thumbnail_path, is_active
) VALUES (
  '${variant_id}', '${product_id}', 'Black', '128 GB', 10000, ${stock},
  'concurrency/a.png', true
);
"
}

expected_total() {
  local variant_id="$1"
  local total
  total="$(sql_value "
    SELECT price_piasters + public.shipping_fee_piasters()
    FROM public.product_variants
    WHERE id = '${variant_id}'::uuid;
  ")"
  if [[ "$total" != "15000" ]]; then
    die "expected total for ${variant_id} was '${total}', want 15000"
  fi
  printf '%s' "$total"
}

assert_last_unit() {
  local out_a out_b success_out failure_err orders stock lines winner_lines order_id
  out_a="$(tr -d '[:space:]' <"$tmp/a.out")"
  out_b="$(tr -d '[:space:]' <"$tmp/b.out")"

  if [[ "$code_a" -eq 0 && "$code_b" -ne 0 ]]; then
    success_out="$out_a"
    failure_err="$(cat "$tmp/b.err")"
  elif [[ "$code_b" -eq 0 && "$code_a" -ne 0 ]]; then
    success_out="$out_b"
    failure_err="$(cat "$tmp/a.err")"
  else
    dump_activity
    die "last-unit: expected one success and one failure, got ${code_a} and ${code_b}"
  fi

  if [[ "$failure_err" != *INSUFFICIENT_STOCK* ]]; then
    dump_activity
    die "last-unit: loser did not raise INSUFFICIENT_STOCK"
  fi
  if ! is_uuid "$success_out"; then
    dump_activity
    die "last-unit: success output is not an order uuid: '${success_out}'"
  fi

  orders="$(sql_value "
    SELECT count(*)
    FROM public.orders
    WHERE user_id IN ('${LAST_USER_A}', '${LAST_USER_B}');
  ")"
  stock="$(sql_value "
    SELECT stock FROM public.product_variants WHERE id = '${LAST_VARIANT}';
  ")"
  lines="$(sql_value "
    SELECT count(*)
    FROM public.cart_items AS ci
    JOIN public.carts AS c ON c.id = ci.cart_id
    WHERE c.user_id IN ('${LAST_USER_A}', '${LAST_USER_B}');
  ")"
  order_id="$(sql_value "
    SELECT id::text
    FROM public.orders
    WHERE user_id IN ('${LAST_USER_A}', '${LAST_USER_B}');
  ")"
  winner_lines="$(sql_value "
    SELECT count(*)
    FROM public.cart_items AS ci
    JOIN public.carts AS c ON c.id = ci.cart_id
    JOIN public.orders AS o ON o.user_id = c.user_id
    WHERE o.id = '${success_out}'::uuid;
  ")"

  if [[ "$orders" != "1" || "$stock" != "0" || "$lines" != "1" || "$winner_lines" != "0" ]]; then
    dump_activity
    die "last-unit: orders=${orders} stock=${stock} lines=${lines} winner_lines=${winner_lines}, want 1, 0, 1, 0"
  fi
  if [[ "$(printf '%s' "$success_out" | tr '[:upper:]' '[:lower:]')" != "$(printf '%s' "$order_id" | tr '[:upper:]' '[:lower:]')" ]]; then
    dump_activity
    die "last-unit: returned ${success_out} but stored ${order_id}"
  fi
}

assert_same_key() {
  local out_a out_b orders stock lines order_id stored_key
  out_a="$(tr -d '[:space:]' <"$tmp/a.out")"
  out_b="$(tr -d '[:space:]' <"$tmp/b.out")"

  if [[ "$code_a" -ne 0 || "$code_b" -ne 0 ]]; then
    dump_activity
    die "same-key: both sessions should succeed, got ${code_a} and ${code_b}"
  fi
  if ! is_uuid "$out_a" || ! is_uuid "$out_b"; then
    dump_activity
    die "same-key: outputs are not order uuids: '${out_a}' and '${out_b}'"
  fi
  if [[ "$(printf '%s' "$out_a" | tr '[:upper:]' '[:lower:]')" != "$(printf '%s' "$out_b" | tr '[:upper:]' '[:lower:]')" ]]; then
    dump_activity
    die "same-key: sessions returned ${out_a} and ${out_b}"
  fi

  orders="$(sql_value "SELECT count(*) FROM public.orders WHERE user_id = '${SAME_USER}';")"
  stock="$(sql_value "SELECT stock FROM public.product_variants WHERE id = '${SAME_VARIANT}';")"
  lines="$(sql_value "
    SELECT count(*)
    FROM public.cart_items AS ci
    JOIN public.carts AS c ON c.id = ci.cart_id
    WHERE c.user_id = '${SAME_USER}';
  ")"
  order_id="$(sql_value "SELECT id::text FROM public.orders WHERE user_id = '${SAME_USER}';")"
  stored_key="$(sql_value "SELECT idempotency_key::text FROM public.orders WHERE user_id = '${SAME_USER}';")"

  if [[ "$orders" != "1" || "$stock" != "4" || "$lines" != "0" ]]; then
    dump_activity
    die "same-key: orders=${orders} stock=${stock} lines=${lines}, want 1, 4, 0"
  fi
  if [[ "$(printf '%s' "$out_a" | tr '[:upper:]' '[:lower:]')" != "$(printf '%s' "$order_id" | tr '[:upper:]' '[:lower:]')" ]]; then
    dump_activity
    die "same-key: returned ${out_a} but stored ${order_id}"
  fi
  if [[ "$(printf '%s' "$stored_key" | tr '[:upper:]' '[:lower:]')" != "$SAME_KEY" ]]; then
    dump_activity
    die "same-key: stored idempotency key ${stored_key}"
  fi
}

place_cancel_order() {
  local expected out order_id
  expected="$(expected_total "$CANCEL_VARIANT")"
  out="$(printf '%s\n' "
BEGIN;
SELECT set_config('request.jwt.claim.sub', '${CANCEL_USER}', true);
SELECT set_config('request.jwt.claims', json_build_object('sub', '${CANCEL_USER}')::text, true);
SET LOCAL ROLE authenticated;
SELECT public.create_order_from_cart(${expected}, '${CANCEL_KEY}'::uuid);
COMMIT;
" | docker_psql psql -tA)"
  order_id="$(printf '%s\n' "$out" | grep -Eio '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' | tail -n 1)"
  if ! is_uuid "$order_id"; then
    die "double-cancel: place did not return an order uuid: '${order_id}'"
  fi
  printf '%s' "$order_id"
}

assert_double_cancel() {
  local order_id="$1"
  local stock_before="$2"
  local failure_err orders status stock

  if [[ "$code_a" -eq 0 && "$code_b" -ne 0 ]]; then
    failure_err="$(cat "$tmp/b.err")"
  elif [[ "$code_b" -eq 0 && "$code_a" -ne 0 ]]; then
    failure_err="$(cat "$tmp/a.err")"
  else
    dump_activity
    die "double-cancel: expected one success and one failure, got ${code_a} and ${code_b}"
  fi

  if [[ "$failure_err" != *CANNOT_CANCEL* ]]; then
    dump_activity
    die "double-cancel: loser did not raise CANNOT_CANCEL"
  fi

  orders="$(sql_value "
    SELECT count(*) FROM public.orders WHERE user_id = '${CANCEL_USER}';
  ")"
  status="$(sql_value "
    SELECT status FROM public.orders WHERE id = '${order_id}'::uuid;
  ")"
  stock="$(sql_value "
    SELECT stock FROM public.product_variants WHERE id = '${CANCEL_VARIANT}';
  ")"

  if [[ "$orders" != "1" || "$status" != "cancelled" || "$stock" != "$stock_before" ]]; then
    dump_activity
    die "double-cancel: orders=${orders} status=${status} stock=${stock}, want 1, cancelled, ${stock_before}"
  fi
}

on_exit() {
  local status=$?
  local release_status=0
  local cleanup_status=0
  local pid

  release_barrier || release_status=$?
  if [[ "$release_status" -ne 0 ]]; then
    echo "concurrency.sh: barrier release failed during exit" >&2
  fi

  if ((${#worker_pids[@]} > 0)); then
    for pid in "${worker_pids[@]}"; do
      wait "$pid" || true
    done
    worker_pids=()
  fi

  cleanup_fixtures || cleanup_status=$?
  if [[ "$cleanup_status" -ne 0 ]]; then
    echo "concurrency.sh: fixture cleanup failed" >&2
  fi

  if [[ -n "${tmp}" && -d "${tmp}" ]]; then
    rm -rf "$tmp"
  fi

  if [[ "$status" -eq 0 && ( "$release_status" -ne 0 || "$cleanup_status" -ne 0 ) ]]; then
    exit 1
  fi
  exit "$status"
}

main() {
  require_container
  tmp="$(mktemp -d)"
  trap on_exit EXIT
  write_worker_sql
  write_cancel_worker_sql
  clear_test_sessions
  cleanup_fixtures

  echo "concurrency.sh: last-unit race"
  clear_test_sessions
  setup_variant "$LAST_CATEGORY" concurrency-last-unit \
    "$LAST_PRODUCT" "Concurrency last unit" "$LAST_VARIANT" 1
  insert_buyer "$LAST_USER_A" concurrency-last-a@example.com "$LAST_VARIANT"
  insert_buyer "$LAST_USER_B" concurrency-last-b@example.com "$LAST_VARIANT"
  run_overlapped_pair "$LAST_VARIANT" \
    "$LAST_USER_A" "$LAST_KEY_A" \
    "$LAST_USER_B" "$LAST_KEY_B" \
    "$(expected_total "$LAST_VARIANT")"
  assert_last_unit

  cleanup_fixtures

  echo "concurrency.sh: same-key race"
  clear_test_sessions
  setup_variant "$SAME_CATEGORY" concurrency-same-key \
    "$SAME_PRODUCT" "Concurrency same key" "$SAME_VARIANT" 5
  insert_buyer "$SAME_USER" concurrency-same@example.com "$SAME_VARIANT"
  run_overlapped_pair "$SAME_VARIANT" \
    "$SAME_USER" "$SAME_KEY" \
    "$SAME_USER" "$SAME_KEY" \
    "$(expected_total "$SAME_VARIANT")"
  assert_same_key
  cleanup_fixtures

  echo "concurrency.sh: double-cancel race"
  clear_test_sessions
  setup_variant "$CANCEL_CATEGORY" concurrency-double-cancel \
    "$CANCEL_PRODUCT" "Concurrency double cancel" "$CANCEL_VARIANT" 5
  insert_buyer "$CANCEL_USER" concurrency-cancel@example.com "$CANCEL_VARIANT"
  local stock_before cancel_order_id
  stock_before="$(sql_value "
    SELECT stock FROM public.product_variants WHERE id = '${CANCEL_VARIANT}';
  ")"
  cancel_order_id="$(place_cancel_order)"
  run_overlapped_cancel_pair "$CANCEL_VARIANT" "$CANCEL_USER" "$cancel_order_id"
  assert_double_cancel "$cancel_order_id" "$stock_before"
  cleanup_fixtures

  echo "concurrency.sh: passed"
}

main "$@"
