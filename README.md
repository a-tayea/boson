# BOSON

BOSON is an Android electronics store for the Egyptian market. Customers browse phones, tablets, and appliances, sign in, keep a cart, and place a cash-on-delivery order. Prices are shown in Egyptian pounds.

The client is Flutter. Authentication, catalog data, the signed-in cart, wishlist, and orders are served by Supabase. Guests keep a local cart on the device. Local development uses the Supabase CLI and a seeded demo catalog. Hosted `boson-dev` uses the same frozen schema and seed.

## Status

BOSON v1 is the current product slice. The package version is `1.0.0+1`. The Android launcher label is `Boson`. The application id is `io.github.atayea.boson`.

The app runs against a local Supabase stack for day-to-day development. A signed release build talks to hosted `boson-dev` over HTTPS. This repository is a public source snapshot of a proprietary product. It is not a production store and it is not commercially available.

## Implemented features

| Area | Current behaviour |
| --- | --- |
| Authentication | Email and password sign-up, sign-in, and sign-out. Password reset with a deep link. Session restore on launch. Local sign-up does not require email confirmation. Hosted sign-up does. |
| Catalog | Home, category listing, search, filters, sort, paging, and pull-to-refresh. Guests can browse. An unknown path shows a recovery screen with a path back home. |
| Product details | Variant selection, price, stock, seeded rating summary, and a swipeable image carousel. |
| Cart | Guest cart on the device, with quantity changes, stock checks, a navigation badge, and persistence across relaunch. Sign-in merges that cart into the remote cart. A retry uses `GREATEST` and does not double quantities. The signed-in cart keeps the same quantity, stock, and badge behaviour. |
| Checkout | Server-calculated total, Egyptian phone and address capture, cash on delivery. An empty cart shows a dedicated empty state and keeps Place order disabled. |
| Orders | Confirmation, history, details, and cancel while the order is pending. A failed cancel keeps the error and offers Retry. |
| Profile | View and edit name, phone, and one delivery address. |
| Wishlist | Signed-in hearts on catalog cards, product details, and the wishlist screen. Add and remove saved products. The list is newest-saved first. Each card opens the product with View product. |

Guests can open home, search, category, product, and cart pages, and can add to cart. Checkout, orders, profile, and wishlist require sign-in. A guest who taps Proceed to checkout is sent to login and returned to checkout after sign-in, which waits for the cart merge. A guest who taps a wishlist heart sees Sign in to save favorites and can open login from that message.

Search and category lists support newest, price low to high, price high to low, and rating. Filters cover category, price range, in-stock, and minimum rating 3+ or 4+. Home has neither filter nor sort controls. Catalog and order lists page in groups of 8. Home, category, and search lists support pull-to-refresh.

## Architecture

The Flutter app uses a feature-first layout. Each feature has `data`, `domain`, and `presentation` layers.

```mermaid
flowchart LR
  guestCart[On-device guest cart]
  app[Flutter app]
  auth[Supabase Auth]
  db[Postgres RLS and RPCs]
  storage[Public product-images bucket]
  guestCart --> app
  app --> auth
  app --> db
  app --> storage
```

```text
lib/
  core/                 theme, routing, config, errors, logging, money
  features/
    auth/
    catalog/
    cart/
    wishlist/
    orders/
    profile/
  l10n/                 English ARB source
  bootstrap.dart        composition root
  app.dart
```

- State is managed with `flutter_bloc` (`Bloc` and `Cubit`).
- Navigation and auth redirects use `go_router`.
- Dependencies are composed in `bootstrap()`. There is no service locator.
- Repositories return `Result<T>` and map backend errors to typed `Failure` values.
- Domain code does not import Flutter or Supabase types.

The guest cart is stored on the device as `[{variant_id, qty}]`. User-scoped state is cleared on sign-out so the next session does not see the previous user's remote cart, wishlist, profile, or orders. The guest cart becomes empty only after both the remote merge and local clearing succeed. If the merge succeeds but local clearing fails, the app retains the cleanup state and offers Retry. After a failed merge, leftover guest items return on sign-out.

## Screenshots

These screenshots come from a debug build against the local seeded catalog. They use demo catalog content only.

| Home | Search |
| --- | --- |
| ![Home catalog](docs/screenshots/home.png) | ![Search](docs/screenshots/search.png) |

| Product details | Cart |
| --- | --- |
| ![Product details](docs/screenshots/product-details.png) | ![Cart](docs/screenshots/cart.png) |

| Checkout | Orders |
| --- | --- |
| ![Checkout](docs/screenshots/checkout.png) | ![Orders](docs/screenshots/orders.png) |

| Wishlist | Profile |
| --- | --- |
| ![Wishlist](docs/screenshots/wishlist.png) | ![Profile](docs/screenshots/profile.png) |

## Demo script

Use a debug build against the local HTTP stack for the local demo. Use a signed release build against hosted `boson-dev` for the hosted demo. On hosted, also complete confirmation-on signup and the password-reset deep link. Open those email links on the phone.

1. Open the app. Catalog loads without login.
2. Search and filter. Open a product, switch variants, swipe the carousel, and use the rating filter.
3. Add to cart as a guest.
4. Open the cart. Change quantity. Remove a line.
5. Proceed to checkout, sign in, wait for the guest-cart merge, enter phone and address if missing, and place the cash-on-delivery order.
6. Open orders. Cancel the pending order.
7. Edit the profile.
8. Add to the wishlist and open the list.
9. Sign out, add as a guest, sign in, and confirm the merge.

## Design

The app uses Material 3 in light mode only. The visual system is a calm, minimal electronics storefront: Midnight Navy (`#233A5E`) as the primary colour, a cool canvas (`#F7F8FA`), and hairline borders.

Typography is bundled locally:

- Red Hat Display for headings
- Commissioner for body text
- Reddit Mono for prices and technical values

The in-app brand mark is the `BOSON` wordmark. Launcher artwork lives in [`assets/brand/`](assets/brand/). Android launcher icons are generated from those sources. The `ios/` directory remains the unused Flutter template.

## Backend

Local development uses Supabase Auth, Postgres 15, and Storage. Hosted `boson-dev` uses Postgres 17 with the same frozen migrations.

| Item | Detail |
| --- | --- |
| Migrations | `supabase/migrations/0001_foundation.sql` through `0006_orders.sql` |
| Access control | Row Level Security on user and catalog tables. Cart and order writes go through database functions. Guests never call cart RPCs. `merge_guest_cart` is authenticated-only. Wishlist reads and writes are own-row `wishlist_items` SELECT, INSERT, and DELETE. |
| Demo catalog | 17 products in Phones, Tablets, and Appliances, with variants and images |
| Product images | Public Storage bucket `product-images` |
| Shipping | Fixed fee of `50.00 EGP`, stored as 5000 piasters |
| Payments | Cash on delivery only |

Seed data lives in `supabase/seed.sql`. Image files live in `supabase/buckets/product-images/`. Reset, image-upload, and hosted push notes are in [supabase/README.md](supabase/README.md). The seed images are demo catalog assets; this repository does not record a separate licence or source statement for those files.

## Requirements

- Flutter 3.47.5, matching CI
- Dart SDK `^3.13.4`
- Docker, for local Supabase
- Supabase CLI 3.5.0
- An Android emulator, or a USB-connected Android phone

The `ios/` directory is the unused Flutter template. This project currently targets Android.

## Setup

Start the local backend first:

```sh
supabase start
```

Copy the example config and set `SUPABASE_PUBLISHABLE_KEY` from the local `supabase start` output:

```sh
# macOS or Linux
cp config/dart_defines.json.example config/dart_defines.json

# Windows PowerShell
Copy-Item config/dart_defines.json.example config/dart_defines.json
```

Then fetch packages and run the app:

```sh
flutter pub get
flutter run --dart-define-from-file=config/dart_defines.json
```

The example URL is `http://127.0.0.1:54321`. Cleartext for that HTTP URL is allowed in debug builds only. Release builds reject a non-HTTPS `SUPABASE_URL`.

On a phone, after `supabase start` is healthy and the phone is authorized, and again after the cable is replugged or the phone reboots:

```powershell
adb reverse tcp:54321 tcp:54321
```

## Hosted run

A hosted debug or release run uses the `boson-dev` HTTPS API URL and the hosted publishable key. Put those values in a gitignored dart-defines file. Do not commit that file. Do not use the service-role key in the app.

Hosted Auth uses email confirmation, a minimum password length of 8, custom SMTP, and the deep link `io.github.atayea.boson://login-callback`. Confirmation and reset messages must be opened on the phone so the app can complete the PKCE flow.

A signed release build also needs gitignored [`android/key.properties`](android/key.properties.example). Release packaging fails if that file or the keystore is missing.

## Configuration

The app reads two values from `--dart-define-from-file`:

| Key | Purpose |
| --- | --- |
| `SUPABASE_URL` | Supabase API URL. The example uses the local stack. Release builds require HTTPS. |
| `SUPABASE_PUBLISHABLE_KEY` | Publishable client key. The example value is empty and must be filled in locally. |

`config/dart_defines.json` is gitignored. Do not commit local keys. The committed template is [config/dart_defines.json.example](config/dart_defines.json.example).

Local Auth settings include email sign-up, a minimum password length of 8, and email confirmation disabled. Password reset uses the deep link `io.github.atayea.boson://login-callback`.

The main Android manifest requests `INTERNET`, sets `allowBackup="false"`, and excludes app data from backup and device transfer.

## Local Supabase

The Supabase CLI is pinned to 3.5.0. CI installs that exact version and talks only to the local stack.

```sh
supabase start
supabase test db
bash supabase/tests/concurrency.sh
supabase stop
```

These commands use the local database. The concurrency script needs that stack running. `--remote` is the v3 flag for a hosted project. Do not point `supabase test db` or `supabase db reset` at `boson-dev`.

## Hosted Supabase

Hosted preview, approved push, and image upload use the `boson-dev` project ref. Confirm the CLI `Target:` line identifies `boson-dev` before reviewing a preview or applying a push. Never pass `--include-seed`. Never put the database password on the command line.

```sh
supabase db push --dry-run --remote=qzvzmkligezbibqtotsd --skip-vault
supabase db push --remote=qzvzmkligezbibqtotsd --skip-vault
supabase seed buckets --remote=qzvzmkligezbibqtotsd
```

The dry-run is a preview. The actual push happens only after that preview is reviewed. Catalog SQL is applied separately when the hosted catalog is empty. Image upload uses `seed buckets --remote`. Local confirmation stays off in [`supabase/config.toml`](supabase/config.toml).

## Testing

```sh
flutter test
dart format --set-exit-if-changed lib test
flutter analyze
```

Database checks:

```sh
supabase test db
bash supabase/tests/concurrency.sh
```

`supabase test db` runs the pgTAP suite. `concurrency.sh` covers multi-session races for order placement and cancellation.

GitHub Actions runs the Flutter checks and the local database tests on pull requests into `master` and on pushes to `master`.

## Release APK

A local signed release build uses hosted HTTPS dart-defines and gitignored `android/key.properties`:

```sh
flutter build apk --release --dart-define-from-file=config/dart_defines.json
```

The dart-defines file for that command must contain the hosted HTTPS URL. Release packaging fails closed when signing material is missing. It does not fall back to the debug keystore.

GitHub Actions builds a signed release APK only for version tags such as `v1.0.0` and for manual `workflow_dispatch`, and only after [`.github/workflows/release-apk.yml`](.github/workflows/release-apk.yml) is on `master`. Ordinary pull-request and `master` CI stays on the Flutter and Database jobs. Do not create or push `v1.0.0` until that workflow is on `master`.

## Release signing recovery

The release signing key, credential copy, and `android/key.properties` stay out of git. The committed shape is [`android/key.properties.example`](android/key.properties.example). Required keys are `storePassword`, `keyPassword`, `keyAlias`, and `storeFile`.

GitHub Actions secrets hold the CI copy of the signing material. Those secrets are not the only backup. Recovery currently uses the out-of-repo working copy plus the offline backup that was made with the key. Restore `android/key.properties` from the backed-up credentials, point `storeFile` at the restored keystore, and rebuild the signed APK. Do not commit the keystore, credentials, or `key.properties`. Do not put passwords or private key material in this repository.

## Order status

Dashboard changes may only move `pending → confirmed → shipped → delivered`. A dashboard cancel is blocked by the status trigger. Users cancel only through `cancel_order`, and only while the order is pending.

## Roadmap

Implemented now:

- Authentication, catalog browse and search, variant selection
- Minimum-rating filter, rating sort, and product image carousel
- Signed-in cart, cash-on-delivery checkout, order history, pending cancel
- Profile view and edit screens
- Signed-in wishlist hearts and the wishlist screen
- Guest cart and merge on sign-in
- Remaining empty, error, and unknown-route states, catalog pull-to-refresh, accessibility and RTL-safety fixes
- Release HTTPS enforcement, backup exclusion, `1.0.0+1` identity, launcher icons, and fail-closed release signing
- Hosted `boson-dev` schema, catalog seed, product images, confirmation-on Auth, and the app deep link

Out of scope for the current v1 product direction: Arabic UI, shipping iOS, reviews, admin screens, and real card payments.

## Licence

BOSON is proprietary software. All rights reserved.

Viewing and inspection of this public repository are permitted only for personal educational and evaluation purposes. Reuse, redistribution, commercial exploitation, and use of the BOSON name or visual identity require prior written permission.

See [LICENSE](LICENSE).

The bundled fonts remain under the SIL Open Font License. See the `OFL-*.txt` files in `assets/fonts/`. Third-party packages remain under their own licences.
