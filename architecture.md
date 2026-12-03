# Architecture

## Summary

Egypt-focused electronics e-commerce app (phones, tablets, appliances). Android only (minimum API level 24 / Android 7.0+). English only in v1 (ARB + gen-l10n ready for Arabic later). Cash-on-delivery payments (mocked). Real Supabase auth + data.

**In v1:** Auth (email/password + reset with deep link), catalog (categories, search, filters including minimum rating, details, variants with image carousel), guest cart + merge on sign-in, remote authenticated cart (optimistic), wishlist, checkout (address snapshot, server total, idempotency key), order placement/history (statuses: pending/confirmed/shipped/delivered/cancelled; user cancels only pending), profile (name, phone, one address), splash bootstrap.

**Out of v1:** Arabic/RTL UI, reviews and review-writing, admin UI, multi-vendor, push, real gateway, hierarchical categories, multiple addresses, offline writes, crash reporting.

Guests can browse the catalog, add to cart, and view the cart without logging in. Login is required for checkout, orders, profile, and wishlist. A guest at `/checkout` goes to `/login`, then back to `/checkout`. The Checkout page, not the router, waits for the merge.

**RTL-safe from day one (English only):** use `EdgeInsetsDirectional` and `AlignmentDirectional`. No hardcoded left/right. ICU plurals in ARB. All money formatted through one util in `core/utils`.

## Priority within v1

1. Core flow: auth, catalog, variants, authenticated cart, checkout, orders, profile. The `CartRepository` two-source seam is designed in this core cart work. Only the local guest source and the merge ship last.
2. Rating filter and image carousel.
3. Wishlist.
4. Guest cart and merge last.

All v1 schema (rating columns, `image_paths`, the wishlist table, and the idempotency, merge, `get_cart`, `set_cart_quantity` and `remove_cart_item` functions) lands in the initial migrations even where the UI ships later, so no later data migration is needed.

`milestones.md` will follow this order later.

## Architecture

Feature-first clean architecture.

```text
lib/
  core/                  # errors, theme, routing, DI, constants, utils, widgets
  features/
    auth/
      domain/            # entities, repo interface, use cases
      data/              # models, Supabase data source, repo impl
      presentation/      # pages, widgets, BLoC
    catalog/
    cart/
    wishlist/
    orders/
    profile/
  main.dart              # calls bootstrap()
```

**Layers:** Presentation (widgets + BLoC) → Domain (entities, interfaces, use cases) ← Data (Supabase, models). Domain is pure Dart. No Flutter/platform imports in domain/. No Supabase types (`User`, `Session`, `AuthChangeEvent`) in domain. Domain user is `AppUser`.

**Data flow:** UI event → BLoC → use case → repository interface → Supabase client. Repository maps low-level errors to domain failures.

**Error handling:** Typed `Failure` sealed class. Subtype names: `NetworkFailure`, `AuthFailure`, `ValidationFailure`, `ServerFailure`, `StockFailure`, `PriceChangedFailure`, `NotFoundFailure`, `UnexpectedFailure`. Repositories/use cases return `Result<T>` with variants `Ok` / `Err` (not named Failure, to avoid colliding with the error base). Unmapped exceptions become `UnexpectedFailure`. No swallowed errors.

Database functions raise with `HINT` set to the bare machine code. Repositories read `PostgrestException.hint` and match that field exactly. They do not regex the message. Mapping:
- `INSUFFICIENT_STOCK`, `ITEM_UNAVAILABLE` → `StockFailure`
- `TOTAL_CHANGED` → `PriceChangedFailure`
- `CART_EMPTY`, `ADDRESS_REQUIRED`, `PHONE_REQUIRED`, `CANNOT_CANCEL`, `INVALID_QUANTITY` → `ValidationFailure`
- `NOT_AUTHENTICATED` → `AuthFailure`
- `IDEMPOTENCY_KEY_REQUIRED` → `UnexpectedFailure`

Complete mapping in the data layer:
- Network or timeout exceptions → `NetworkFailure`.
- `AuthException` → `AuthFailure`.
- `PostgrestException` with a known `HINT` → per the table above.
- `PGRST116` (no rows) → `NotFoundFailure`.
- Other `PostgrestException`, or HTTP 5xx → `ServerFailure`.
- Anything else → `UnexpectedFailure`.

This HINT contract is to be added in `database.md`.

`TOTAL_CHANGED` (null expected total, overflow, or real mismatch): do not place the order. Refresh the cart, call `get_cart_total()`, show the new total.

**DI:** `main.dart` calls `bootstrap()`. `bootstrap` builds the Supabase client and repositories, then `runApp` with `RepositoryProvider` / `BlocProvider`. No service locator in business logic. Route-scoped Blocs (product details by id) are created by the route builder.

**Cross-feature:** a root `BlocListener<AuthBloc>` dispatches to Cart, Wishlist, Orders, and Profile. No Bloc-to-Bloc references. Domain layers do not import each other. Catalog product cards use a `WishlistButton` widget exported by the wishlist feature.

On sign-out, every user-scoped Bloc (Cart, Wishlist, Orders, Profile) resets to its initial state before the next user can see the previous user's data.

`listenWhen` for the guest-cart merge: fire when the new state is `Authenticated` and the previous state is not `Authenticated` (any other previous state, including `AuthLoading`, `EmailConfirmationPending`, and `PasswordRecovery`, or none). Token refresh and user updates are `Authenticated → Authenticated` and never re-trigger it. If the local guest cart is non-empty, run the single-flight merge. `GREATEST` makes a repeated merge safe after a crash.

**State management:** flutter_bloc only (Bloc and Cubit). Transformers from `bloc_concurrency` and `stream_transform`.
- Auth: Bloc.
- Catalog list: `ProductListBloc` (search/filters). Details: `ProductDetailsCubit`.
- Cart: Bloc (serialized optimistic queue).
- Wishlist: Bloc (transformers; per-product serialization).
- Orders: Bloc (placement is multi-step; `droppable` on place order).
- Profile: Cubit.

**Models:** hand-written `fromJson` / `toJson`. No code-gen.

## Package list

All versions “to verify on pub.dev” before adding:

| Package | Version | Purpose | Why |
|---------|---------|---------|-----|
| flutter_bloc | ^9.1.2 | BLoC/Cubit | Fixed decision |
| bloc_concurrency | to verify | restartable, droppable, sequential | Search, cart, place-order, wishlist |
| stream_transform | to verify | debounce | restartable does not debounce |
| bloc_test | ^10.0.0 | BLoC tests | Official companion |
| equatable | ^3.0.0 | Value equality | No code-gen |
| supabase_flutter | ^2.18.3 | Auth/DB/Storage | Stable v2 |
| go_router | ^18.1.4 | Routing + guards | Official |
| cached_network_image | ^4.0.7 | Image caching | Standard |
| skeletonizer | ^3.0.0 | Skeleton loaders | Replaces spinners |
| flutter_native_splash | to verify (dev) | Native splash | Bootstrap |
| shared_preferences | to verify | Guest cart persistence | Local `{variant_id, qty}` list |
| uuid | to verify | Idempotency key | Client-generated v4 uuid per checkout attempt |
| flutter_lints | to verify (dev) | Lint rules | Zero-warning bar |
| flutter_launcher_icons | to verify (dev) | Launcher icon | Release readiness |
| flutter_localizations + intl | SDK / any | ARB, money format | Built-in |
| mocktail | ^1.0.4 | Mocks | No code-gen |

Do not add: rxdart, hive/isar/drift, carousel packages, connectivity_plus, freezed/json_serializable/get_it.

## Auth design

Supabase email/password. Session persisted by the SDK (SDK default accepted for v1).  
Flows: register, login, logout, password reset (email link → recovery session → new password).  
Auth state: `AuthBloc` listens to `onAuthStateChange`.  
go_router uses a `refreshListenable` bridge from the AuthBloc stream (`core`). The router never interprets `AuthInitial` by itself. It waits for AuthBloc to leave `AuthInitial`.

Route guarding: guests browse the catalog, add to cart, and view the cart. Checkout, orders, profile, and wishlist redirect to login with a return path. Guest at `/checkout` → `/login` → `/checkout`. The router only handles the login redirect and the return path. The Checkout page waits for the merge.

**Auth** (Bloc)  
Entities: `AppUser`. Repo: AuthRepository. Use cases: SignIn, SignUp, SignOut, ResetPassword, UpdatePassword, GetCurrentUser.  
Events: SignInRequested, SignUpRequested, SignOutRequested, AuthStateChanged, UpdatePasswordRequested, BootstrapTimedOut.  
States: AuthInitial, AuthLoading, Authenticated, Unauthenticated, EmailConfirmationPending, PasswordRecovery, AuthError.  
Screens: Login, Register, ResetPassword, NewPassword (`/reset/new`).

**Password-reset deep link:** AndroidManifest intent filter for the Supabase redirect URL. `supabase_flutter` registers its own deep-link listener and exchanges the recovery token. The app does not process the URI a second time. Its job is to redirect the callback URI away from the unknown-route screen. Verify the exact SDK API once on the chosen version.

A recovery session is a real authenticated session. `PasswordRecovery` is routed to `/reset/new` and is never treated as normal `Authenticated` by the guards. It exits to `Authenticated` only after `UpdatePassword` succeeds, or to signed-out if the user abandons it.

**Email confirmation:** Off in local/dev (`config.toml`). On for hosted. Local Mailpit: http://localhost:54324. Hosted: after sign-up, `EmailConfirmationPending` (“check your email”). No checkout until a confirmed session. Same redirect/intent filter. Custom SMTP on hosted (free-tier mail is rate-limited).

**Signup trigger:** On `auth.users` INSERT (security definer, fixed search_path): profile (empty fields allowed) + empty cart. No client INSERT on carts.

## Navigation and routing

`StatefulShellRoute` for Home, Search, Cart, Orders, Profile. No sixth tab.  
Routes: /splash, /login, /register, /reset, /reset/new, /, /category/:slug, /product/:id, /search, /cart, /checkout, /order-confirmation/:id, /orders, /orders/:id, /profile, /wishlist.  
`/wishlist` is a root route entered from Profile.

## Splash

Native splash via `flutter_native_splash`, then `/splash` while AuthBloc is `AuthInitial`. After 3 seconds, AuthBloc handles `BootstrapTimedOut`: it reads the SDK's current session and emits `Authenticated` or `Unauthenticated`. The router never interprets `AuthInitial` by itself. A late `onAuthStateChange` then updates the state normally. The splash must not hang offline.

## Catalog

**ProductListBloc** (separate instances for Home/category and Search, so state does not leak).  
**ProductDetailsCubit** (product + variants + selection).  
Entities: Product, Category, ProductVariant, ProductListing.  
Use cases: GetCategories, GetProducts, GetProductDetails, GetVariantsByIds (for guest cart display).  
List states: initial loading, loaded, empty, load-more loading, load-more error (list kept), initial error.

**Search and filters**
- `SearchQueryChanged`: debounce 350 ms + restartable. Trim. Empty query returns to browse immediately. `restartable` discards stale handler emissions; it does not cancel the HTTP request.
- `FiltersChanged`: applied on “Apply” or slider `onChangeEnd`, not per drag tick.
- `LoadMore`: droppable.
- Request generation id in state. Discard any response whose generation is older than the current one (covers LoadMore racing a filter/search change).
- Matching: `name ILIKE '%' || escaped || '%'`. Client escapes `%`, `_`, `\`. A `pg_trgm` GIN index on `name` is to be added in `database.md`. A btree on name does not serve leading-wildcard ILIKE. Search starts at 2 characters. Shorter input does not query.
- Sort: newest (`created_at DESC, id`), price asc/desc, rating. Rating sort puts unrated products last. Tie-breaker is always `id`. Note for later: `created_at` must be exposed on `product_listing` in `database.md` for the newest sort.
- Price filter: the slider applies both bounds to the from-price (`min_price_piasters`). “No max_price in v1” means the view has no `max_price` column, not that the slider has no upper bound.
- Category filter: single-select.
- Availability: `in_stock` from the view.
- Rating filter: minimum rating (4+, 3+). `rating_avg numeric(2,1)` is nullable. `rating_count int` defaults to 0. Unrated products are excluded when a minimum-rating filter is active. The UI shows “No ratings yet” when `rating_count` is 0. Seeded. Display and filter only. Reviews stay out. Columns are shaped so a future `reviews` table can feed them via trigger. To be added in `database.md`.
- Page size constant. Seed is 15–20 products; set the constant so the seed spans at least two pages (for example 8) so load-more can be shown.

List/search/filters read `product_listing`. Details load variants from `product_variants`.  
Image URLs: relative paths → `<SUPABASE_URL>/storage/v1/object/public/product-images/<path>`.

## Variants

Two axes in v1: `color`, `storage_or_size`. Free text. Max two axes. No generic option schema.  
Uniqueness is `UNIQUE NULLS NOT DISTINCT (product_id, color, storage_or_size)` (Postgres 15+). Set `major_version` to 15 or later in `config.toml`. One row per combination, including single-axis and no-option products.  
Images: keep `thumbnail_path`. Replace `full_image_path` with `image_paths text[]` (ordered, first = hero). Variants that share a color repeat the same paths in the seed. To be added in `database.md`.  
Swatches: text chips. No `color_hex` unless added later.

**Selection (pure Dart, unit-tested).** Input: active variants + current selection. Output: resolved variant and which options are selectable.  
- Default: cheapest in-stock variant.  
- Color change with missing size: auto-select first available size for that color.  
- Existing but out-of-stock combinations: shown disabled, not hidden. Missing combinations: disabled.  
- Single variant or no axes: hide the selector.  
- All out of stock: “Out of stock”, add-to-cart disabled.

**State:** `ProductDetailsCubit` holds `selectedColor` and `selectedStorageOrSize`. The variant is derived, not stored. One query loads the product and its active variants.  
**UI:** selection updates price, stock label (“In stock” / “Only N left” / “Out of stock”), and the carousel together. Carousel is a built-in `PageView`, reset to page 0 on selection change. Precache the next image. Quantity stepper capped at min(stock, 10). Add-to-cart sends `variant_id`. Cart and order lines display the variant label.  
Displayed stock can be stale. The server re-validates at checkout and in `merge_guest_cart`.

## Cart

Entities: Cart, CartItem. Repo: CartRepository. Use cases: GetCart, AddItem, UpdateQuantity, RemoveItem, MergeGuestCart.  
The authenticated cart is loaded eagerly on entering `Authenticated`. If an add arrives before the first load completes, it waits for that load.  
`AddItem` sends `set_cart_quantity(variantId, min(10, displayedQty + n))`. `displayedQty` is read from the Cart Bloc's displayed cart (confirmed plus queued). The product page's quantity stepper and add-to-cart control are also capped by the stock rule already stated.  
One `CartRepository` interface. Two data sources: `GuestCartLocalDataSource` (`shared_preferences`, stores only `[{variant_id, qty}]` as JSON) and `CartRemoteDataSource`. The active source switches on auth. Guests use the local source. Guest local mutations are applied to in-memory state immediately and persisted in order by a single writer. No rollback is needed, and the serialized queue is not used. Display data is fetched from the public catalog by variant ids (`GetVariantsByIds`). A missing or inactive variant is unavailable.

**Authenticated cart read:** do not embed `product_variants` on the client. Variant RLS only exposes active variants, so a deactivated line would come back null or be dropped. Use `get_cart()`, `SECURITY DEFINER`, authenticated only. It returns every cart line with `is_available`, `stock`, current price, and display fields, including inactive, out-of-stock, and short-stock variants. To be added in `database.md`.  
The Cart screen renders unavailable lines as “Unavailable” with a remove action, and short-stock lines with the current stock.  
`get_cart()` flags each line (`is_available`, short-stock). Checkout uses those flags.

**Authenticated cart writes:** no client write policy on `cart_items`. Mutations go through `SECURITY DEFINER` functions, authenticated only: `set_cart_quantity(p_variant_id, p_quantity)` and `remove_cart_item(p_variant_id)`. They validate that the variant is active, enforce the 1–10 cap and stock, raise `HINT` codes (`INVALID_QUANTITY` for a quantity outside 1–10), and return the confirmed cart in the same shape as `get_cart()`. To be added in `database.md`.

**Merge:** fire when the new state is `Authenticated` and the previous state is not `Authenticated` (any other previous state, including `AuthLoading`, `EmailConfirmationPending`, and `PasswordRecovery`, or none). Token refresh and user updates are `Authenticated → Authenticated` and never re-trigger it. If the local guest cart is non-empty, run the single-flight merge. While merging, cart controls are disabled. On failure, the local cart is kept and the Cart screen shows a banner with Retry. Retry re-runs the single-flight merge, which is safe because of `GREATEST`. Server function `merge_guest_cart(p_items jsonb)`, `SECURITY DEFINER`, authenticated only. It validates active variants, caps quantities (stock and max 10 per line), upserts on `(cart_id, variant_id)` using `GREATEST(existing, guest)` so a retry cannot double-add. Returns adjusted and removed lines so the UI can say “some items were adjusted”. Local storage is cleared only after success. Logout clears in-memory cart state and switches back to the (empty) guest source. Function is to be added in `database.md`.

Authenticated mutations use absolute `setQuantity(variantId, n)` upserts (1–10), not increments, so a retry is idempotent. Rapid +/− on one line are coalesced into the latest quantity before send.

Optimistic flow (serialized queue):  
Only one mutation request in flight. Later actions are queued in order. The UI must apply those queued actions optimistically.  
Success: server response is the new confirmed cart; next queued action starts from that confirmed state.  
Failure: drop the failed action; keep the rest of the queue; re-fetch; re-apply the remaining queue; emit `CartError`. Do not restore an old snapshot.  
Displayed cart is the last confirmed server cart, or that cart plus still-queued actions.  
`INSUFFICIENT_STOCK`, `INVALID_QUANTITY`, `ITEM_UNAVAILABLE`: same path. Failed line is not retried.  
Cart screen total is an estimated subtotal. Shipping and the payable total come from the server at checkout.  
Screens: Cart. Uses `variant_id`.

## Wishlist

Product-level, not variant-level. `wishlist_items` table with PK `(user_id, product_id)` and RLS own-rows. Wishlist is the only table with direct client writes. `cart_items` has no client write policy. To be added in `database.md`.

`WishlistRepository`, `WishlistBloc` (Bloc, not Cubit, because it needs transformers), wishlist screen.  
On login, load all wishlisted product ids once into an in-memory set that drives every heart.  
Events are idempotent: `WishlistSetRequested(productId, isWishlisted)`, not a bare toggle. Concurrent across products. Per product, events are serialized and the latest desired value wins. Roll back only that product on failure.  
Guests tapping the heart get “Sign in to save favorites”. No guest wishlist.  
Entry is in Profile. Route `/wishlist`. No sixth bottom tab.

## Orders

Entities: Order, OrderItem. Repo: OrderRepository. Use cases: GetCartTotal, PlaceOrder, GetOrders, GetOrderDetails, CancelOrder.  
Checkout shows `get_cart_total()` before confirm.  
`get_cart_total()` returns the sum of all cart lines at the current price plus shipping, regardless of availability. It never throws for unavailable lines. Shipping is a flat fee from a single DB source of truth (to be defined in `database.md`). The total functions return a breakdown (subtotal, shipping, total), so the UI can show all three.  
`get_cart()` flags each line (`is_available`, short-stock). Checkout blocks “Place order” from those flags.  
`create_order_from_cart` is all-or-nothing. If any line is unavailable it raises `ITEM_UNAVAILABLE`. If any line is short it raises `INSUFFICIENT_STOCK`. In either case it creates no order and changes no stock. If all lines are fine, it recomputes the same sum and compares it with `expected_total`.  
Checkout blocks “Place order” while any line is unavailable or short. While the CartBloc is merging, Checkout shows a skeleton and keeps “Place order” disabled. On merge failure, Checkout shows “Couldn't sync your cart” with Retry and keeps “Place order” disabled.  
`create_order_from_cart(expected_total, idempotency_key)`. The key is generated when Checkout opens, reused for retries, and discarded after success or when the user leaves Checkout. Same key returns the existing order (even if the cart is empty or the expected total differs).  
Checkout persists phone and address by calling the app-level `ProfileCubit` from the page (widget-level composition) and awaiting success before PlaceOrder. No domain-to-domain import. Area optional. Place order disabled when total is 0 or fields are invalid.  
PlaceOrder is `droppable`. After a network failure, refetch cart and recent orders before offering retry (the first call may have succeeded; same key then returns that order).  
`TOTAL_CHANGED`: refresh cart, recalculate, show the new total. Do not place.  
Screens: Checkout, OrderConfirmation, OrdersList, OrderDetails. Uses `variant_id`.

## Profile

Entities: Profile. Repo: ProfileRepository. Use cases: GetProfile, UpdateProfile.  
Screens: Profile, EditProfile. Checkout writes phone/address through the app-level `ProfileCubit` (widget-level composition) and does not wait for the Profile feature. Profile is the entry to Wishlist.

## Skeleton loaders

Skeletons use placeholder entities of the real shape. Apply to grids, details, cart, and order lists, including load-more footer rows. Spinners only inline inside buttons.

## Testing strategy

Unit: every BLoC/Cubit (`bloc_test`), repositories (mock data source), use cases, variant selection table tests, guest-cart local repo and merge, wishlist Bloc, debounce and stale-page generation token.  
Merge `listenWhen` unit test: fires for sign-in via `AuthLoading`, restored session, email confirmation, and recovery exit; does not fire for token refresh (`Authenticated → Authenticated`).  
Widget: login, product details selector, cart, wishlist heart.  
DB: `supabase/tests/` for order/cancel, `merge_guest_cart`, `get_cart`, `set_cart_quantity`, `remove_cart_item`, and idempotency replay. Concurrency is `concurrency.sh` with two `psql` sessions (pgTAP is one transaction and cannot do this).  
Mock at the repository/data-source boundary. No real network in unit tests.  
CI: analyze, test, and `supabase test db` plus `concurrency.sh` (required; Docker is available on GitHub runners).

## CI/CD and quality

GitHub Actions: `dart format --set-exit-if-changed`, `flutter analyze`, `flutter test`, `supabase test db`, `concurrency.sh`.  
Lint: flutter_lints, zero warnings.  
Branches: feature/*, main protected. Commits: Conventional.  
Release (minimal): application id, launcher icon, versioning, signed release APK as a CI artifact. Keystore never in the repo.

## Security and production readiness

- Anon key via `--dart-define-from-file` (gitignored JSON + committed `.example`). The anon key ships in the APK; it is not a secret. RLS is the protection. Service role never in the app.  
- RLS on every table. Order create/cancel, guest-cart merge, and cart mutations only through functions. EXECUTE revoked from public/anon. Wishlist is the only table with a client write policy.  
- Input validation at UI and data boundary.  
- Loading (skeletonizer), error (retry), empty on every list screen.  
- Network failures → `NetworkFailure`.  
- No secrets or personal data in logs.  
- `FlutterError.onError` and `PlatformDispatcher.instance.onError` go to a `Logger` with PII redaction. Crash reporting is out of v1.  
- HTTPS in release. Debug emulator reaches the host at `10.0.2.2`; local Supabase is HTTP, so cleartext is debug-manifest only.  
- Lock order `ORDER BY id` on cart lines and variants.  
- Theme: Material 3, light. 48 dp targets. Semantics on heart and quantity buttons.

## Dev setup

Local Supabase via Docker (`supabase start`). Mailpit at http://localhost:54324. Email confirmation off in local `config.toml`. Hosted free project for remote testing (confirmation on; custom SMTP if rate limits hit).

## Risks and open questions

- Stock locking under concurrent orders (`concurrency.sh`).  
- Guest-merge idempotency (`GREATEST`) and single-flight on the real auth transition.  
- Optimistic cart queue correctness under failure.  
- Search performance of leading-wildcard ILIKE; fine at seed size.  
- Stale list responses discarded by generation id; must be tested.  
- Thumbnails and `image_paths` are manual (upload, then relative paths in seed).  
- Deep-link testing needs a device/emulator.  
- Free-tier email limits.  
- supabase_flutter v3 still prerelease; stay on v2. Verify deep-link session API.  
- View must stay in sync with table changes, including `rating_avg`, `rating_count`, and `created_at`.  
- Cart quantity UI must match the 1–10 CHECK.  
- Structured HINT contract is to be added in `database.md`.  
- The SDK persists a recovery session. A user who kills the app mid-reset restores as a normal logged-in session without having set a new password. Accepted for v1.
