# DEBUG launch arguments

DEBUG-only launch arguments, for headless checks. The app reads them in one place,
`BlockParty/Support/LaunchFlags.swift`, and a Release build reads none.

**A flag's line is the `///` comment above its case in `LaunchFlags.Flag`**: what it does, what it needs
and its ticket. Xcode's Quick Help shows it; `grep -B3 '"-town-news"' BlockParty/Support/LaunchFlags.swift`
finds it from a shell. A new flag gets its line there, never here: `LaunchFlagsTests` fails on a flag with
no line (codebase-health-3 17). This file keeps only what holds across flags.

## How flags work together

- **Samples and offline.** Only the app's one client (`Supabase.mode`) acts on them. Under
  `-town-samples` nothing leaves the phone: every write (Join, heart, save) is answered on the phone, and
  every read as the server would answer it (`SampleAnswers`: the Town feed's and You's built from now,
  the reads open to everyone as the live server answered on the day they were saved, moved on to today); under `-town-offline` every call fails before it is sent, so a Join or heart stays tapped and
  keeps trying. When both are passed, offline wins on every screen. `-town-refuse`, `-town-server-fault`
  and `-town-offline-for` are read with them (codebase-health-3 07).
- **Most `-town-*` flags need `-town-samples`**, and each game flag needs `-town-games`: a flag's line
  names what it needs.
- **Onboarding.** A first launch shows onboarding. `-skip-onboarding` skips it, and so does `-ui-tests`
  without `-onboarding`; eyes.py adds `-skip-onboarding` to every launch whose flags don't hold
  `-onboarding`. Its saved step lives in `UserDefaults` (`onboarding.step`, `onboarding.finished`).
- **Any launch flag** keeps the day's hello pill away (`-hello-drop` and `-new-event-photo` let it drop)
  and turns off reopening where you left off (`-left-off` keeps it), so a screenshot run starts plain.
- **The launch** plays on every launch except under `-ui-tests` (`-launch-play` plays it there too).
- **Nothing here can type or scroll on BP Build**, which is why many flags type words, pick photos or
  open screens for you.
- **The bell's screen and its samples** are reached only by a tap: `-open-notifications` and
  `-notice-samples` are the only way to screenshot them.

## Dead flags, for grep

These parse to nothing or no longer exist. Listed so a search for one lands here instead of
in a confusing silence: `-seed-places` (the Google place seeder, removed 2026-11-01), `-open-tab map`, `-profile-autoclose` (the Profile sheet, gone with five-tabs 03), `-briefing-gallery`, `-gallery-state`, `-feed-gallery`,
`-feed-state`, `-townnotes-gallery`, `-townnotes-gallery-page`, `-foryou-sample`,
`-foryou-no-tags`, `-foryou-empty`, `-almanac-write`, `-almanac-static`, `-almanac-fail`,
`-almanac-part`, `-almanac-demo-line`, `-horizon-press-card`, `-horizon-press-seeall`,
`-horizon-sky-gallery`, `-horizon-sky-gallery-page`, `-horizon-card-gallery`, `-horizon-scrub-demo`,
`-horizon-scrub-demo-script`, `-horizon-a11y-demo`, `-BPMockNow`, `-BPMockSunTimes`, `-BPMockDayState`,
`-BPMockNowSpeed`, `-map-sheet`, `-map-detent`, `-map-open`, `-map-open-poi`,
`-map-detail-expanded`, `-map-filter`, `-map-search`, `-map-search-open`, `-map-search-committed`,
`-map-save`, `-map-force-live`, `-map-autozoom`, `-town-rain`, `-town-rain-preview`, `-show-map-intro`
(the map reset, 2026-10-30), `-poi-logo-stub`, `-anon-data`, `-show-home` (2026-11-01), `-open-friends-chat` (2026-11-02),
`-yourday-*`, `-header-hairline`, `-open-speeddial`, `-speeddial-loop`, `-show-loader`,
`-show-loading-cover`, `-launch-splash-hold`, `-launch-splash-skip`, `-open-search` (now
`-open-notifications`), `-profile-expand`, `-show-onboarding`, the old `-onboarding-*` and `-bp-*`
families (all but `-onboarding-not-yet`), `-day-sheet-state cta`,
`-briefing-preview`, `-briefing-state`, `-feed-focus`, `-trivia-sample`, `-trivia-answered`,
`-trivia-streak`, `-trivia-low-sample`, `-today-feed-preview`, `-today-feed-empty`,
`-today-feed-skeleton`, `-day-sheet-preview`, `-day-sheet-state`, `-day-sheet-hold`,
`-day-sheet-demo`, `-utility-row-preview`, `-utility-expand`, `-utility-customize`,
`-utility-empty`, `-open-menu`, `-menu-autoclose` (all deleted 2026-10-25 with their code), every `-explore-*` flag (Activities), and every `-calendar-*`, `-insights-*`,
`-bento-*` and `-entries-expand` flag (Calendar).
