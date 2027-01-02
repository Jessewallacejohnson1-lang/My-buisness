# Flaky tests

Tests that have gone red on GitHub with no change that touched them. bp-build's `ci_wait.sh` reads
this file at the pushed commit and says "known flaky" for a test listed under Flaky, so a red run
tells a ship whether the red is its own. Unit tests count too: the list lives here, beside the
UI tests that flake most.

One line per test: `Class.testMethod`, when it flaked, the cause if found, the fix commit. A fixed
flake moves to Fixed, dated, and stays there.

## Flaky

- 2027-01-02 · `NewsCardGrowsUITests.testAnOutletsStoryOpensInTheAppAndADragDownClosesIt` and `NewsPostPillUITests`'
  `testANoPhotoPostsLineOpensThePostFromItsBottom`, `testANoPhotoPostsLineOpensThePostFromItsTop`,
  `testANoPhotoPostsNameOpensThePlace` and `testATapOnThePhotoStillOpensThePhotos` · red on GitHub at iOS main 1944d6e
  (run 53273522523, BP app you-tab 20, the one top bar), then green on the second try of the same commit: taps landed, but
  no drag scrolled Town or Friends for about 6 minutes of launches one after the other; green on the Mac at GitHub's
  phone size, 17 of 17 in GitHub's own order · cause not found
- 2027-01-01 · `SwipeOutTests.testAPageThereFromTheFirstFrameSwipesBack` ("the swipe didn't leave Settings") and
  `LaunchBallTests.testATapOnceTheYellowIsGoneReachesTown` · each red, then green on its second try in one `xc.sh test`
  on the Mac at load 28 to 50 (BP app you-tab 20, which touches neither Settings nor the launch) · cause not found; a
  guess: the load
- 2027-01-01 · `HelloPillPushUITests.testASlowPushUpSendsThePillAway` ("pushed up, the pill came back down") and
  `NewsPostPillUITests.testANoPhotoPostsLineOpensThePostFromItsBottom` ("the tap didn't open", both tries) · red in one
  `xc.sh test` on the Mac after another run's build and test there (BP app town-feed 111, which changes only which picture
  a pill and its list show); green in the full run four hours before, and both green alone right after, at load 4; the
  first also red on GitHub at bf4a604, then green on its second try (BP app backlog 168) · cause not found
- 2026-12-31 · `OnboardingDoubleTapTests.testADoubleTapOnBackStopsOnTheFirstQuestion` ("never reached the name page") ·
  red, then green on its second try in one `xc.sh test` on the Mac, the load near 57 after it (BP app backlog 170, which
  changes the Events page only) · cause not found
- 2026-12-30 · `EventCardPhotoTapTests.testSingleTapOnPhotoPushesTheEventPage` ("a single tap on the photo did not push
  the event page") and `PollTitleTapUITests.testATapJustOffTheTitlePutsTheCursorInIt` ("at the finger, not the end:
  First post is up nowV") · each red, then green on its second try in one `xc.sh test` on the Mac that began at load 3
  (BP app watch-every-place 87, which changes the small game rows only) · cause not found
- 2026-12-30 · `EventCardPhotoTapTests.testDoubleTapOnPhotoLikesAndDoesNotPush` ("a double tap on the photo pushed the
  event page") and `StartGroupSwipeTests.testTheEdgeSwipeGoesBackToStartAGroup` ("the swipe didn't go back to Start a
  group") · each red, then green on its second try in one `xc.sh test` on the Mac at load 30 to 58, the database stories
  running beside it (BP app town-feed 108, which touches neither) · cause not found; a guess: the load
- 2026-12-29 · `SmallCardsTests.testALogoThatFailedIsReadAgainWhenTheCardComesBack` ("the circle asks for nothing": 3
  asks, not 0) · red, then green on its second try in one `xc.sh test` on the Mac (BP app area-news 11, which adds a
  list to a Newsroom's page, no logo code); green first time in the full run an hour before · cause not found
- 2026-12-28 · `LaunchBallTests.testTownIsThereAndTappableAfterTheLaunch` ("Town's card didn't open after the launch",
  both tries) and `EventCardPhotoTapTests.testASidewaysSwipeOnTheCardOpensNothing` (red, then green on its second try) ·
  in one `xc.sh test` on the Mac that ended at load 79 (BP app town-feed 103, which changes only what stands in for a
  missing logo); both green in the full runs before it and in the next one, at load 3 · cause not found
- 2026-12-28 · `NewsPostPillUITests.testTheLineUnderTheWordsOpensThePost` ("Not hittable" on the posted line at
  y 712, then "a tap on the posted line didn't open the post" on its second try) · red in one `xc.sh test` on the Mac
  (BP app break-it 62, which changed only the Group chat's Block; 2127 passed), then its class 3 of 3 green alone ·
  cause not found; a guess: the `-feed-scrolled-y` jump missing, as the photo test's Fixed line below
- 2026-12-28 · `NeighbourPostCardUITests.testADoubleTapHeartsAndATapOpensThePhotos` ("a double tap didn't heart the
  post") and `OnboardingNextBarTests.testNextBarHoldsStillOnEveryStep` (the bar 2.5 pt low on step 1) · each red, then
  green on its second try in one `xc.sh test` on the Mac (BP app inside-cards 48's Ship after merging main 00efcdff; the
  change is the Event page's small map; load about 20, the UI suite 707 s); both green first time in the next run, 561 s
  at load 5, beside 559 s for the run before the change · cause not found
- 2026-12-27 · `PushTests.testAppleGetsBothAnswersOnTheMainThread` · red on GitHub in runs 51135352500, 51312323471,
  51383509790 and 51539010876 (2026-12-22 to 12-24), always "alert answered" unfulfilled, the last two after its wait
  went from 2 s to 10 s; green on the Mac each time · cause not found; a guess: the tap, answered first, has the host
  app's shell open a page on the main thread before the alert's turn · tried 2026-12-27 (BP app backlog 145): the alert
  is answered first. Back to Fixed after two weeks with no red
- 2026-12-26 · `EventCardPhotoTapTests.testAHeldCardOpensItsMenuAndItsButtonsKeepTheirTaps` · red, then green on its
  second try on GitHub (run 52033936303, BP app codebase-health-5 08's Ship, which changed no Town card) · cause not
  found
- 2026-12-25 · `CodeBoxPasteUITests.testTapOnTheOpenBoxPastesTheCode` and
  `EventCardPhotoTapTests.testAHeldCardOpensItsMenuAndItsButtonsKeepTheirTaps` · each red, then green on its second try
  in one `xc.sh test` on the Mac (BP app break-it 22's run, which changed only the Friends Contacts page; load 150 to
  230 from other chats' builds) · cause not found
- 2026-12-25 · `PostPageHidesUITests.testNotInterestedFoldsThePostToItsUndoLineAndUndoBringsItBack` · red, then green on
  its second try in `xc.sh test` on the Mac (BP app friends 30's Ship after merging main 3072313c; the change is the
  Friends tab's picture tabs, no post page code; load over 30, another chat building beside it) · cause not found
- 2026-12-23 · `LaunchBallTests.testTownIsThereAndTappableAfterTheLaunch` · red, then green on its second try in
  `xc.sh test` on the Mac (BP app codebase-health-5 04's Ship after merging main 0816a6e; the change is a photo's
  fallback, no launch or Town card code; load about 15): "Town's card didn't open after the launch" · cause not found
- 2026-12-22 · `NeighborSearchTests.testNoResultsStaysWhileTheNextWordsAreAsked` · red, then green on its second try in
  `xc.sh test` on the Mac (BP app backlog 103's run, which changed only the For you card's top; other chats' builds were
  running) · cause not found
- 2026-12-17 · `EventCardPhotoTapTests.testASidewaysSwipeOnTheCardOpensNothing` · red, then green on its second try in
  `xc.sh test` on the Mac (BP app backlog 67's run, which changed no Town card: its photo option is off there; load
  over 100 during the run) · cause not found
- 2026-12-17 · `LaunchBallTests.testATapOnceTheYellowIsGoneReachesTown` · red, then green on its second try in
  `xc.sh test` on the Mac (you-tab 17's Ship after merging main, minutes after a restart; the change adds a Town bar
  button, not the launch) · cause not found
- 2026-12-13 · `EventCardPhotoTapTests.testADragOnThePhotoScrollsTheFeed` · red, then green on its second try in
  `xc.sh test` on the Mac (notifications 06's run, which touched no Town card; load near 20 after a cold build) · cause
  not found

- 2026-12-08 · `town_feed_top.test.mjs` "a roll leads with the real happenings of the next 7 days, the big ones the
  likeliest first (town-feed 73)" · red once on GitHub (run 47986163355, a7cbd78, a Swift and image change; its parent
  a02dbd2, the same SQL, green ten minutes before): Big Saturday led 55 of 60 rolls against its floor of 57 · green on
  rerun · no fix yet: its seeds are fixed, so something in the roll still draws at random
- 2026-12-04 · `AfterFramesTests.testRunsOnceAndNotBeforeTheFrames` · red once on GitHub (run 47272078441, 2b1c61c, a
  push that changed one comment): its 2-second wait ran out · green at 1c30249 · red again
  2026-12-27 (run 52088392369, e015dee, BP app inside-cards 46, which changed the Event page's bar only) · cause: a slow
  GitHub Mac draws no frame for 2 s; the wait is 20 s now, moves to Fixed once GitHub has been green with it
- 2026-12-02 · `PhoneSignInTests.testLeavingALateVerifyFreesTheScreenAndItsAnswerSignsNobodyIn` · hung 5 minutes in a full
  run on the Mac on feat/post-day-limit (New post's day limit; no sign-in code), at load over 20 with three runs building,
  and the run was interrupted · passed alone straight after, and the other 1,399 passed without it · no fix yet
- 2026-11-30 · `TownFeedEventsTests.testAStuckSendDoesNotHoldThePull` · red once on GitHub on where-a-tap-goes
  (no feed code): 19.6 s against its own 10 s wall-clock limit · green on rerun · no fix yet: its wait counts the
  runner's speed
- 2026-11-23 · `EventCardPhotoTapTests.testDoubleTapOnPhotoLikesAndDoesNotPush` · red once on the Mac in a full run on
  feat/new-tab-pops-in: the double tap did nothing ("Not liked", no page pushed) · main 10716d7's own code fails the same
  way, 3 of 40 repeats (the branch 1 of 40), at load 2 to 12 · no fix yet: a lost double tap, not a slow one · 40 of 40
  passed on 2026-12-05 (small-ios-fixes-6, main 254c3ad's double-tap code) at load 10 to 56, so left unchanged ·
  red again once on 2026-12-12 in a full run on feat/friends-tab-pills (no feed code), green on xc.sh's retry
  · and on 2026-12-25 on feat/typed-welcome (onboarding only), green on xc.sh's retry
- 2026-11-22 · `EventCardPhotoTapTests.testSingleTapOnPhotoPushesTheEventPage` · red once on the Mac in a full run on
  feat/new-tab-pops-in (the tap pushed nothing) · passed alone straight after and in the next full runs · no fix yet
  · red again 2026-11-25 in a full run on feat/follow3-rating (onboarding's Follow 3; no Town card code) at load about 36,
  passed alone straight after
- 2026-11-18 · `AppSessionTests.testLaunchRunsEachJobOnceAndStopsWithTheShell` · red once on the Mac in a full run on
  feat/player-stats (a game page's player stats; no launch or Search code) at load about 19: XCTAssertTrue failed at
  line 225 · passed alone straight after · no fix yet · red again 2026-11-19 in a full run on
  feat/business-profile-look (a place's page; no launch code), passed alone straight after
- 2026-11-15 · `EventCardPhotoTapTests.testEdgeSwipeOverTheHeroPopsAndTheRootStillPushes` · crashed (signal term)
  once on the Mac in a full run on feat/name-hint (the onboarding name box's hint text only) just after merging
  663ca83, at load 30 to 50 · passed alone straight after · no fix yet
- 2026-11-15 · `LaunchBallTests.testTownIsThereAndTappableAfterTheLaunch` · red once on the Mac in a full run on
  feat/search-titles (Search's header and pills only; no launch or Town code) at load over 100: "Town's card didn't
  open after the launch" · passed alone straight after, and in the next full run at load about 15 · no fix yet
- 2026-10-30 · `town_feed.test.mjs` "the feed is read in under 100 ms with 5,000 people" · red on
  fix/rootview-typecheck (run 41157284060, a Swift-only change): median 250.2 ms against CI's 250 ms
  budget · a slow GitHub runner; green on main at fbd23337 and 4d97358e · no fix yet on GitHub (the
  Mac's half is under Fixed)
- 2026-11-15 · `LaunchBallTests.testTownIsThereAndTappableAfterTheLaunch` · red once on the Mac in a full run on
  feat/inside-cards-29-live-door (the bell and pill's own-Event card; no launch or Town card code) at load 48 to 17:
  "Town's card didn't open after the launch" · passed alone straight after (23 s) · no fix yet · the same run's
  `EventCardPhotoTapTests.testDoubleTapOnPhotoLikesAndDoesNotPush` crashed (signal term) and passed alone too
- 2026-11-13 · `EventCardPhotoTapTests.testAHeldCardOpensItsMenuAndItsButtonsKeepTheirTaps` · red once on the Mac
  in a full run on feat/nothing-scheduled (no Town card code: school rows and the sources scripts) just after merging
  e5d335e4: "a tap on the poster's heart didn't like it" (the like's wait timed out) · passed alone straight after,
  at load 33 to 40 · no fix yet · red again 2026-11-13 in a full run on feat/game-logo-lift (game card logos; no
  poster or heart code) just after merging f9d31a9e, the same timed-out like, at load 45 to 57 · passed alone straight
  after, at load 10 to 29 · red again 2026-11-25 in a full run on feat/follow3-rating (onboarding's Follow 3; no Town
  card code) at load about 36, passed alone straight after · red again 2026-12-06 in a full run on feat/terms-privacy-app (Settings rows and the Welcome line; no card code) just after merging 16bb093d, "a tap on the card's heart didn't like it", after a hung run at load 50 · passed alone straight after · red again 2026-12-22 in a full run on feat/polls (a post's poll; no Event card code) just after merging 3c1a9a00, "no big event card on Town", green on its second try
- 2026-11-13 · `EventCardPhotoTapTests.testDoubleTapOnPhotoLikesAndDoesNotPush` · red once on the Mac in that alone
  run, at load 40: "a double tap on the photo pushed the event page" (the two taps read as one) · passed in the full
  run just before · no fix yet: on a loaded Mac the double tap's gap can outlast the single-tap wait
- 2026-11-07 · `EventCardPhotoTapTests.testADragUpOnThePhotoScrollsTheFeed` · red once on the Mac in a full run at load 50,
  on feat/review-queue-details just after merging a941d5e7, a change with no Town card
  code: the card never moved (659 not under 609) · passed 3 of 3 alone straight after, at load 16 to 26 · no fix
  yet: a 0.05 s press before the drag may read as a hold on a loaded Mac
  · red again 2026-11-18 in a full run on feat/map-glass-ring just after merging 9a6a0f2 (Town feed read-ahead),
  load about 17 over 15 minutes: same 659 not under 609 · passed 3 of 3 alone straight after, at load 4 to 5

- 2026-11-07 · `morning.py --selftest` "finish once more writes nothing new but the report's one row, and
  says the same" · red once on the Mac on feat/never-blind (a change to `live_lines` only), green on the next
  two runs · the report's Firecrawl line ("credits unknown (... Could not reach the Composio Dashboard ...)")
  comes from a live call, so two runs a moment apart can word it differently · no fix yet: fake the credits read
  in the self-test
- 2026-11-13 · `RealLifeActionsTests.testTheLastTapWins` · red at c6d316a4 (run 43468545945, attempt 1), a change
  to `sources/` and `DECISIONS.md` only (BP app event-photos 19): "Leave lands after Join, never before" got `[true]`
  where `[true, false]` was expected, and its mirror `[false, true]` for `[true]` · the rerun passed · cause not
  found: two taps' writes land out of order on a slow runner · no fix yet
- 2026-11-15 · `RealLifeActionsTests.testAHeartAndAJoinShakeOnlyWhereTheirControlIs` · red at 9488448 (run
  43799992618, attempt 1), a change to Search's matching only (BP app search-helpful 02): "the card's RSVP shakes
  and buzzes as Join does" got 0 shakes where 1 was expected · passed on the Mac (1,061 tests) and on the rerun ·
  it sleeps a fixed `(hold + flip) * 3` before reading, as the 2026-10-30 RealLifeActions flakes did · no fix yet:
  wait on the count, as its heart half already does
- 2026-11-14 · `OnboardingNextBarTests.testNextBarHoldsStillOnEveryStep` · red once on the Mac in a full run on
  feat/splash-wordmark (the launch only; UI tests skip the launch) at load 100 to 150, just after a macOS update:
  "Failed to get list of active applications: Timed out while fetching attributes
  'XC_kAXXCAttributeFocusedApplications'", XCTest's own read of the screen timing out · passed alone straight after
  (66 s) · no fix: XCTest's accessibility read under load
- 2026-11-14 · `friend_requests.test.mjs` "search and the Friends page stay quick with 5,000 neighbours", on the Mac
  only · red in the pre-push quick checks at load 390 (feat/guardrails-4, a change to `scripts/` only): search 1503 ms
  against 1500, Friends 3760 ms against 3000; the whole database stories took 12 minutes; red again the same hour in a
  full `ci_checks.sh` at load 100 to 300 (Friends 3756 ms), every other story green · no fix yet: skip its timing
  on a busy Mac, as town_feed.test.mjs's 5,000-people read does (Fixed, 2026-11-01)
- 2026-11-14 · `PhotoPinchUITests.testAPinchOpensNothingAndLeavesTheFeedWorking` · red once on the Mac on
  feat/pinch-edge just after merging 070f0204, at load 134: "after a pinch the feed didn't scroll" (the poster stayed
  at 137.7, the drag after the pinch never moved the feed) · passed alone twice straight after, at load 120 to 175 ·
  no fix yet: the 0.05 s press-then-drag can land as a tap on a busy Mac; drag again until the poster moves
- 2026-12-31 · `town_feed.test.mjs` "the feed is read in under 10 yardsticks with 5,000 people" · red once on the Mac in a
  full run on feat/school-visits, at load over 200 with six other test runs going: 10.80 yardsticks · the old and the new
  `private.events_shown_to` read in turns in one process, 11 rounds: 7.29 and 5.31 yardsticks, the same rows in the same
  order · no fix yet
- 2026-12-31 · `activity_games_day_games_many.test.mjs` "a day's games for a reader who stars 25 school activities are read
  in under 2 yardsticks" · red once on the Mac in a full run on feat/school-visits, at load about 90: 2.01 yardsticks (0.93 in
  the full run before) · the old and the new `private.events_shown_to` in turns, 21 rounds: 1.01 and 0.91, the same games in
  the same order; passed alone straight after (1.09) · no fix yet

## Fixed

- 2027-01-02 · `TownFeedGapsTests.testNotInterestedLeavesNoBlankCard` ("80.0 is not less than 40.0 - a card went blank
  after the one above it was hidden", 80 or 81 each time) · red on GitHub at iOS mains f513f05, 5afeb88, bf4a604 and
  49403c1 (2026-12-30 to 2027-01-01), never on the Mac · no blank card: its picture is the third frame of an ordinary
  fold, which the Mac passes through 0.1 s after the tap and closes 0.3 s later; GitHub's machine was still there after
  the test's one second · the class now gives a gap up to 10 s to close, and one that stays is red (BP app backlog 176)
  · fix in this commit
- 2026-12-31 · `town_feed.test.mjs` "the mix spreads the ads: each once a round, at most 1 card in 15 over the rounds,
  never by its own host, gone once hidden, muted or taken down (town-feed 108)" ("0 !== 1": 14 Events and 4 ads gave no
  ad) · red once on the Mac 2026-12-30 and once on GitHub (run 52912882723, iOS main 1630353e) · the 14 Events were a
  slice of the feed's order, which moves with each run's new ids; beside one of Bo's, Bo's ad waits a round, as it
  should (10 of 200 draws with one such Event, 27 with three, 0 with none) · the 14 are now none of Bo's · fix in this commit
- 2026-12-31 · `GroupCardPressTests.testABarOverAPressedPictureDimsWithTheScreen` ("210" is not less than "210" - the
  bar dims over the picture) · red once on GitHub (run 52917941644, iOS main d7773202, a change to sends) · the test
  stopped waiting at the page's first grey of 210, with the dim still coming in · it, and the class's other dim test,
  now wait until the grey holds still · fix in this commit
- 2026-12-29 · `EventCalendarPageTests.testTheCalendarsButtonsAnswer` ("Failed to determine hittability of "Event
  calendar" Button: Activation point invalid", both tries on GitHub, run 52548605514; once on the Mac 2026-12-25) ·
  Town's copy of the button stands off screen while Search shows, and XCUITest sometimes throws when asked `isHittable`
  of it · `onScreen(in:)` (`OnScreen.swift`) asks only the copies whose middle is in the window, shared with
  `FriendsTabTurnsUITests` · 20 of 20 on the Mac · fix in this commit
- 2026-12-29 · `AtNamesUITests.testTypingAtShowsTheRowAndAPickWritesTheName` ("Pi @Dale Brunner" on GitHub, run
  52548605514; "Pith @Dale Brunner" at fa713b4a; once on the Mac 2026-12-25) · only "dal" was typed a key at a time, the
  words before it still in one burst, and letters were lost · every letter is typed a key at a time · 20 of 20 on the
  Mac · fix in this commit
- 2026-12-21 · `NewsPostPillUITests.testATapOnThePhotoStillOpensThePhotos` · red 2 of its first 15 GitHub runs on
  main (042c2ac, 8846c99; both green on the next run): "a tap on the photo didn't open the photos" · cause: the
  `-feed-scrolled-y 1150` launch jump sometimes does nothing (the photo at y 1337, exactly 1150 pt below where it lands,
  2 to 8 of 10 runs in three sets on the Mac at load about 25), and the test tapped a fixed point 250 pt under the pill,
  off the screen; the other tests on that flag can still miss the same way · fix in this commit (BP
  app post-card 06): it finds the photo itself, drags the feed until the photo shows, waits for it to hold still, and
  taps its left side · 10 of 10 on the Mac, three sets
- 2026-12-09 · `EventCardPhotoTapTests` (all 7) · on feat/small-cards (town-feed 87) a 200 s hang on the first look
  at the screen, `link.exists` in `firstBigTownCard`, in half the runs and 7 of 7 with the feed opened at one spot ·
  cause: a News photo card on screen (`-town-news`, which the branch had added for room) keeps the main thread busy
  under XCUITest's looks; the same spot with Going swapped for an empty block hung too, and with no `-town-news` all 7
  passed on the first try · fix in this commit: no `-town-news`, and the drag test drags down, where there is room ·
  the News card itself is BP app town-feed 88
- 2026-12-06 · `EventCalendarPageTests.testNextMonthTurnsTheMonthOnTheWeeksCalendar` · red in 2 of 3 full runs
  on feat/calendar-for-you, and in 1 of 29 runs alone on main (7 more passed in 23 to 37 s, against 8 s) ·
  each photo the Event calendar draws ran Vision's face and saliency look on the simulator's CPU, all at once, and one
  XCUITest look at the screen then took up to 19 s, past the 20 s wait · photos skip that look under `-ui-tests`: 16 of
  16 alone at 8 to 10 s · fix in this commit

- 2026-12-05 · `OnboardingFinishTests.testNextOnTheLastStepBringsUpTheTabs` ("the tabs never came up after Next": red twice
  in a full run on feat/small-ios-fixes-6, on GitHub at 8372222, and 39 of 40 on a fresh simulator) · Contacts reads
  iPhone's contacts as it shows; on a simulator that had never answered, Apple's sheet came up and Next's tap landed on
  its "Select Contacts" · the test asks fresh each run and allows the prompt (`ContactsPrompt`, shared with
  `OnboardingNextBarTests`) till the step shows what it read: 20 of 20 on a fresh simulator at load 110 to 180
- 2026-12-05 · `AtNamesUITests.testTypingAtShowsTheRowAndAPickWritesTheName` ("typing @dal showed no row", red in
  full runs and alone about 14 times since 2026-11-15, three in a row on 2026-11-19) · typed in one burst, faster than
  the field's redraws, the cursor slipped back a letter and the words read "@dla" (main red 3 of about 120 on
  2026-12-05) · the test types the name a key at a time, as a thumb does: 120 of 120 (small-ios-fixes-6). The app's
  cursor slip at burst speed is BP app backlog 20's
- 2026-12-03 · `YouCalendarTests.testRealLifeActionsDriveLiked` (red at 0b154f22, 2026-11-08),
  `FriendsBookTests.testAFailedUnfriendComesBackAndShakes` (red at load 38, 2026-10-30) and
  `FriendsBookSuggestionTests.testAnXThatFailsBringsThemBackWhereTheyWere` (red at load about 200, 2026-11-14) ·
  each slept a fixed time (50 ms, hold + flip + 150 ms, 200 ms) that a busy Mac outlasted; in the You test, a heart
  still on its way when the failing tap came read that tap as already written, so nothing failed and the card
  stayed · they wait on the state they check (`waitWhile`): the You test on what the server took, the Friends
  tests on the turn back and its shake, as do FriendsBookTests' other turn backs · fix in this commit
- 2026-11-01 · `EventCardPhotoTapTests.testASwipeOnTheTitlePagesThePhoto` · red again on 076c0223, a
  database-only commit (run 41256785507, attempt 1; the rerun passed), after its 2026-10-25 fix
  below · cause not found · gone with the test: a Town card no longer swipes (BP app town-feed 40)
- 2026-11-04 · `town_feed.test.mjs` "feed-load: with 5,000 people, Event of the day never works out the
  whole feed, and reads faster" · red on 57f3a253, a commit touching only `social.md` and `check_judge.py`
  (run 41857161145, attempt 1; the re-run passed): no picks 127.7 ms against 178.2, half being 89.1. Red on
  the Mac on 2026-11-03, in fix/morning-1103's `ci_checks.sh db` while another chat was building (load near
  120): 76.6 ms against 148.6, half being 74.3. Red on 2026-11-04 in a pre-push check (load near 14): 38.6 ms
  against 75.7, half being 37.8 · it compared two timings on a busy Mac or a slow GitHub runner · it now
  counts the Events each read works out with Postgres's own count (11 of the feed's 59, 3 runs of 3 the same;
  59 of 59 when Event of the day is made to read the whole feed), and times nothing · fix in this commit
- 2026-11-03 · `SearchModelTests.testAroundTown` · red once in feat/play-words (no Search change): "Lee's Ace" came back nil · `aroundTown` orders tiles by `Hasher()`, which Swift seeds anew each launch, then keeps `aroundMax`, so 1 launch in about 11 cuts the place the test looks for; the same seed also isn't the same order across launches · fixed 2026-11-04 in 5d8f1f50: the test now deals exactly two whole blocks, so no shuffle can cut the place it looks for

- 2026-11-02 · `event_photos.py --selftest` "the batch names each picture and its source; a block
  with none isn't shown" · red on 4419fe77, a DECISIONS.md-only commit (run 41502676020, attempt 1)
  · it looked for "e3" anywhere in the batch file, whose first line holds the random temp folder's
  path, and about 1 name in 200 holds "e3" (reproduced with TMPDIR set to a folder named e3) · it
  now looks for the block itself, `"event": "e3"` · fix in this commit

- 2026-11-01 · `town_feed.test.mjs` "an event card shows its place's photo of what the event is, in
  season, taking turns (event-photos 07)" · red on 94738acd, a Swift-only change (run 41114834248) ·
  its 8 Events had random ids, which hash (`md5(e.id || s.id)`) onto 2 any-season photos, so about 1
  run in 128 all picked one · fixed Event and photo ids that pick both, 20 runs of 20 green · fix
  d82e178c
- 2026-11-01 · `town_feed.test.mjs` "the feed is read in under 100 ms with 5,000 people", on the Mac
  only · red while the Mac was building, against the busy Mac's 250 ms budget: twice in the pre-push
  quick checks (489 ms at load 90; once at load 11) and 782 ms at load 68 · a busy Mac (load over 8)
  now logs the reading without timing it, since GitHub times every push: 254.8 ms at load 15 passed
  · fix in this commit
- 2026-10-30 · `RealLifeActionsTests.testTheLastHeartTapWins` (red at 30e6168, 2026-10-25),
  `RealLifeActionsTests.testAClosedPageCountsNoShake` (red at 54a27ac, 2026-10-21, and fb5cedb) and
  `YouCalendarTests.testRealLifeActionsDriveWhatShows` (red at b2331ba) · each slept a fixed time
  (150 ms, 720 ms, 50 + 200 ms) that a slow GitHub runner outlasted · they wait on the state they
  check (`waitWhile`, at most 5 s), and the You test's refused Join is its own Event, so no write
  still in flight can fail · fix in this commit
- 2026-10-25 · `EventCardPhotoTapTests.testASwipeOnTheTitlePagesThePhoto` · red on 4 main runs
  in a row from ee03ef6 · a quick drag flung the feed until the title sat under the status bar,
  where iOS keeps the touch · fix 6484bce (the drag stops before it swipes)
