# Twogether brand assets

The app icon: a tilted white phone with a heart that loops out of the screen and a swoosh around the phone's right side, on a Burgundy → Rose → Soft Pink field.

Palette (only these colours are used; the shading is gradients, opacity and one multiply pass of Rose):

| Name | Hex |
|---|---|
| Burgundy | `#6B102D` |
| Rose | `#F45B83` |
| Soft Pink | `#FFC0D1` |
| White | `#FFFFFF` |

## Files

| File | What it is | Used for |
|---|---|---|
| `twogether-icon.svg` | Full icon, rounded square (r = 23.5 %) | Android legacy `mipmap-*/ic_launcher.png`, website favicon |
| `twogether-icon-fullbleed.svg` | Same, square corners (the OS rounds them) | iOS `AppIcon.appiconset`, `twogether-icon-1024.png` |
| `twogether-adaptive-background.svg` | Background layer, 108 dp canvas | `mipmap-*/ic_launcher_background.png` |
| `twogether-adaptive-foreground.svg` | Phone + heart only, the icon square mapped to the 72 dp viewport, so the glyph stays inside the 66 dp safe circle | `mipmap-*/ic_launcher_foreground.png` |
| `twogether-adaptive-monochrome.svg` | Same geometry, plain white | `mipmap-*/ic_launcher_monochrome.png` (Android 13 themed icons) |
| `twogether-glyph-white.svg` | White glyph, 20 of 24 units, transparent | `drawable-*/ic_notification.png` (status-bar icon) |
| `twogether-icon-1024.png` | 1024 px opaque PNG of the full-bleed icon | store listings, sharing |
| `twogether-logo.svg` | Older wordmark logo (still the previous mark) | not used in the app |

All shapes share one coordinate space (the traced reference: icon square = 46..1210), so the layers line up exactly.

## Regenerating the PNGs

The rasters were rendered from these SVGs with headless Chrome (`chrome --headless=new --screenshot --window-size=1024,1024 --default-background-color=00000000 file.svg`) and then downscaled with high-quality bicubic. iOS icons are flattened to opaque RGB. Sizes:

- Android `ic_launcher` 48 dp; adaptive layers 108 dp; `ic_notification` 24 dp; at mdpi ×1, hdpi ×1.5, xhdpi ×2, xxhdpi ×3, xxxhdpi ×4.
- iOS: every entry in `AppIcon.appiconset/Contents.json` (size × scale).

The SVGs use `mix-blend-mode` and masks, so render them with a browser engine; simpler converters may drop the multiply pass and come out lighter.
