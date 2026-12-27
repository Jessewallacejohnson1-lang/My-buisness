# Design

Visual system for Block Party, captured from `BlockParty/Theme/` (`BlockPartyColor.swift`, `BlockPartyFont.swift`, `BlockPartyMetrics.swift`) and the shipped screens. Source of truth is the Swift tokens; this document mirrors them for design work. When they drift, the code wins — update this file.

## Working mode

Screens here get built in passes, with Jesse directing. A UI request is a step in that direction, not a brief for a finished screen.

- **Build what was asked, at the scope it was asked.** Do not extend a request into a complete, polished design because the current state looks unfinished.
- **Loose ends are intentional.** A placeholder, a stubbed action, a half-wired state, or a screen with one working path is often the deliberate stopping point — "we'll make it work later" is a real plan, not an oversight to repair.
- **Improving the process is welcome; improving the design past the ask is not.** Cleaner structure, reused tokens, fewer files, a faster path to seeing it on device — all good. Inventing layout, states, or polish that was not requested is not.
- **When the instruction and "what a finished screen would need" disagree, follow the instruction.** Name the gap in a line, then stop. Unrequested UI is UI that gets deleted and remade.

## Colour direction (Jesse, 2026-09-18)

**Two colours define the app: white, and the logo's yellow.**

1. **White is the ground.** `Hue.surface` #FFFFFF for cards, `Hue.paper` #FFFFFF (Instagram's
   white, BP app backlog 44) for the page. The app reads as white; everything else sits on it. Two pages are the exception,
   each by Jesse's pick: a game's Event page is its teams' colours (2026-11-01) and every other
   Event page is its picture's own colour, Apple Invites' melt (2026-11-08, BP app inside-cards
   17, `EventLook`). A business page in Search stays white.
2. **Yellow is the accent, and it is the logo's yellow — `#FCE804`.** Sampled from the
   master (`docs/brand/source-logo-1254.png`), the modal value across the field. It
   lives in `BlockPartyColor.swift` as `Hue.brandYellowHex`, and **every yellow in the
   UI derives from it.** There is no second yellow, and no yellow hex at a call site.
   Re-sampled on 2026-09-19 when the logo changed (it was `#F2B800`, off the retired
   wave-figure icon): the rule is the artwork's yellow, so the token follows the
   artwork.

**One red, and it is state, not chrome.** `Hue.heart` #FF3040 fills a heart you have
tapped, and nothing else — never a border, never a background, never an error colour.
A heart that stays ink reads as a shape; a heart that turns red reads as something you
did, which is the control's whole job. The lines a heart sends out as it is liked
(`HeartPump`) are their own red and pink, `Hue.heartBurst` and `Hue.heartBurstPink`,
measured from Jesse's clip (BP app references/heart-pump, 2026-12-01), and only those lines.

**Accents are small by rule.** The yellow marks the Town bar's map
disc, a 50pt circle in `Hue.brandDisc` — the brand yellow at FULL strength, solid, with
no glass and no tint (2026-09-24). The tab bar has none: it copies Instagram's, every
icon ink and the selected one filled (Jesse, 2026-09-27; it was yellow from
2026-09-25). Every saved bookmark wore it from 2026-09-26 until the heart replaced Save
(BP app inside-cards 16, 2026-11-07): there is no bookmark now, and a heart once yours is
`Hue.heart`. The tab bar's Create disc that also wore it was removed on 2026-09-24, when
posting was paused.

It is not a background wash, not body copy, not a card, not a category colour. The map
disc was the one; the tab icon the second and the saved bookmark the third, each scoped in
by Jesse (the tab icon and the bookmark have since gone). More yellow is Jesse's call to scope, not an agent's to spread.

**What sits ON the yellow is not a free choice.** #FCE804 has a relative luminance of
0.784 — nearly as bright as paper. White on it measures **1.26:1** and the dark ramp's
`Hue.ink` **1.11:1**; only the light ink clears, at **15.0:1**. So the map disc's
glyph is `Hue.onBrandDisc`, pinned to the light ramp the way the map canvas's ink is,
and a white glyph is never an option. `BrandDiscContrastTests` pins all four of those
numbers.

Selected states are ink, and "live" is `Hue.now`, Apple's green, as on a Town card's
"Now" dot. The brand accent is the yellow. One green button: You's Coming up gives each Group
get-together you haven't put on your Agenda a green Add, `Hue.add` (Apple's deeper green, so its
white word reads), where an Event has Attend (Jesse, 2026-11-13, BP app rsvp-and-groups 09).

## Theme

**Ink on paper (July 2026 rebrand), now white-and-yellow at the top level.** White cards lift off a warm near-white page; near-black ink carries text, buttons, active states and pins. **The only accent is the brand yellow, scoped small** (see Colour direction above) — photographs otherwise carry all the colour in the app, and that contrast against near-monochrome chrome is the point of the system. The warm-linen surfaces and the old green buttons are retired; do not reintroduce any of them (the one green Add above is Jesse's, 2026-11-13). Warmth comes from the paper tone and the copy.

If a design seems to need an accent, it needs hierarchy instead — weight, size, value, or fill-vs-outline.

Mood: a calm community bulletin board in daylight. Light mode only today.

## Color

All values are sRGB hex from `Hue` (`BlockPartyColor.swift`). Six tokens, and nothing else.

| Token | Hex | Role |
|---|---|---|
| `Hue.ink` | `#111111` | Primary text, buttons, FABs, active states, pins |
| `Hue.paper` | `#FFFFFF` | App page background (Instagram's white, BP app backlog 44) |
| `Hue.surface` | `#FFFFFF` | Cards |
| `Hue.inkSecondary` | `#6E6E6E` | Secondary text, captions, inactive states |
| `Hue.hairline` | `#E7E7E4` | Borders, dividers |
| `Hue.fill` | `#F1F1EF` | Inert fills — placeholders, skeletons, disabled |
| `Hue.actionPill` | `#EEF0F3` | A post's heart, comment and share pills, Nextdoor's cool grey (BP app like-comment-share) |
| `Hue.brandYellowHex` | `#FCE804` | **The accent**, sampled from the logo's field. Tints derive from it |
| `Hue.brandDisc` | `#FCE804` | The Town bar's map disc, Daily's top and the poster's date — the same yellow, solid, each scoped in by Jesse |
| `Hue.onBrandDisc` | `#111111` | Ink ON the map disc, pinned to the light ramp (the disc is a fixed canvas) |
| `Hue.heart` | `#FF3040` | A heart once yours, which is a save too (BP app inside-cards 16), and nothing else. State, not chrome |
| `Hue.heartBurst` | `#FE002E` | The long lines a heart sends out as it is liked (`HeartPump`), and nothing else |
| `Hue.heartBurstPink` | `#F62482` | The short lines between them, and nothing else |

> Note the surface/page swap in the rebrand: `Hue.paper` used to mean "white card" and
> `Hue.canvas` meant "page background". `Hue.paper` **is** the page background now, and
> cards are `Hue.surface`. Deleted entirely: `accent`, `accentPressed`, `accentSoft`, the
> `moss`/`sky`/`honey`/`clay` ramps, `paper100/200/300`, `canvas`, `ink2`, `ink3`, `gray`,
> `grayLight`, `bgSubtle`, `mapInk`, `mapHairline`.

**Contrast:** `ink` passes AA everywhere. `inkSecondary` measures 4.88:1 on `paper`,
5.10:1 on `surface`, and **4.51:1 on `fill`** — passing with no margin, so do not add
opacity to secondary text over a filled surface.

**Emphasis is weight, never colour.** Where a state used to be carried by hue it is now
carried by value, weight, shape, or filled-vs-outlined — e.g. calendar days with
happenings are `ink` and empty days `inkSecondary`; live map pins carry a static ring.

**Allowed raw hexes** — only two files: `BlockPartyColor.swift` itself, and
`Features/Map/BasemapPalette.swift`, whose cartography ramp is **deliberately
colourful** (see Map below). The basemap is the one place in the app where hue
survives the monochrome system, because the map is content rather than chrome.

## Typography

**Font Dubai for every title and heading, Inter Tight SemiBold for button words and smaller headers, Apple's SF Pro for everything else** (Jesse, 2026-12-01, BP app font-dubai 01: BP Event Heading and Inter Tight Bold left the app; Inter Tight since 2026-11-02; SF Pro in place of BP Body since 2026-11-18, when BP Body, Fraunces and Jost left the app: BP app backlog 35). Helpers live in `BlockPartyFont.swift`, whose header lists every face:

| Helper | Maps to | Use |
|---|---|---|
| `Font.display(_)` | **Font Dubai** `FontDubai-Black` | Titles and headers: Event, News and game card titles, the Event page's, page titles, section headers, questions, page names. Not the Town feed's small Event row (SF Medium 17, BP app town-feed 87) nor its News card (SF Semibold 17, Jesse 2026-12-14, BP app news 02). Card titles take `.lineHeight(Font.cardTitleLine)` (1.08 em); a negative `lineSpacing` does nothing |
| `Font.displaySemi(_)` | **Inter Tight** `InterTight-SemiBold` | Button words (Attend, Follow, Continue) and smaller headers |
| `Font.shareTitle(_)` / `Font.shareLine(_)` | **Google Sans** `GoogleSans-SemiBold` / `GoogleSans-Medium` | The share card's words and nothing else: Luma's card (Jesse, 2026-12-26, BP app framed-card 09) |
| `Font.sans(_)` | system regular | Body |
| `Font.sansMedium/Semibold/Bold(_)` | system medium/semibold/bold | UI emphasis |
| `Font.mono(_)` / `Font.monoMedium(_)` | system regular/medium | Data — **pair with `.monospacedDigit()`** for tabular figures |

- **Numbers are always tabular** (`.monospacedDigit()` at the call site). This is a house rule — times, temps, counts.
- Small labels/eyebrows use `Font.mono(11)` with `.tracking(1.5)` in `Hue.inkSecondary` (e.g. `TODAY IN ST. JOE`). This tracked-mono micro-label is an established in-app pattern, not the banned generic eyebrow.
- **PostScript names must be exact** — `FontDubai-Black`, `InterTight-SemiBold`. A wrong name falls back to the system font **silently**, with no error; `testEveryFaceIsBundled` catches it.
- **Text takes a role, never a raw point size.** `BlockPartyFont` is the ONLY file in the app allowed to name a size, because the two ways of naming one behave oppositely: `Font.system(size:)` is frozen and never grows, while `Font.custom(_:size:)` grows with no ceiling. Mixing them is what broke text scaling app-wide — at AX5 a 22pt Jost title reached ~55pt and truncated mid-word while the 13pt SF body beside it did not move at all. Every helper now scales against a shared text style, so the two faces move together. `TypographyScalingGuardTests` fails the build if a raw size appears anywhere else, and separately proves at render time that body text actually grows at AX5.
- **The SF helpers snap to the nearest system step** (caption2 11, caption 12, footnote 13, subheadline 15, callout 16, body 17, title3 20, title2 22, title 28, largeTitle 34), because SwiftUI has no `system(size:relativeTo:)` — so `Font.sans(14)` renders at 15. Font Dubai and Inter Tight keep their exact size and use the step only as their growth rate. Ties round up: this file serves the user who asked for larger text.
- **One helper does not scale, and says why in its own doc comment.** `Font.glyph(_:weight:)` is for ARTWORK: a symbol centred in a fixed-diameter map marker, the double-tap heart burst over a photo, a placeholder inside a circular avatar, the tab bar icons. Text reaching for `glyph` is a bug. The tab bar has no labels since 2026-09-27. Anything using them owes the reader an alternative — `accessibilityHidden` if decorative, a label if it carries meaning, `.accessibilityShowsLargeContentViewer()` on map chrome and on every tab.
- Do not add a third family.

## Layout, radii & elevation

From `BlockPartyMetrics.swift`.

- **Radius scale — three tokens:** `Radius.button 12` (buttons — a **rounded square, never a pill**), `Radius.tile 16`, `Radius.card 20`. Always `.continuous`. The old `sm/md/lg/xl` scale is gone.
- **One elevation:** `CardShadow` = black @ 6%, radius 10, y 4 — neutral, replacing the old warm-brown hex. Prefer a `hairline` border over a shadow; reach for shadow only when something genuinely floats (FAB, sheet).
- **`blockPartyCard(radius:padding:)`** — the house card: `surface` fill, hairline border, `card` radius, the one shadow. Default padding 16.
- **Map shadows:** `mapFloatShadow` (y2, blur10, 10%) and `mapSheetShadow` (y−2 upward, blur16, 8%) — softer/diffuse, no hard edges.
- **Spacing:** Home stack uses ~18pt section spacing and 18pt horizontal insets; vary rhythm rather than one uniform gap. Cards are used deliberately; **never nest cards**.

## Motion

- **Staggered spring reveal** (`.springReveal(index, revealed:animated:)`) — the signature entrance: sections cascade in on appear / after pull-to-refresh. Springy, warm, staggered by index.
- **Ease-out, no bounce/elastic** for transitions.
- **Reduce Motion is mandatory:** every reveal/animation must degrade to a crossfade or instant appearance under the system setting (the ShareCenter reveal is the reference implementation). Reveals enhance already-visible content — never gate visibility on an animation that won't fire in a headless render.

## The top of the screen

The Today bar carries no fill. It is a **top `safeAreaBar` on the feed's own scroll**,
so the feed passes underneath it, and `.scrollEdgeEffectStyle(.soft, for: .top)` does
the rest: content sliding under the status bar is blurred and washed toward the page
instead of being covered by a white lid (Jesse, 2026-09-19, matching Instagram's
feed). `safeAreaInset` does **not** get that effect — only a bar does.

Because it is a bar, **its height is the scroll's top inset**, so nothing about its
height may be derived from the scroll position. The chrome leaves by fading and
lifting; the bar itself stays 58pt. A version that collapsed the bar as you scrolled
shipped for one commit and the feed would not scroll at all — the offset rang between
-0.1 and 1.0 instead of advancing.

The map disc's glyph is traced 1:1 off Jesse's reference: a nearly round head, a
concentric ring, and flanks that hold the head's width most of the way down before
turning into a soft point (`MapPinShape`). Straight tangent flanks were tried first
and read visibly pointier than the reference — that shape's proportions are measured,
not eyeballed, and the numbers are in the source.

## Iconography

SF Symbols, small and quiet (`.font(.system(size: 12–13, weight: .medium))`), always `Hue.ink` or `Hue.inkSecondary` — **meaning is carried by the glyph, not by a tint.** Category, POI family, and pin type all read by glyph now. Square-framed marks are preferred where there's a choice, and the block mark (`building.2.fill`) is the brand glyph; it replaces decorative lifestyle iconography. Photo-less states use a `fill` placeholder with a square-frame mark — never an emoji, never a coloured illustration.

## Logo & app icon

The icon is **the house**, Jesse's Icon Composer file `BlockParty/AppIcon.icon`:
a house in Robinhood black `#1B190C` (Dec 20, 2026; Jesse matched it to the Robinhood icon's feather) with a chimney on solid BP yellow `#FCE804`, curvy edges and round corners, the roof reaching past the walls (Dec 18, 2026; `curvy.svg` in BP app's `references/app-icon/chunky/`), flat, lifted slightly by Apple's edge highlight and a 25% neutral shadow, with dark (yellow on near-black),
tinted and clear looks. Edit it in Icon Composer. It replaced "Bp!" (Oct 29, 2026), which replaced the stacked "Block /
Party." of Oct 8, which replaced the one-line "BlockParty." lockup of Sep 19 and the
Aug 25 wave figure (Jesse, 2026-09-19: "remove that logo with a person, totally
delete it").

The header's `Wordmark` is the joined "BlockParty." of 2026-12-19, from its master
`docs/brand/wordmark-joined.svg` (how to remake it: `docs/brand/README.md`).

The icon is brand **content**, like photography and the basemap — not UI chrome. The
in-app world stays ink on paper; the icon is the front door.

- Assets: `BlockParty/AppIcon.icon` (the home-screen icon), and in
  `BlockParty/Assets.xcassets` `LaunchMark` (the icon's Default export inset 36/1024 on
  every side, corners filled flat yellow) and `Wordmark` (the tight crop of the
  letterforms, black on alpha, **template-rendered** so it takes `Hue.ink`).
- **Two views, two meanings.** `BlockPartyMark` is *the app icon* — field and all,
  squircle-clipped, for the launch loader, invite cards, and anywhere the home-screen
  icon is what is meant. `BlockPartyWordmark` is *the logo on our own page* — ink
  letterforms, no tile — and it is what the Today bar carries.
- Re-export `LaunchMark` whenever the .icon changes; the squircle clip is the iOS
  corner ratio, so the loader mark reads as the icon does on the home screen.
- **The yellow field stays on the loader mark.** The loader shows the actual icon,
  background and all — decided, not an oversight. The header is the other case: there
  the logo belongs *to the page*, so it is the alpha wordmark in ink.
- Where the logo is meant, ship `BlockPartyWordmark` — the art, never a face imitating it.
  Jost, the old stand-in, left the app on 2026-11-18 (BP app backlog 35).

## Voice

Warm neighbour with block-party energy. Short sentences, plain words, written like
you're talking to someone you actually know from the street.

- The house phrase is **"on the block"** — "Everything happening on the block.",
  "Quiet on the block". Time-of-day plus first name is the greeting register.
- **No cozy-Danish references anywhere** — no "hygge", no candles, no
  blankets/wool/fireplace imagery. That brand is retired.
- Don't over-exclaim. Warmth comes from specificity, not punctuation.

Good: "3 things happening today." / "Nobody's signed up yet — be first."
Bad: "Cozy up with today's events!" / "Your hygge awaits ✨"

## Map

**The basemap is colourful, and that is deliberate** — the one exception to the
monochrome rule alongside photography. The map is a picture of the town, so its
natural features keep real colour. Values live in `BasemapPalette.swift`
(`mapbox/light-v11`, recoloured once on style load via `recolor(_:)`).

- Greens carry the headline: parks `#A9D584`, pitches `#B9DB8F`, woods `#B0D291`,
  lawns `#C3DFA2`, farmland `#DFEAC5`, cemetery `#CBDCB4`. Water is `#7FBFE8`, with
  waterway strokes a shade darker (`#6FB6E2`) because thin lines render optically
  lighter. Campus, commerce and sand take warm tans.
- **Built form stays neutral and on-token:** land is `Hue.paper`, buildings
  `Hue.fill`, roads `Hue.surface`. Colour is spent only on features that carry
  meaning. `light-v11` consolidates every road class into one `road-simple` layer
  differentiated by width, not colour — there is no road hierarchy to style.
- **Do not make the basemap grayscale.** It was, briefly, and it failed: land, parks
  and water sat within ~6% luminance, so the river and the parks became
  indistinguishable grey shapes on the one screen whose background *is* the content.
  Reverted deliberately.
- **Markers stay monochrome** and route through `MonoMarkerPalette`, a role table
  (POI / cluster / civic / live) encoding importance as a value ladder — POI
  lightest, civic darkest — plus shape and motion. Never add hue at a marker call
  site; change the role table.
- POI rendering is SwiftUI view annotations (`POICluster`, `POIMarkers`,
  `SJMapView+POIClustering`). The Mapbox symbol-layer `POILayer` is retired.
- Live is a **static ink ring** plus the pulse. The ring is what survives Reduce
  Motion and selection, where the pulse is suppressed or invisible.
- Map controls are `Hue.surface` with hairline borders; active inverts to ink fill.

## Strategy source

`docs/playbook.md` ("Steal This") is the competitive playbook behind these
decisions — Partiful/Linear/Notion for the visual system, Front Porch
Forum/Nextdoor for community mechanics, Instagram/Airbnb/Twitter for rebrand
execution. It explains *why* the system is monochrome, why buttons are squares
rather than pills, and why empty states are treated as onboarding.

**Where the playbook conflicts with this file, this file wins.** One live conflict:
the playbook recommends a three-state status palette (green/amber/red for
Going/Interested/Can't), which the Bans below rule out. That is an open decision
for Jesse, not a licence to ship coloured status chips.

## Bans (this project)

- No accent colour beyond BP yellow. No cream/linen/sand body background, no green primary button.
- No pill-shaped buttons; buttons are rounded squares at `Radius.button`. Recorded exceptions: Meetup's charcoal pill for RSVP, Invite and Join group (`MeetupPillStyle`, `DECISIONS.md` 2026-10-17) and the Event page's floating glass RSVP capsule (`DECISIONS.md` 2026-10-18).
- No fabricated counts or seeded demo data in any surface.
- No AI-drawn mascots/illustrations as final art (real photos or vector UI only).
- No decorative gradient text, no side-stripe accent borders, no nested cards.
- No spinner where content is loading, and no blank screen — placeholder shapes in the content's own layout (`Features/Components/Skeleton.swift`; rule in CLAUDE.md). `ProgressView` is only the busy state of a control already tapped.
