# Ship checklist — the pass that runs once, at the end of production

**Why this file exists** (Jesse, 2026-09-22): some checks are worth running before the
App Store build and are not worth running on every change. The Dynamic Type / text-size
layout audit was the first of them — it costs about a minute per surface, needs an
uncontended simulator to be trustworthy, and re-proved the same fixes over and over.
Those checks live here now. They run in one deliberate pass, and anything already
confirmed is not run again.

This file is meant to grow. Anything that belongs at the end of production rather than
in the daily loop gets added under **Run before ship** using the template below.

---

## How to use it

1. Work down **Run before ship**, top to bottom. Each item names its own command and what
   a pass looks like, so no item needs outside context.
2. When an item passes clean, move it to **Confirmed — do not recheck** with the date and
   the evidence. That is the whole point of the file: a confirmed item is finished.
3. A confirmed item comes back to **Run before ship** only when its *Re-run if* line
   actually happens. Not "to be safe" — the re-run line is the trigger.
4. Items that are blocked on unfinished screens sit in **Waiting on pages** until the page
   they name exists. They are not silently dropped.

## How to add an item

Copy this block into **Run before ship**. Every field is required; an item without a
command or without a pass condition is a reminder, not a check, and reminders rot.

```
### <name>

- **What it proves:** <the user-visible failure this catches>
- **Command:** <exact command, runnable as written>
- **Pass looks like:** <the specific output or number that means pass>
- **Re-run if:** <what invalidates the result once confirmed>
```

---

## Run before ship

### Dynamic Type / text-size layout audit

- **What it proves:** the app still works when a reader turns text size up. Launches the
  real app at AX3 and AX5 and lets iOS report what clips, truncates, or overlaps.
- **Command** — one uncontended simulator, nothing else running:

  ```bash
  TEST_RUNNER_BP_SHIP_AUDIT=1 lockf -k /tmp/bp-xc.lock xcodebuild test \
    -project BlockParty.xcodeproj -scheme BlockParty \
    -destination 'platform=iOS Simulator,name=BP Build' \
    -only-testing:BlockPartyUITests \
    CODE_SIGNING_ALLOWED=NO
  ```

  Without that variable the audit skips itself, which is what keeps it out of every-change
  runs and out of CI. **The variable goes in front of `xcodebuild`, as an environment
  variable of the shell** — `TEST_RUNNER_` is the prefix Xcode strips before handing the
  rest to the UI test runner process. Passing `TEST_RUNNER_BP_SHIP_AUDIT=1` as an argument
  after `xcodebuild`, the way build settings are passed, does **not** reach the runner:
  measured on 2026-09-22, that form skipped the test while the environment form ran all six
  audits. A skip is the failure mode here, so read the result — "1 test skipped" means the
  audit did not run.
  Resolve `-destination` against the machine (`xcrun simctl list devices available`) — a
  name that does not exist fails the whole invocation. Use a **non-primary** simulator: a
  test run replaces the installed app and wipes that simulator's app container, including
  the signed-in session. `iPhone Air` is Jesse's screenshot simulator: never test on it.
- **Pass looks like:** the suite passes with `knownIssueCounts` still empty in
  `BlockPartyUITests/DynamicTypeAuditTests.swift`. An empty map means every audited surface
  must report zero issues, so a pass is a real zero and not a tolerated number.
- **Re-run if:** a surface is added to `DynamicTypeAuditTests.surfaces`, a layout on an
  audited surface changes (line limits, stacking, fixed heights, truncation), or
  `BlockPartyFont` changes how a role scales. Run it once more on the final release build.
- **If it fails:** the failure names the surface, the text size, and every element, with a
  screenshot attached. Fix the layout — do not add a baseline number to make it green, and
  do not add the element to `isFrozenByDesign` unless it is chrome that is frozen on
  purpose in the app already.
- **Reopened 2026-09-25.** Town, town menu and scrolled town were confirmed at AX3 and AX5
  on 2026-09-22 (all six audits clean, commit `dc45d18`). The glass tab bar changed the
  bottom chrome on all three, so that row came back here. Not run since.
- **Also check by hand, at the same sizes: the large content viewer opens on a long press
  of each tab.** Verified once on the eyes sim at AX3 (2026-09-26, Daily). Set the size with
  `xcrun simctl ui <udid> content_size accessibility-extra-large` (AX3) or
  `accessibility-extra-extra-extra-large` (AX5), launch with `-open-tab town`, and
  long-press each of the five tabs. Pass: each shows its icon and name enlarged.
- **Known breaks, to fix in this pass** (moved here from BP app backlog 20 with Jesse's yes,
  2026-12-04): Under 13 ("Come back when you're 13", `OnboardingTooYoung`) doesn't scroll, so
  on an iPhone SE its words can run under Close: put it in the steps' ScrollView with
  `bottomClear`. You's Calendar weekday names wrap into pieces ("Su n", "M one") in
  `YouPage.swift`'s weekday row (still: BP app `references/profile-left/implement/01-yours-largest-text.png`).

### Audit coverage ledger — decide the deferred screens

- **What it proves:** every screen the app can present has actually been looked at once at
  accessibility text sizes, rather than being unseen. `DynamicTypeAuditCoverageTests`
  guarantees each screen is *listed*; it cannot tell you a listed screen was ever opened.
- **Command:** read the `.notYetAudited` entries in
  `BlockPartyTests/DynamicTypeAuditCoverageTests.swift`. For each one, either add the
  surface to `DynamicTypeAuditTests.surfaces` (with a launch flag from
  `BlockParty/Support/LaunchFlags.swift`) and run the audit above, or write down why it ships unaudited.
- **Pass looks like:** no `.notYetAudited` entry is left for a screen that ships, except
  ones with an explicit written decision.
- **Re-run if:** new screens land after this pass. The coverage test will force them onto
  the ledger; this item decides what happens next.
- **Priority order when time is short:** anything holding user-generated text of any
  length — comments, profile, the add form — then long explanatory copy (About,
  Moderation, Map help), then pickers and chip grids.

### Stale numbers and copy in the shipped UI

- **What it proves:** the app does not ship a claim that contradicts the seeded content.
- **Command:** grep the app for event-count copy and compare against what is actually
  seeded:

  ```bash
  grep -rniE "[0-9]+\+? *(st\.? joe|happenings|events a month|events per month|places)" BlockParty/
  ```

- **Pass looks like:** every number in shipped copy matches the current public estimate in
  `MEMORY.md` (**200+ events a month across 150+ places**) and the seeded data. Onboarding
  screen 13's "200+ events a month in {town}" is checked against each town's real Events.
- **Re-run if:** the public estimate changes, or seeded content is regenerated.

### Every tappable is at least 44×44 pt

- **What it proves:** no button, link or row on a main screen takes a tap on less than Apple's
  44 × 44 pt. A drawn mark can be smaller; its tap area grows around it (`PageMetric.tapMin`,
  `.contentShape(TapArea())`), so nothing on screen moves. AXe reports a control's tap area as
  its frame (a glass circle with no `contentShape` read 13 pt: only its glyph took a tap).
- **Command:** on a non-primary simulator with the app installed:

  ```bash
  S=<simulator udid>; AXE=~/.npm-global/lib/node_modules/xcodebuildmcp/bundled/axe
  for args in "-open-tab town -town-samples" "-open-tab town -town-samples -open-event e1" \
      "-open-tab friends -daily-samples" "-open-tab search" "-open-map" "-open-tab you -town-samples" \
      "-open-tab you -town-samples -open-profile" "-open-tab town -town-samples -open-friends"; do
    xcrun simctl terminate $S Jesse.BlockParty; xcrun simctl launch $S Jesse.BlockParty $args -skip-onboarding
    sleep 8; echo "== $args"
    $AXE describe-ui --udid $S | jq -r '.. | objects | select((.type=="Button" or .type=="Link")
      and .frame and (.frame.width < 43.5 or .frame.height < 43.5))
      | "\(.AXLabel) \(.frame.width|round)x\(.frame.height|round)"'
  done
  ```

- **Pass looks like:** only the known exceptions print: Apple's Sheet Grabber; the Event page's
  host words (VoiceOver's; a finger presses the whole host card); `Point north` at 38 (the
  hidden compass, 44 once the map turns); a friend request's name (Confirm sits 4 pt under it,
  so it isn't grown). Last clean 2026-10-31 (BP app hit-targets).
- **Re-run if:** a screen gains a button, or a button's drawn size changes.

### Dark mode pass

- **What it proves:** every screen reads in dark mode. That means no ink-on-charcoal text,
  no light-only colour left in a view, and no white card stranded on a dark page.
  Deferred out of the daily loop by Jesse on 2026-09-24; see `MEMORY.md`.
- **Command:** launch each shipped surface in dark mode with the app's own appearance
  flag. The simulator's system appearance is not enough, because the in-app choice
  overrides it:

  ```bash
  S=<simulator udid>
  for args in "-open-tab town" "-open-tab friends" "-open-tab search" "-open-tab you" "-open-map"; do
    xcrun simctl terminate $S Jesse.BlockParty
    xcrun simctl launch $S Jesse.BlockParty -appearance dark $args
    sleep 4
    xcrun simctl io $S screenshot "dark-${args// /_}.png"
  done
  ```

- **Pass looks like:** every screenshot has legible text and icons, and no surface is
  still drawn in its light colours. Put each one next to its light twin.
- **Re-run if:** a `Hue` token changes, or a view adds a colour that isn't a `Hue` token.

---

### Age assurance for state app-store laws

- **What it proves:** Block Party meets the Texas, Utah and Louisiana app-store age laws before it is
  listed nationwide. Onboarding asks a birthday on its own wheel (BP app onboarding ticket 19); Apple's
  Declared Age Range sheet was left out on purpose for the Minnesota launch (Jesse, 2026-10-25).
- **Command:** `grep -rn "DeclaredAgeRange\|AgeRangeService" BlockParty/`
- **Pass looks like:** either a hit, with the sheet shown where Apple says the account is in a covered
  state, or Jesse's dated "not needed" in BP app `docs/plans/onboarding/issues/19-birthday.md`.
- **Re-run if:** another state passes an app-store age law, or the app is listed outside Minnesota.

---

## Confirmed — do not recheck

| Item | Confirmed | Evidence | Re-run if |
|---|---|---|---|
| Text scales everywhere — no raw point sizes outside `BlockPartyFont` | 2026-09-22 | `TypographyScalingGuardTests` runs in the unit target on every change, so this one stays continuously proven rather than needing a ship pass | never manually; the unit test owns it |
| Loading states are skeletons, never spinners or full-screen covers | 2026-09-21 | Commit `768b814`, plus `LoadingGuardTests` in the unit target as the standing regression guard | never manually; the unit test owns it |
| Accessibility audit is scoped to developed pages only | 2026-09-22 | `DynamicTypeAuditTests.surfaces` holds town, town-menu, town-scrolled; unfinished pages are parked in `notDevelopedYet` with reasons | a parked page is finished — move it one line into `surfaces` |
| The audit harness survives a contended simulator | 2026-09-22 | One retry on a thrown audit, added after `XCAXAuditConfiguration` timed out under full-suite load while the same surface audited clean in 57s alone. Only a thrown audit retries, and findings are cleared first, so it cannot hide a real finding | the harness times out twice in a row |
| Every main screen reads in dark mode | 2026-12-31 | BP app settings-appearance 02: 31 screens shot on main and the branch in dark and in light, side by side (BP app `references/light-and-dark/`); each fixed line measured 6.0:1 or more. One left, with its own ticket: dark logos on Search's Businesses page (BP app settings-appearance 03) | a `Hue` token changes, or a view adds a colour that isn't a `Hue` token |

Add a row here when an item passes. Keep the evidence column concrete — a commit, a
number, or a test name. "Looked fine" is not evidence and will get the item re-run.

---

## Waiting on pages

These are on the record rather than forgotten. Each returns to **Run before ship** the day
the page it names is finished.

- **Search** — a real page since 2026-10-02, not yet opened by the audit. **Daily** shows a
  `BlankTab` placeholder when it has nothing to show: a title and one line.
- **You / profile** — `ProfileView` is real but still moving. Its unfinished states ("No
  plans yet", "a neighbor", "Around town") were what the auditor kept reporting. High
  priority the day it settles: a profile is user-generated text of any length.
- **Map** — mostly frozen marker chrome; the payoff is the search and filter row, not the
  map itself.

Surfaces are parked in `DynamicTypeAuditTests.notDevelopedYet` and screens in the
coverage ledger, so both lists stay in the code next to what they describe.
