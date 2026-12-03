# ASSET_GAPS.md

Explicit list of assets or references that remain unavailable in this design package.  
No empty placeholder files have been created.

## Missing from Stitch export

1. **Standalone component HTML files**  
   The original `boson_design_system.md` referenced individual component sticker sheets that were never delivered:  
   `components/badge.html`, `components/bottom-nav.html`, `components/button.html`, `components/card.html`, `components/chip.html`, `components/input-field.html`, `components/modal.html`, `components/searchbar.html`, `components/skeleton.html`, `components/stepper.html`.  
   Reusable components are fully specified in `01_design_system/DESIGN.md`. Visual examples live in the screen and state-showcase HTML files.

2. **Discrete product photography files**  
   No separate product image files (PNG/JPG/WebP) exist in the export.  
   Product images appear only as base64 data URIs embedded inside certain HTML files (home, search, category listing, product details, cart, checkout, orders, wishlist, and some showcases).  
   Named models in alt text include Galaxy S24 Ultra 5G, iPhone 15 Pro, iPad Air M2, Galaxy Tab S9 FE, LG Dual Inverter, De’Longhi Dedica, etc.  
   These are design-reference placeholders only.  
   **Production catalog images will be uploaded to Supabase Storage** (`product-images` bucket) according to the architecture. Do not extract screenshots or invent matching assets.

3. **Local font files**  
   No `.ttf` / `.otf` / `.woff` files are present.  
   Required families (do not substitute):  
   - Red Hat Display (SIL OFL 1.1) — https://github.com/RedHatOfficial/RedHatFont  
   - Commissioner (SIL OFL 1.1) — https://github.com/kosbarts/Commissioner  
   - Reddit Mono (SIL OFL 1.1) — https://github.com/reddit/redditsans  
   License texts are stored in `fonts_reference/`.  
   Weights used in the design: Red Hat Display 600; Commissioner 400/500/600; Reddit Mono 500/600.

4. **Dark-mode implementation assets**  
   Dark palette tokens exist in `boson-design-tokens.json` but V1 is light-mode only. Dark tokens are reserved for future use. No dark-mode screens or requirements for V1.

## Architecture notes (not gaps, but verification required)

- Password minimum length on Registration is shown as 8+ characters in the design. This is **not** an approved architectural requirement. Verify against the actual Supabase authentication configuration.
- Password recovery flow corrected in `DESIGN.md` to match architecture (UpdatePassword success → Authenticated).

## What is complete

- All 5 brand SVGs  
- All 18 customer screen HTML + PNG pairs  
- All 5 state showcase HTML + PNG pairs  
- Design system documentation + tokens  
- Corrected developer-facing `DESIGN.md` with accurate relative paths  
- OFL license texts for the three required fonts
