---
name: "BOSON — Calm Premium"
description: "Material 3 design system for BOSON, a calm, minimal, and trustworthy Android electronics e-commerce application."
---

---
name: "BOSON — Calm Premium"
description: "Material 3 design system for BOSON, a calm, minimal, and trustworthy Android electronics e-commerce application."
---

# Developer Notes (Implementation Handoff)

This DESIGN.md is the developer-facing design system. Behavior contracts live in the Flutter project's `architecture.md` and `database.md`. The original Stitch document is preserved as `boson_design_system.md`. HTML, PNG, and SVG files are unchanged exports. Where a prototype disagrees with this file, implement this file.

## Architecture alignments and corrections

- **Password recovery**: After a successful password update the user is Authenticated and Home opens. Leaving `/reset/new`, including Back, signs the user out. Do not implement the new-password HTML success panel that says “You can now sign in” and links to Login.
- **Password minimum length**: 8 characters on registration and on the new-password screen. Supabase `minimum_password_length` is 8. No required character classes.
- **V1 theme**: Design tokens include a dark palette. **V1 is light mode only** (Material 3 light theme). Dark-mode tokens are reserved for future use. Do not implement dark mode in V1.
- **Product images**: For isolated electronics product photography, use `BoxFit.contain` so devices are not cropped. Use `BoxFit.cover` only for a future lifestyle or promotional background. V1 has none. Catalog images come from the Supabase Storage bucket `product-images`. Photos embedded in the HTML are placeholders. Do not extract them.
- **Icons and fonts**: Bundle Red Hat Display 600, Commissioner 400/500/600, and Reddit Mono 500/600 locally with their OFL texts. Do not add `google_fonts`. Use Flutter's built-in Material Icons. Do not add a Material Symbols package. Prototype class names such as `material-symbols-outlined` are not the implementation.
- **Components**: Standalone component HTML files (`components/*.html`) referenced in the original design system were **not delivered**. Reusable components are fully specified in this DESIGN.md. Visual references are the actual screen HTML files under `../02_customer_screens/` and state showcase HTML files under `../03_state_showcases/`.

### Prototype labels and interactions that must not be implemented

The exports stay unchanged. Implement the corrections below instead.

- `06_new_password/new-password.html` success state returns the user to sign in. Success enters the signed-in app.
- `12_checkout/checkout.html` and `17_edit_profile/edit-profile.html` use one address box and an 11-digit mobile check. Use separate address line, city, and optional area, and the canonical `+20` phone rule in `database.md`.
- `17_edit_profile/edit-profile.html` requires a full name and blocks save until phone and address pass. Name is optional. Edit profile allows a partial save. Checkout requires phone, address line, and city.
- `08_search/search.html` labels the sheet button **Reset**. The label is **Clear filters**. It does not clear the search query and it does not change the sort.
- `18_wishlist/wishlist.html` uses **Add to cart** on the card. The label is **View product**, and it opens `/product/:id` without choosing a variant.
- `04_auth_account/auth-account.html` shows `#BSN-4071`, and `02_feedback_components/feedback-components.html` shows `#BSN-4092`. The display form is `BOS-` plus the unpadded `order_number`.
- `13_order_confirmation/order-confirmation.html` shows `#{{order_id}}`. Show `BOS-` plus `order_number`. The route parameter remains the order uuid.
- Product-card markup that uses `object-cover` is not the fit rule. Use `BoxFit.contain`.

## Fonts

- **Red Hat Display** (headings), **Commissioner** (UI body), **Reddit Mono** (technical / pricing). All are SIL Open Font License 1.1.
- Official sources: 
  - Red Hat Display: https://github.com/RedHatOfficial/RedHatFont
  - Commissioner: https://github.com/kosbarts/Commissioner
  - Reddit Mono: https://github.com/reddit/redditsans
- Also available as downloadable files from Google Fonts. The app bundles the files below. Do not depend on the `google_fonts` package. License files are in `../fonts_reference/`.
- Recommended Flutter `assets/fonts/` structure (weights used in design: Red Hat Display 600; Commissioner 400/500/600; Reddit Mono 500/600):
  ```
  assets/fonts/
  ├── RedHatDisplay-SemiBold.ttf
  ├── Commissioner-Regular.ttf
  ├── Commissioner-Medium.ttf
  ├── Commissioner-SemiBold.ttf
  ├── RedditMono-Medium.ttf
  └── RedditMono-SemiBold.ttf
  ```
- Include the corresponding OFL.txt files alongside when bundling.

---



## Overview

**BOSON** is a minimal, sophisticated electronics e-commerce application for Android smartphones. The brand draws subtle inspiration from the Higgs Boson—the fundamental particle that gives matter mass and stability—translated into quiet precision, balanced geometry, and effortless clarity rather than sci-fi tropes or visual noise.

- **Brand Personality:** Modern, calm, premium, trustworthy.
- **Design Style:** Material 3 Minimalism with tonal surface layering, generous whitespace, hairline borders, and strict `48px` (`48dp`) minimum touch targets.
- **Recommended Logo Direction — Concept 1 ("Boson Resonance"):** A clean geometric `B` formed by a vertical stem and two concentric orbital arcs, anchored by a single Muted Teal (`#4F8A8B`) particle dot at the focal node. It feels engineered, timeless, and legible at any size from an Android launcher icon to a checkout header.

## Colors

The **Calm Premium** palette anchors trust in **Midnight Navy** (`#233A5E`) and introduces quiet technical distinction with **Muted Teal** (`#4F8A8B`). Content rests on crisp **Pure White** (`#FFFFFF`) cards over a cool **Alabaster Canvas** (`#F7F8FA`), separated by subtle `#E5EAF0` hairline borders.

- **Primary (`#233A5E`):** Primary CTAs, active navigation indicators, selected states, and brand headers.
- **Secondary (`#4F8A8B`):** Muted Teal accents, selected filter highlights, verified specs, and the focal particle in the BOSON mark.
- **Semantic Status:** High-contrast, accessible tones for stock availability, order tracking, warranty alerts, and form validation—always paired with icons or labels, never color alone.

```yaml
colors:
  midnight-navy: "#233A5E"
  muted-teal: "#4F8A8B"
  canvas-bg: "#F7F8FA"
  pure-surface: "#FFFFFF"
  ink-primary: "#1C2633"
  ink-secondary: "#758191"
  hairline-border: "#E5EAF0"
  light:
    primary: "#233A5E"
    on-primary: "#FFFFFF"
    primary-container: "#D6E3FF"
    on-primary-container: "#001B3D"
    secondary: "#2A6768"
    on-secondary: "#FFFFFF"
    secondary-container: "#B1EDEE"
    on-secondary-container: "#002020"
    surface: "#FFFFFF"
    surface-dim: "#F7F8FA"
    surface-container-lowest: "#FFFFFF"
    surface-container-low: "#F7F8FA"
    surface-container: "#EFF0F9"
    surface-container-high: "#E5EAF0"
    on-surface: "#1C2633"
    on-surface-variant: "#545F6E"
    outline: "#758191"
    outline-variant: "#E5EAF0"
    inverse-surface: "#1C2633"
    inverse-on-surface: "#F7F8FA"
    scrim: "#000000"
    success: "#15803D"
    on-success: "#FFFFFF"
    success-container: "#DCFCE7"
    on-success-container: "#052E16"
    warning: "#B45309"
    on-warning: "#FFFFFF"
    warning-container: "#FEF3C7"
    on-warning-container: "#451A03"
    error: "#B91C1C"
    on-error: "#FFFFFF"
    error-container: "#FEE2E2"
    on-error-container: "#450A0A"
    info: "#1D4ED8"
    on-info: "#FFFFFF"
    info-container: "#DBEAFE"
    on-info-container: "#1E3A8A"
  dark:
    primary: "#B1C7F3"
    on-primary: "#001B3D"
    primary-container: "#31476C"
    on-primary-container: "#D6E3FF"
    secondary: "#7AB5B6"
    on-secondary: "#002020"
    secondary-container: "#074F50"
    on-secondary-container: "#B1EDEE"
    surface: "#101C29"
    surface-dim: "#0B141E"
    surface-container-lowest: "#0B141E"
    surface-container-low: "#18222F"
    surface-container: "#26313F"
    surface-container-high: "#3C4856"
    on-surface: "#F7F8FA"
    on-surface-variant: "#BBC7D9"
    outline: "#8692A2"
    outline-variant: "#3C4856"
    inverse-surface: "#F7F8FA"
    inverse-on-surface: "#1C2633"
    scrim: "#000000"
    success: "#79DB8D"
    on-success: "#00210A"
    success-container: "#005323"
    on-success-container: "#C5FFCA"
    warning: "#FFB68E"
    on-warning: "#331200"
    warning-container: "#763300"
    on-warning-container: "#FFDBCA"
    error: "#FFB4AB"
    on-error: "#410002"
    error-container: "#93000B"
    on-error-container: "#FFDAD6"
    info: "#B7C4FF"
    on-info: "#001551"
    info-container: "#0039B5"
    on-info-container: "#DCE1FF"
```

## Typography

BOSON pairs **Red Hat Display** for geometric, authoritative headings with **Commissioner** for crisp, highly legible Android UI copy and **Reddit Mono** for technical specifications, model numbers, and tabular pricing.

- **Scale & Ratio:** Structured around Material 3 type roles with tight tracking on display/headline levels and comfortable `1.45–1.5x` line height on body copy.
- **Accessibility:** Minimum functional label size is `11px` (`label-sm` for bottom nav labels); primary body copy uses `14px`–`16px` with `on-surface` (`#1C2633`) or `on-surface-variant` (`#545F6E`) to exceed 4.5:1 WCAG AA contrast.

```yaml
typography:
  display-lg:
    fontFamily: "Red Hat Display"
    fontSize: 36px
    fontWeight: 600
    lineHeight: 44px
    letterSpacing: -0.5px
  display-lg-mobile:
    fontFamily: "Red Hat Display"
    fontSize: 30px
    fontWeight: 600
    lineHeight: 38px
    letterSpacing: -0.25px
  headline-lg:
    fontFamily: "Red Hat Display"
    fontSize: 28px
    fontWeight: 600
    lineHeight: 36px
    letterSpacing: -0.2px
  headline-md:
    fontFamily: "Red Hat Display"
    fontSize: 24px
    fontWeight: 600
    lineHeight: 32px
    letterSpacing: -0.15px
  headline-sm:
    fontFamily: "Red Hat Display"
    fontSize: 20px
    fontWeight: 600
    lineHeight: 28px
    letterSpacing: 0px
  title-lg:
    fontFamily: "Commissioner"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: 0px
  title-md:
    fontFamily: "Commissioner"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 22px
    letterSpacing: 0.1px
  title-sm:
    fontFamily: "Commissioner"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0.1px
  body-lg:
    fontFamily: "Commissioner"
    fontSize: 16px
    fontWeight: 400
    lineHeight: 24px
    letterSpacing: 0.15px
  body-md:
    fontFamily: "Commissioner"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0.2px
  body-sm:
    fontFamily: "Commissioner"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 18px
    letterSpacing: 0.25px
  label-lg:
    fontFamily: "Commissioner"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0.1px
  label-md:
    fontFamily: "Commissioner"
    fontSize: 12px
    fontWeight: 600
    lineHeight: 16px
    letterSpacing: 0.3px
  label-sm:
    fontFamily: "Commissioner"
    fontSize: 11px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0.4px
  mono-md:
    fontFamily: "Reddit Mono"
    fontSize: 14px
    fontWeight: 500
    lineHeight: 20px
    letterSpacing: 0px
  mono-sm:
    fontFamily: "Reddit Mono"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0.2px
  caption:
    fontFamily: "Commissioner"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 16px
    letterSpacing: 0.3px
  price-lg:
    fontFamily: "Reddit Mono"
    fontSize: 24px
    fontWeight: 600
    lineHeight: 30px
    letterSpacing: -0.25px
  price-md:
    fontFamily: "Reddit Mono"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 22px
    letterSpacing: 0px
  price-sm:
    fontFamily: "Reddit Mono"
    fontSize: 14px
    fontWeight: 500
    lineHeight: 20px
    letterSpacing: 0px
```

## Layout & Spacing

Designed for Android smartphones (`390dp`–`412dp` standard viewport) using a **4-column fluid grid** with `16px` (`16dp`) horizontal page margins and `12px`–`16px` gutters.

- **Base Rhythm:** Strict `4px` (`4dp`) micro-step and `8px` (`8dp`) primary scale.
- **Touch Targets:** Every interactive control (buttons, chips, list rows, icon actions, bottom nav items) maintains a minimum `48px` (`48dp`) touch target height/width, even when the visible pill or icon is smaller.
- **Generous Whitespace:** Product cards use `12px`–`16px` internal padding and `24px` vertical spacing between major sections so technical specifications remain scannable.

```yaml
spacing:
  xs: 4px
  sm: 8px
  md: 12px
  lg: 16px
  xl: 24px
  2xl: 32px
  section: 40px
  touch-target: 48px
  page-margin: 16px
```

## Elevation & Depth

BOSON uses **tonal surface layering** and **low-contrast hairline borders** instead of heavy drop shadows:

- **Level 0 (Canvas):** `#F7F8FA` (`surface-dim`) forms the calm resting ground behind scrollable feeds.
- **Level 1 (Cards & Inputs):** `#FFFFFF` (`surface`) with a crisp `1px` `#E5EAF0` (`outline-variant`) border. No shadow at rest.
- **Level 2 (Interactive / Tonal Containers):** `#EFF0F9` (`surface-container`) for search bars, inactive chips, and specification callouts.
- **Level 3 (Navigation & Floating Chrome):** Bottom navigation bar and sticky checkout bars use `#FFFFFF` with a `1px` top border (`#E5EAF0`) and a subtle upward ambient shadow (`0 -4px 16px rgba(28, 38, 51, 0.04)`).
- **Level 4 (Dialogs & Bottom Sheets):** `#FFFFFF` with `0 12px 32px rgba(28, 38, 51, 0.12)` over a `32%` `#000000` scrim.

## Shapes

Corner radii follow Material 3's approachable-yet-engineered geometry:

- **Inputs & Text Fields:** `12px` (`md`) for balanced clarity.
- **Product Cards & Dialogs:** `16px` (`lg`) to frame hardware photography cleanly.
- **Bottom Sheets:** `28px` (`sheet`) top corners only, anchored flush to the bottom edge.
- **Buttons, Chips, Search Bars & Status Pills:** `9999px` (`full`) pill geometry for immediate tactile recognition.

```yaml
rounded:
  xs: 4px
  sm: 8px
  DEFAULT: 12px
  md: 12px
  lg: 16px
  xl: 24px
  sheet: 28px
  full: 9999px
```

## Motion & Micro-interaction

Motion is crisp, purposeful, and restrained—mirroring precision hardware. State transitions land within `100ms–150ms`, while sheets and dialogs decelerate smoothly into place. No decorative loops or bounce effects. Honour `prefers-reduced-motion` by reducing transitions to instant opacity crossfades.

```yaml
motion:
  state-change:
    duration: 100ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  chip-select:
    duration: 150ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-enter:
    duration: 250ms
    delay: 0ms
    timingFunction: cubic-bezier(0.05, 0.7, 0.1, 1)
  surface-exit:
    duration: 150ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 0.8, 0.15)
  sheet-expand:
    duration: 300ms
    delay: 0ms
    timingFunction: cubic-bezier(0.05, 0.7, 0.1, 1)
```

## Voice & Content Strategy

- **Tone:** Calm, precise, helpful, and objective. Avoid hype ("INSANE DEAL!", "NEXT-GEN BEAST") and sci-fi jargon.
- **Capitalisation & Copy:** Sentence case across all headings, buttons, chips, and navigation labels (e.g., *"Add to cart"*, *"In stock"*, *"Only 3 left"*, *"Out of stock"*, *"No ratings yet"*).
- **Market & Currency (Egypt v1):** Electronics retail focused on **phones, tablets, and appliances** in Egypt. Format all prices in **EGP** via a single `core/utils` money formatter using `Reddit Mono` (`tabular-nums`). Checkout supports **Cash on Delivery (COD)** in v1.
- **Action Labels:** Specific verb-noun phrases (*"Add to cart"*, *"Place order"*, *"Clear filters"*, *"View product"*, *"Cancel order"*) rather than generic *"OK"* or *"Submit"*.
- **Clear filters** clears category, price range, and availability. It preserves the search query and the current sort. From milestone 8 it also clears the minimum-rating filter. The search HTML button says **Reset**. Implement **Clear filters**.
- **Error & Empty States:** State what happened plainly and offer one clear recovery action (*"Couldn't sync your cart. Retry."* or *"Sign in to save favorites"*).

## Logo Usage Guidelines

- **Approved Mark:** **Concept 01 — Boson Resonance** (Refinement B: calibrated 45/55 upper-to-lower bowl ratio, `3.2px` uniform stroke on `44x44` viewBox, Muted Teal `#4F8A8B` particle centered in the upper chamber, paired with **Red Hat Display** SemiBold uppercase wordmark at `+0.06em` tracking).
- **Clear Space:** Maintain a minimum clear zone equal to the width of the `B` vertical stem (`0.25x` symbol height) on all four sides.
- **Minimum Sizes:** Standalone symbol must not render below `24dp` (`24px`). Primary horizontal lockup must not render below `24dp` symbol height.
- **Color Modes:**
  - *Light surfaces (`#FFFFFF`, `#F7F8FA`):* Midnight Navy (`#233A5E`) monogram + Muted Teal (`#4F8A8B`) particle.
  - *Dark surfaces (`#233A5E`, `#101C29`):* Pure White (`#FFFFFF`) monogram + Light Teal (`#7AB5B6`) particle.
  - *Monochrome:* Single-ink `#1C2633` on light or `#FFFFFF` on dark when color printing/embossing is unavailable.
- **Android Adaptive Launcher Icon:** `108dp x 108dp` full bleed Midnight Navy (`#233A5E`) background layer with the white/teal monogram centered inside the `66dp` (`61%`) safe-zone circle so OEM masks (circle, squircle, rounded square) never clip the geometry.

## Interaction States & Flutter Material 3 Rules

- **Interaction States:**
  - *Default:* Resting surface (`#FFFFFF` or `#EFF0F9` container) with `1px` `#E5EAF0` border.
  - *Selected:* `2px` `#233A5E` border or `#D6E3FF` (`primary-container`) / `#B1EDEE` (`secondary-container`) tonal fill with leading checkmark.
  - *Pressed:* `98%` scale + `Material` ink ripple (`#233A5E` at `12%` opacity) landing within `100ms`.
  - *Disabled:* `38%`–`40%` opacity or `#E5EAF0` surface with `#758191` label; keep out-of-stock variant chips and bound-disabled (`1–10`) stepper buttons visible, never hidden.
  - *Loading:* Use `skeletonizer` shape-matched placeholders across grids, product details, cart, order lists, and load-more footers; reserve inline spinners exclusively for buttons.
  - *Error:* `2px` `#B91C1C` border + `#B91C1C` icon and `role="alert"` helper text.
- **Architecture & Flutter Material 3 Alignment:**
  - **Light Mode v1:** Android API 24+ (Flutter 3.47.5 `flutter.minSdkVersion`; do not hardcode 24), Material 3 light theme (`useMaterial3: true`), `MaterialTapTargetSize.padded` (`48dp` minimum hit area on all interactive controls). Icons are Flutter Material Icons.
  - **Navigation (`StatefulShellRoute`):** Exactly **5** bottom navigation destinations: **Home**, **Search**, **Cart**, **Orders**, **Profile** (no 6th tab; Wishlist `/wishlist` is entered from Profile).
  - **RTL-Safe from Day One:** Always use `EdgeInsetsDirectional` and `AlignmentDirectional`—no hardcoded `left`/`right` spacing or alignment.
  - **Product Variants & Ratings:** Two variant axes max (`color`, `storage_or_size`) rendered as **text chips** (no color hex swatches). Rating indicators show `rating_avg` + `rating_count` or *"No ratings yet"* when `0`; reviews/review-writing are out of v1.
  - **Cart & Order States:** Quantity stepper capped at `min(stock, 10)`; unavailable/deactivated cart lines render *"Unavailable"* with a remove action. Order status pills cover `pending`, `confirmed`, `shipped`, `delivered`, and `cancelled`. The customer-facing order label is `BOS-` plus the unpadded `order_number`.
  - **Theme Tokens:** Map `light:` tokens to `ColorScheme.light(...)`, register `success`, `warning`, and `info` via `ThemeExtension<BosonStatusColors>`, and apply `FontFeature.tabularFigures()` to `Reddit Mono` (`price-*`, `mono-*`).

## Components

Component implementations live as individual HTML sticker sheet files in
`DESIGN.md` component specifications. Standalone component HTML sticker sheets were not delivered in the Stitch export. Reusable components are fully specified in this document. Reference the actual screen HTML files under `../02_customer_screens/` and state showcase HTML files under `../03_state_showcases/` for visual examples.
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Badge, Stock & Rating** → `DESIGN.md (component specifications; standalone HTML not delivered)` — `badge-success`, `badge-warning`, `badge-error`, `badge-info`, `rating-compact`, `rating-stars`, `badge-numeric`, `badge-dot`
- **Bottom Nav** → `DESIGN.md (component specifications; standalone HTML not delivered)` — `bottom-nav-default`
- **Button** → `DESIGN.md (component specifications; standalone HTML not delivered)` — `button-primary`, `button-primary-pressed`, `button-primary-loading`, `button-primary-disabled`, `button-secondary`, `button-secondary-selected`, `button-secondary-disabled`, `button-icon`, `button-with-icon`
- **Card** → `DESIGN.md (component specifications; standalone HTML not delivered)` — `card-elevated`, `card-selected`, `card-action`, `card-interactive`, `card-interactive-2`
- **Chip** → `DESIGN.md (component specifications; standalone HTML not delivered)` — `chip-action`, `chip-category-selected`, `chip-category-disabled`, `chip-filter`, `chip-filter-selected`, `chip-input`, `chip-with-icon`
- **Input Field** → `DESIGN.md (component specifications; standalone HTML not delivered)` — `input-field-text`, `input-field-error`, `input-field-disabled`, `input-field-icon`
- **Modal & Bottom Sheet** → `DESIGN.md (component specifications; standalone HTML not delivered)` — `modal-standard`, `modal-drawer`
- **Searchbar** → `DESIGN.md (component specifications; standalone HTML not delivered)` — `searchbar-standard`, `searchbar-loading`, `searchbar-with-suggestions`
- **Skeleton** → `DESIGN.md (component specifications; standalone HTML not delivered)` — `skeleton-text`, `skeleton-card`
- **Stepper (Quantity Selector)** → `DESIGN.md (component specifications; standalone HTML not delivered)` — `stepper-standard`, `stepper-min-bound`, `stepper-invalid`

---

## Component Specifications (Dimensions & States)

All interactive controls enforce a `48dp` (`48px`) minimum touch target (`touch-target: 48px`). Dimensions below reflect approved values from DESIGN.md specifications and the actual screen/showcase HTML files.

1. **Buttons (DESIGN.md component specifications (standalone HTML not delivered))**
   - **Primary (`button-primary`):** `min-height: 48px`, `border-radius: 9999px` (`full`), `padding: 0 24px`, fill `#233A5E` (`light.primary`), text `#FFFFFF` (`label-lg`, `14px` SemiBold).
     - *Pressed:* `scale(0.98)` + ink ripple (`#233A5E` at `12%`).
     - *Loading:* inline `18px` spinner (`progress_activity`) inside button; label remains visible.
     - *Disabled:* `38%–40%` opacity or `#E5EAF0` surface with `#758191` label.
   - **Secondary Outlined (`button-secondary`):** `min-height: 48px`, `border-radius: 9999px`, `1px solid #758191` (`light.outline`), text `#233A5E` (`label-lg`).
   - **Destructive Outlined:** `min-height: 48px`, `border-radius: 9999px`, `1px solid #758191`, text `#B91C1C` (`light.error`), hover tint `#FEE2E2` at `30%`.
   - **Icon Button (`button-icon`):** `48px × 48px` hit area, `9999px` radius, `20px–22px` Material Icon.

2. **Text Fields (DESIGN.md component specifications (standalone HTML not delivered))**
   - **Dimensions:** `min-height: 48px`, `border-radius: 12px` (`md`), `padding: 0 12px` (or `pr-12` when trailing icon present), `1px solid #758191` (`light.outline`), background `#FFFFFF`.
   - **Label:** `label-md` (`12px` SemiBold) above input with `4px` (`xs`) gap.
   - **States:** Focus `border-color: #233A5E`; Error `2px solid #B91C1C` + `#B91C1C` caption (`12px`) below; Disabled `#E5EAF0` surface with `#758191` text.

3. **Product Cards (DESIGN.md component specifications (standalone HTML not delivered))**
   - **Dimensions:** `border-radius: 16px` (`lg`), `1px solid #E5EAF0` (`outline-variant`), `#FFFFFF` surface, `12px–16px` internal padding.
   - **Media:** `aspect-[4/3]` or `aspect-square` container on `#F7F8FA` (`surface-dim`) with `BoxFit.contain` product photo and top-right `48px` hit-area Wishlist heart button.
   - **Content:** Product title (`title-sm`, `14px` SemiBold), rating row (`rating-compact` or *"No ratings yet"*), stock badge, and price in `Reddit Mono` (`price-md` / `price-sm`, `tabular-nums`, `EGP` prefix).

4. **Search Bars (DESIGN.md component specifications (standalone HTML not delivered))**
   - **Dimensions:** `min-height: 48px`, `border-radius: 9999px` (`full`), `#EFF0F9` (`surface-container`) or `#FFFFFF` with `1px solid #E5EAF0`.
   - **States:** Standard (leading `search` icon + placeholder), Loading (trailing `18px` spinner), With Suggestions (dropdown/list card below with recent or matching queries).

5. **Filter & Variant Chips (DESIGN.md component specifications (standalone HTML not delivered))**
   - **Dimensions:** `min-height: 36px–40px` visual pill inside `48px` touch row, `border-radius: 9999px` (`full`), `padding: 6px 14px`.
   - **States:** Default (`#EFF0F9` or `#FFFFFF` + `1px #E5EAF0`), Selected (`2px #233A5E` border or `#D6E3FF` / `#B1EDEE` fill with leading checkmark), Disabled (`40%` opacity, visible for out-of-stock/unavailable variants, never hidden).

6. **Quantity Selectors / Stepper (DESIGN.md component specifications (standalone HTML not delivered))**
   - **Dimensions:** `min-height: 48px`, `border-radius: 9999px`, `1px solid #E5EAF0`, `#FFFFFF` surface, `36px × 36px` `−` and `+` buttons flanking centered `Reddit Mono` (`mono-sm`) count.
   - **Rules:** Hard-capped at `1` minimum and `min(stock, 10)` maximum. Bound-disabled buttons stay visible at `40%` opacity.

7. **Rating Indicators (DESIGN.md component specifications (standalone HTML not delivered))**
   - **Compact (`rating-compact`):** Filled `16px` star (`#B45309` / `#233A5E`) + `rating_avg` (`mono-sm`) + `(rating_count)` in `caption`. When `rating_count == 0`, renders *"No ratings yet"*. (No review-writing UI in V1.)

8. **Stock & Order Status Badges (DESIGN.md component specifications (standalone HTML not delivered))**
   - **Dimensions:** `border-radius: 9999px`, `padding: 4px 8px` (`py-xs px-sm`), `label-sm` (`11px` Medium).
   - **Stock Tones:** *In stock* (`#DCFCE7` / `#052E16`), *Only N left* (`#FEF3C7` / `#451A03`), *Out of stock* / *Unavailable* (`#FEE2E2` / `#450A0A`).
   - **Order Status Tones (exact 5):** `Pending` (`warning-container`), `Confirmed` (`secondary-container`), `Shipped` (`primary-container`), `Delivered` (`success-container`), `Cancelled` (`error-container`).

9. **Bottom Navigation (DESIGN.md component specifications (standalone HTML not delivered))**
   - **Dimensions:** Fixed `64px–72px` height (`py-sm px-xs`), `grid-cols-5`, `#FFFFFF` surface with `1px` top border `#E5EAF0`.
   - **Destinations (exact 5):** **Home**, **Search**, **Cart** (with numeric badge), **Orders**, **Profile**.
   - **Active State:** `56px × 32px` (`w-14 h-8`) pill indicator in `#D6E3FF` (`primary-container`) with `#001B3D` icon and `#233A5E` `label-sm` text.

10. **Snackbars (`../03_state_showcases/02_feedback_components/feedback-components.html`)**
    - **Dimensions:** `border-radius: 12px` (`md`), `#1C2633` (`inverse-surface`) fill, `#F7F8FA` (`inverse-on-surface`) `body-md` text, optional `#7AB5B6` action button (e.g., *"Sign in"* for guest wishlist tap).

11. **Error Banners (`../03_state_showcases/02_feedback_components/feedback-components.html`, `../03_state_showcases/03_cart_checkout/cart-checkout.html`)**
    - **Dimensions:** `border-radius: 12px` (`md`), `#FEE2E2` (`error-container`) fill, `#450A0A` text, leading `error` icon (`#B91C1C`), and pill **Retry** action button.

12. **Dialogs (DESIGN.md component specifications (standalone HTML not delivered))**
    - **Dimensions:** `max-width: 384px` (`max-w-sm`), `border-radius: 24px` (`xl`), `padding: 24px` (`xl`), `#FFFFFF` surface over `32%–35%` `#000000` scrim, `0 12px 32px rgba(28, 38, 51, 0.12)` shadow. Used for Pending-order cancellation confirmation.

13. **Bottom Sheets (DESIGN.md component specifications (standalone HTML not delivered), `../02_customer_screens/08_search/search.html`)**
    - **Dimensions:** `border-radius: 28px 28px 0 0` (`rounded-t-sheet`), `#FFFFFF` surface over `32%` scrim, `32px × 4px` drag handle, sticky footer with **Clear filters** and **Apply**. **Clear filters** clears category, price range, and availability, and from milestone 8 the minimum-rating filter. It does not clear the search query and it does not change the sort. The search HTML says **Reset**.

14. **Skeleton Loaders (DESIGN.md component specifications (standalone HTML not delivered))**
    - **Pattern:** Shape-matched `#EFF0F9` / `#E5EAF0` blocks with pulse animation (`skeletonizer` in Flutter). Applied to product grids, product details, cart, order lists, and load-more footers.

15. **Empty States**
    - **Pattern:** Centered card or full-height container with `48px–56px` tonal icon circle (`#EFF0F9`), `headline-sm` or `title-md` heading, `body-md` explanation, and one primary pill CTA (e.g., *"Start shopping"*, *"Clear filters"*).

---

## Screen-by-Screen Design Specifications

All mobile screens target a `390px` (`390dp`) reference width with `16px` (`page-margin`) horizontal padding. Business logic and backend contracts remain in `architecture.md` and `database.md`.

### Group 1 — Splash & Authentication
1. **Splash (`../02_customer_screens/01_splash/splash.html` · `/splash`):** Centered Boson Resonance mark (`80px` container, `44px` SVG) + `BOSON` wordmark + bottom `progress_activity` spinner and *"Restoring session…"*. No bottom nav.
2. **Login (`../02_customer_screens/02_login/login.html` · `/login`):** Contextual back bar + compact lockup, email & password fields with visibility toggle, *"Forgot password?"* link, primary **Sign in** CTA, and *"Create account"* link. Supports `?redirect=checkout` return path.
3. **Registration (`../02_customer_screens/03_registration/registration.html` · `/register`):** Back arrow, email, password (minimum 8 characters), confirm password, inline validation, primary **Create account** CTA. When email confirmation is required, route to `/confirm-email`. Local confirmation is off, so that route is skipped in local development. No bottom nav.
4. **Email Confirmation (`../02_customer_screens/04_email_confirmation/email-confirmation.html` · `/confirm-email`):** Public route. Link-based confirmation notice (no OTP), *"Check your email"* guidance, and **Back to sign in** CTA. No bottom nav.
5. **Password Reset (`../02_customer_screens/05_password_reset/password-reset.html` · `/reset`):** Email input + **Send reset link** CTA + deep-link continuation to New Password. No bottom nav.
6. **New Password (`../02_customer_screens/06_new_password/new-password.html` · `/reset/new`):** New password + confirm password, minimum 8 characters, and **Update password**. Success enters Authenticated and opens Home. Back signs out. Do not implement the HTML success panel that returns to Login. No bottom nav.

### Group 2 — Main Shopping Experience
7. **Home (`../02_customer_screens/07_home/home.html` · `/`):** BOSON brand header, search bar entry point, 3 category cards (**Phones**, **Tablets**, **Appliances**), featured products & discovery 2-column grid, 5-tab bottom nav (**Home** active).
8. **Search (`../02_customer_screens/08_search/search.html` · `/search`):** Search branch of the shell. Search input, sort selector, **Filters** button opening the filter sheet. Milestone 3b filters are single-select category, price range, and availability. Minimum rating 4+/3+ is drawn on the HTML and ships in milestone 8. **Clear filters** does not clear the query or the sort. 2-column product grid. Search tab active.
9. **Category Listing (`../02_customer_screens/09_category_listing/category-listing.html` · `/category/:slug`):** Child of the Home branch. Back arrow + category title, filter/sort bar, 2-column product grid. The Home tab stays selected.
10. **Product Details (`../02_customer_screens/10_product_details/product-details.html` · `/product/:id`):** Root route, no bottom nav. Back arrow, hero image (`BoxFit.contain`; the `PageView` carousel ships in milestone 8), title, rating summary, stock badge, two-axis variant text chips (`color`, `storage_or_size`) with disabled out-of-stock states, quantity stepper (`1..min(stock, 10)`), sticky bottom bar with **Add to cart** and the wishlist heart.

### Group 3 — Cart & Checkout
11. **Cart (`../02_customer_screens/11_cart/cart.html` · `/cart`):** Line items with `96px` (`w-24 h-24`) thumbnails, variant label, stock badge, unit price, `1–10` stepper, remove icon, **Estimated subtotal** disclaimer, **Proceed to checkout** CTA, 5-tab bottom nav (**Cart** active).
12. **Checkout (`../02_customer_screens/12_checkout/checkout.html` · `/checkout`):** Root route, no bottom nav. Protected. Separate fields: phone, address line (required, max 200), city (required, max 100), and area (optional, max 100). Phone accepts `01012345678` or `+201012345678` and is stored as canonical `+20`. Locked **Cash on Delivery** card. Server **Order summary** (items, subtotal, shipping, total). Normal **Place order** stays disabled for an empty cart. After a lost place-order response, a separate retry action may call `create_order_from_cart` with the original idempotency key even when that refreshed cart is empty. Do not implement the single “full delivery address” textarea or the 11-digit-only phone message in the HTML.
13. **Order Confirmation (`../02_customer_screens/13_order_confirmation/order-confirmation.html` · `/order-confirmation/:id`):** Root route, no bottom nav. Success check, customer-facing `BOS-` plus unpadded `order_number` (the HTML `{{order_id}}` token is not the display value; the route id is the order uuid), **Cash on Delivery** + `Pending`, order total, purchased items, **View order** and **Continue shopping**.

### Group 4 — Orders
14. **Orders (`../02_customer_screens/14_orders/orders.html` · `/orders`):** Orders shell branch. Card list with header `BOS-` plus unpadded `order_number` (for example `BOS-10482`), date, status badge, compact `48dp` thumbnail preview (`1`, `2`, `3`, or `3 + +N` for 4+ lines) + total unit count, footer with EGP total + **View Details**. Orders tab active. Ignore any `#BSN-` string in the state showcases.
15. **Order Details (`../02_customer_screens/15_order_details/order-details.html` · `/orders/:id`):** Root route, no bottom nav. Protected. The route parameter is the order uuid. The heading uses the same `BOS-` label. Order info + 4-step progress bar (or Cancelled notice), line items, EGP breakdown, delivery info (name when present, phone, address line, city, area), **Cash on Delivery**, and a pending-only **Cancel order** button with confirmation dialog.

### Group 5 — Profile & Wishlist
16. **Profile (`../02_customer_screens/16_profile/profile.html` · `/profile`):** Protected route. Avatar initials + user name/email/phone card, single saved delivery address card, **Wishlist** row, **Edit profile** row (single edit entry point), destructive outlined **Sign out** button, 5-tab bottom nav (**Profile** active).
17. **Edit Profile (`../02_customer_screens/17_edit_profile/edit-profile.html` · `/profile/edit`):** Root route, no bottom nav. Protected. Optional full name (max 100; empty is allowed), phone, address line (max 200), city (max 100), and optional area (max 100). A partial save is allowed. Checkout, not this screen, requires phone, address line, and city. **Save changes**. Do not implement the HTML rule that full name is required.
18. **Wishlist (`../02_customer_screens/18_wishlist/wishlist.html` · `/wishlist`):** Root route, no bottom nav. Entered from Profile. Product cards with hero images (`BoxFit.contain`), EGP pricing, remove heart, and **View product**, which opens `/product/:id`. Do not implement the HTML **Add to cart** button.

---

## Product Image & Asset Guidelines

- **Brand vector assets** (do not invent an `images/` directory):
  - `../00_brand_assets/logos/boson_logo_primary_light.svg`
  - `../00_brand_assets/logos/boson_logo_primary_dark.svg`
  - `../00_brand_assets/logos/boson_monogram_light.svg`
  - `../00_brand_assets/logos/boson_monogram_dark.svg`
  - `../00_brand_assets/logos/boson_android_adaptive_icon.svg`
- **Catalog photography:** No product JPEG or PNG files ship in this design package. Production images are relative paths in `product_variants`, loaded from the public Supabase Storage bucket `product-images`. Milestone 3a commits seed files under `supabase/buckets/product-images/`. Do not extract the base64 photos embedded in the HTML.

---

## Accessibility & Approved-Value Boundaries

- **Accessibility:**
  - Minimum `48dp` (`48px`) hit area on all interactive controls (`MaterialTapTargetSize.padded`).
  - All primary text (`#1C2633` on `#FFFFFF` / `#F7F8FA`) and secondary text (`#545F6E`) meet WCAG AA `4.5:1+` contrast.
  - Semantic status badges always pair color with text labels and/or icons.
  - Explicit `Semantics` labels required in Flutter for wishlist hearts, quantity steppers, and remove buttons.
  - Use `EdgeInsetsDirectional` and `AlignmentDirectional` across all layouts for future RTL readiness.
- **Approved vs. Unspecified Values:**
  - **Approved:** All color tokens (`light` & `dark`), 20 typography roles (`Red Hat Display`, `Commissioner`, `Reddit Mono`), spacing scale (`4px`–`40px`, `16px` page margin), corner radii (`4px`–`28px`, `9999px`), elevation levels `0–4`, motion durations/easings, and the 18-screen / 5-tab structure.
  - **Not Specified in V1 Design:** Exact tablet/desktop responsive breakpoints beyond the `390dp–412dp` Android phone target, dark-mode screen-by-screen overrides (dark tokens are defined in `DESIGN.md`, V1 ships light mode), and custom physics springs beyond the documented `motion` cubic-bezier curves.

