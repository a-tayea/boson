# BOSON Design Assets — Organized Package

This directory is a clean, developer-friendly reorganization of the Google Stitch design export for the BOSON e-commerce application.

**Important notes**
- The original Stitch export remains untouched.
- No PNG, SVG, or HTML visual content has been modified.
- `architecture_b17bbc.md` is an exported snapshot only. The living application architecture is maintained separately in the Flutter project as `architecture.md`. The snapshot lives under `source_snapshots/` so it cannot become a competing source of truth.
- All design information has been preserved.

## Directory structure

```
stitch_boson_organized/
├── 00_brand_assets/
│   ├── logos/                          # 5 brand SVG assets
│   ├── logo_concepts/                  # Logo concept board (HTML)
│   └── logo_variations/                # Refined logo variations (HTML)
├── 01_design_system/
│   ├── boson_design_system.md          # Canonical design system documentation
│   ├── boson-design-tokens.json        # Design tokens
│   └── ui_showcase/                    # Full system UI showcase (HTML)
├── 02_customer_screens/                # 18 customer-facing screens
│   ├── 01_splash/ … 18_wishlist/
│   └── each folder contains: <descriptive>.html + screen.png
├── 03_state_showcases/                 # 5 state showcase boards
│   ├── 01_product_variants/ … 05_orders_history/
│   └── each folder contains: <descriptive>.html + screen.png
├── source_snapshots/
│   └── architecture_b17bbc.md          # Exported architecture snapshot only
├── README.md                           # This file
├── ASSET_INDEX.md                      # Complete file inventory + purpose
└── MAPPING.md                          # Original Stitch path → organized path
```

## How a developer should navigate this package

1. Start with `01_design_system/DESIGN.md` (developer-facing, corrected paths and architecture alignments). The original Stitch document is preserved as `boson_design_system.md`.
2. Load tokens from `01_design_system/boson-design-tokens.json`.
3. Open the matching screen folder under `02_customer_screens/` for both the interactive HTML reference and the static PNG screenshot.
4. Use `03_state_showcases/` when you need variant, feedback, cart, auth, or order state examples.
5. Brand marks live in `00_brand_assets/logos/`.
6. Do **not** treat `source_snapshots/architecture_b17bbc.md` as the application architecture. Refer to the Flutter project’s `architecture.md` instead.

## File naming conventions used

- Screen HTML files use descriptive names (e.g. `home.html`, `product-details.html`, `email-confirmation.html`).
- Showcase HTML files use descriptive names (e.g. `product-variants.html`, `feedback-components.html`).
- Logo and brand SVGs keep clear, self-documenting names.
- Design tokens renamed from `boson_design_tokens_json.json` to `boson-design-tokens.json`.
- UI showcase renamed to `design-system-showcase.html`.

## Missing assets (explicitly reported)

The following items referenced in `boson_design_system.md` are **not present** in this export and have not been invented:

- Standalone component HTML files (`components/button.html`, `components/card.html`, `components/badge.html`, etc.).
- Product photography as discrete image files (imagery is embedded inside the HTML/PNG exports).
- Local font files (Red Hat Display, Commissioner, Reddit Mono). These are named in the design system; acquire them from Google Fonts or the official sources.

See `ASSET_INDEX.md` for the complete inventory and `MAPPING.md` for path mappings. Design-system path resolution status is documented in the audit report and in `MAPPING.md`.


## Additional handoff files

- `01_design_system/DESIGN.md` — corrected developer design system (use this for implementation)
- `ASSET_GAPS.md` — explicit list of unavailable assets (no placeholders created)
- `fonts_reference/` — OFL license texts + font acquisition report
- `source_snapshots/architecture_b17bbc.md` — exported architecture snapshot only (not the living source of truth)

## Key implementation notes

- Password recovery: UpdatePassword success → Authenticated (not return to Login)
- Password min length on registration: requires verification against actual auth config
- V1 is light mode only; dark tokens are reserved for future use
- Product photography: use `contain` for isolated electronics; production images go to Supabase Storage
- Components are specified in DESIGN.md; standalone component HTML files were not delivered
