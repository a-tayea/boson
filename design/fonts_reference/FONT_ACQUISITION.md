# Font Acquisition Report

All three required typefaces are licensed under the **SIL Open Font License, Version 1.1**.  
Do not substitute different font families.

## Required fonts

| Family | Role | License | Official source | OFL text in package |
|--------|------|---------|-----------------|---------------------|
| Red Hat Display | Headings / display | SIL OFL 1.1 | https://github.com/RedHatOfficial/RedHatFont | `fonts_reference/OFL-RedHatDisplay.txt` |
| Commissioner | UI body / labels | SIL OFL 1.1 | https://github.com/kosbarts/Commissioner | `fonts_reference/OFL-Commissioner.txt` |
| Reddit Mono | Technical specs / pricing | SIL OFL 1.1 | https://github.com/reddit/redditsans | `fonts_reference/OFL-RedditMono.txt` |

Also available via Google Fonts (https://fonts.google.com).

## Weights used in the design system

- **Red Hat Display**: 600 (SemiBold)
- **Commissioner**: 400 (Regular), 500 (Medium), 600 (SemiBold)
- **Reddit Mono**: 500 (Medium), 600 (SemiBold)

## Recommended Flutter structure

```
assets/fonts/
├── RedHatDisplay-SemiBold.ttf
├── Commissioner-Regular.ttf
├── Commissioner-Medium.ttf
├── Commissioner-SemiBold.ttf
├── RedditMono-Medium.ttf
├── RedditMono-SemiBold.ttf
└── OFL.txt   (or per-family OFL copies)
```

Declare them in `pubspec.yaml` under `flutter: fonts:` and include the OFL license file(s) when bundling.

## Status

Original font binary files were **not** included in the Stitch export and have **not** been downloaded into this package (to keep the design handoff self-contained and license-clean).  
Download the required weights from the official repositories above and place them in the recommended structure. License texts are already present under `fonts_reference/` for reference.
