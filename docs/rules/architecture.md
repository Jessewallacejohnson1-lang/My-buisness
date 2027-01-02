# Architecture

Read this before adding a file, changing a screen, or deciding where a new feature's shape
belongs. It holds only the rules: where a thing lives and how it works today, the code says
("the code wins", `AGENTS.md`). What was deleted, and how to get it back:
`docs/archive/GUTTING-LEDGER.md`.

## Project

- SwiftUI + Mapbox; the only SPM dependency is `mapbox-maps-ios`. Project, scheme, bundle id,
  target: `docs/rules/identifiers.md`. One Supabase project, shared with the Android port.
- **The Android port waits until iOS is done (Jesse, 2026-11-02): don't port iOS changes as you
  go.** `[prose]` Server-side logic is never ported: Kotlin calls the same Supabase functions.
- **A migration file is made with `supabase migration new <name>`** `[script]`; `apply_migration.py`
  refuses a round or future version, and one another worktree holds.
- **A migration goes live through `scripts/apply_migration.py <file> --apply`** `[script]`, after
  Jesse's yes. It refuses a branch behind main, a taken version, and a function that differs live
  from main's newest copy (2026-10-17, the friends lift).

## The shell

- **The launch never holds the app** (`LaunchHost`, `LaunchMotion`; its look is BP app
  `references/robinhood-opening/`): the app loads underneath from the first frame, a tap does
  nothing, UI tests skip it (`-ui-tests`) unless they ask (`-launch-play`), and the app shows within
  6 s whatever happens.
- **Nobody gets past the Welcome without an account**: `RootView` shows onboarding until
  `AuthStore.hasAccount`. DEBUG `-skip-onboarding` and `-ui-tests` let screenshots and UI tests in
  with no account.
- **Anonymous accounts act but never publish** `[test]`: restrictive `is_real_account()` rules
  (`supabase/tests/`). **Unsigned simulator builds can't use the Keychain** (-34018): there the
  session lives in UserDefaults (`Keychain.simulatorKey`) and doesn't survive eyes.py's uninstall.
- **One `NavigationStack` wraps the whole shell** `[prose]`. Hide its bar with
  `.toolbar(.hidden, for: .navigationBar)`, never `navigationBarBackButtonHidden`, which kills the
  edge swipe. **Never nest a second `NavigationStack` inside a tab or a pushed page.**
- **Where a tap goes is the `Opener`** `[test]` (`OpenerTests`). A new page is a target in the
  opener and a line in `ShellPages`, never a feature's own `navigationDestination` on the shell's
  stack. Push with `NavigationLink(value:)` or
  `opener.open(...)`; a view-built `NavigationLink { }` sits above the path, so only a page that
  opens nothing may use one. A sheet may carry its own stack.
- **The target uses a checked-in `BlockParty/Info.plist`** with a membership exception, not
  `GENERATE_INFOPLIST_FILE`. `[prose]`

## The tab bar

- **One slot per tab in `Tab.bar(business:)`** `[test]` (`TabBarTests`): Town, Friends, Search; an Owner's
  Town, Insights, Search. No compose entry in the bar: the Post button beside it on Town posts. Your Profile
  is not a tab: the round button at the top right of all three pushes it (`YouButton`,
  `Opener.Target.profile`, BP app you-tab 17, 20). The map is not a tab either: a `.fullScreenCover` from
  Search's map and an Event page's.
- **BP's own bar, not Apple's `TabView`** (why: `DECISIONS.md`, 2026-09-25). **Every size, inset,
  scale and timing is a `TabBarMetric` constant**: change a number there, not in a doc. It never
  hides; it shrinks while the Town feed reads down.
- **The glass stays light and the ink never changes** `[prose]`: `.glassEffect(.regular)` sits on
  a white underlay (`TabBarMetric.glassUnderlay`), and icons are `Hue.ink.onLightCanvas`, never
  adaptive `Hue.ink`. Removing either flips the bar dark over a dark photo.
- **Icons only, one ink, the selected one filled** `[test]`. No labels, no yellow, no bounce, no
  colour animation (Jesse, 2026-09-27).
- **One touch drives the bar; there are no per-tab `Button`s** `[prose]`. Release picks the tab
  nearest the finger's x `[test]`, with no cancel zone. The haptic and page slide stay in
  `MainTabsView.select`.
- **Never animate `.glassEffect` across the bar** `[prose]`: glass draws at its final layout
  position. The Lens is placed straight at the finger and never travels, and stays mounted at zero
  size between touches (glass inserted fresh draws two frames late).
- **Each tab is one VoiceOver element and keeps `.accessibilityShowsLargeContentViewer`**
  `[prose]`; the icons are frozen (`Font.glyph`).

## Backend: hand-rolled, no `supabase-swift` (`BlockParty/Backend/`) `[prose]`

- **Never build a Supabase request outside `Supabase`** (`SupabaseHTTP.swift`). `[prose]`
- **Always get tokens via `AuthStore.validAccessToken()`** `[prose]`: GoTrue rotates the refresh
  token, so refreshes funnel through one in-flight task.
- **Community identity lives in `town_profiles`, never the other app's `profiles`.** `[prose]`
- **Never open a second `RealtimeClient` on `club_events`**: `LiveGames` holds the one connection.
- **Realtime sends a DELETE to everyone subscribed, past the read rule, with the row's primary
  key**: a table in the publication never has a key that says anything. A column no client should
  see isn't granted.
- **Chat: every write and read is a function.** A new kind of room stays out of
  `private.in_chat`'s member branch and `get_chats`' `others`, or everyone who opened it stays in.
- The publishable key is safe to ship; **RLS is the real boundary.**

## Features (`BlockParty/Features/`, one folder per screen)

- A `SomethingView` paired with a `SomethingModel` that owns state and API calls; new code goes in
  the folder its feature already owns.
- `user_utility_prefs` holds real per-user settings: a Civic tab built later must read it back,
  not start from defaults.
- **`ONBOARDING.md` is the spec: read it before changing onboarding.** `[prose]` The primary
  button keeps one fixed position for the whole flow; the shell owns the chrome and footer.
- **You: no made-up counts** `[prose]`. `EditProfileView` writes server-first and shows a real
  save failure.
- **One `ProfileModel`, one `GroupsModel`** `[test]`, both held by `AppSession`. Never make a
  second `ProfileModel` or write `Interests`' keys elsewhere `[prose]`; never read `get_groups` or
  keep a Group's state anywhere else.
- **Every read and write goes through the one client** `[test]`: a model's is the session's (`AppSession`), and a
  screen outside one uses `Supabase.app`; never a client of its own. Live, samples or offline is the client's
  `mode`, never a screen's. Under samples the client answers each read in the server's shape (`SampleAnswers`) and
  nothing leaves the phone, so a new sample is a server-shaped answer, never a hand-built card (codebase-health-3
  07, 24, 26).
- **Any share calls `ShareCenter.shared.present(SharePayload(...))`**; the preview is what is sent.
  Add a share as a `SharePayload` factory.

## Town feed

- **What is in it and in what order is the database's** `[test]` (`get_town_feed`, whose body is
  `private.town_feed`). **Never filter, re-sort or re-word it in the app** `[prose]`: change the
  function and its tests. Both are edited in `supabase/town_feed.sql` and each new migration copies
  it `[test]` (steps: `supabase/README.md`). `get_event_of_the_day` repeats the feed's start-time
  patterns: a change to `start_minutes` changes it too.
- **`TownFeed` is the app's one module for it** `[test]`; its client is the session's, and whether it is
  live, showing samples or offline is the client's (`Supabase.mode`).
- **`RealLifeActions` is the one home for Going, Heart and Save** `[test]`. **Never keep Going or a
  heart in a screen's own state** `[prose]`. A card or Event page outside the shell needs
  `RealLifeActions.preview`, or it crashes.
- **The order changes only under the Splash screen, on a pull, a retry or a new account** `[test]`
  (`TownFeed.covered`): never re-sort in the app. The poster, Going and Today keep the same rule
  (`TownFeed.column`), so a new thing at Town's top goes through it or it pushes the cards down late.

## Town top bar (`Features/Town/TownBar.swift`)

- **The bar's height is a constant 58 and must stay one** `[prose]`: as a `safeAreaInset`, its
  height is the feed's top inset (the scroll-geometry loop in `docs/rules/swift-traps.md`).
- **Never `.safeAreaBar` + `.scrollEdgeEffectStyle(.soft)`**: it flipped dark over photos. The bar
  brings its own soft edge (`StatusEdge`, `BarEdge`; BP app `references/soft-top-edge/SPEC.md`).
- **The edge is not a material** `[test]` (`PartialBlurView`): start its paused animator on the
  next run-loop turn after the view lands in a window; one blur spans the whole height; UI tests
  launch with `-ui-tests`, which leaves the blur off.
- **The feed holds the clock black** `[test]` (`AppearanceStore.holdsClock`, a set of holders).
- **The chrome is removed when hidden, not faded** `[prose]`, and **chrome that has left takes no
  taps** (`.allowsHitTesting`, `.accessibilityHidden`). Keep the `+ geometry.contentInsets.top`
  term: it makes 0 mean "at rest".
- **One row on Town, Friends and Search** `[test]` (`TopRow`, `TownBarTests`): the house and BlockParty. where
  Pinterest's logo is, your Profile's round button alone at the right (BP app you-tab 20). The bell is beside your name
  on your Profile (`NoticesBell`); nothing else goes in the row.

## Feed content and admin

- **The Town feed's rules live in `get_town_feed`, not in the app** `[prose]` (BP app town-feed 05,
  Jesse, 2026-10-08): do not adopt `feat/tab-town`'s `townSurfacing`.
- **Admin is a flag on one account, not an email** `[prose]`: `public.is_admin()` reads
  `app_metadata.admin`, which only the service key writes; the app's gate is `AuthStore.isAdmin`.
