# Block Party — the mark

**The app icon** is Jesse's Icon Composer file `BlockParty/AppIcon.icon`: a house in Robinhood black `#1B190C` with a chimney on solid
BP yellow `#FCE804`, curvy edges and round corners, the roof reaching past the walls (Dec 18, 2026; `curvy.svg` in
BP app's `references/app-icon/chunky/`), lifted slightly by Apple's edge highlight and a 25% neutral shadow, with
dark, tinted and clear looks. Edit it in Icon Composer. It replaced `Bp!` (Oct 29, 2026), which is gone from the
app: the notifications ask's sample alert shows the house since 2026-12-20 (BP app wordmark-joins 02).

**The wordmark** is the joined "BlockParty." Jesse picked on 2026-12-19 (pick B, BP app
`references/wordmark-joins/`), the same mark as the website and the business card. Its master is
`wordmark-joined.svg` here (a copy of the website's `print/blockparty-wordmark-joined.svg`).

Earlier marks (the stacked `Block` / `Party.` of Oct 8, the one-line Sep 19 lockup, the Aug 25 wave figure) are
retired. `source-logo-1254.png` is the Sep 19 lockup, kept only as the sample behind the brand yellow.

## Assets

| asset | size | made from |
|---|---|---|
| `Assets.xcassets/Wordmark.imageset/Wordmark.png` | 1075 × 216, RGBA | `wordmark-joined.svg`: the letterforms' tight crop, black ink with coverage in alpha, **template-rendered** |
| `Assets.xcassets/LaunchMark.imageset/LaunchMark.png` | 952², RGB | Icon Composer's Default export inset 36 px, corners filled flat yellow |

To remake `Wordmark.png` from the master:

```
magick -density 1200 docs/brand/wordmark-joined.svg -background white -alpha remove -trim +repage \
  -resize 1075x -colorspace gray -negate /tmp/a.png
magick -size 1075x216 xc:black /tmp/a.png -alpha off -compose copy-opacity -composite \
  BlockParty/Assets.xcassets/Wordmark.imageset/Wordmark.png
```

## The number that moves

`BlockPartyWordmark.aspect` (`BlockParty/Features/Components/BlockPartyWordmark.swift`) is the picture's width over
its height: **4.9768** (1075 × 216). Stale, it mis-sizes the mark quietly rather than failing. Re-measure on every
re-export (`sips -g pixelWidth -g pixelHeight`). History: 4.8657 (Sep 19 lockup) → 4.9768 (joined, Dec 19).

## Rules that still hold

- Export the icon **full-bleed**: no alpha. iOS applies its own squircle mask.
- The icon's yellow is the app's **accent**: `#FCE804`, in `BlockPartyColor.swift` as `Hue.brandYellowHex`. Every
  UI yellow derives from it.
- Use the exact mark on every live brand surface. Do not tint, trace, redraw, or substitute a typographic
  imitation. `Wordmark` is the one exception to "do not tint": it is a template so it can take `Hue.ink` or white.
- **`BlockPartyMark` means the app icon** (field and all, squircle-clipped);
  **`BlockPartyWordmark` means the logo on our own page** (ink letterforms, no tile).
  Picking the wrong one is how a square of the wrong paper ends up on the page.
- The waitlist site's icons (`block-party-waitlist/`) are made in that repo; they show the wordmark on yellow.
