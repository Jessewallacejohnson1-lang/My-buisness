# Block Party rebrand — decisions and outstanding actions

This is the durable record for the identifier purge and the deliberately retained
historical/external references. Dated implementation sections below remain as history;
the 2026-08-09 decision in §1 supersedes their earlier keep-the-identifiers analysis.

---

## 1. Decided 2026-08-09 — full identifier purge

The original carve-out treated persisted identifiers as permanently frozen because a
rename would log out every existing install and erase local state. That analysis was
incomplete: it never considered a one-time migration that reads the old value, writes
the new value, then deletes the old value.

The app is pre-launch. At the decision point the production project had **4 auth
users, 2 active in the prior 30 days, and 1 town profile**. With such a small surface,
an explicit migration removes the data-loss risk and the App Store continuity cost is
known rather than speculative.

**Jesse's decision on 2026-08-09: full purge.** The accepted end state is:

| Identifier | End state |
|---|---|
| Bundle identifier | `Jesse.BlockParty` |
| Log subsystem | `Jesse.BlockParty` |
| Keychain account | `bp.session` |
| Product-namespaced UserDefaults | `bp.*` |
| Realtime topic | `realtime:bp-<table>` |

**No migration shim exists, and one is impossible.** The original plan was to preserve
user data with a read-old → write-new → delete-old migration. That plan was wrong, and
the reason is worth recording so nobody re-proposes it: iOS scopes `UserDefaults` to the
app container and Keychain items to an access group derived from the bundle id.
`Jesse.BlockParty` is therefore a **different app** with an empty container — it cannot
read anything `Jesse.Hygge` wrote. Bridging would require a shared keychain access group
declared in **both** builds, and the already-shipped build has none, which cannot be
fixed retroactively.

A migration was written, proven unreachable, and removed rather than shipped as dead
code. **Consequence: the rename is a clean break — existing installs re-authenticate and
re-onboard.** That was accepted because the app is pre-launch: 4 accounts, 2 active in
30 days, 1 town profile. It would not be acceptable after launch, which is precisely why
the rename happened now. Realtime topics are ephemeral and need no migration.

### OUTSTANDING console actions

1. ~~**Google Cloud:** add `Jesse.BlockParty` to the Places API key's iOS bundle-id
   restrictions.~~ **DONE — verified 2026-08-19**: a Places request with
   `X-Ios-Bundle-Identifier: Jesse.BlockParty` succeeds and a bogus bundle id is
   rejected 403, so the key is restricted and the new bundle is allowlisted.
2. **App Store Connect:** create the new app record for `Jesse.BlockParty`. This bundle
   change intentionally orphans the old listing and its TestFlight builds; they cannot
   be transferred to the new identifier.

These are external actions. No repository edit can substitute for either one.

---

## 2. Deliberate remaining references

- **The Expo twin is retired (2026-11-02).** Its `@hygge/core` package was the last live
  `hygge` name; a Swift comment that still names it is history, not a sync boundary.
- A handful of comments still name `hygge.*` to explain what the keys used to be and
  why nothing is migrated. Those are explanatory, not live identifiers.
- **`supabase/migrations/*` is applied history. Never edit it retroactively.** Old
  identifiers in those files record what actually ran. Consequently,
  `grep -ri hygge` will always find legitimate migration-history hits even after the
  application purge is complete; changing those files would falsify history and would
  not update production anyway.
- The shared Supabase project (`lxdgwhvqjqmqliobwjpi`) also contains an unrelated
  retired **Hygge Health** schema. Do not apply a blind repository- or project-wide
  replacement to another product's data.
- App groups, keychain access groups, associated domains, and URL schemes do not exist
  in this project. `DEVELOPMENT_TEAM = 5Z6CXL9QA8` and automatic-signing configuration
  remain unchanged.

## 3. `.gitignore` — secret paths repointed

`.gitignore` ignored `Hygge/Config/MapboxConfig.swift` and
`Hygge/Config/GooglePlacesConfig.swift`. After the folder rename those paths
must become `BlockParty/Config/...`, otherwise the **Mapbox token and Google
Places API key stop being ignored** and are one `git add -A` away from being
committed. Repointed as part of the rename.

---

## 4. Deferred branches

Two branches were NOT merged before the rebrand, by decision, because they
conflict on genuinely divergent map work rather than on anything mechanical:

- `feat/map-poi-markers` — Phases A–C, replaced `POILayer.swift` (Mapbox symbol
  layers) with SwiftUI view annotations (`POICluster`, `POIMarkers`,
  `SJMapView+POIClustering`).
- `feat/upcoming-personal-insights` — the Upcoming "personal town dashboard"
  remake (adds `SpotlightWheel.swift`); an earlier version of this work is
  already in `main` via `7cf6964`. Carries one map commit
  (`cc89eb2` Liquid-Glass chrome) which is the source of most of its conflicts.

Both must now be merged **across the rename**, so their paths will need
repointing. This was the accepted cost of not reconciling divergent map
architectures inside a rebrand task.

### Decided — POI rendering architecture
The **SwiftUI view-annotation rewrite** (`feat/map-poi-markers`) is the intended
future; `main`'s `POILayer.swift` is to be retired.

**Consequence for Phase 3:** the map reskin is deliberately limited to
token/colour changes (cluster fill, pin tint, control borders) that port cleanly
to either architecture. No structural map changes, because that code is being
replaced. Expect to re-apply the ink tokens to `POICluster`/`POIMarkers` when
that branch lands.

---

## 4b. Open design questions raised by going monochrome

These are consequences of removing the accent colour. None is a bug; each is
a judgement call for Jesse. **Do not "fix" any of them by reintroducing a
hue** — the fix, if wanted, is weight, size, value, or spacing.

### RESOLVED 2026-07-20 — the basemap is colourful again
Jesse's call: **keep the UI white/monochrome, but the map keeps real colour.**
Parks `#D9E8C8`, water `#A8D8EE`; land stays `Hue.paper` and buildings/roads stay
on tokens, so colour is spent only on the natural features that carry meaning and
ink markers still dominate.

The framing that makes this consistent rather than an exception-by-exception
carve-out: **the map is content, not chrome** — the same category as photography.
Chrome is monochrome; content keeps its colour.

The original grayscale attempt and its failure are recorded below, because the
reasoning still applies to any future "make it quieter" instinct.

### Superseded: basemap contrast — the grayscale attempt
The grayscale ramp is land `#FAFAF7` → parks `#EFEFEC` → water `#E4E4E0`:
about a 6% luminance spread. The Sauk River and the parks are visible but
faint, where before they were sky-blue and sage and read instantly. The map
is the one screen where the background *is* the content, so this is the
weakest point of the monochrome system. Widening to roughly water `#DDDDD8`
and parks `#E9E9E5` stays fully grayscale while letting them work as
landmarks again.

### The Saved pin is the weakest state
Pin state precedence (selected > live > saved > rest) is intact, but Saved
now differs only by a small bookmark corner badge and effectively disappears
in compact mode. Colour used to carry it. Needs a weight/size/fill treatment.

### Accepted, not fixed: POI dots below zoom 14.25
`PlaceCategoryMap.tint` collapses food and business to `Hue.ink` (they were amber
and indigo). Glyphs distinguish them, but glyphs only cross-fade in around the
awake threshold (`POILayer.revealAtAwake`, ~14.25–14.55), so at town-level zoom
the two families are undifferentiated ink dots where colour used to separate them.

Not fixed here on purpose. The only in-place fixes are lowering the awake
threshold — which changes tuned decluttering behaviour, outside a reskin — or
restructuring the Mapbox `circle-color` expression, which is work on
`POILayer.swift`, the file being retired for the SwiftUI-annotation rewrite
(§4). **Carry this into that rewrite:** the new markers need a non-colour way to
separate food from business at low zoom (size, or filled-vs-ring).

### Value now carries what colour used to
Several states are deliberately distinguished by value or weight alone:
- Calendar: days with happenings are `ink`, empty days `inkSecondary`. This
  was a real regression when both were `ink` (fixed in `dc1c467`) — upcoming
  events had become invisible in the grid.
- `InlineAction` success vs error: both `ink`, separated by the check /
  exclamation glyph and bold copy.
- Login success vs error messages: same treatment.
- Destructive actions: the row label loses its red, but the confirmation
  dialog still uses SwiftUI's `.destructive` role, which iOS renders red
  outside our theme — so the warning survives where the decision happens.

## 5. Deferred / out of scope for this rebrand

- **Dark mode.** The `Hue` tokens carry dark values, but dark-mode checks wait until Jesse
  picks them back up (MEMORY.md, 2026-09-24). There is also a pre-existing Dark Mode tab-bar
  contrast bug noted on the map branch.
- **A single accent colour — RETIRED.** Plum `#8E3B6B` is gone from the code. The one
  accent is the brand yellow `#FCE804` (`Theme/BlockPartyColor.swift`), small by rule; plum
  is never used or mentioned again (MEMORY.md).
- **App Store distribution work.** The original plan deferred a listing rename. The
  2026-08-09 bundle-id decision supersedes that plan: a new App Store Connect record is
  now required and remains outstanding in §1, along with marketing assets, screenshots,
  and the App Store description.
- **App icon pixels.** The old 1024×1024 `AppIcon.png` had the "Hygge" wordmark
  baked into the image — the one rebrand artifact a grep could never catch.
  Replaced in Phase 4 (`4a0fd09`).

  The supplied artwork needed mechanical correction first: it was 1092×1092
  with rounded corners, a drop shadow, and ~200px of outer margin baked in.
  iOS applies its own superellipse mask, so shipping it unmodified would have
  double-rounded the corners and left a shadow ring and grey margin inside the
  tile, shrinking the mark by roughly 15%. It was remapped so the rounded card
  fills the full canvas (mark at 64.6%, centred), output 1024×1024 8-bit RGB
  with no alpha. **If the icon is ever re-exported, export it full-bleed** —
  no rounded corners, no shadow, no transparency.

  **Replaced again 2026-08-07** with the new Block Party logo: the script "BP"
  monogram wearing a striped party hat, with confetti — coral-orange and purple
  on a near-black tile. The supplied render was 1254×1254 with the tile floating
  on pure black; the tile face was measured by luminance (the face vignettes to
  ~1.5 luma, the void is ~0.1), the largest centred square cropped full-bleed
  with a 1% edge inset, output 1024×1024 8-bit RGB, no alpha. `LaunchMark`
  (72/1024 inset crop) and `MarkTemplate` (alpha = artwork coverage) were
  regenerated from the same pixels, and the sizing constant was re-measured:
  `inkFraction 0.7511` → `contentFraction 0.8273` (the lockup = letters + hat,
  confetti excluded so placements don't undersize the letters).

  **Replaced again 2026-08-12** with Jesse's supplied geometric lowercase `bp`:
  coral-orange glossy letters on a near-black glass tile. The original 1254×1254 RGB
  PNG is preserved byte-for-byte as `docs/brand/source-render-1254.png`. The measured
  tile bbox is `(81,56) 1087×1132`; the largest centered 1087px face crop starts at
  `(81,78)` and is high-quality-resampled to the required opaque 1024px app icon.
  `LaunchMark` and `MarkTemplate` were regenerated from those same pixels, the Apple
  0.2237-corner mask simulation passed, and `contentFraction` is now `0.8591` (756px
  of the 880px launch asset). Live brand surfaces use the exact full-colour raster—no
  tinted or redrawn substitutes—so its gloss, bevel, texture, and spacing stay intact.
  **Replaced again 2026-08-25** with the wave figure: a painted black figure, arms
  raised, inside three concentric yellow broadcast arcs on warm paper, shipped 1:1
  from the painted render (`contentFraction 0.9727`, and the `LaunchMark` inset moved
  72 → 36 because 72 clipped the art). This entry is written after the fact; that
  revision shipped without one.

  **Replaced again 2026-09-19** with the current wordmark lockup: black
  `BlockParty.` on a yellow field. Jesse cut the wave figure outright ("remove that
  logo with a person, totally delete it"), so its master was deleted rather than
  retired in place, along with the coral-era `source-render-1254.png`,
  `block-party-mark.svg`/`.json`, and the unreferenced `MarkTemplate` /
  `LaunchWordmark` imagesets. The new art is flat two-colour, so the export changed
  shape: `scripts/brand/wordmark.py` resolves every master pixel to an ink-coverage
  value and writes all three assets from it — `AppIcon` (1024², opaque),
  `LaunchMark` (the 36/1024 inset crop, 880²), and, new, `Wordmark` (the letterforms
  tight-cropped with the field resolved into alpha, template-rendered). That alpha
  export is what let the Today bar stop shipping the logo as a square tile.
  `contentFraction` is now `0.9014` (1051 px of the 1166 px crop) and
  `BlockPartyWordmark.aspect` is `4.8657`. **The accent yellow was re-sampled with
  the art**: `Hue.brandYellowHex` `#F2B800` → `#FCE804`, the modal pixel of the
  field. The rule did not change — the accent is the logo's yellow — the logo did.

- **Superseded test note:** at the time of the original rebrand, `HyggeTests/` was
  inert and had no project target. It has since become the wired `BlockPartyTests`
  target with active coverage; do not treat the old statement as current setup advice.

---

## 3. Migrations applied 2026-08-09 — and the one deliberately split

Applied to `lxdgwhvqjqmqliobwjpi`, in this order, each verified before the next:

1. `board_items_news` — `image_url` + `fetched_at`, the `board_sweeps` table
   (authenticated read only, no client write path), and the backfill that
   published 30 real non-civic staging rows. Town Notes pool is now 41; the 23
   civic rows stay held back for the Civic tab.
2. `posting_dismissals` — own-row RLS mirroring `event_saves`. For You's dismiss
   now persists.
3. `rename_hygge_place_ids` — 62 synthetic ids `hygge-stjoe-*` -> `stjoe-*`,
   sources -> `bp_research` / `bp_curated`. 29 Google `ChIJ*` ids untouched, and
   all 77 `logo_url` values survived (they key off the row uuid, not `place_id`).
4. `trivia_schema` — `correct_idx`, the widened `kind` check, per-lane unique
   indexes, `claim_trivia`, `touch_stats` and `trivia_streak`.
5. `trivia_seed` — 30 questions, all with answers. Today's is claimed.
6. `briefing_touch_excludes_trivia` — see below.
7. `spotlight_weeks_archive` — the archive table, `subject_type`, and a backfill
   of one row per historical ISO week.

### Two authored redefinitions were NOT applied as written

Both `20260809300000_trivia.sql` and `20260809210000_weekly_spotlight_rotation.sql`
rewrite a whole live function. **Neither authored copy matches what is deployed.**

`get_today_briefing` live has a `touch_tally` lateral join — "one grouped scan,
not one count per option" — that the authored copy does not. Applying that file
verbatim would have silently reverted the optimization while looking like a
feature migration. Instead, `briefing_touch_excludes_trivia` reads whatever is
actually deployed, rewrites the single predicate it needs
(`and dt.kind in ('poll','history')`, so a claimed trivia row is never served to
the poll card), and refuses rather than guesses if that predicate is not found.
Verified after: patch present, tally preserved, length +45 chars.

`compose_briefing` is **still the daily rotation.** Its rewrite is the half of
the weekly-spotlight migration that was not applied, for the same reason: it is a
170-line replacement of a live 4KB function and it has not been diffed against
what is deployed. Consequence: `spotlight_weeks` exists and is backfilled, but
nothing writes to it yet and the spotlight still changes daily. The client-side
week key and the "week of August 3" label are already correct, so this is a
server-side rotation change only.

**Rule going forward: never apply an authored `create or replace` of a live
function without diffing it against `pg_get_functiondef` first.** This batch
produced two that would have regressed live behaviour.

---

## 6. Decided 2026-08-13 — map pin-detail sheet (map polish Phase 3)

- **Status-card tint is one token — RESOLVED 2026-08-14: the BP mark's orange.**
  The Flighty-anatomy pin sheet's status card routes its wash through
  `Hue.statusTint` (`Theme/BlockPartyColor.swift`). Jesse's call: use the logo's
  orange. The mark's lockup samples to `#F78067` (mean of the render's saturated
  coral pixels); the token holds that hue mixed to a pale wash, `#FDECE8` — the
  Flighty pale-card treatment in our coral, AA-checked for the card's ink and
  `inkSecondary` text. Header dot/word stay ink. Note:
  this is a *derived-from-the-mark* coral, distinct from the retired banned
  `#FF6B57`; the derivation was Jesse's explicit decision, not a precedent for
  reviving the coral ramp elsewhere.
- **The sheet's action bar is a PILL — a deliberate brand exception.** The brand
  rule stays "buttons are 12pt rounded squares, never pills"; Jesse chose the
  Flighty-faithful capsule for this one floating bar. It lives behind one
  constant (`PinDetailSheet.actionBarShape`) with a `.roundedSquare` variant one
  line away; both variants were screenshotted at the decision.

---

## Decided 2026-09-20 — the Alta nav-chrome pass

Jesse supplied a Mobbin frame of the **Alta** iOS app and asked for three things: the
magnifying glass copied 1:1 into the top-left corner, the map button slid left with a
notifications bell taking its place, and a larger yellow "Create" circle in the centre
of the tab bar, "exactly like the reference except it is BP yellow".

The frame was pulled at native resolution and scanned rather than eyeballed. Every
measurement, the scanners, and the raw frame live in **`refs/chrome/`**.

### What the reference actually showed, against the brief

Three differences, all measured, all of which changed what got built:

1. **The bell carries no red dot.** A colour census over the mark returns only black,
   white and antialias neighbours, in both available frames. A 1:1 copy therefore has
   no badge — and the app has no notifications feature to badge honestly, which is the
   "fabricated counts" DESIGN.md already bans. **Built without the dot.**
2. **Alta's top bar has no magnifier at all** — its top-left mark is a calendar, and
   the magnifier is the fourth *tab-bar* slot. "Copy it 1:1" can only mean the drawing;
   the placement and the size were fresh calls either way.
3. **Neither mark is an SF Symbol**, and not by a weight either. `magnifyingglass` has
   no inner reflection arc and is 50% heavier relative to its lens (0.264 vs 0.176);
   `bell` has a crown nub Alta lacks and a skirt that flares continuously where Alta's
   wall is dead vertical. Both fail the silhouette test the `MapPinShape` comment
   already applies, so both are **drawn in-house**, in the same ratio-space idiom.

### The two places the reference could not be followed

- **The plus is ink, not white.** #FCE804 has a relative luminance of 0.784. White on
  it measures **1.26:1**; the dark ramp's `Hue.ink` measures **1.11:1**; only the light
  ink clears, at **15.0:1**. Swapping black for yellow forces the glyph to invert.
  `CreateDiscContrastTests` pins this, both counterfactuals included.
- **The bell is a bare mark, not a disc.** Geometry, not taste: the 150.8pt lockup
  claims 75.4pt either side of the midline, and a second 50pt disc trailing takes the
  clearance to **−11.9pt at 375 and −2.9pt at 393**. Bare glyphs run **+6.1 / +15.1**.
  The reference draws its top-bar marks bare too, so fidelity and arithmetic agreed.

### Structural calls

- **Create is not a fifth `Tab` case.** `Tab` is `Int`-backed and its rawValue is what
  picks the page-slide direction; a case with no screen would corrupt that silently.
  `BlockPartyTabBar` writes its five children out longhand instead.
- **The tab bar's height did not change.** The 40pt disc is centred on the 23pt icon
  lane and allowed to overflow it — which is what the reference does, and what keeps
  all five labels on one baseline and the ratchet's bar geometry where it was.
- **Search and the bell open a reserved screen, not a dead tap.** Neither feature
  exists. `ReservedScreen` is the same call `BlankTab` already makes for the unbuilt
  tabs: a named, empty room reads as reserved where a dead control reads as broken. It
  is scaffolding with a half-life — when the real screens land, its last caller goes.

### Left open, deliberately

- **Glyph weight.** `MapPinGlyph` draws 2.088pt of ink; the two new marks draw ~1.38pt
  at reference size. All three now sit in the same 58pt bar. Shipped at true 1:1 so the
  decision gets made on a screenshot; the three ways out and their arithmetic are at
  the foot of `refs/chrome/REFERENCE-SPEC.md`.
- **The map disc in Dark Mode** renders `Hue.ink` over `Hue.mapWash` on dark glass at
  roughly **2.19:1**. Pre-existing, not introduced here — but the crisp new bell beside
  it now makes the muddiness obvious, so it wants its own pass.

## Decided 2026-09-21 — loading is a skeleton, and the loading screen is gone

The rule had been written down in `DESIGN.md` and `AGENTS.md` for months and was not
true in the app. Two things contradicted it: a dark full-screen cover, and five spinners
standing in for content. Both are now gone.

### The cover was covering finished screens

`TabLoadingCover` — a dark field, wordmark, rainbow-wave indicator and rotating facts —
was hung over any tab whose content had not reported ready within 3s, and held for at
least half a second once shown. The readiness signal came from a SwiftUI preference,
`TabReadyPreferenceKey`, published by three tabs.

The Town tab's signal was `controller.briefing.hasLoaded`. But the briefing module
registry is empty (`modules ?? []`), so the briefing renders nothing, and what the tab
actually shows is `DailyFeedColumn(items: DailyView.currentItems)` — static local data,
no fetch, an empty array in Release. So the tab reached its final visual state on the
first frame and then, on a slow network, had a dark screen dropped over it three seconds
later. The cover was not hiding a half-built screen; it was hiding a finished one.

That is not a tuning problem. A cover is a promise that something better is coming, and
on the one tab that showed it most, nothing was. Deleted: `TabLoadingCover`,
`TabLoadingHost`, `RainbowWaveIndicator`, `TabReadiness.swift`, all three `.tabReady(…)`
call sites, and `MapModel.styleLoaded` / `markStyleLoaded()` with the map's
`.onMapLoadingError` hook, which existed only to lift the cover when tiles failed.

`LaunchLoaderView` and `GarbageTruckIcon` went in the same pass — reachable only by
`-show-loader` since the launch splash was removed on 2026-09-18. `LoaderBlockPartyMark.swift`
did NOT go: it defines `BlockPartyMark`, which five live surfaces use. It moved to
`Features/Components/BlockPartyMark.swift` so its name stops referring to a deleted screen.

### The map gets nothing

A map has no content shape to stand in for — a skeleton of a map is a drawing of a map.
Mapbox paints its own basemap as tiles arrive, and `SJMapView` already owns its error and
offline surfaces. So the map tab shows the map, painting.

### Five spinners became skeletons

`BoardView`, `ModerationView`, `FeedCommentSheet`, `FeedInterestEditorDestination`, and
the `AsyncImage` `.empty` case in `ProfileAvatar`. Each renders placeholder shapes in its
own real layout, so content resolves in place. Where a heading was already known before
the fetch — the board's three section titles, the review queue's section label, the
editor's screen title — it renders for real; only the unknown shapes stand in. That is
what `FeedSkeletonSection` was built for, and this is its first live use.

`ProgressView` keeps exactly one job: the busy state of a control the user already
tapped. `LoginView`, `AddFormView`, `EditProfileView`, `InlineAction`.

### Why a test and not a note

The debt list in `AGENTS.md` named all five of these spinners and sat unactioned long
enough that new screens copied the pattern from them. A written rule that is not enforced
decays into a description of what the code used to aspire to. `LoadingGuardTests` scans
the source: it fails on `ProgressView` outside those four files, and on any return of the
cover or its readiness plumbing.

### Left open, deliberately

`BriefingSkeletons.swift` stays written and unmounted. The briefing registry is empty, so
mounting them would mean inventing a wait that does not exist. `SkeletonGalleryPreview`
remains their only caller; `FeedModuleColumn` carries a comment pointing the first
briefing module at them.

## Decided 2026-09-24 — Create removed, posting paused

Jesse paused posting. Nothing in the app opens a composer any more, and there is no
replacement entry point. The tab bar is back to **four even slots built from
`Tab.allCases`**, the shape it had before the Alta pass (`9544115^`); `TabBarTests` pins
the four destinations in order and one slot per `Tab`. The Alta section above stays as
the record of why Create was added.

**Superseded 2026-09-25:** still four slots from `Tab.allCases`, but no longer that bar's
shape. They sit on Apple's measured glass capsule under a Selection bubble and a Lens;
see *Decided 2026-09-25* below.

- **Token rename, same colour.** `Hue.createDisc` / `onCreateDisc` / `onCreateDiscHex`
  became `Hue.brandDisc` / `onBrandDisc` / `onBrandDiscHex`, and `CreateDiscContrastTests`
  became `BrandDiscContrastTests` (same pbxproj IDs, same four pinned numbers). The Town
  bar's map disc is the ONE control that wears it, still exactly `#FCE804`
  (`TownBarTests.testMapDiscIsExactBrandYellow`).
  **Superseded 2026-09-25:** the map disc is no longer the only one. `brandDisc` also
  fills the selected tab-bar icon (Jesse); see *Decided 2026-09-25* below.
- **Deleted:** `Features/Add/` (`AddView`, `AddFormView`, `AddModel`, `AddKind`),
  `ComposeSpeedDial` (with `SpeedDialItem` / `SpeedDialAction` / `SpeedDialAnchor`),
  `VenueAutocompleteField`, the town menu's "Add an event" row, `HomeView.onCompose`,
  `TodayFeedView.onCompose` and its plus, the day sheet's "Add to today" button with its
  `.callToAction` anchor, `cta` fixture state and `cta*` metrics, `YourDayRailCopy.addTile`,
  and the `-open-speeddial` / `-speeddial-loop` flags.
- **Back-end writes left dead, deliberately not touched.** Their only callers were the
  deleted composer: `CommunityAPI.addEvent`, `.addTrail`, `.submitClub`;
  `Storage.uploadEventImage`; `NewEventInput` / `NewTrailInput` / `ClubInput`;
  `KnownVenues.suggestions`; `GooglePlacesService.autocomplete`. No Supabase, RLS,
  migration or edge-function change. When posting returns, these are the starting point.
- **Carried through the `chore/instruction-system` merge.** That branch moved the
  AGENTS.md prose into `docs/rules/architecture.md`, `docs/rules/design.md` and
  `docs/rules/map.md`; these edits landed there when `origin/main` was merged into
  `feat/remove-create`, and AGENTS.md is regenerated by `scripts/bp_rules.py build`.

## Decided 2026-09-25 — the event card tracks its own touch-down

**Superseded 2026-12-08 (BP app town-feed 86):** Town cards hold still under a finger, so
`FeedTouchDownTracker` and `FeedMotion.quietPress` are gone. `PhotoDoubleTap` below stands.

The Town event card's host row, photo and going line are one link to the event page, and
the whole card squishes by `FeedMotion.quietPress` on touch-down (event-detail Phase 1).
What Jesse approved is the behaviour: the whole card squishes on touch-down, and a photo tap
opens the event after the double-tap window, cut to ~0.3 s, while a double tap still likes.
Two UIKit recognizers are the implementation choice that follows from that. Together they
are one deliberate exception to the "no card-level gesture in a scroll view" rule in
`docs/rules/swift-traps.md` and the `FeedMotion.swift` header.

- **`FeedTouchDownTracker`** — a `UILongPressGestureRecognizer`, `minimumPressDuration = 0`,
  on the link. It only observes: its delegate recognizes simultaneously with every other
  recognizer and `cancelsTouchesInView` is off, so the feed's pan, the link and the photo's
  double tap all still get the touch. It lets go after a 10pt slide, so a drag that becomes
  a scroll releases the squish. It exists because the photo's double tap holds the link's
  own `isPressed` until it fails, so a `ButtonStyle` press reached the photo late or never.
  A SwiftUI `LongPressGesture` in its place, even `.simultaneousGesture`, stopped the feed
  scrolling and turned a drag into a push (recorded 2026-09-25); the UIKit one scrolls.
- **`PhotoDoubleTap`** — a two-tap `UITapGestureRecognizer` whose window closes 0.2 s after
  the first lift, attached to the photo with `.gesture`. The exception covers it because a
  UIKit tap fails as soon as the finger moves, so it never competes with the scroll. The
  link waits for it to fail, so the window is a single tap's delay: lift to push median
  0.29 s (0.248–0.347 s over six recordings). Jesse asked for ~0.3 s. Unrecorded
  observations, not evidence: a 0.25 s window gave 0.36–0.43 s, the host row 0.02–0.04 s,
  and SwiftUI's `SpatialTapGesture(count: 2)` 0.50–0.53 s. A double tap whose second touch
  comes later than 0.2 s after the first lift reads as a tap and opens the page.
  `EventCardPhotoTapTests` proves a double tap likes and never pushes; with the recognizer
  removed, it fails.
- **The squish stays a `.scaleEffect`.** Even at scale 1 it stops SwiftUI pixel-snapping the
  card, which draws the cropped Memorial Park photo half a pixel softer in the DEBUG
  `-today-feed-preview`, and nudges the going line 1 px at some Town scroll depths. Jesse
  accepted both over a Metal squish, which, switched off at rest, still re-rendered the
  card's icons and avatar and moved every event-card screen.


## Decided 2026-09-26 — the stack keeps its swipe back with the bar hidden

The event page hides the system navigation bar, as the shell does, so neither shows a
title or a "Done". Hidden on the pushed page too, UIKit refused every swipe back on iOS
26.5; with the bar shown the same recorded swipe followed the finger (event-detail
Phase 3). Two recognizers do that swipe: `interactivePopGestureRecognizer` from the
leading edge, and `interactiveContentPopGestureRecognizer` anywhere else on the page.
`SwipeBack` in `RootView.swift` becomes the delegate of both. It lets them begin whenever
there is a page to go back to and no push or pop is running, and, only while there is a
page to go back to, it makes a horizontal scroll view's pan (paging, or content wider
than the view) wait for the edge one to fail, so an edge swipe that starts on the photo
carousel pops the page. Vertical scrolls never wait on it, and at the root nothing does.
(Until 2026-09-27 the code applied that wait to every scroll view at every depth, the
feed's included, which this entry and the comments never said; the result debate caught
it.)

- UIKit's header says these recognizers should only be used for failure requirements, so
  replacing their delegate is a deliberate exception. It is scoped to the one app-level
  `NavigationStack`, and at the root (`viewControllers.count == 1`) both refuse, as UIKit
  did. That is a defensive guard against the known root-pop freeze; the freeze did not
  reproduce on iOS 26.5.
- The first version restored only the content recognizer, and an edge swipe over the
  photo carousel rubber-banded the photos instead of popping (independent review,
  2026-09-26). `EventCardPhotoTapTests.testEdgeSwipeOverTheHeroPopsAndTheRootStillPushes`
  now proves the edge swipe on the hero pops and a swipe at the root leaves the stack
  pushable; it fails with the edge recognizer's delegate removed, and again with the
  priority over the scroll pan removed. It launches with `-event-page-two-photos`, a
  bundled second photo in place of Google's, so the carousel it swipes over is there
  with no network; it used to skip itself when Google sent no venue photo.
- AXe's simulated touches never start the edge recognizer (logged: it receives the touch
  and never asks to begin), so on the simulator an AXe "edge" swipe only reaches the
  content recognizer, which yields to the carousel. XCUITest's drags do start it; the
  slow, fast and reversed-halfway edge swipes were recorded from XCUITest.
- Recorded: an edge swipe on the hero follows the finger, pops, and turned back halfway
  leaves the page; a right swipe on the page body pops it; a right swipe that starts on
  photo 1 away from the edge rubber-bands the carousel (Jesse approved); a right swipe
  from photo 2 goes back to photo 1.
- Jesse approved `SwipeBack` on 2026-09-26. The real-device check is still owed, at the
  event page's Gate 2.

## Decided 2026-09-27 — every saved bookmark is the brand yellow

Jesse, over the event-detail build: the event page's saved bookmark fills with the brand
yellow exactly (2026-09-24), then the Town card's (2026-09-26/27), then **every saved
bookmark in BP** (2026-09-27, the result debate). That makes the saved bookmark the third
use of `Hue.brandDisc` #FCE804, after the Town bar's map disc and the selected tab-bar icon,
and takes "saved" off the plum `Hue.accent`'s list.

- **One view draws it: `BookmarkGlyph`** (`Features/Components/ExploreKit.swift`), the
  yellow `bookmark.fill` inside the ink `bookmark` outline. It is on the feed cards'
  action row (events and postings), the event page's top circle, the map's pin sheet
  (plum until now), the map pin's saved badge (ink until now) and `SaveBookmarkButton`
  (ink until now; on no screen today, so `BrandDiscContrastTests` renders it). The fill
  is `brandDisc`, never `Color(hex: Hue.brandYellowHex)` at a call site.
- **The outline is ink**, the stroke Jesse's first answer guessed so the yellow reads on
  white; nobody has asked to change it.
- The glyph is one compositing layer: the pin sheet's action bar casts `mapFloatShadow`
  over its whole content, and per layer the outline's shadow fell on the fill and turned
  it #F9E504.
- `docs/rules/design.md`, `DESIGN.md` and the `Hue` comments say the same.

## Decided 2026-09-27 — the tab bar copies Instagram's, with BP's icons

Jesse recorded Instagram's iOS 26 bar and asked for it 1:1, keeping BP's icons, every icon
black, and Instagram's colours (Check-in 1, 2026-09-27). The recording, its frames and the
measured values are in `/Users/owner/BP app/references/instagram-tab-bar/`; every number
is a `TabBarMetric` constant with its source. Still BP's own bar, for the reason below.

- **Icons only, all ink, the selected one filled.** No labels (`Font.tabLabel` is deleted)
  and no yellow: `brandDisc` is back to two uses. The symbol swaps with no animation; under
  the tab switch's spring the outline and the fill blended into a grey blob.
- **Instagram's geometry:** 60pt tall, the slots split the capsule evenly inside a 9pt side
  inset, the bubble one slot wide and 50pt tall, the icons 22pt boxes.
- **Instagram's colours:** the bubble is black at 13% (0.87x the glass); the white layer
  behind the glass dropped to 30%, which read 188–194 over a near-black photo against
  Instagram's 192 over black, and never flipped over the recorded flick (lowest 183).
- **It shrinks while the Town feed reads down**, to 0.84x on a critically damped 0.3s
  spring, on the top bar's own come-and-go (`TabBarCompactKey`), and a finger on it
  brings it back to full size while it is down. The way back on a scroll up is GUESSED:
  Instagram's recording never scrolls up.
- **The Lens is clear glass again**, which is what the 2026-09-25 build could not do. It
  sits straight under the finger and never travels; the grey bubble does the sliding and
  takes over in the same frame on release. It stays mounted at zero size between touches:
  inserted fresh, it drew two frames late and left the touch-down bare.
- **Pressed, it lightens as Instagram's does** (Jesse, Check-in 2): the bar's glass is
  Apple's interactive glass, which draws the press swell itself (the hand-made swell is
  gone: the two together reached ~1.08x against Instagram's 1.044x), and the white layer
  behind it thickens from 30% to 40% under a finger. Over a dark photo the pressed bar
  measured +18 to +20 lighter; Instagram's measured +14 to +47.
- **You shows the neighbour's photo** (`TabAvatar`, from Your profile, `ProfileModel`, read
  once at launch; BP app codebase-health-2 09 retired the re-read on every tab change), the person icon while it
  loads, when it fails or when there is none. No red dot: the Town bar's bell covers notifications. The ink ring on the
  selected photo is GUESSED; the recording never selects that tab.

The 2026-09-25 entry below stays as the record of the glass work this builds on; its
yellow, labels, sizes and grey Lens are superseded by the list above.

## Decided 2026-09-25 — BP keeps its own tab bar, restyled to the glass Reference

Jesse supplied a Tripadvisor frame from Mobbin (the Reference) and asked for its glass
tab bar in BP's black and yellow. Plan: `~/Documents/archive/agent-os/plans/archive/2026-09-25-glass-tab-bar.md`.
Every number lives in the code, `TabBarMetric` and `BlockPartyTabBar` in
`BlockParty/App/RootView.swift`, and each comment says whether the value was measured,
estimated or guessed, and where from. The raw evidence (the Reference, Apple's `TabProbe`
bar, recordings, contact sheets and `MEASURED.md`) sits in
`/Users/owner/BP app/references/tab-bar/`; `refs/chrome/REFERENCE-SPEC.md` (*Tab bar*)
lists the sources.

**Approved by Jesse at Gate 2, 2026-09-26** ("I agree with all"): keep the white layer
behind the glass, the Lens as the grown grey bubble, the press swell, the bubble's
darkness on white pages, and the `house.fill` door cut-out.

### Why not Apple's `TabView`

Jesse rejected it. Over dark photos Apple's bar flips its glass to the dark state and its
ink to white: 20 flips in one slow scroll of the Town feed, and nothing pins it. BP's bar
is hand-built so the ink never changes, whatever sits under it.

### What was built

- **Capsule:** Apple's measured size, the same gap from each side and from the physical
  bottom edge, at both measured widths. It never hides on scroll. `TabBarMetric` holds
  the geometry, capsule-local; `TabBarTests` pins the tab centres to Apple's at both
  widths.
- **Glass:** `.glassEffect(.regular)` with a white capsule (`Hue.surface.onLightCanvas`)
  BEHIND it, and a thin white rim. The underlay exists because the plain glass flipped
  too: over a near-black feed card (Town at `-feed-scrolled-y 1200`, measured 2026-09-26)
  it went to its dark state with the ink invisible, and no colour-scheme pin stopped it.
  The strengths that flipped and held, and the margin shipped, are in the comment on
  `TabBarMetric.glassUnderlay` and the underlay in `BlockPartyTabBar`.
- **Ink:** fixed #111111 (`Hue.ink.onLightCanvas`) on every icon and label. Adaptive
  `Hue.ink` drew white, because flipped glass hands its items a dark trait.
- **Selection bubble:** translucent black over the glass, matching the Reference's
  bubble-to-bar brightness ratio. Its size, inset and width rule are `TabBarMetric`'s.
- **Selected icon:** Apple's reveal, icon drawing only (Jesse, Gate 1). A solid #FCE804
  filled symbol (`Hue.brandDisc`) is masked to the moving bubble over the ink outline, so
  mid-slide the yellow shows only inside the bubble. Labels are never revealed and stay
  #111111. No bounce, no colour animation.
- **Labels:** SF Pro, Medium (Semibold selected), frozen via `Font.tabLabel(selected:)`,
  as Apple's are.
- **One touch drives the bar.** On touch-down (a plain tap included) the Selection bubble
  lifts into a Lens: the same grey capsule grown to Apple's measured Lens size. It follows
  the finger, clamped a little past the end centres; icons magnify by distance from it;
  the whole bar swells while pressed (measured). After a tap the Lens keeps its size until
  the bubble lands; after a drag it shrinks back quickly, as Apple's does. Growth is a
  critically damped spring fitted to Apple's measured touch-down, scoped to size only.
  Travel is a critically damped spring fitted to Apple's arrival time (an earlier
  underdamped spring arrived late and overshot). Every value, with its measurement, is a
  `TabBarMetric` constant.
- **Why the Lens is grey, not clear glass like Apple's:** a `.glassEffect` capsule draws at
  its final layout position, so it jumped straight to the finger while the bubble and the
  yellow slid across the bar behind it (result debate round 2, 2026-09-26). The plan's
  fallback is the dark pressed capsule, and that is what shipped.
- **No cancel zone.** Apple's bar switches on a release far above it (measured; see
  `TabBarMetric.tab(atX:capsuleWidth:)`), so a release picks the tab nearest the finger's
  x, however high the finger is.
- **No dim band** (Jesse, Gate 1). The Reference's full-width darkening behind the bar is
  Tripadvisor's, not iOS's.
- **Reduce Motion:** no Lens, growth, magnification or swell; on a change the bubble and the
  yellow crossfade from the old tab to the new on the page's short ease (recorded
  2026-09-26).
- **Accessibility:** `TabPressStyle` and the four per-tab `Button`s are deleted. The bar is a
  tab-bar container (`.isTabBar`) whose synthetic children are exactly four tab elements
  over the slots, `.isSelected` on the current one, each with its own action (snapshot:
  Town/Daily/Business/You, one selected). Each slot keeps the long-press large content
  viewer (verified at AX3 on the eyes sim, 2026-09-26: a long press on Daily shows the
  enlarged "Daily").

### Not built

- Apple's post-tap squash wobble: its bubble lands squashed and settles about a second
  after the tap (measured on `TabProbe`; the numbers are in `refs/chrome/REFERENCE-SPEC.md`,
  *Measured on Apple's bar, not built*).
- A haptic per tab crossed while scrubbing. The release already ticks once on a real
  change, so a crossing tick would double on landing.

### Recovering the old bar

The bar before this one (four `Button`s, a `Hue.fill` matchedGeometry pill, the 0.92 press
squish of `TabPressStyle`, `Hue.inkSecondary` for unselected tabs) is recoverable with:

```bash
git show 0348d20:BlockParty/App/RootView.swift
```

`BlockPartyTabBar` is at lines 531–611 of that file and `TabPressStyle` at 616–624.

## Decided 2026-10-02 — Search's logos are bundled with the app (moved to Storage 2026-10-08)

- **Moved 2026-10-08 (Jesse: "why not just organize in database?", then "yes"):** every
  logo now lives in Storage, one folder per business, `places/st-joseph/<place_id>/`:
  `logo-<hash>.webp` (Search's cut-out or 3D render) and `pin-<hash>.png` (the same logo on a
  white 256 px square, for the map's pins and the town rain). `places.search_logo` (jsonb:
  url, hue, chroma, d3, rank, wall) and `places.logo_url` point at the current files;
  migration `20261008000000`. The working files behind each logo (the business's own file,
  every 3D try, the detail list, notes.json with the choices) sit in the private
  `place-sources` bucket under the same folder. BP app's `logo3d.py publish` writes all of
  it and deletes superseded versions, so a swap no longer waits on an App Store release.
  Search loads its logos through `POILogoCache`, the map's cache (disk-backed, immutable per
  URL): the first open needs the network, as the places rows already did. The bundled
  `Resources/SearchLogos` and the 256 px favicon pipeline (`fetch_place_logos.py`,
  `logo_montage.py`, `upload_place_logos.py`, the `place-logos` bucket) are gone. The 8
  places with a pin but no Search logo keep their old pin, cut clean (`flat.json`
  `pin_only`). Everything below is the history.

Search draws each business's logo cut out and centred on a photo-shoot backdrop in its own
hue, and seven of them as checked 3D renders (the `logo-3d` skill in the BP app folder).
Those files are made offline (`designs/artifacts/search-tab/build.py <dir>` exports them)
and ship in `BlockParty/Resources/SearchLogos`, keyed by `places.place_id`, with
`search-logos.json` holding each one's hue and the mockup's row order. Jesse chose bundling
over a database change ("yes", Check-in 1): no live migration, no new Storage paths.

- **The exception:** design.md's rule that logos come from `places.logo_url` at runtime
  still holds for the map's pins. Search's cut-outs and 3D renders are different files from
  those 256 px favicons, so they don't fit that column.
- **The cost:** a business that changes its logo, or a new 3D render, needs an app update.
  When owners upload their own logos (the Business side), move these to Storage.
- **When to move, and how (Jesse, 2026-10-06):** move them to Storage when the second town
  starts or when owners can upload their own logo, whichever comes first. Bundled, every town
  adds about 2 MB to every phone, and each new business or official logo swap waits on an App
  Store release. Lay Storage out as one bucket, `places/<town>/<place_id>/`, a folder per
  business holding all its files (`logo-…webp`, `logo-3d-…webp`, `map-pin-…png`, later
  `photos/`). The folder is named by `place_id`, never the name: names change. Each new
  version gets a new file name (`logo-2026-06.webp`), not an overwrite, so phones holding a
  copy notice the swap; the database row points at the current file, and the old one is
  deleted. The map pins' flat `place-logos` bucket folds into the same folders then.
- **Re-cut 2026-10-06:** the first flat cut-outs left white inside letters and a white glow
  round thin type. `build.py` now cuts every flat logo itself, at 512 px, from the
  business's own full-size file where one was found. `search-tab/flat.json` holds the
  per-logo choices: which source, which logos keep their badge's white (Jesse: keep it), the
  Sisters' dome alone (Jesse: symbol over a thin wordmark), and Coborn's Pharmacy kept off
  the wall (`"wall": false`) so Coborn's apple shows once there (Jesse); it still opens from a
  search.
- **Photos stay live:** restaurant cards and a business's photo grid are Google's, each with
  its `PhotoCredit`. A place with a Google id asks for its photos alone
  (`GooglePlacesService.photos(placeId:)`, the IDs-only tier, no Pro field billed); the
  rest still clear Locked Rule A through `confidentDetails`. Result rows show a logo or a
  glyph, never a Google photo: a 44 pt avatar has no room for the credit.
- **Google ids are stored once** (Jesse, 2026-10-04, "yes" to saving them): the new
  `places.google_place_id` (migration `20261005000000`) holds Google's id for a row whose
  `place_id` is local (`stjoe-*`), found by `scripts/resolve_google_place_ids.py` through
  the same Rule A. 39 of the 62 local rows cleared on 2026-10-05; the other 23 keep
  searching at runtime. Place ids are the one Google field the terms let us keep.

## Decided 2026-10-08 — the Town feed's rules and order live in `get_town_feed`

- **One database function, both apps:** what is in the Town feed, when an event leaves, how
  a series collapses and how it repeats in words, and the order are `public.get_town_feed`
  (migration `20261008120000_town_feed.sql`), applied to the live database on 2026-10-08 with
  Jesse's yes. Android calls it too; neither app filters or re-sorts. Its stories run in
  PGlite (`supabase/tests/`), under the live read rules, so no Docker is needed.
- **Security invoker:** RLS decides what each caller sees, so a signed-out read counts no
  RSVPs, exactly as the app's own read did.
- **`DailyRanker` is deleted.** Its note said to move ranking to the server "when a page
  stops fitting in memory"; ticket 04 said now. The order until the recipe is settled
  (ticket 09) is soonest first, with the ones you go to below the rest.
- **Two decided rules wait on data** (BP app ticket 05): City meetings stay in until people
  can follow the City or a board, and the ZIP check waits until events carry a ZIP or a
  Place.

## Decided 2026-10-09 — anonymous accounts: every install can act, none can publish

- **Supabase anonymous sign-in is on** (Jesse's yes), so every install quietly gets an
  account and Going, Save and Heart work before sign-in exists. Manual identity linking
  stays off: turning an anonymous account into a real one belongs to the onboarding build.
- **They act but never publish:** `public.is_real_account()` and restrictive rules on
  posting events, starting clubs, commenting, and uploading avatars or event images
  (migration `20261009220000_anonymous_accounts.sql`), applied before the sign-in setting
  was switched on, so no gap opened.
- **Profile photos are a real account's only;** an anonymous account can still save a name,
  which only its owner can read.
- **`compose_briefing` closed to the public key** in the same migration: it was a security
  definer anyone could call to write the day's briefing. The nightly job runs as postgres.
- **Losses are logged, not hidden:** an anonymous session can't be signed back into, so the
  app logs a rejected anonymous session and a failed sign-up.

## Decided 2026-10-12 — You's photo arrives as a first-name pill

- **Retired 2026-11-01** (BP app five-tabs 03): You became your Profile, whose own big photo
  is on screen, so the pill and `YouBadge` are gone. Kept below as the record.
- **A second capsule, on purpose.** `Radius.button` says a button is never a pill, and the
  photo at the top left of You is a button. Each time the neighbour switches to You it shows
  as a white capsule holding their first name, then folds into the photo's circle after 2
  seconds (Jesse asked for the pill; mock https://claude.ai/artifact/3pi7cpc7GUZvFrK8WP1tDJ).
  It is the photo at a second size, not an action button, so don't "fix" it to 12pt
  corners. `YouBadge` in `Features/You/YouPage.swift`.
- **The name is `Interests.displayName`**, the local mirror Profile's save and the launch
  read keep and sign-out clears, read once per visit so a late name never pops in. No
  saved name: the photo alone.

## Decided 2026-10-18 — the Event page's RSVP bar floats (rsvp-and-groups 02)

- **Meetup's capsule, 35 pt above the screen's bottom** (Jesse at Check-in 1), not the
  Figma page's 74 pt: that number was measured on a Mobbin export, which adds a 40 pt caption
  strip under the screen. 20 pt from the sides, 57 pt tall; inside, the card's `RSVPArea` at
  the page's size (17 and 15 pt words, the 46 pt pill) with the friends' faces.
- **A little glass** (Jesse at Check-in 2: "slightly glass just like meetups"): Apple's
  Liquid Glass over a white layer at 60%, the tab bar's way of keeping glass light, so the
  words behind show through blurred and faint, as Meetup's do.
- **Fewer words in the bar** (`RSVPWords.make(bar:)`): no "Can't go?" (Jesse at Check-in 2;
  leaving stays on the Town card), and beside the faces the friends' names alone, "Sam and
  Marlene": with "are going" the line didn't fit beside the faces on a 402 pt phone.
- **An inset, not `.safeAreaBar`.** `.safeAreaInset` lets the page scroll under the capsule
  and stop its last line clear of it; `.safeAreaBar` let iOS recolour the Town bar over
  photos (2026-09-24). The page fades to paper under the bar from 115 pt above the bottom,
  as Meetup's does, drawn by the bar itself.
- **No Canceled tag.** A called-off page shows the red pill in the bar and the photo in black
  and white, as the card does; `CanceledTag` is deleted, and so is `YourDayLogic.goingLabel`,
  whose only reader was the old bar.

## Decided 2026-10-17 — RSVP is Meetup's charcoal pill (rsvp-and-groups 01)

- **A capsule, and not ink, on purpose.** `Radius.button` says a button is never a pill and
  DESIGN.md says buttons are ink; Jesse picked Meetup's black and its depth for RSVP, Invite
  and Join group (BP app `docs/plans/rsvp-and-groups/SPEC.md`, Figma "Meetup depth"). The
  fill is charcoal lit from above (`Hue.pillTop`, `pillDeep`, `pillBottom`), with a 1 pt
  line of light inside the top (`pillRim`) and two shadows (`meetupPillDepth`). Pure ink
  hid the light and the shadow. `MeetupPillStyle` in `Features/Components/MeetupPill.swift`;
  don't "fix" it to 12pt corners or to `Hue.ink`.
- **The Town card has no bookmark.** RSVP took its place; saving stays on the Event page and
  Daily's Suggestions, and Saved, Daily's filter and the feed's order still read it.
- **Called off: a red "Canceled" pill, no tag on the photo** (Jesse at Check-in 2). The photo
  still goes black and white; the pill is Apple's red (`Hue.canceled`, `.systemRed`), the
  app's second red after `heart`, for this pill only. The Event page followed in ticket 02.

## Decided 2026-10-18 — groups are real, with a page of their own (rsvp-and-groups 05)

- **One read, `get_groups`** (`supabase/migrations/*_groups.sql`): approved groups only, in the
  shelf's order (members, then a photo, then a logo, then name), with their pictures, their next
  three get-togethers, the member count (`private.member_count`, so the public key sees it too)
  and whether you're in. Android calls the same function.
- **A group's pictures live in `place_photos` under its own key**, `clubs.entry_id`, which starts
  `group-` (`group-st-joseph-lions-club`) so it never meets a registry place's id. Its own photos
  come first, then its logo; with neither, its meeting place's logo when
  that is all the place has (`clubs.place_entry_id`), never that place's photo (Jesse, 2026-12-31, place-photos 13). A logo takes
  the slot after the photos: `place_photos_one_per_slot` is one live row per position, whatever
  the kind.
- **Coming up is worked out, not stored.** `clubs.meets` holds rules (weekday, weeks of the month,
  time, months off) and `group_meetings` turns them into the next dates, so the page never goes
  stale. A meeting a group skips for a holiday still shows; dated exceptions wait until a
  calendar needs one.
- **Join group draws but doesn't join yet** (ticket 06). It squishes like every pill.

## Decided 2026-10-13 — views and popularity per view (town-feed ticket 20)

- **`feed_actions`** (event, action, who, when): insert-only for the signed-in caller, no
  read for anyone through the API, own rows included. `action` is `view` or `open`; ticket
  21 widens it for Not interested. The server makes each row's id: a phone-made id with
  ignore-duplicates would need a select policy under row security. So a batch resent after
  a lost answer can land twice; the summary counts distinct people, so popularity doesn't
  move, and ticket 26 should count distinct people too. Index on `user_id` so an account's
  deletion doesn't scan the table.
- **A view** is a card at least half on screen (`onScrollVisibilityChange(threshold: 0.5)`)
  for 1 second (`TownFeed.viewAfter`), once per card per feed load: a fresh order starts a
  new load. An open is the Event page reached from the Town tab (Daily pushes the same page
  and isn't counted). Batches go up every 30 seconds (`FeedViews.sendEvery`) and when the
  app goes to the background; no network, no account or a 5xx keeps the batch for the next,
  a 4xx drops it. Test runs (`AuthStore.isTestRun`) and the sample modes send nowhere.
- **Popularity** is the playground's: popular × min(Going / max(viewers, 20) × 10, 3), from
  `private.feed_item_stats` (refreshed every 10 minutes), and nothing until someone has
  seen the event in the feed. "Popular in town" as the reason needs at least 3 Going and the
  top quarter of the read's seen events by Going per viewer (Jesse, 2026-10-13: popular
  compared with other events); an event nobody has seen takes no rank. The new-item spot
  needs under 30 viewers. A screen that went (a tab switch rebuilds it) forgets its cards,
  so they never count again in a later feed load.
- **Jobs** (`*_feed_jobs.sql`, pg_cron): summary every 10 minutes, views older than 60 days
  deleted at 3:30 am Central. Free plan: 18 MB of 500 MB on 2026-10-13; views reach about
  1 GB kept at 3,000 daily people, so Pro comes before then (Jesse's spending yes).

## Decided 2026-11-01 — no Google Places in the app (codebase-health 07)

Jesse: "I don't want any of the Google photos anymore." The app had made no Google call since
the map's open-now lookup went (iOS `716d5ea5`, 2026-10-30), and the old place page with
Google's "Hours & contact" had no way in since 2026-09-18. Removed: `GooglePlacesService`,
`VenueInfoView`, `PlaceDetailView`, the `-seed-places` seeder, the photo loader's bundle-id
header, the CI placeholder key, `scripts/review_park_photos.py` and
`scripts/resolve_google_place_ids.py`; `BlockParty/Config/GooglePlacesConfig.swift` is no
longer needed. Kept: `places.google_place_id` and the weekly hours the server takes from Google
(MEMORY 2026-10-26). This supersedes the Google photo decisions above (Locked Rule A,
`photos(placeId:)`).

## Decided 2026-11-02 — GitHub skips the iPhone tests when no app file changes (BP app ci-skip 01)

About 30% of pushes to main changed only the database, sources or docs, yet each waited about
17 minutes for iPhone tests that could not have changed. CI's first job (`scripts/ci_scope.py`)
now lists what changed; when every file is on its safe list, the iPhone tests job shows as
skipped and the run is green in about 3 minutes. Anything else, a push to another branch, a run
started by hand, or any doubt about what changed runs them. A skipped run means "no app file
changed", not "the app is fine". `docs/debug-flags.md` ran them, as `LaunchFlagsTests` read it, until
each flag's line moved into `LaunchFlags.swift` (codebase-health-3 17, 2026-12-04). When the app or a test
starts reading a file outside the app folders, `scripts/test_ci_scope.py` fails until that file joins
`TESTS_READ`.

## Decided 2026-11-06 — an open shares one read (BP app town-feed 48)

`TownFeed.refresh` and `EventOfTheDay.refresh` share a read already out instead of sending another. One open sent
`get_town_feed` 4 times and `get_event_of_the_day` 2 or 3 times, and kept only the last answer. `reload` (pull to
refresh, retry, a new account) still sends its own. The read runs in its own task, so a view going away no longer
cancels it. `TownFeed.joinFor` is 10 s, the agent's pick: a read older than that may be dying (the phone slept
mid-read), so a refresh asks again.

## Decided 2026-11-09 — a pinch lifts a photo where it sits (BP app photo-zoom)

`pinchToZoom` (`PhotoPinch.swift`) is a second deliberate exception to "never attach a pan-competing gesture
to a scrollable feed cell", beside `FeedTouchDownTracker` and `PhotoDoubleTap`: a UIKit
`UIPinchGestureRecognizer` on the Town card's face, the Event of the day poster, a post's photo and the
Event page's picture. It never competes with the scroll: it needs two fingers, and its delegate recognizes
simultaneously with every recognizer. While it holds, the scroll views under the fingers have
`isScrollEnabled` off, so two fingers zoom rather than scroll, and back on the moment they lift. The lift is
Instagram's: a window snapshot of the photo's spot over a black dim in the window, so it rides over the tab
bar and top bar; the spot shows its ground (`slot`) till it lands. Its numbers (`PinchMath`) are guessed
until Jesse's recording of Instagram's pinch is measured.

## Decided 2026-11-11 — a school's page: glass in the bar, see-through cards (BP app school-search 05)

`TeamPage` is Apple Sports' league page in the school's colour (mock version 2). The bar's Back and Follow and
the search field are Liquid Glass (`glassEffect`, the bar's tinted with the school's colour brightened 2 times
at 60%); the events, Following and Activities cards are not glass but a black 42% fill with a hairline
(`schoolCard()`, `Radius.schoolCard` 30, the mock's): a star slides its row between cards, and glass draws at
its end size and place, so a glass card jumped while its rows slid. The events card reads each activity's
`activity_events` (only those with a next event) and merges them in the activities' own order, so an event two
share takes the first one's icon, since `team_page` sends only 5 games; Upcoming shows every coming event (the
run's review: no ticket asks for a cap). The reads are `TeamPageModel`'s, through the injected client; a refresh
reads the events of the activities on screen beside `team_page` (about 3 s), not after it, and a page that
can't be read says so once. Yesterday stays empty until a read returns past days: both reads start today.
`EventWhen.minutes` is `nonisolated` so the merge can sort by it.

## Decided 2026-11-11 — Search's Sports pill: dark at once, the tab bar left light (BP app school-search 04)

The Sports pill turns Search to the app's dark ramp with `.environment(\.colorScheme, .dark)` on the page (as
`TeamPage`), not `.preferredColorScheme`, so the tab bar and the rest of the window keep theirs. Into or out of
Sports the change is one frame (`SearchPage.pick`, a transaction with `disablesAnimations`): a spring cross-faded
two grounds into a visible band, held the old pill's rows on screen in dark colours (Search's content leaves with
`.identity`), and the field's glass drew where it lands rather than where it moved. The tab bar keeps its light
glass on its white underlay over the dark page (the agent's pick; the mock draws it dark, but the bar's glass is
pinned light on every screen, `docs/rules/architecture.md`).

## Decided 2026-11-13 — a small flyer runs sharpened (BP app event-photos 19)

The morning's photo step keeps a picture from `SMALLEST` (360 px) to `MIN_WIDTH` (1000) wide, marked `small`, which
runs only as a flyer: `sharpen.py` makes it 4x with Real-ESRGAN's anime model and blends each text line under
`FINE_PX` (13 px) back from a plain enlargement, since the model re-letters text that small with made-up words (Jesse,
2026-11-13, Apollo's 379 px SpongeBob poster: "make it clear to read", "add it to automating events"). A flyer
`PLAIN_FROM` (700) or wider runs as it is: it reads, and the model would take minutes on the cloud's CPU. The two
models (22 MB, `sources/models/weights/`) are a deliberate exception to keeping binaries out of the repo: the cloud
routine gets its code from the repo and its libraries from PyPI, and Real-ESRGAN's own weights need torch to read.
`convert_realesrgan.py` there remakes the larger model from them. numpy and onnxruntime are the morning's libraries only (`ci-packages.txt` "-").

## Decided 2026-11-14 — the ball show twice a day, the wordmark the rest (BP app backlog 28)

Only the day's first two cold starts play the ball show (`LaunchShows.fullShowsADay`); every
other open, a link's and Reduce Motion's too, is `LaunchMotion.Kind.word`: the still's
BlockParty. wordmark holds `wordHold` (0.20 s, guessed), then shoots out at you as the link
open's Bp! did (the zoom to 6x on `glideFast`, gone 60% of the way) while the yellow and the
signature fade in `yellowFadeFast` (0.18 s) and the app settles from 105%. Jesse: "for the other
ones, I want it to say block party across, and then instead of the sheet going down, it just all
fades into the app", then at Check-in 2: "the blockparty. splash shoots the text like the one we
made when you open a event in message". Reduce Motion keeps the plain fade (`yellowFade`, 0.30 s,
no zoom, the app still). The short cut and the link's own pop (backlog 27) are gone. The launch screen's
still is now the wordmark (`LaunchStill`, 320 pt wide, Bp!'s shade), drawn by the app as the same
picture, so a ball show starts from it and hands over to Bp in `wordSwap` (0.15 s of the show's
time, 0.2 s on screen) as the ball drops in. The signature reads "Made by Jesse" alone
(`LaunchFooter`), so BlockParty. shows once. A link that arrives during the ball show, before its
ending, fades the show's last frame back into the wordmark over `wordSwap`; after that the show
finishes over the page.

## Decided 2026-11-17 — the ball's hits squeeze BlockParty. into Bp!, once a day (BP app backlog 33)

Only the day's first cold start plays the ball show now (`LaunchShows.fullShowsADay` 1; Jesse:
"The first open of the day."; two since 2026-11-14). The show no longer fades the still's
BlockParty. into Bp over `wordSwap`: the ball's hits squeeze it (`LaunchMotion.squeeze`, the
approved mock's Snap, BP app references/launch-squeeze). The still's own picture (`LaunchStill`)
shows until the first hit, when eleven pieces of the same wordmark (`LaunchWordB` … `LaunchWordDot`,
each a picture the wordmark's size holding one letter) take its place. The hit on B swells Bp!'s B
out of the wordmark's B (the same shape at a third of the size) on the mock's Snap rhythm (Jesse:
the letters "dont have a dramatic rythme", then "snap"; it replaced four even gulps 0.045 s apart):
once the hit lets go the B holds 0.09 s (`snapHold`), crouched 3.5% of the way back (`snapDip`) while
l, o, c, k lean away up to 5° (`flinch`), then takes them in 0.014 s apart (`snapLag`), each beat
its letter's share of the swell, the last on a bouncy spring (`snapPop`, response 0.14 damping 0.42)
so it ends in a pop. The letters shrink whole toward the
B's widest point (`bellyB` 76 canvas units above the line) leaning `gulpLean` 6°, never cut and
never faded (Jesse: "i dont like how the letters just fade out at a visible line point"). The hit on
P does the same with a, r, t, y (`bellyP` 115) while B moves over, and the ball lands on the full
stop as the !'s dot. Snap's numbers, the lean, the bellies and `squeezeGap` (6) are guessed. The ball
reaches the wordmark's lower B 0.02 s later than it reached Bp's; its two hops are solved
(`Flight.arc(…taking:)`) so p's hit and the landing come when they did, and from the jump on the
show is unchanged, 3.80 s in all. `wordSwap` stays for a link that catches the show.

## Decided 2026-12-01 — the launch is one still, Robinhood's way (BP app robinhood-opening 01)

Jesse: "match the robin hood opening no animation just our BlockParty. Logo across the screen match
robin hoods sizing", then "try 275" and "yes today and keep made by jesse". Every open, Reduce
Motion or not, is what Reduce Motion was, with the word there from the first frame: the still holds
0.35 s (`LaunchMotion.hold`, The Fork's measured word hold) and the yellow fades in 0.30 s on the
mock's ease-out; nothing under it moves (Town's top bar and cards, Welcome's header, the tab bar).
The still is one picture, `LaunchName` (305 x 90 pt: the wordmark 275 pt wide with the word's
shade, BP app references/robinhood-opening/make_still.py), its middle at `nameDown` 0.2975 of the
screen's height, Robinhood's feather's on Jesse's screenshot (260 of 874 pt); the launch screen
holds the same as a 0.595 multiplier on the screen's middle. The yellow keeps the icon's glass edge
(2026-11-02), now still: the tilt light went with the shows. Gone: `LaunchShows` and its
`launch.fullShows` count (left on phones, unread), the fork and ball shows and their art
(`LaunchDot`, `LaunchWord*`, `LaunchMarkB`/`P`, `LaunchCrest`), `-launch-kind`, `-launch-reduce`,
and the tab bar's, Town's and Welcome's launch hooks (`launchLanding`, `launchCatch`,
`launchSettle`, `headerUp`, `townSettles`). `LaunchBall.swift` is `LaunchHost.swift`.

Then, at Check-in 2 (2026-12-02): "for refresh or fresh start openings, it does a quick animation at
the end. where it drops down and compresses midair into the BP icon logo and falls into the icon
place, and then that's where the circle opens up from", and on the mock "it just clicks together
mid-air and then drops down"; then, on the built drop, "make it less bouncy copy the cashapp
opening ref pretty closly change the circle opening to copy it too". So the close is Cash App's,
fitted to his recording frame by frame (BP app references/robinhood-opening/cashapp): after the
hold the yellow draws in to a circle around the word, starting 3% past the farthest corner and
shrinking to nothing in 0.356 s on cubic-bezier(0.448, 0.168, 0.588, 1), while its middle carries
the word down a gently bent path in 0.35 s on cubic-bezier(0.486, 0.778, 0.544, 1) into the tab
bar's own Bp!, which shows when it arrives (`launchLanding`), with one light buzz. On the way the
word shrinks with the circle and clicks together into Bp! 0.12 s in, in 0.06 s (guessed). No hop,
squash, lean or tab bar dip. Then, with "yes merge": "make the first opening however (when you
first open the app the original one that comes forward and fades": with no tab bar to go to (the
first open, on the Welcome) the word comes forward to 6x on the old launch's glide spring and
fades, as its zoom through did, while the yellow fades. Reduce Motion keeps the plain fade. He
meant "the one that shoots at you", Nov 14's, "only ... when someones logged out": so signed out
(no tab bar) it is the 2026-11-14 shoot-out exactly, from iOS main 0463857: 6x on the fast spring
(0.26, 0.95), the word gone by 60% of the way, the yellow and signature fading in 0.18 s, the app
settling from 105% (the safe-area padding trick of 2026-11-01 is back for it).

## Open — should the server decide which posts go live?

Today the app decides: a post Claude clears is saved as `approved`, and nothing on the
server stops a signed-in user from sending `approved` themselves. The fix is a trigger
that forces every non-admin post to `pending`, which also means Jesse approves every post
by hand instead of Claude auto-approving. Posting has been paused since 2026-09-24, so
this waits until it comes back. The drafted SQL (an admin table plus the trigger) is
recoverable with:

```bash
git show 49781ccthorization.sql
```

## Decided 2026-11-15 — the Town feed's refresh swirl is hidden through UIKit

The Town feed's pull-to-refresh is BP's own loop (`RefreshLoop.swift`, BP app town-feed 69). Apple's
`.refreshable` keeps the pull, the trigger and the held gap; only its swirl goes. `.tint(.clear)` on the
feed never reached the `UIRefreshControl` (iOS 26.5, the swirl recorded over the gap), so `SwirlHider`
walks up to the feed's `UIScrollView` and sets its `refreshControl.tintColor` to clear, again whenever a
pull starts. A rebuilt pull from scroll geometry was the other way, and it would have to hold the gap
open by changing the content's padding off the scroll's own offset, the loop `swift-traps.md` bans.

## Decided 2026-11-18 — a new launch: the dot writes BlockParty., later opens drop it into Bp! (BP app references/splash-fork)

Jesse: "i wanna create a completly new spash screen thats super similar" to The Fork's, then "for
fast opens let it be BP! with drop in dot and moves to tab bar". The ball show's squeeze and
bounces on B and p, the wordmark shooting out, the link's turn into it (`openedLink`,
`-launch-link-at`) and tap to skip (`-launch-skip`) are gone. Both shows play at full speed (the
ball show played at ¾, the leap with it), from one still, an 85 pt dot (`LaunchDot`: a new name,
so a phone that updates over the old build doesn't keep the old still's cached picture).

`LaunchMotion.Kind.first`, the day's first cold start (`LaunchShows.firstOpensADay`; the key stays
`launch.fullShows`, so nobody's count resets): the dot follows the Reference's mark frame by frame
(`LaunchMotion.reference`, measured off Jesse's recording by BP app
references/splash-fork/make_mock.py, 402/512 of its pixels) until it shoots right at 0.60 s; from
there their path is stretched to end on our full stop, the dot shrinking to it in step, because
their mark stays large and ours is a full stop. The ten letters (`LaunchWordB` … `LaunchWordY`)
start between the Reference's first and last (0.617 to 0.750 s), never before the dot has passed
their left edge; `LaunchWordDot` takes over from the dot at 1.00 s. The word holds 0.35 s and the
full stop opens as a circle to the far corner in 0.36 s (`Frame.hole`, a mask).

`Kind.later` is the short cut of 2026-11-08, back from commit 09debdf7 (Jesse, 2026-11-18: "no
for the later one i wanted our already made joetown falls down ball"): the Town's ball falls
straight into the !'s dot, goes black, B, p and the ! jump without the hang (`jumpLands` 0.35,
`jumpEnds` 0.49), and Bp! leaps into the tab bar on 2026-11-02's numbers, all at full speed as it
shipped then. New around it: the still's dot goes as Bp pops out about the screen's middle in the
first 0.15 s (`stillGoes`, `burst`), and the yellow opens from its middle in place of the curtain.
Guessed, with no Reference: a letter's 45% and 12° and 0.20 s, the burst's 0.15 s and its spring
(0.30, 0.70), and Reduce Motion's 0.15 s fade-in.
A later open's ending (the leap, or the zoom with no tab bar) is the one in place as it starts
(`LaunchClock.ending`): the ending now starts about 1 s in, not 3, and a tab bar measured after
that would have turned a zoom under way into a leap.

## Decided 2026-12-01 — every heart pumps on a like, with the clip's lines (BP app references/heart-pump)

One view, `HeartPumpGlyph` (`Features/Components/HeartPump.swift`), draws every heart button's mark:
the Town card's (and so the Event page's photo, the Event of the day poster and News cards), the
Event page's round heart, the map card's, the Search calendar's and a post's grey pill. It replaces
the pop to 1.3 that each of them carried as its own copy. Jesse picked the mock's "Slight" take
with the lines of his clip: the outline dips to 0.85 by 70 ms, turns red and filled there, pumps
to 1.15 at 200 ms, 0.98 at 340, rests at 1 from 460; ten lines, long `Hue.heartBurst` and short
`Hue.heartBurstPink` by turns, shoot out at 133 ms and are gone by 533 (`HeartPump`, pinned by
`HeartPumpTests`). The lines' reach, widths and timing are measured from his clip's 61 frames;
the pump's numbers are the mock's picks he said yes to. An unlike fades back to the outline in
0.12 s with no pump. Reduce Motion fades both ways in 0.15 s. The photo's double-tap heart
(`FeedCardLikeBurst`) is unchanged; the small heart under it pumps as its state turns.

2026-12-28 (BP app backlog 150, references/heart-float): the ten lines and `Hue.heartBurst` are gone.
In their place two or three `Hue.heart` hearts float up from every `HeartPumpGlyph`, on the paths
read from Jesse's clip (`HeartFloat`, pinned by `HeartFloatTests`): 70 ms after the tap, the last gone
by 787 ms. A second like starts its own set; an unlike and Reduce Motion send none.
`Hue.heartBurstPink` stays for onboarding's colour pick.
