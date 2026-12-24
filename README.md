# BOSON

BOSON is an Android electronics store for Egypt. Customers can browse phones, tablets, and appliances, create an account, keep a cart, and place a cash-on-delivery order. Prices are shown in Egyptian pounds.

The app is built with Flutter. Supabase provides authentication, the catalog, the signed-in cart, wishlist, and orders. Guests can shop with a cart stored on the device. Local development uses the Supabase CLI and a seeded demo catalog.

This repository is a public source snapshot of a proprietary product, published for inspection and evaluation.

| | |
| --- | --- |
| Version | `1.0.0+1` |
| Package | `io.github.atayea.boson` |
| Launcher name | Boson |
| Platform | Android |

## Languages and platforms

| | |
| --- | --- |
| Platform | Android |
| Languages | English only. [`lib/l10n`](lib/l10n) currently contains `app_en.arb`. |
| Android SDK | `minSdk`, `targetSdk`, and `compileSdk` use the Flutter defaults (`flutter.minSdkVersion`, `flutter.targetSdkVersion`, and `flutter.compileSdkVersion`). [`android/app/build.gradle.kts`](android/app/build.gradle.kts) does not pin numeric SDK versions. |

The `ios/` directory is the unused Flutter template. This project currently targets Android.

## Screenshots

These screenshots come from a debug build against the local demo catalog.

| Home | Search |
| --- | --- |
| ![Home](docs/screenshots/home.png) | ![Search](docs/screenshots/search.png) |

| Product details | Cart |
| --- | --- |
| ![Product details](docs/screenshots/product-details.png) | ![Cart](docs/screenshots/cart.png) |

| Checkout | Orders |
| --- | --- |
| ![Checkout](docs/screenshots/checkout.png) | ![Orders](docs/screenshots/orders.png) |

| Wishlist | Profile |
| --- | --- |
| ![Wishlist](docs/screenshots/wishlist.png) | ![Profile](docs/screenshots/profile.png) |

## Features

Guests can open home, search, category, product, and cart pages, and can add items to the cart. Checkout, orders, profile, and wishlist require an account.

| Area | What the app does |
| --- | --- |
| Authentication | Email and password sign-up, sign-in, and sign-out. Password reset uses a deep link. The session is restored on launch. Local sign-up skips email confirmation. Hosted sign-up requires it. |
| Catalog | Home, category listing, search, filters, sort, paging, and pull-to-refresh. An unknown path shows a recovery screen with a link back home. |
| Product details | Variant selection, price, stock, a rating summary, and a swipeable image carousel. |
| Cart | Quantity changes, stock checks, a navigation badge, and persistence across relaunch. Signing in merges the guest cart into the account cart. |
| Checkout | Server-calculated total, Egyptian phone and address capture, and cash on delivery. An empty cart shows an empty state and keeps Place order disabled. |
| Orders | Confirmation, history, details, and cancel while the order is still pending. A failed cancel keeps the error and offers Retry. |
| Profile | View and edit name, phone, and one delivery address. |
| Wishlist | Hearts on catalog cards, product details, and the wishlist screen. Saved products appear newest first. |

A guest who taps Proceed to checkout is sent to login and returned to checkout after sign-in. A guest who taps a wishlist heart sees a sign-in message and can open login from that message.

Search and category lists can be sorted by newest, price low to high, price high to low, or rating. Filters cover category, price range, in-stock items, and a minimum rating of 3+ or 4+. Catalog and order lists load 8 items at a time. Home, category, and search lists support pull-to-refresh.

## Demo

A local walkthrough uses a debug build against the local HTTP stack. A hosted walkthrough uses a signed release build against hosted `boson-dev`. On hosted, complete confirmation-on signup and the password-reset deep link, and open those email links on the phone.

1. Open the app. The catalog loads without login.
2. Search and filter. Open a product, switch variants, swipe the carousel, and use the rating filter.
3. Add to cart as a guest.
4. Open the cart. Change quantity. Remove a line.
5. Proceed to checkout, sign in, wait for the guest-cart merge, enter phone and address if missing, and place the cash-on-delivery order.
6. Open orders. Cancel the pending order.
7. Edit the profile.
8. Add to the wishlist and open the list.
9. Sign out, add as a guest, sign in, and confirm the merge.

## Requirements

- Flutter 3.47.5
- Dart SDK `^3.13.4`
- Docker, for local Supabase
- Supabase CLI 3.5.0
- An Android emulator, or a USB-connected Android phone

The `ios/` directory is the unused Flutter template. This project currently targets Android.

## Getting started

Start the local backend first:

```sh
supabase start
```

Copy the example config and set `SUPABASE_PUBLISHABLE_KEY` from the `supabase start` output:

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

The example API URL is `http://127.0.0.1:54321`. Debug builds allow that local HTTP address. Release builds require an HTTPS `SUPABASE_URL`.

On a phone, forward the local API port after `supabase start` is running and the phone is authorized. Repeat this after the cable is reconnected or the phone reboots:

```powershell
adb reverse tcp:54321 tcp:54321
```

`config/dart_defines.json` is gitignored. The committed template is [`config/dart_defines.json.example`](config/dart_defines.json.example).

Local Auth allows email sign-up, requires a password of at least 8 characters, and leaves email confirmation off. Password reset uses the deep link `io.github.atayea.boson://login-callback`.

Catalog seed and image-upload notes are in [`supabase/README.md`](supabase/README.md).

## Configuration

The app reads two values from `--dart-define-from-file`:

| Key | Purpose |
| --- | --- |
| `SUPABASE_URL` | Supabase API URL. The example file uses the local stack. Release builds require HTTPS. |
| `SUPABASE_PUBLISHABLE_KEY` | Publishable client key. The example value is empty and is filled in locally. |

A hosted debug or release run uses the hosted HTTPS API URL and the hosted publishable key in a local dart-defines file.

Hosted Auth uses email confirmation, a minimum password length of 8, custom SMTP, and the same deep link. Confirmation and reset messages are opened on the phone so the app can complete sign-in.

A signed release build also needs a local [`android/key.properties`](android/key.properties.example) file. Packaging stops if that file or the keystore is missing.

The main Android manifest requests `INTERNET`, sets `allowBackup="false"`, and excludes app data from backup and device transfer.

## Hosted run

A hosted debug or release run uses the `boson-dev` HTTPS API URL and the hosted publishable key. Those values belong in a local dart-defines file. The app uses the publishable client key.

Hosted Auth uses email confirmation, a minimum password length of 8, custom SMTP, and the deep link `io.github.atayea.boson://login-callback`. Confirmation and reset messages are opened on the phone so the app can complete the sign-in flow.

A signed release build also needs a local [`android/key.properties`](android/key.properties.example) file. Packaging stops if that file or the keystore is missing.

## Architecture

The Flutter app uses a feature-first layout. Each feature has `data`, `domain`, and `presentation` layers.

```mermaid
flowchart LR
  guestCart[On-device guest cart]
  app[Flutter app]
  auth[Supabase Auth]
  db[Postgres]
  storage[Product images]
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
- Dependencies are composed in `bootstrap()`.
- Repositories return `Result<T>` and map backend errors to typed `Failure` values.
- Domain code stays free of Flutter and Supabase types.

The guest cart is stored on the device. Account data is cleared on sign-out, so the next session starts without the previous user's cart, wishlist, profile, or orders. After a successful sign-in, the guest cart is merged into the account cart and then cleared locally. If that local cleanup fails, the app keeps the pending cleanup and offers Retry.

## Backend

Local development uses Supabase Auth, Postgres 15, and Storage. The hosted project uses Postgres 17 with the same migrations.

| Item | Detail |
| --- | --- |
| Migrations | `supabase/migrations/0001_foundation.sql` through `0006_orders.sql` |
| Access control | Row Level Security on user and catalog tables. Cart and order writes go through database functions. |
| Demo catalog | 17 products in Phones, Tablets, and Appliances, with variants and images |
| Product images | Public Storage bucket `product-images` |
| Shipping | Fixed fee of `50.00 EGP` |
| Payments | Cash on delivery |

Seed data lives in `supabase/seed.sql`. Image files live in `supabase/buckets/product-images/`. Customers can cancel an order only while it is pending. Later status changes follow `pending`, `confirmed`, `shipped`, and `delivered`.

The seed images are demo catalog assets. This repository does not record a separate licence or source statement for those files.

## Hosted Supabase

Hosted schema, catalog, and image notes for `boson-dev` are in [`supabase/README.md`](supabase/README.md). Hosted commands use the Supabase CLI `--remote` flag. Catalog SQL is applied when the hosted catalog is empty. Product images are uploaded after the catalog rows exist.

Local Auth confirmation stays off in [`supabase/config.toml`](supabase/config.toml). Hosted Auth uses email confirmation.

## Order status

Customers can cancel an order only while it is pending, and only through the app. The customer app has no admin screens.

Forward status changes follow `pending` → `confirmed` → `shipped` → `delivered`. Those moves are made from the Supabase dashboard. A dashboard cancel is blocked. Cancel happens only while the order is pending.

## Testing

```sh
flutter test
dart format --set-exit-if-changed lib test
flutter analyze
```

Database checks, with the local Supabase stack running:

```sh
supabase test db
bash supabase/tests/concurrency.sh
```

`supabase test db` runs the pgTAP suite. `concurrency.sh` covers overlapping order placement and cancellation.

GitHub Actions runs the Flutter checks and the local database tests on pull requests into `master` and on pushes to `master`.

## Release builds

A local signed release build uses a hosted HTTPS dart-defines file and a local `android/key.properties`:

```sh
flutter build apk --release --dart-define-from-file=config/dart_defines.json
```

Release packaging requires the signing files and uses the release keystore.

GitHub Actions builds a signed release APK for version tags such as `v1.0.0` and for a manual workflow run. See [`.github/workflows/release-apk.yml`](.github/workflows/release-apk.yml). Pull-request and `master` CI run the Flutter and database jobs.

The release signing key and `android/key.properties` stay out of git. The committed template is [`android/key.properties.example`](android/key.properties.example). Required keys are `storePassword`, `keyPassword`, `keyAlias`, and `storeFile`.

## Release signing recovery

The release signing key, credential copy, and `android/key.properties` stay out of git. GitHub Actions secrets hold the CI copy of the signing material.

If the local signing files are missing, restore `android/key.properties` from the backed-up credentials, point `storeFile` at the restored keystore, and rebuild the signed APK. Keep the keystore, credentials, and `key.properties` out of this repository.

## Design

The app uses Material 3 in light mode. The visual system is a calm, minimal electronics storefront: Midnight Navy (`#233A5E`) as the primary colour, a cool canvas (`#F7F8FA`), and hairline borders.

Typography is bundled locally:

- Red Hat Display for headings
- Commissioner for body text
- Reddit Mono for prices and technical values

The in-app brand mark is the `BOSON` wordmark. Launcher artwork lives in [`assets/brand/`](assets/brand/). Android launcher icons are generated from those sources.

## Out of scope for v1

Out of scope for v1.0.0 — see Roadmap.

## Roadmap

These items are planned or coming soon. None of them is available in the current app, and none has a date.

| Item | Status |
| --- | --- |
| iOS app, from the same Flutter codebase | Coming soon, no date |
| Arabic UI and localization | Coming soon, no date. The app is English-only today. |
| Online and card payments | Planned, no date. Cash on delivery is currently the only payment method. |
| Customer reviews | Planned, no date. Product pages currently show a rating summary only. |
| Admin dashboard and screens | Planned, no date |
| Dark mode | Planned, no date. The app currently ships a light theme only. |
| Google Play Store release | Planned, no date. Signed APKs are currently built by [`.github/workflows/release-apk.yml`](.github/workflows/release-apk.yml) on `v*` tags, and `v1.0.0` is tagged. |

## How to get the app

There is no GitHub Release and no Google Play Store listing yet. A signed APK is produced by the Release APK workflow on `v*` tags, and `v1.0.0` is tagged. See [`.github/workflows/release-apk.yml`](.github/workflows/release-apk.yml).

## Privacy

Sign-up, sign-in, and checkout store the account email and order contact and address details in Supabase. No formal privacy policy is published yet.

## Contact

Questions and reports can go to [GitHub Issues](https://github.com/a-tayea/boson/issues).

## Licence

BOSON is proprietary software. All rights reserved.

Viewing and inspection of this public repository are permitted for personal educational and evaluation purposes. Reuse, redistribution, commercial exploitation, and use of the BOSON name or visual identity require prior written permission.

See [LICENSE](LICENSE).

The bundled fonts remain under the SIL Open Font License. See the `OFL-*.txt` files in `assets/fonts/`. Third-party packages remain under their own licences.
