# BOSON Design Asset Index

Complete inventory of every file in `stitch_boson_organized`.  
Total files: 60 (57 original assets + 3 documentation files).

## 00_brand_assets/

| File | Purpose |
|------|---------|
| `logos/boson_logo_primary_light.svg` | Primary logo — light variant |
| `logos/boson_logo_primary_dark.svg` | Primary logo — dark variant |
| `logos/boson_monogram_light.svg` | Monogram — light variant |
| `logos/boson_monogram_dark.svg` | Monogram — dark variant |
| `logos/boson_android_adaptive_icon.svg` | Android adaptive icon SVG |
| `logo_concepts/logo-concepts.html` | Brand identity logo concepts board |
| `logo_variations/logo-variations.html` | Refined logo variations board |

## 01_design_system/

| File | Purpose |
|------|---------|
| `boson_design_system.md` | Canonical design system (colors, type, spacing, components, screen specs) |
| `boson-design-tokens.json` | Machine-readable design tokens |
| `ui_showcase/design-system-showcase.html` | Full Calm Premium system UI showcase |

## 02_customer_screens/ (18 screens)

Each folder contains a descriptive HTML reference and a matching `screen.png` screenshot.

| Folder | HTML | PNG | Purpose |
|--------|------|-----|---------|
| `01_splash/` | `splash.html` | `screen.png` | Splash / session restore |
| `02_login/` | `login.html` | `screen.png` | Login |
| `03_registration/` | `registration.html` | `screen.png` | Registration |
| `04_email_confirmation/` | `email-confirmation.html` | `screen.png` | Email confirmation |
| `05_password_reset/` | `password-reset.html` | `screen.png` | Password reset request |
| `06_new_password/` | `new-password.html` | `screen.png` | New password entry |
| `07_home/` | `home.html` | `screen.png` | Home feed |
| `08_search/` | `search.html` | `screen.png` | Search |
| `09_category_listing/` | `category-listing.html` | `screen.png` | Category listing |
| `10_product_details/` | `product-details.html` | `screen.png` | Product details |
| `11_cart/` | `cart.html` | `screen.png` | Cart |
| `12_checkout/` | `checkout.html` | `screen.png` | Checkout |
| `13_order_confirmation/` | `order-confirmation.html` | `screen.png` | Order confirmation |
| `14_orders/` | `orders.html` | `screen.png` | Orders list |
| `15_order_details/` | `order-details.html` | `screen.png` | Order details |
| `16_profile/` | `profile.html` | `screen.png` | Profile |
| `17_edit_profile/` | `edit-profile.html` | `screen.png` | Edit profile |
| `18_wishlist/` | `wishlist.html` | `screen.png` | Wishlist |

## 03_state_showcases/ (5 showcases)

| Folder | HTML | PNG | Purpose |
|--------|------|-----|---------|
| `01_product_variants/` | `product-variants.html` | `screen.png` | Product variant state examples |
| `02_feedback_components/` | `feedback-components.html` | `screen.png` | Reusable feedback / state components |
| `03_cart_checkout/` | `cart-checkout.html` | `screen.png` | Cart & checkout state examples |
| `04_auth_account/` | `auth-account.html` | `screen.png` | Auth & account state examples |
| `05_orders_history/` | `orders-history.html` | `screen.png` | Orders & history state showcase |

## source_snapshots/

| File | Purpose |
|------|---------|
| `architecture_b17bbc.md` | Exported architecture snapshot only. **Not** the living source of truth. The Flutter project maintains `architecture.md` separately. |

## Documentation

| File | Purpose |
|------|---------|
| `README.md` | Package overview and navigation guide |
| `ASSET_INDEX.md` | This file |
| `MAPPING.md` | Original Stitch export path → organized destination |

## Explicitly missing (not present in this export)

- Standalone component HTML files referenced in the design system (`components/button.html`, `components/card.html`, `components/badge.html`, `components/chip.html`, `components/input-field.html`, `components/modal.html`, `components/searchbar.html`, `components/skeleton.html`, `components/stepper.html`, `components/bottom-nav.html`).
- Discrete product photography files (images are embedded inside the HTML exports and PNG screenshots).
- Local font files for Red Hat Display, Commissioner, or Reddit Mono (named in the design system; acquire from Google Fonts or official sources). No font acquisition instructions beyond the names are present in the export.
