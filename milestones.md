# Milestones

Each milestone is a vertical slice. Checkboxes for progress.

`architecture.md` and `database.md` are frozen. A milestone may use only schema, functions, and UI that exist in earlier milestones, except where this file explicitly says otherwise.

After milestone 7 the core flow is demoable end to end.

Cut line: if time runs short, cut from the end in this order. Guest cart and merge UI first (schema stays), then wishlist UI (table stays), then rating filter and carousel UI. Core flow and Polish always ship.

## Migration mapping

`database.md` numbers are frozen and must be applied in order.

| Migration | Applied in |
|-----------|------------|
| 0001_foundation | 1 |
| 0002_profiles_carts | 2 |
| 0003_catalog (includes rating columns, `image_paths`, view, RLS, bucket) | 3a |
| 0004_cart (includes `merge_guest_cart`, schema only until milestone 10) and 0005_wishlist (schema only until milestone 9) | 5 |
| 0006_orders (includes `cancel_order` and the status guard) | 6a |

0005 lands in milestone 5 because migration numbering requires it before 0006, and later milestones must not add out-of-order migrations or alter existing tables.

Seed data is `supabase/seed.sql`, not a migration. Schema never goes in it.

## Required on every milestone

Every definition of done also includes:

- [ ] `flutter analyze` clean
- [ ] All tests and CI green
- [ ] New strings in ARB (not only in Polish)
- [ ] Loading (skeleton), error (retry) and empty states on every new screen
- [ ] Every new user-scoped Bloc resets on sign-out, with a test

## 1. Foundation

**Goal:** Runnable app with theme, routing, DI, env, ARB skeleton, CI, Supabase CLI, and the first migration.

**Depends on:** nothing.

**Migrations:** `0001_foundation`.

**Files:** project setup, `analysis_options.yaml`, GitHub Actions, `supabase/config.toml` (`major_version = 15`), composition root, core theme + routing skeleton, `l10n.yaml` and ARB skeleton, `bootstrap()`, core `Result`/`Failure` types with the data-layer mapper, money util, Logger with PII redaction, FlutterError and PlatformDispatcher handlers.

**Definition of done:**
- [ ] Frozen package list only (none of the forbidden packages)
- [ ] Env via `--dart-define-from-file` (gitignored JSON plus a committed `.example`)
- [ ] Material 3 theme
- [ ] RTL-safe conventions (`start`/`end`, no hardcoded left/right)
- [ ] Debug-only cleartext manifest for `10.0.2.2`; emulator reaches local Supabase
- [ ] `supabase start` works locally
- [ ] `0001_foundation` applied
- [ ] Pin the Supabase CLI to v3 (the `--remote` flag) in CI and the README
- [ ] CI job for `supabase test db` with a smoke test

**Tests:**
- Unit: data-layer mapper (HINT table and exception rules)
- Widget: none
- DB: smoke test that the foundation migration applies
- Manual: emulator reaches local Supabase

## 2. Auth

**Goal:** Email/password, session, route guards, password-reset deep link, signup trigger, local confirmation off.

**Depends on:** 1.

**Migrations:** `0002_profiles_carts`.

**Files:** auth feature layers, AuthBloc, AndroidManifest intent filter, go_router redirects, Supabase redirect URL config, native splash, `/splash` bootstrap, `refreshListenable` bridge, AppUser, full state and event lists, UpdatePassword and `/reset/new`, root BlocListener infrastructure for sign-out resets, placeholder Profile tab that hosts Logout.

**Definition of done:**
- [ ] Register/login/logout works
- [ ] Session persists
- [ ] Catalog is open. Checkout, orders, profile and wishlist require login (with return path). Cart rule is interim until milestone 10: guests tapping Add to cart or the Cart tab go to login with a return path
- [ ] Native splash plus `/splash` bootstrap. `BootstrapTimedOut` after 3 seconds. Router never interprets `AuthInitial` by itself
- [ ] Password-reset deep link opens the app. Callback URI never hits an unknown-route screen. Handler passes the URI to the Supabase SDK and obtains a recovery session before the new-password form is accepted
- [ ] New password is set with that recovery session. Success enters Authenticated and opens Home. Leaving `/reset/new`, including Back, signs out
- [ ] Password minimum is 8 characters on registration and on `/reset/new`, and `minimum_password_length = 8` is set in local `config.toml` and on the hosted project. No character-class rule
- [ ] Fresh signup creates profile + empty cart
- [ ] Email confirmation off in local `config.toml`; Mailpit shows any mail the CLI emits
- [ ] Create the hosted dev project, with confirmation on and custom SMTP
- [ ] Migrations 0001 and 0002 are pushed to the hosted project (`db push --remote`, with `--yes` if non-interactive), and the hosted Auth redirect URLs include the app's deep-link URL
- [ ] Manual check: a confirmation-on signup and the reset deep link both work against the hosted project
- [ ] Root BlocListener resets user-scoped Blocs on sign-out
- [ ] Merge `listenWhen` predicate is implemented and unit-tested (wired to the cart in milestone 10)

**Tests:**
- Unit: AuthBloc (sign-in via AuthLoading, restored session, email confirmation, recovery exit, token refresh). Merge predicate unit test. Repository mock
- Widget: login
- DB: signup trigger (profile and empty cart), profiles RLS and column grants, start of the anon-cannot-execute-any-public-function test
- Manual: deep-link test on device or emulator. Recovery token is exchanged and a new password can be submitted

## 3a. Catalog base

**Goal:** Categories + product list (from `product_listing`) + product details. Seed 15–20 products. Relative image paths.

**Depends on:** 2.

**Migrations:** `0003_catalog`.

**Files:** catalog feature layers (partial), `ProductListBloc` (Home/category instance) and `ProductDetailsCubit`, migration `0003` plus `supabase/seed.sql`, `[storage.buckets.product-images]` config with committed images, image URL builder, routes `/`, `/category/:slug`, `/product/:id`.

**Definition of done:**
- [ ] Realistic catalog loads from `product_listing`
- [ ] Details load variants from `product_variants` (not the view)
- [ ] Details hero image from `image_paths[0]`
- [ ] Image URLs built as `<SUPABASE_URL>/storage/v1/object/public/product-images/<path>`
- [ ] Seed has 15–20 products, 2–4 variants each, and every coverage bullet from `database.md`
- [ ] `supabase seed buckets` loads the committed images
- [ ] Skeleton loaders

**Tests:**
- Unit: `ProductListBloc` load. `ProductDetailsCubit` load
- Widget: none
- DB: CHECK constraints, `NULLS NOT DISTINCT`, `product_listing` orderings and filters, hidden products, anon read
- Manual: images appear in list and details

## 3b. Catalog search and filters

**Goal:** Debounced search, filters, and pagination.

**Depends on:** 3a.

**Migrations:** none.

**Files:** `ProductListBloc` events and transformers, filter UI, Search instance of `ProductListBloc`, route `/search`.

**Definition of done:**
- [ ] Search debounces and discards stale responses
- [ ] Minimum search length 2. Client escapes `%`, `_`, and `\` for ILIKE
- [ ] Filters: single-select category, from-price range, availability. Apply or `onChangeEnd` rule
- [ ] The search HTML also shows rating controls. Those ship in milestone 8. This milestone does not add them
- [ ] **Clear filters** clears category, from-price range, and availability. It does not clear the search query and it does not change the sort. From milestone 8 it also clears the minimum-rating filter
- [ ] Sorts: newest, price asc, price desc
- [ ] Load more appends. Page size is a constant chosen so the seed spans at least two pages (for example 8)
- [ ] Search and filters reset the offset
- [ ] Generation-id stale-response test: a LoadMore racing a filter change is discarded

**Tests:**
- Unit: debounce, filter events, escaping, generation-id stale-response
- Widget: none
- DB: none
- Manual: search and each filter on a device

## 4. Variants UI

**Goal:** Variant selection UI only. Table and seed already exist from 3a. The details HTML shows a carousel. This milestone updates the hero image only. The `PageView` ships in milestone 8.

**Depends on:** 3b.

**Migrations:** none.

**Files:** Product details variant selector widget.

**Definition of done:**
- [ ] Default is the cheapest in-stock variant
- [ ] A color change auto-selects the first available size
- [ ] Disabled combinations are not selectable
- [ ] Selector is hidden when the product has no options
- [ ] All-out-of-stock shows the stock label and disables add
- [ ] Derived variant (not stored)
- [ ] Price, stock label ("In stock" / "Only N left" / "Out of stock") and the hero image update when the selection changes
- [ ] Stepper cap is `min(stock, 10)`
- [ ] Add-to-cart callback carries `variant_id`

**Tests:**
- Unit: pure-Dart table tests for the selection rules
- Widget: selector
- DB: none
- Manual: switch colors and sizes on a multi-variant product

## 5. Cart

**Goal:** Remote cart. Serialized optimistic queue. Uses `variant_id`. Function-based mutations.

**Depends on:** 4.

**Migrations:** `0004_cart` (includes `merge_guest_cart`, schema only until milestone 10) and `0005_wishlist` (schema only until milestone 9).

**Files:** cart feature layers, CartBloc, queue and optimistic logic, CartRepository two-source seam (interface and remote source only).

**Definition of done:**
- [ ] No client policies on `cart_items`. Mutations only through `set_cart_quantity` and `remove_cart_item`, which return the confirmed cart
- [ ] `get_cart` is the only read path
- [ ] One request in flight. Queued actions are applied optimistically
- [ ] On failure: the failed action is dropped, the queue is kept, the cart is re-fetched and the queue re-applied, then `CartError` is emitted. No snapshot restore
- [ ] Unavailable lines show “Unavailable” with a remove action. Short-stock lines show current stock
- [ ] `AddItem` uses `set_cart_quantity(variantId, min(10, displayedQty + n))`
- [ ] Cart loads eagerly on `Authenticated`. An add before the first load waits for it
- [ ] Rapid +/− taps are coalesced
- [ ] Cart screen shows an estimated subtotal. Nav badge shows the item count
- [ ] Interim guest behaviour: until milestone 10, guests tapping Add to cart or the Cart tab go to login with a return path
- [ ] CartRepository two-source seam is designed. Remote source ships here. Guest local source ships in milestone 10

**Tests:**
- Unit: CartBloc for optimistic success, failure with a non-empty queue, coalescing, the add cap, and the eager-load wait
- Widget: cart
- DB: `get_cart`, `set_cart_quantity`, `remove_cart_item`, `merge_guest_cart` (all listed edge cases), private-helper privileges, wishlist RLS (own rows, inactive-product insert rejected). Extend the function-privilege test to cover the functions this milestone adds
- Manual: add, change quantity, remove, and hit a stock error

## 6a. Checkout

**Goal:** Show server-calculated total. Collect missing phone and address. Place order via function. Map function error codes.

**Depends on:** 5.

**Migrations:** `0006_orders`.

**Files:** orders feature (partial), Checkout screen, `ProfileRepository`, `GetProfile`, `UpdateProfile`, `ProfileCubit`, `GetOrderDetails`, client phone and address validation, call `get_cart_total()` then `create_order_from_cart(expected)`, OrderConfirmation route.

**Definition of done:**
- [ ] Total shown is server-calculated (`get_cart_total`). Breakdown shows subtotal, shipping, and total
- [ ] Checkout collects phone, address line, and city through the app-level `ProfileCubit` when the profile lacks them, and awaits success before a normal Place order. Area optional. Address line max 200, city max 100, area max 100. Client strips spaces and dashes and normalizes Egyptian mobiles to the `profiles.phone` CHECK
- [ ] Idempotency key is generated when Checkout opens, kept for an uncertain retry, and discarded on confirmed success or leaving. Do not generate a new key for that retry
- [ ] `PlaceOrder` is droppable. After a network failure the cart is refetched and the original key is kept. `GetOrders` is not the idempotency lookup
- [ ] Normal Place order stays disabled for an empty cart, a zero total, an unavailable or short line, or invalid required fields. A separate explicit retry action remains available and calls `create_order_from_cart` with the original key even when the refreshed cart is empty or the refreshed total differs
- [ ] If that call returns the existing order, open Order Confirmation. If the first request never committed, the function applies its normal validations
- [ ] `TOTAL_CHANGED` on a normal Place order: clear error, refresh, and recalculate. That rule does not block the separate retry of an uncertain attempt
- [ ] Place order is blocked from `get_cart` availability flags while any line is unavailable or short
- [ ] `ITEM_UNAVAILABLE` or `INSUFFICIENT_STOCK` if a line still fails at the server: clear error, cart reloads
- [ ] `ADDRESS_REQUIRED` / `PHONE_REQUIRED` not reachable if the form blocked the call; if the server still returns them, show the error
- [ ] Address, phone, and optional `full_name` snapshots stored on the order
- [ ] OrderConfirmation route loads the order through `GetOrderDetails`

**Tests:**
- Unit: OrderBloc for success and each mapped failure
- Widget: none
- DB: `get_cart_total`, `create_order_from_cart` (every HINT and idempotency replay after the cart emptied), `cancel_order`, status guard. Orders RLS (cross-user reads blocked, no direct writes to `orders` or `order_items`). Extend the function-privilege test to cover the functions this milestone adds. `concurrency.sh` with the last-unit race and the same-key-twice scenarios. CI runs `concurrency.sh` alongside `supabase test db`
- Manual: place an order and confirm the confirmation screen

## 6b. Order history

**Goal:** List and details. Cancel pending orders via `cancel_order`.

**Depends on:** 6a.

**Migrations:** none.

**Files:** Orders list and details screens, Cancel use case.

**Definition of done:**
- [ ] User sees own orders
- [ ] List and details use the order snapshots. History still works if a variant is deactivated
- [ ] Can cancel only while pending. Stock restored
- [ ] `CANNOT_CANCEL` for non-owner or non-pending
- [ ] Dashboard status changes follow the forward-only path. Cancelling from the dashboard is blocked by the trigger. Document that in the README
- [ ] Pull-to-refresh shows dashboard status changes (no realtime in v1)
- [ ] `concurrency.sh` adds the double-cancel scenario

**Tests:**
- Unit: OrderBloc for cancel success and `CANNOT_CANCEL`
- Widget: none
- DB: none new. `cancel_order` and the status guard are tested in 6a. 6b adds only the double-cancel scenario to `concurrency.sh`
- Manual: cancel a pending order and confirm stock returns

## 7. Profile

**Goal:** View and edit name, phone, and one address. Checkout already wrote phone and address when needed.

**Depends on:** 6b.

**Migrations:** none.

**Files:** Profile and EditProfile screens. Wishlist entry row (placeholder until milestone 9).

**Definition of done:**
- [ ] Updates persist
- [ ] Later orders snapshot the updated address and phone
- [ ] Empty fields still allowed on signup
- [ ] Wishlist entry row is present and disabled or shows a placeholder until milestone 9

**Tests:**
- Unit: ProfileCubit
- Widget: none
- DB: none
- Manual: edit the profile and confirm the next order uses the new values

After milestone 7 the core flow is demoable end to end.

## 8. Rating filter and image carousel

**Goal:** Minimum-rating filter and a PageView carousel on the details screen.

**Depends on:** 7.

**Migrations:** none. Rating columns and `image_paths` landed in 3a.

**Files:** filter UI for minimum rating, details `PageView` over `image_paths`.

**Definition of done:**
- [ ] Minimum rating filter options are 4+ and 3+. Unrated products are excluded
- [ ] **Clear filters** also clears the selected minimum-rating filter, and still preserves the search query and the sort
- [ ] The carousel resets to the first page on a selection change and precaches the next image
- [ ] Unrated products show “No ratings yet”
- [ ] Rating sort puts unrated last
- [ ] Details carousel shows every path in `image_paths`

**Tests:**
- Unit: filter and sort
- Widget: carousel
- DB: none
- Manual: filter by rating and swipe the carousel

## 9. Wishlist

**Goal:** Add and remove products from a wishlist. Own-rows only.

**Depends on:** 8.

**Migrations:** none. `0005_wishlist` landed in milestone 5.

**Files:** WishlistBloc, heart control, Wishlist screen, route `/wishlist` from Profile.

**Definition of done:**
- [ ] Hearts are driven by an in-memory set of wishlisted product ids, loaded once on `Authenticated`
- [ ] Events are idempotent `WishlistSetRequested(productId, isWishlisted)`. Per product they are serialized and the latest desired value wins. Across products they are concurrent
- [ ] Tapping the heart updates the UI immediately. On failure only that product rolls back, with a visible error
- [ ] Guests tapping the heart see "Sign in to save favorites". There is no guest wishlist
- [ ] The Profile entry row is enabled. The `/wishlist` screen has loading, error and empty states
- [ ] A wishlist card opens `/product/:id` with the label **View product**. It does not choose a variant and it does not add a cart line
- [ ] Wishlist screen lists products in `created_at DESC` order. It reads `product_id` from `wishlist_items` ordered by `created_at DESC`, then loads `product_listing` filtered by those ids, and the client keeps that order. Products that are no longer visible (deactivated) are silently omitted
- [ ] Hearts on catalog cards and on details use the same `WishlistButton` widget
- [ ] Sign-out resets the WishlistBloc

**Tests:**
- Unit: success, failure rolls back only that product, rapid taps on the same product (latest wins), taps on different products in parallel, and sign-out reset
- Widget: the heart
- DB: none (RLS tested in milestone 5)
- Manual: add, remove, and reopen the list

## 10. Guest cart and merge

**Goal:** Guests can browse and keep a local cart. Login merges it into the remote cart.

**Depends on:** 9.

**Migrations:** none. `merge_guest_cart` landed in milestone 5.

**Files:** guest local source for CartRepository, merge wiring, remove the interim login redirect for Add to cart and the Cart tab.

**Definition of done:**
- [ ] Local source: `[{variant_id, qty}]` JSON in `shared_preferences`. Display data comes from `GetVariantsByIds`. Missing or inactive variants are pruned
- [ ] Guest mutations apply to in-memory state immediately and persist in order by a single writer. The serialized queue is not used. Quantity is capped at 10 and by stock
- [ ] Merge runs on entering `Authenticated`, including a session restored at startup with a non-empty guest cart. A token refresh never re-triggers it. It is single-flight, and the local cart is cleared only after success
- [ ] The adjusted and removed lines from `merge_guest_cart` produce a "some items were adjusted" message
- [ ] A failed merge keeps the local cart and shows Retry. Cart controls are disabled while merging, and Checkout shows its skeleton
- [ ] Guest at `/checkout` → `/login` → back to `/checkout`, which waits for the merge
- [ ] Sign-out clears in-memory cart state and switches back to the empty guest source
- [ ] Interim login redirect for Add to cart and the Cart tab is removed

**Tests:**
- Unit: the guest repository (persist, prune, cap, order of writes), merge success, failure plus retry, the restored-session trigger, and no re-trigger on token refresh
- Widget: none
- DB: none (function tested in milestone 5)
- Manual: merge failure while offline

## 11. Polish and release

**Goal:** Consistent states, release readiness, hosted setup, accessibility, and a README.

**Depends on:** 10.

**Migrations:** none.

**Files:** shared widgets, remaining screens, README, CI release job.

**Definition of done:**
- [ ] All screens have loading, error, and empty states
- [ ] No connectivity package. Network failures map to `NetworkFailure`
- [ ] Release readiness: app id, launcher icon, versioning, a signed release APK as a CI artifact, no keystore in the repo
- [ ] Hosted project setup with `db push`, `seed buckets --remote`, confirmation on, custom SMTP, and the deep link verified on hosted. Repeat the confirmation-on signup and reset deep-link check against the final build
- [ ] Accessibility pass: 48 dp targets and semantics for the heart and quantity buttons
- [ ] RTL-safety check
- [ ] README: run instructions, architecture diagram, screenshots, demo script
- [ ] Widget tests: none outstanding. Login (2), selector (4), cart (5) and wishlist heart (9) shipped with their features. Add tests only for gaps found in the audit

**Tests:**
- Unit: none new
- Widget: none new
- DB: none
- Manual: full demo script on a device, then the hosted deep-link check

## Manual verification checklist

Each milestone’s Manual tests above are the checklist for that milestone. Complete them before marking the milestone done.

## Demo script

1. Open the app. Catalog loads without login.
2. Search and filter. Open a product and switch variants.
3. Add to cart as a guest (after milestone 10) or log in and add (before).
4. Open the cart. Change quantity. Remove a line.
5. Go to checkout. Enter phone and address if missing. Place the order.
6. Open orders. Cancel the pending order.
7. Edit the profile.
8. (After 8) Filter by rating and swipe the carousel.
9. (After 9) Add to the wishlist and open the list.
10. (After 10) Sign out, add as a guest, sign in, and confirm the merge.

## Progress tracker

- [ ] 1. Foundation
- [ ] 2. Auth
- [ ] 3a. Catalog base
- [ ] 3b. Catalog search and filters
- [ ] 4. Variants UI
- [ ] 5. Cart
- [ ] 6a. Checkout
- [ ] 6b. Order history
- [ ] 7. Profile
- [ ] 8. Rating filter and image carousel
- [ ] 9. Wishlist
- [ ] 10. Guest cart and merge
- [ ] 11. Polish and release
