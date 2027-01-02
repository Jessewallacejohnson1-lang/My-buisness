# Design system, loading states and imagery

Read this before you touch a colour, a size, a spacing value, a font, a loading state or a
venue photograph.

## The one rule this file exists for

**Never hardcode a colour, a font size or a radius at a call site.** `[hook]` `[test]`
Colour comes from `Hue.*` (`BlockParty/Theme/BlockPartyColor.swift`), type takes a role from
`BlockPartyFont.swift` — the only file permitted to name a size — and radii come from
`BlockPartyMetrics`. `.claude/hooks/token-guard.sh` refuses the edit and
`TypographyScalingGuardTests` fails the build. **Do not add yourself to either allowlist**;
use a helper instead.

**Know where that enforcement stops.** `[prose]` Both checks read **one physical line at a
time** — the hook matches raw edit text, the test scans committed source for the literal
`.system(size:`. So a call split across lines, colour or font, is caught by **neither**:

```swift
Color(
    red: 0.1, green: 0.2, blue: 0.3
)   // invisible to both
```

Write such calls on one line if you want the guard to see them. The hook is registered only
for `Edit`/`Write`/`MultiEdit`, so a Swift file changed through `Bash` (a heredoc, `sed -i`)
is never seen at all — `TypographyScalingGuardTests` backstops that gap in the test run, for
fonts and, since 2026-10-19, for colours (`testNoColourLiterals`, with its own short
allowlist of the palettes named below). A call split across lines is still caught by neither.

## Design system (`BlockParty/Theme/`) — ported from the Expo app

- **`BlockPartyColor`** (`Hue.*`) `[hook]` — six neutral tokens (`ink`, `paper`, `surface`,
  `inkSecondary`, `hairline`, `fill`) plus scoped colour:
  - Selected states are **ink**; "live" is **`now`**, Apple's green.
  - **`statusTint`** #F1F1EF — the pin-detail status card's light grey wash and nothing else.
  - **`canceled`** — Apple's red (`.systemRed`), for a called-off Event's "Canceled" pill and
    nothing else (Jesse, 2026-10-17; `DECISIONS.md`).
  - **`heart`** #FF3040 — a liked heart and nothing else: state, not chrome. Pass it *into*
    `glyphIcon(_:filled:tint:)`, which sets `foregroundStyle` closer to the glyph; an
    outer style silently loses.
  - **`heartBurstPink`** #F62482 — onboarding's pink colour pick (`OnboardingColor.pink`), from the
    lines a liked heart sent out before its floating hearts (BP app references/heart-float).
  - **`initialsTop`** #B1C3DF to **`initialsBottom`** #7D87BA, with white **`initialsInk`** — your initials in
    your Profile's round button when you have no photo, the App Store's (`YouButton`, BP app you-tab 17), on the pill
    of your own post too (town-feed 103), and nothing else.
  - **`brandYellowHex`** #FCE804 — the app's accent, taken from the logo's yellow field.
    **`brandDisc`** is that yellow at full strength, solid, for the Post button and the launch (the Town bar's
    map disc wore it until 2026-12-17, BP app you-tab 17)
    (renamed from `createDisc` on 2026-09-24 when the tab bar's Create disc was removed; the
    selected tab icon, yellow from 2026-09-25, went back to ink on 2026-09-27 with the
    Instagram bar, Jesse). It filled every saved bookmark from 2026-09-26 until the heart
    replaced Save (BP app inside-cards 16): the app has no bookmark now. `mapWash`, the 68% translucent version that disc used to use, is still
    declared but no longer drawn — it went mustard over photographs.
    The Town's Event of the day poster prints its date in `brandDisc`, as DICE does (Jesse,
    2026-10-19, BP app event-card 03), on the poster's own dark, `Hue.poster`.
    Never put a SwiftUI `.mask` over the status edge: masking its UIKit blur kept the app from
    going idle and the UI tests waited minutes per step (2026-10-01).
  - The rule is **white ground + small yellow accents, every yellow derived from
    `brandYellowHex`** — never a second yellow, never a call-site hex. These are scoped
    surface tints, not second accents.
  - **What sits ON the yellow is not a free choice.** `[test]` #FCE804 has luminance 0.784,
    so white measures 1.26:1 and the dark ramp's `ink` 1.11:1 — only the light ink clears,
    at 15.0:1. Hence **`onBrandDisc`**, pinned to the light ramp. `BrandDiscContrastTests`
    pins all four numbers and pins `onBrandDiscHex` to `ink`'s light column.
  - Chrome stays predominantly ink-on-paper; photographs and cartography
    carry their own controlled colour.
- **`BlockPartyFont`** — **text takes a role, never a raw point size.** `[hook]` `[test]`
  `Font.system(size:)` is FROZEN while `Font.custom(_:size:)` scales unbounded, and mixing
  them broke Dynamic Type across every screen. Both faces now scale against a shared text
  style. The SF helpers snap to the nearest system step, so `Font.sans(14)` renders at 15;
  Font Dubai and Inter Tight keep their exact size. `Font.glyph(_:weight:)` is the one
  deliberate frozen exception — **ARTWORK only** (map markers, the heart burst, avatar
  placeholders, tab bar icons), and text reaching for it is a bug. The tab bar has no
  labels (2026-09-27).
  - **Faces.** Every title and heading, Event, News and game card titles included, is **Font
    Dubai** (the app's own, one weight, `scripts/font-dubai/`) via `Font.display`, but for the Town
    feed's small Event row (SF Medium 17, town-feed 87) and News card (SF Semibold 17, news 02) and a Group page's name (SF Bold 28, start-a-group 15); button words and
    smaller headers are **Inter Tight** SemiBold via `Font.displaySemi` (OFL licence alongside;
    Jesse, 2026-11-02 and 2026-12-01); body/UI/data are Apple's **SF
    Pro** via `Font.sans*`/`Font.mono*`, with numbers tabular via `.monospacedDigit()` (BP Body,
    Fraunces and Jost left the app on 2026-11-18, BP app backlog 35). **Onboarding is the exception:** every word in
    `Features/Onboarding/`, the Welcome and Done included, is Apple's system font via
    `Font.apple`/`appleFont` (Jesse, 2026-11-09; BP app onboarding 34), but for its typed pages: their question,
    answer line and gender pills are Inter Tight SemiBold (Jesse's yes to mock v6, 2026-12-24; BP app onboarding 73),
    and so are the phone number's and its code's question and digits (BP app onboarding 82).
    **The share card is the other:** its words are Google Sans via `Font.shareTitle`/`shareLine`, as Luma's card
    (Jesse, 2026-12-26; BP app framed-card 09).
  - **PostScript names must be used exactly** `[prose]` — `FontDubai-Black`,
    `InterTight-SemiBold`. A wrong name falls back to the
    system font **silently**; `testEveryFaceIsBundled` catches it.
    `registerBlockPartyFonts()` registers every bundled ttf, so each face self-registers.
- **Brand artwork** `[prose]` — the app icon is Jesse's Icon Composer file
  `BlockParty/AppIcon.icon` (2026-12-18): **a house in Robinhood black `#1B190C` (2026-12-20) with a chimney on solid BP yellow `#FCE804`, curvy edges and round corners, the roof reaching past the walls (Dec 18, 2026; `curvy.svg` in BP app's `references/app-icon/chunky/`)**, lifted slightly (edge highlight, 25% neutral shadow), with dark, tinted and clear looks. Edit it in Icon Composer, never by hand;
  `LaunchMark` is its Default export inset 36 px (see `BlockPartyMark`). The joined
  `Wordmark` (2026-12-19) comes from `docs/brand/wordmark-joined.svg`; `docs/brand/README.md`
  says how to remake it.
  **Two views, two meanings:** `BlockPartyMark` is the app icon, field and all,
  squircle-clipped (launch loader, invite card); `BlockPartyWordmark` is the logo on the
  app's own page, ink on nothing, after the house in every tab's top row (`TopRow`). Every live brand
  surface uses the exact raster. On a wordmark re-export, regenerate `Wordmark` plus the
  waitlist site's favicons from the same master and re-measure `BlockPartyWordmark.aspect`
  (the script prints it).
- **`BlockPartyMetrics`** — four radii `[prose]`: `button` 12 (a rounded square, **never a
  pill**, with exactly one recorded exception — `PinDetailSheet`'s floating action bar is a
  Flighty-faithful capsule behind the `actionBarShape` constant, per `DECISIONS.md` §6, so
  do not "fix" it), `tile` 16, `card` 20, and `bento` 22, deliberately outside the 12/16/20
  scale for large gradient slabs. `bento` and `Motion.bentoExpand`/`tilePress` have one
  consumer left after the strip-down; **keep them** — they are the spec the parked tiles are
  rebuilt against. Search's measured radii (`searchField`, `logoTile`, `photoCard`) and the
  Event of the day poster's DICE corner (`poster` 10) sit beside them. Plus one neutral `CardShadow` (black @ 6%) and the map shadows
  (`mapFloatShadow`, `mapSheetShadow`).

**Raw colour is centralized by role, not banned outright.** `[prose]` Beyond
`BlockPartyColor`: `BasemapPalette.swift` (sage parks, blue water). Logo fallback art and the garbage-truck illustration
are content-specific exceptions. **Do not make the basemap grayscale** — that experiment
failed because the river and parks disappeared into the land. Category is carried by
the glyph, not colour, while live/active/selected state may use `Hue.accent`.

## Strategy playbook — `docs/playbook.md`

**Read `docs/playbook.md` ("Steal This") before design or launch-strategy work.** `[prose]`
Partiful is the north-star model (quiet action hierarchy, photography-forward content,
SMS-first not push-first); Front Porch Forum and Nextdoor set the community mechanics
(verified real-name signup, per-town go-live thresholds, seed content *before* users arrive,
no raw social feed). It is a dated document and parts of it are superseded — live Theme code
and `DECISIONS.md` win wherever they disagree.

## Loading, spinners and imagery

- **Loading is a skeleton, never a spinner, never a blank screen, and never a full-screen
  cover.** `[test]` Any surface waiting on a fetch renders placeholder shapes the size and
  position of the content that is coming, so the real data resolves *in place* with no
  layout jump. **The system already exists — do not write a new one:** `SkeletonBlock` /
  `SkeletonLine` / `SkeletonCircle` plus `.shimmering()` in
  `Features/Components/Skeleton.swift` (one masked light sweep for the whole group, GPU-only,
  phase-driven off the wall clock so every skeleton on screen sweeps in lockstep; Reduce
  Motion degrades it to a slow opacity breath), and the wrapper `FeedSkeletonSection` in
  `FeedStateViews.swift`. **`LoadingGuardTests` enforces this at the
  source level; if it fails, build a skeleton rather than adding yourself to its allowlist.**
  The rules:
  - Match the real layout closely enough that swap-in doesn't move anything.
  - A heading known before the fetch renders for REAL — only the unknown shapes stand in.
  - Cross-fade the hand-off keyed on the load flag (`.animation(Motion.smooth, value:
    model.loaded)` with `.transition(.opacity)` on both branches).
  - Mark placeholder shapes `.accessibilityHidden(true)`, or give the group one
    `.accessibilityLabel("Loading …")`.
  - **Don't flash** — if the data is already cached, render it directly rather than showing a
    skeleton for one frame.
- **`ProgressView` has exactly one legitimate use: an action already tapped, in flight,
  inside the control that started it.** `[test]` The onboarding Next bar (Log in, mid-request),
  `EditProfileView` and New post are the entire allowlist in `LoadingGuardTests` — there is no content shape
  to stand in for there. (`AddFormView` was a fourth until 2026-09-24, when posting was
  paused and the compose screens were deleted.) Content — a screen, a list, a card, a feed
  section, an image well — never gets a spinner.
- **There is no full-screen loading cover, and no tab-readiness plumbing.** `[prose]` It was
  deleted on 2026-09-21 because it had begun covering content that was already on screen: a
  slow network dropped a dark screen over a finished one. **A tab still fetching shows its
  own skeleton, for as long as it takes.** Do not reintroduce a readiness gate.
- **An event's picture is the photo Block Party keeps of its place, saved once, not a Google
  lookup.** `[prose]` (Jesse, 2026-10-16; MEMORY.md: Google at runtime cost about $40,000 a
  month at 10,000 users.) Each found event carries the registry entry it happens at
  (`club_events.place_entry_id`, set by the morning writer); `public.place_picture` picks that
  place's live photo from `public.place_photos`, else its logo, and the three card reads
  (`get_town_feed`, `get_my_going`, `get_my_saves`) send it as `place_picture`. The app maps it
  to `FeedCardImageSource.placePhoto` (with its credit chip: the site, or a free photo's author
  and licence) or `.placeLogo` (the logo on its Search backdrop, ink words), after an
  organizer's own photo and `KnownLocalPhoto`, and before ink. Photos come from the place's own
  website or freely licensed sources, picked by a person, shown before the owner replies and
  taken down on request; a refresh only proposes a swap (`status = 'proposed'`), Jesse's yes
  makes it live. The pipeline is BP app `~/Documents/designs/artifacts/place-photos/`.
  Search reads the same store (place-photos ticket 01): `CommunityAPI.getPlacePhotos` by
  `places.entry_id`, the cover on a food card with its credit chip, every photo on a business's
  page, and a park's by its `CityParks` id before its bundled photo. A place with none shows its
  logo on its backdrop, else its kind's glyph; Search asks Google for nothing.
- **A photo fills its frame around where the eye goes, not its middle.** `[prose]` (Jesse,
  2026-10-31: "the heads are so high up you cant see them".) `FeedCardURLPhoto` centres each
  photo on its faces, else on what Vision's attention saliency picks
  (`FeedCardImageLoader.focus(of:)`), found on the phone as it loads, so every photo gets it,
  the cloud's new Event photos included; nothing is saved. BP app's place-photos `focus.swift`
  draws the approval sheet with the same rule: change both together.
- **No Google Places in the app** `[prose]` (Jesse, 2026-11-01: "I don't want any of the
  Google photos anymore"): no Google photo, call or key. Every picture is a saved photo
  above, a logo, or a bundled image.
- **Bundling a local image is the narrow exception** `[prose]`, for a place with no saved
  photo: a hand-picked landscape in `Resources/Images` plus a `KnownLocalPhoto` entry,
  sourced from city or owner-supplied material (never a Google photo), recording the source
  and any permission caveat in the code comment.
- **Business logos are an OFFLINE pipeline, not runtime** `[prose]`, like the saved place
  photos above. Every logo lives in Storage, one folder per business:
  `places/<town>/<place_id>/logo-<hash>.webp` (Search's cut-out or 3D render, via
  `places.search_logo`) and `pin-<hash>.png` (the same logo on a white 256 px square, via
  `places.logo_url`, which onboarding's follow list falls back to when a place has no Search
  logo). BP app's `logo-3d` skill makes them and `logo3d.py publish` uploads them,
  points the rows at them and deletes the versions they replace. Don't bundle logos in the
  app (`DECISIONS.md` 2026-10-02, moved 2026-10-08).
