# Architecture

## Summary

Egypt-focused electronics e-commerce app (phones, tablets, appliances). Android only. The product floor is API level 24 / Android 7.0+, which is `flutter.minSdkVersion` on the Flutter 3.47.5 baseline. `android/app/build.gradle.kts` keeps `minSdk = flutter.minSdkVersion` and does not hardcode 24. The `ios/` directory is the unused Flutter template. V1 does not configure, sign, or ship iOS. English only in v1 (ARB + gen-l10n ready for Arabic later). Cash-on-delivery payments (mocked). Real Supabase auth + data.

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

`milestones.md` is the build order. It follows the priority above. Rating filter and the image carousel stay in milestone 8.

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

The HINT codes and the SQL that raises them are in `database.md`. `CART_MISSING` is not in the table above, so it maps to `ServerFailure`. `STATUS_LOCKED` is a dashboard trigger code and is not mapped in the app.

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

Constraints below were verified on pub.dev on 4 December 2026. A caret may resolve a newer compatible patch. `pubspec.lock` is the resolved record. Stay on `supabase_flutter` v2. Pass the public client key to `Supabase.initialize` as `publishableKey`. The guest cart uses `SharedPreferencesWithCache` from `shared_preferences`. Do not pin `intl` separately. This Flutter SDK's `flutter_localizations` requires `intl: ^0.20.3`.

| Package | Constraint | Verified stable | Purpose |
|---------|------------|-----------------|---------|
| flutter_bloc | ^9.1.2 | 9.1.2 | BLoC/Cubit |
| bloc_concurrency | ^0.3.1 | 0.3.1 | restartable, droppable, sequential |
| stream_transform | ^2.1.2 | 2.1.2 | debounce. restartable does not debounce |
| equatable | ^3.0.0 | 3.0.0 | Value equality. No code-gen |
| supabase_flutter | ^2.18.3 | 2.18.3 (v3 is prerelease) | Auth/DB/Storage |
| go_router | ^18.1.4 | 18.1.5 | Routing + guards |
| cached_network_image | ^4.0.7 | 4.1.1 | Image caching |
| skeletonizer | ^3.0.0 | 3.0.0 | Skeleton loaders |
| shared_preferences | ^2.5.6 | 2.5.6 | Guest cart. Use `SharedPreferencesWithCache` |
| uuid | ^4.6.0 | 4.6.0 | Idempotency key. Client-generated v4 per checkout |
| flutter_localizations + intl | SDK | intl ^0.20.3 via the SDK | ARB, money format |
| bloc_test | ^10.0.0 (dev) | 10.0.1 | BLoC tests |
| mocktail | ^1.0.4 (dev) | 1.0.5 | Mocks. No code-gen |
| flutter_lints | ^6.0.0 (dev) | 6.0.0 | Lint rules. Already in `pubspec.yaml` |
| flutter_native_splash | ^2.4.8 (dev) | 2.4.8 | Native splash |
| flutter_launcher_icons | ^0.14.4 (dev) | 0.14.4 | Launcher icon |

Do not add: rxdart, hive/isar/drift, carousel packages, connectivity_plus, freezed/json_serializable/get_it, google_fonts, or an icon-font package. Icons are Flutter's built-in Material Icons. Fonts are bundled locally.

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
Screens: Login, Register, EmailConfirmation (`/confirm-email`), ResetPassword, NewPassword (`/reset/new`).  
Password minimum is 8 characters on registration and on `/reset/new`. The confirm field must match. Supabase `minimum_password_length` is 8 in local `config.toml` and on the hosted project. No required character classes and no leaked-password check in v1.

**Password-reset deep link:** AndroidManifest intent filter for the Supabase redirect URL. `supabase_flutter` registers its own deep-link listener and exchanges the recovery token. The app does not process the URI a second time. Its job is to redirect the callback URI away from the unknown-route screen. Verify the exact SDK API once on the chosen version.

A recovery session is a real authenticated session. `PasswordRecovery` is routed to `/reset/new` and is never treated as normal `Authenticated` by the guards. It exits to `Authenticated` only after `UpdatePassword` succeeds, then opens Home. Leaving `/reset/new`, including Back, abandons recovery and signs the user out.

**Email confirmation:** Off in local/dev (`config.toml`). On for hosted. Local Mailpit: http://localhost:54324. Hosted: after sign-up, `EmailConfirmationPending` opens public `/confirm-email` (“check your email”). There is no OTP. No checkout until a confirmed session. Same redirect/intent filter. Custom SMTP on hosted (free-tier mail is rate-limited).

**Signup trigger:** On `auth.users` INSERT (security definer, fixed search_path): profile (empty fields allowed) + empty cart. No client INSERT on carts.

## Navigation and routing

`StatefulShellRoute` for Home, Search, Cart, Orders, Profile. No sixth tab.

Shell branches, with the tab bar visible:

- Home: `/` and `/category/:slug`. The Home tab stays selected on a category.
- Search: `/search`.
- Cart: `/cart`.
- Orders: `/orders` only.
- Profile: `/profile` only.

Root routes, with no tab bar: `/splash`, `/login`, `/register`, `/confirm-email`, `/reset`, `/reset/new`, `/product/:id`, `/checkout`, `/order-confirmation/:id`, `/orders/:id`, `/profile/edit`, `/wishlist`.

`/confirm-email` is public. `/profile/edit` and `/wishlist` require auth. `/wishlist` is entered from Profile. `/profile/edit` is the only edit-profile route.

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
- **Clear filters** clears the active filters and does not change the search query or the sort. In milestone 3b those filters are category, from-price range, and availability. From milestone 8 it also clears the minimum-rating filter.
- `LoadMore`: droppable.
- Request generation id in state. Discard any response whose generation is older than the current one (covers LoadMore racing a filter/search change).
- Matching: `name ILIKE '%' || escaped || '%'`. Client escapes `%`, `_`, `\`. `database.md` defines the `pg_trgm` GIN index on `name`. A btree on name does not serve leading-wildcard ILIKE. Search starts at 2 characters. Shorter input does not query.
- Sort: newest (`created_at DESC, id`), price asc/desc, rating. Rating sort puts unrated products last. Tie-breaker is always `id`. `product_listing` exposes `created_at`. Rating sort ships with the rating filter in milestone 8.
- Price filter: the slider applies both bounds to the from-price (`min_price_piasters`). “No max_price in v1” means the view has no `max_price` column, not that the slider has no upper bound.
- Category filter: single-select.
- Availability: `in_stock` from the view.
- Rating filter: minimum rating (4+, 3+). `rating_avg numeric(2,1)` is nullable. `rating_count int` defaults to 0. Unrated products are excluded when a minimum-rating filter is active. The UI shows “No ratings yet” when `rating_count` is 0. Seeded. Display and filter only. Reviews stay out. The columns are in `database.md` and are shaped so a future `reviews` table can feed them via trigger. The filter UI ships in milestone 8.
- Page size constant. Seed is 15–20 products; set the constant so the seed spans at least two pages (for example 8) so load-more can be shown.

List/search/filters read `product_listing`. Details load variants from `product_variants`.  
Image URLs: relative paths → `<SUPABASE_URL>/storage/v1/object/public/product-images/<path>`.

## Variants

Two axes in v1: `color`, `storage_or_size`. Free text. Max two axes. No generic option schema.  
Uniqueness is `UNIQUE NULLS NOT DISTINCT (product_id, color, storage_or_size)` (Postgres 15+). Set `major_version` to 15 or later in `config.toml`. One row per combination, including single-axis and no-option products.  
Images: keep `thumbnail_path`. `image_paths text[]` is ordered, and the first element is the hero. Variants that share a color repeat the same paths in the seed. The column is in `database.md`. Milestone 4 updates the hero image. The `PageView` carousel ships in milestone 8. Isolated catalog photos use `BoxFit.contain`.  
Swatches: text chips. No `color_hex` unless added later.

**Selection (pure Dart, unit-tested).** Input: active variants + current selection. Output: resolved variant and which options are selectable.  
- Default: cheapest in-stock variant.  
- Color change with missing size: auto-select first available size for that color.  
- Existing but out-of-stock combinations: shown disabled, not hidden. Missing combinations: disabled.  
- Single variant or no axes: hide the selector.  
- All out of stock: “Out of stock”, add-to-cart disabled.

**State:** `ProductDetailsCubit` holds `selectedColor` and `selectedStorageOrSize`. The variant is derived, not stored. One query loads the product and its active variants.  
**UI:** selection updates price, stock label (“In stock” / “Only N left” / “Out of stock”), and the displayed image together. Milestone 4 changes the hero. From milestone 8 the image is a `PageView` over `image_paths`, reset to page 0 on selection change, and the next image is precached. Quantity stepper capped at min(stock, 10). Add-to-cart sends `variant_id`. Cart and order lines display the variant label.  
Displayed stock can be stale. The server re-validates at checkout and in `merge_guest_cart`.

## Cart

Entities: Cart, CartItem. Repo: CartRepository. Use cases: GetCart, AddItem, UpdateQuantity, RemoveItem, MergeGuestCart.  
The authenticated cart is loaded eagerly on entering `Authenticated`. If an add arrives before the first load completes, it waits for that load.  
`AddItem` sends `set_cart_quantity(variantId, min(10, displayedQty + n))`. `displayedQty` is read from the Cart Bloc's displayed cart (confirmed plus queued). The product page's quantity stepper and add-to-cart control are also capped by the stock rule already stated.  
One `CartRepository` interface. Two data sources: `GuestCartLocalDataSource` (`SharedPreferencesWithCache`, stores only `[{variant_id, qty}]` as JSON) and `CartRemoteDataSource`. The active source switches on auth. Guests use the local source. Guest local mutations are applied to in-memory state immediately and persisted in order by a single writer. No rollback is needed, and the serialized queue is not used. Display data is fetched from the public catalog by variant ids (`GetVariantsByIds`). A missing or inactive variant is unavailable.

**Authenticated cart read:** do not embed `product_variants` on the client. Variant RLS only exposes active variants, so a deactivated line would come back null or be dropped. Use `get_cart()`, `SECURITY DEFINER`, authenticated only. It returns every cart line with `is_available`, `stock`, current price, and display fields, including inactive, out-of-stock, and short-stock variants. The return shape is in `database.md`.  
The Cart screen renders unavailable lines as “Unavailable” with a remove action, and short-stock lines with the current stock.  
`get_cart()` flags each line (`is_available`, short-stock). Checkout uses those flags.

**Authenticated cart writes:** no client write policy on `cart_items`. Mutations go through `SECURITY DEFINER` functions, authenticated only: `set_cart_quantity(p_variant_id, p_quantity)` and `remove_cart_item(p_variant_id)`. They validate that the variant is active, enforce the 1–10 cap and stock, raise `HINT` codes (`INVALID_QUANTITY` for a quantity outside 1–10), and return the confirmed cart in the same shape as `get_cart()`. The functions are in `database.md`.

**Merge:** fire when the new state is `Authenticated` and the previous state is not `Authenticated` (any other previous state, including `AuthLoading`, `EmailConfirmationPending`, and `PasswordRecovery`, or none). Token refresh and user updates are `Authenticated → Authenticated` and never re-trigger it. If the local guest cart is non-empty, run the single-flight merge. While merging, cart controls are disabled. On failure, the local cart is kept and the Cart screen shows a banner with Retry. Retry re-runs the single-flight merge, which is safe because of `GREATEST`. Server function `merge_guest_cart(p_items jsonb)`, `SECURITY DEFINER`, authenticated only. It validates active variants, caps quantities (stock and max 10 per line), upserts on `(cart_id, variant_id)` using `GREATEST(existing, guest)` so a retry cannot double-add. Returns adjusted and removed lines so the UI can say “some items were adjusted”. Local storage is cleared only after success. Logout clears in-memory cart state and switches back to the (empty) guest source. The function is in `database.md`.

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

Product-level, not variant-level. `wishlist_items` has PK `(user_id, product_id)` and own-row RLS for SELECT, INSERT, and DELETE. There is no UPDATE policy. Direct client writes are limited to that wishlist access and to `profiles` UPDATE of `full_name`, `phone`, `address_line`, `city`, and `area`. `carts`, `cart_items`, `orders`, `order_items`, catalog tables, and storage uploads have no client write path. Cart and order mutations go through functions. The schema is in `database.md`.

A wishlist card opens `/product/:id`. Its label is “View product”. It does not choose a variant and it does not add a cart line. Product details is the only screen that sends `variant_id`.

`WishlistRepository`, `WishlistBloc` (Bloc, not Cubit, because it needs transformers), wishlist screen.  
On login, load all wishlisted product ids once into an in-memory set that drives every heart.  
Events are idempotent: `WishlistSetRequested(productId, isWishlisted)`, not a bare toggle. Concurrent across products. Per product, events are serialized and the latest desired value wins. Roll back only that product on failure.  
Guests tapping the heart get “Sign in to save favorites”. No guest wishlist.  
Entry is in Profile. Route `/wishlist`. No sixth bottom tab.

## Orders

Entities: Order, OrderItem. Repo: OrderRepository. Use cases: GetCartTotal, PlaceOrder, GetOrders, GetOrderDetails, CancelOrder.  
Checkout shows `get_cart_total()` before confirm.  
`get_cart_total()` returns the sum of all cart lines at the current price plus shipping, regardless of availability. It never throws for unavailable lines. Shipping is the flat fee from `shipping_fee_piasters()`, which returns 5000 piasters (50 EGP) for development and demo. V1 has no settings table. The total functions return a breakdown (subtotal, shipping, total), so the UI can show all three.  
`get_cart()` flags each line (`is_available`, short-stock). Checkout blocks “Place order” from those flags.  
`create_order_from_cart` is all-or-nothing. If any line is unavailable it raises `ITEM_UNAVAILABLE`. If any line is short it raises `INSUFFICIENT_STOCK`. In either case it creates no order and changes no stock. If all lines are fine, it recomputes the same sum and compares it with `expected_total`.  
Checkout blocks “Place order” while any line is unavailable or short. While the CartBloc is merging, Checkout shows a skeleton and keeps “Place order” disabled. On merge failure, Checkout shows “Couldn't sync your cart” with Retry and keeps “Place order” disabled.  
`create_order_from_cart(expected_total, idempotency_key)`. The key is generated when Checkout opens and discarded after confirmed success or when the user leaves Checkout. The same key returns the existing order even if the cart is empty or the expected total differs. Do not generate a new key to resolve a lost response.

Normal **Place order** stays disabled when the cart is empty, the total is 0, any line is unavailable or short, phone, address line, or city is invalid, or a merge is in progress. Checkout persists phone and address by calling the app-level `ProfileCubit` from the page (widget-level composition) and awaiting success before a normal Place order. No domain-to-domain import. Area is optional. Address line is required at checkout and is at most 200 characters. City is required at checkout and is at most 100 characters. Area is at most 100 characters. `full_name` is optional and is at most 100 characters.

Phone input accepts `01012345678` and `+201012345678` after spaces and dashes are removed. The stored value is `+20` followed by prefix `10`, `11`, `12`, or `15` and eight digits. Empty phone is allowed on a profile save. Checkout requires a normalized number.

PlaceOrder is `droppable`. After a network failure, refetch the cart and keep the original key. Do not call `create_order_from_cart` until the user chooses a separate retry action. `GetOrders` and `GetOrderDetails` do not return `idempotency_key` and are not the lookup. Do not add that column to the history payload.

A lost response may mean the order committed and emptied the cart. Normal Place order stays disabled on that empty cart. The separate retry action stays available. It calls `create_order_from_cart` with the original key even when the refreshed cart is empty or the refreshed total differs. If the first call committed, the function returns that order uuid and the app opens Order Confirmation. If it did not commit, the function runs its normal validations and returns the normal success or `HINT`. An empty refetched cart is not a reason to drop the key.

`TOTAL_CHANGED` on a normal Place order: refresh the cart, recalculate, and show the new total. Do not place. That rule does not cancel the separate retry of an uncertain attempt.

The customer-facing order label is `BOS-` plus the unpadded decimal `order_number` (`BOS-1` for the first order). Routes and `GetOrderDetails` use the order uuid. The prefix is display-only and is not stored.

Screens: Checkout, OrderConfirmation, OrdersList, OrderDetails. Uses `variant_id`.

## Profile

Entities: Profile. Repo: ProfileRepository. Use cases: GetProfile, UpdateProfile.  
Screens: Profile, EditProfile (`/profile/edit`). Edit profile may save a partial profile. A non-empty phone or address field must still pass its rule, and empty `full_name` is stored as null. Checkout is the screen that requires phone, address line, and city. Checkout writes those fields through the app-level `ProfileCubit` (widget-level composition) and does not wait for the Profile feature. Profile is the entry to Wishlist. There is one address and no governorate list.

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
Branches: `feature/*`. `master` is the protected default branch. Commits: Conventional.  
Release (minimal): application id, launcher icon, versioning, signed release APK as a CI artifact. Keystore never in the repo.

## Security and production readiness

- The public client key arrives via `--dart-define-from-file` (gitignored JSON + committed `.example`) and is passed as `publishableKey`. It ships in the APK; it is not a secret. RLS is the protection. Service role never in the app.  
- RLS on every table. Order create/cancel, guest-cart merge, and cart mutations only through functions. EXECUTE revoked from public/anon. Direct client writes are `profiles` UPDATE of `full_name`, `phone`, `address_line`, `city`, and `area`, and `wishlist_items` SELECT, INSERT, and DELETE. No client writes to carts, cart items, orders, order items, catalog tables, or storage uploads.  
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
- The SDK persists a recovery session. A user who kills the app mid-reset restores as a normal logged-in session without having set a new password. Accepted for v1.
