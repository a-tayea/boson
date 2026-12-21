# BOSON

BOSON is an Android electronics store for the Egyptian market. Customers browse phones, tablets, and appliances, sign in, keep a cart, and place a cash-on-delivery order. Prices are shown in Egyptian pounds.

The client is Flutter. Authentication, catalog data, the signed-in cart, wishlist, and orders are served by Supabase. Guests keep a local cart on the device. Local development uses the Supabase CLI and a seeded demo catalog.

## Status

BOSON is in active development. The current package version is `0.1.0+1`.

The app runs against a local Supabase stack. Hosted project setup is not part of the current repository workflow. This repository is a public source snapshot of a proprietary product. It is not a production store and it is not commercially available.

## Implemented features

| Area | Current behaviour |
| --- | --- |
| Authentication | Email and password sign-up, sign-in, and sign-out. Password reset with a deep link. Session restore on launch. |
| Catalog | Home, category listing, search, filters, sort, and paging. Guests can browse. |
| Product details | Variant selection, price, stock, seeded rating summary, and a swipeable image carousel. |
| Cart | Guest cart on the device, with quantity changes, stock checks, a navigation badge, and persistence across relaunch. Sign-in merges that cart into the remote cart. A retry uses `GREATEST` and does not double quantities. The signed-in cart keeps the same quantity, stock, and badge behaviour. |
| Checkout | Server-calculated total, Egyptian phone and address capture, cash on delivery. |
| Orders | Confirmation, history, details, and cancel while the order is pending. |
| Profile | View and edit name, phone, and one delivery address. |
| Wishlist | Signed-in hearts on catalog cards, product details, and the wishlist screen. Add and remove saved products. The list is newest-saved first. Each card opens the product with View product. |

Guests can open home, search, category, product, and cart pages, and can add to cart. Checkout, orders, profile, and wishlist require sign-in. A guest who taps Proceed to checkout is sent to login and returned to checkout after sign-in, which waits for the cart merge. A guest who taps a wishlist heart sees Sign in to save favorites and can open login from that message.

Search and category lists support newest, price low to high, price high to low, and rating. Filters cover category, price range, in-stock, and minimum rating 3+ or 4+. Home has neither filter nor sort controls. Catalog and order lists page in groups of 8.

## Architecture

The Flutter app uses a feature-first layout. Each feature has `data`, `domain`, and `presentation` layers.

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

## Design

The app uses Material 3 in light mode only. The visual system is a calm, minimal electronics storefront: Midnight Navy (`#233A5E`) as the primary colour, a cool canvas (`#F7F8FA`), and hairline borders.

Typography is bundled locally:

- Red Hat Display for headings
- Commissioner for body text
- Reddit Mono for prices and technical values

The public repository does not currently include a separate logo image under `assets/`. The in-app brand mark is the `BOSON` wordmark. Launcher icons come from the Android and iOS project resources.

## Backend

Local development uses Supabase Auth, Postgres 15, and Storage.

| Item | Detail |
| --- | --- |
| Migrations | `supabase/migrations/0001_foundation.sql` through `0006_orders.sql` |
| Access control | Row Level Security on user and catalog tables. Cart and order writes go through database functions. Guests never call cart RPCs. `merge_guest_cart` is authenticated-only. Wishlist reads and writes are own-row `wishlist_items` SELECT, INSERT, and DELETE. |
| Demo catalog | 17 products in Phones, Tablets, and Appliances, with variants and images |
| Product images | Public Storage bucket `product-images` |
| Shipping | Fixed fee of `50.00 EGP`, stored as 5000 piasters |
| Payments | Cash on delivery only |

Seed data lives in `supabase/seed.sql`. Image files live in `supabase/buckets/product-images/`. Reset and image-upload notes are in [supabase/README.md](supabase/README.md). The seed images are demo catalog assets; this repository does not record a separate licence or source statement for those files.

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

The example URL is `http://127.0.0.1:54321`. Cleartext for that HTTP URL is allowed in debug builds only.

On a phone, after `supabase start` is healthy and the phone is authorized, and again after the cable is replugged or the phone reboots:

```powershell
adb reverse tcp:54321 tcp:54321
```

## Configuration

The app reads two values from `--dart-define-from-file`:

| Key | Purpose |
| --- | --- |
| `SUPABASE_URL` | Supabase API URL. The example uses the local stack. |
| `SUPABASE_PUBLISHABLE_KEY` | Publishable client key. The example value is empty and must be filled in locally. |

`config/dart_defines.json` is gitignored. Do not commit local keys. The committed template is [config/dart_defines.json.example](config/dart_defines.json.example).

Local Auth settings include email sign-up, a minimum password length of 8, and email confirmation disabled. Password reset uses the deep link `io.github.atayea.boson://login-callback`.

## Local Supabase

The Supabase CLI is pinned to 3.5.0. CI installs that exact version and talks only to the local stack.

```sh
supabase start
supabase test db
bash supabase/tests/concurrency.sh
supabase stop
```

These commands use the local database. The concurrency script needs that stack running. `--remote` is the v3 flag for a hosted project. Hosted setup comes in a later milestone.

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

Planned, not implemented in the current UI:

- Hosted Supabase setup

Out of scope for the current v1 product direction: Arabic UI, shipping iOS, reviews, admin screens, and real card payments.

## Licence

BOSON is proprietary software. All rights reserved.

Viewing and inspection of this public repository are permitted only for personal educational and evaluation purposes. Reuse, redistribution, commercial exploitation, and use of the BOSON name or visual identity require prior written permission.

See [LICENSE](LICENSE).

The bundled fonts remain under the SIL Open Font License. See the `OFL-*.txt` files in `assets/fonts/`. Third-party packages remain under their own licences.
