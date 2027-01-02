# Onboarding

The spec the onboarding flow is held to. Read it before building, rebuilding, or
changing any first-run screen.

## Status

Built and on (BP app onboarding tickets 16 to 24, 2026-10-30): `Features/Onboarding/
OnboardingFlow.swift` holds the steps, the saved place (`OnboardingStore`) and the Welcome;
`OnboardingChrome.swift` the backdrop, back chevron, progress bar and Next bar;
`OnboardingDone.swift` the Done pill. Phone and its texted code (`OnboardingPhone.swift`, BP app onboarding
17 and 82) are built behind one switch, `PhoneSignIn`, off until Jesse's own yes (BP app onboarding 56); on, they
come first, under "Continue with phone", on a screen over the Welcome that a relaunch never reopens. Continue
with Google (BP app onboarding 39, 2026-11-25) is the Welcome's first pill and Log in's first row (ClassPass's order:
the title, Google, "or", the boxes; no icon circle; like the other account screens, on white): Google's page in Apple's web sign-in sheet (`GoogleSignIn.swift`),
no SDK. An Apple or Google email that already has an account signs into it (BP app onboarding 60): Create account
proves its email with an emailed code (Forgot password's code screen), so GoTrue's own rule joins a proved account and
takes an unproved one's password away;
a new account's name line is filled with Google's name. Seven typed pages follow
(`OnboardingTyped.swift`, BP app onboarding 73, 2026-12-25; see *The typed pages*): the welcome, "What should we call
you?" (one line, the name shown; Search's first and last name are Apple's, Google's or Facebook's, else that line split
at its first space), "pick a color", "what's an event you love going to?", "What's your gender?", "When's your
birthday?" and, for 18 and up, "Do you have kids?" (BP app onboarding 75). Under 13 stops on the birthday; the business
page comes after the kids page. Then the tap steps, "Add a profile picture" first
(`OnboardingProfile.swift`, BP app onboarding 57; Bio left onboarding). A first launch shows it; an install that opened the tabs
before it was on never does. DEBUG `-skip-onboarding` (eyes.py adds it) and `-ui-tests` skip it,
and `-onboarding` shows it anyway. Finishing stamps `town_profiles.onboarded_at` with the
birthday and interests before the Town feed's first read, and a stamp already on the server
skips the flow on a reinstall.

`OnboardingChrome.swift` draws Luma's look (BP app onboarding 34, 2026-11-09): the canvas (the app's
white since BP app backlog 46, 2026-12-17; Luma's pale grey before), a grey icon circle over each question and the flat Next pill. It also draws the Big art
look's shared pieces (BP app onboarding 43, 2026-11-19; see *Direction*): the dashes on every step from
Interests on (the typed pages, the business page and Photo have none, onboarding 73),
and the step colour and large drawing Under 13 wears.
`refs/onboarding/REFERENCE-SPEC.md`'s Duolingo press and progress numbers (section 8) are history:
nothing uses them now.

## Direction — Jesse's calls

**The spec is BP app `docs/plans/onboarding/SPEC.md`** (charted with Jesse 2026-10-23 and
2026-10-24), with its build tickets in `docs/plans/onboarding/issues/`. **The look is becoming Big art** (Jesse, 2026-11-19, BP app onboarding 42): the Reference is mock v2,
https://claude.ai/artifact/GdEqK43ciT5nCgyqxTUaGC, source `docs/plans/onboarding/assets/42-big-art/mock/`
(its sizes, colours and timings are in its CSS and script). Each step has a soft colour of its own, solid
for the top 150 pt and fading to white by 440 pt (#FBFAFD until BP app backlog 46), which glides to the next step's; one drawing 124 pt
tall heads the step and pops in; the question is centred, 26 pt bold on a 31 pt line; boxes are white
with a soft edge; the tracker is one 4 pt dash for each step, this step's filling as it arrives. Built so
far (onboarding 43): the dashes on every step, and the whole look on Profile (sand, its photo as the art)
and Birthday (lilac, Jesse's cake), and Under 13 (grey, an hourglass, its line and Close; onboarding 47, 2026-11-22). On a phone under 700 pt tall (the iPhone SE) Birthday's cake is 112 pt and its wheel has no home bar, so the date clears Next. Profile has since become Clubhouse's Name and Photo steps on white (onboarding 55, 2026-11-22; BP app `references/profile-clubhouse/`): Clubhouse's sizes in Apple's font, a 290 pt cream name box, a 158 pt cream squircle, Skip, and its narrow pill (the second exception below). Photo then became "Add a profile pic" (onboarding 57, 2026-12-04; BP app `references/profile-pic-tip/`): a 184 pt blue face squircle (a circle since 2026-12-09, BP app circle-faces) with a camera badge, a Skip pill and a plain Tip line, on the Code step's grey fade. All three then took October's look with today's parts (onboarding 66, 2026-12-14; BP app `references/name-photo-today/`): the BlockParty. name top left, a 30 pt bold question, the names typed on underlined lines, "Add a profile picture" over October's 170 pt grey face, no badge; the white screen, back chevron, glass Next and Skip kept. The Name steps and Birthday's lilac and cake then left for the typed pages (onboarding 73, 2026-12-25); Photo keeps this look after them, with every tap step's pill. Each other step keeps Luma's look below until its own ticket (48 to
52), as do Log in and Create account. Where mock v2 and Luma's mock differ on a step that wears Big art,
mock v2 wins. **Until then the look is Luma's** (Jesse,
2026-11-08; approved 2026-11-09): the Reference for every screen is mock v8,
https://claude.ai/artifact/MP8F7en27xmiB9Nz3d2k6J, source `docs/plans/onboarding/assets/33-new-look/mock/`
(its sizes are in its CSS; the Luma screens it copies are in `mock/refs/`). Where it and an older
mock or the spec's look differ, mock v8 wins. In short: Apple's font for every word, Done included,
but the Welcome's headline is Font Dubai (Inter Tight Bold from 2026-11-18 to 2026-12-01, onboarding 38); the app's white canvas (Luma's pale grey until BP app backlog 46); a 52 pt grey icon circle above each question; the question
at 24 pt semibold on a 30 pt line; Luma's
flat 48 pt black pill 20 pt from each side, which sinks to 97% and dims when pressed, greys while not
allowed and shakes; soft grey field boxes with a small label above. The Welcome keeps Nextdoor's
layout (ticket 25). Interests is one white card of
rows with check circles, its chips grey until picked; Follow 3 is Spotify's artist grid on a
night sky (onboarding 50, 2026-11-23; BP app `references/follow-spotify/SPEC.md`): a white 31 pt bold question at the left
and a white search box, 112 pt circles (a photo, or a logo on white) with Interests' ring and green check once
followed, the places that give the Town the most first (`follow_spot`, BP app community-value 04), no icon circle, no plus, no Follow pills; its Next pill is
Interests' white one. Schools left Follow 3 and Interests for a step of their own after Follow 3 (BP app onboarding 61,
2026-12-07; `OnboardingSchools.swift`): "Follow any schools?", the 11 schools of `Town.schoolsStep` in Follow 3's
circles, each crest on dark glass; a tap on a school with activities opens its sheet (Apple's sheet, the school page's
top, Follow, Search and a star on each activity, its top folding into the bar as the list scrolls), one with none
follows on the tap; its pill says Skip till a school or an activity is followed. Contacts (BP app onboarding 52,
2026-12-30; `OnboardingContactBubbles.swift`, BP app `references/contact-bubbles/SPEC.md`) is Partiful's "See who's on"
screen on the same night: the question typed with the logo for the name, up to nine of the person's own contacts as
bubbles in Partiful's sizes and places round a telephone, a first name under each. A neighbour already here wears the
app's icon and a tap ticks them for a friend request; any other bubble opens Messages with the invite written and
ticks once it is sent. "See all contacts" under Next opens the list the step was before, in Apple's sheet. The step is
skipped when the phone holds no contact with a number or an email. The alerts ask (BP app notifications 05,
2026-12-07; `OnboardingAlerts.swift`) is the last step on every way to Done (after Contacts, Not now on Find your
friends, contacts refused, a business's yes): Instagram's sign-up "Turn on notifications" page, its spacing measured,
with the bell page's yellow bell ringing in the middle and one Next that brings Apple's question; no back, no Not now. A
phone that has answered Apple's question goes straight to Done. Duolingo's
chunky bar, glint and raised button and chips are gone. Everything below this
section still holds, except where the spec says otherwise: between steps only the question slides
(Reduce Motion: a cross-fade), not a cross-fade of the whole step.

## The bar

Onboarding is smooth and as frictionless as possible. It should feel like the app
carrying the neighbour through, not a form they have to get past. Every screen earns
its place or it does not ship: the shortest flow that still collects what the app
genuinely needs to be useful on day one.

Friction is anything that makes someone stop and think about the interface instead of
the answer — a control that moved, a step with no visible end, a question they can't
answer yet, a spinner with no shape, a keyboard where a tap would do.

## Locked rule: the primary button never moves

**The CTA sits in exactly one place and stays there for the entire flow.** Same
x-position, same y-position, same width, same height, same corner radius, on every
single step. A neighbour tapping through should be able to keep their thumb still and
advance the whole flow without re-aiming once.

A button that moves between steps forces the user to re-find it on every screen. That
re-hunt is the friction — it reads as the app being unsteady, and it is the difference
between a flow that feels premium and one that feels assembled.

What may change per step: the button's **title** (`Continue`, `Continue · 3`, `Done`)
and its **enabled state**. Both live in one place, with what a tap does: the onboarding store's
`nextBar`, worked out from `screen`, the one value for which screen is up (BP app codebase-health-3 15).
The flow view draws what it says. Nothing else, apart from one look Jesse approved in mock v8
(2026-11-09): Find your friends' pill is white with ink words (onboarding 37), in the same frame.
The second exception: the typed pages' pill (Jesse's yes to mock v6, 2026-12-24, BP app onboarding 73; the Name
steps' and Photo's before, onboarding 57) is 16 pt in from each side, 48 tall and round, 58 pt from the
bottom or 12 over the keyboard or the wheel, and it rises in once the page has typed itself.
From Photo on, the pill is every step's again. The
third (Jesse's "night sky", 2027-01-01, BP app onboarding 82, mock v3 in BP app `references/phone-sign-in-today/`):
Phone and Code sit on Follow places' night sky, each question typed 33 pt and centred with no logo and no dashes, then
its box, Next (see-through light grey glass with white words, 16 pt in from each side, 12 over the number pad) and the
number pad. The chevron goes from the code back
to the number, and from the number to the Welcome; Next waits for the server, as signing in can't go on without it,
with the chevron live the whole time. The fourth (Jesse's yes, 2026-12-09, BP app launch-ready 30): the account
screens (Create account, Log in, Forgot password's three and the emailed code) put their Next right under their boxes,
as Instagram's, with Send code again or Forgot password? centred under it; it scrolls with them. Every onboarding
pill is Apple's glass button with black words, butter (`Hue.nextButter`) while it can't go on yet and BlockParty's
yellow once it can, Apple's own press (launch-ready 30, Jesse's blue "Get started"). Specifically
not allowed:

- A centred button on one screen and a bottom-pinned one on the next.
- A button that rides up or down with the content length (short step = button in the
  middle of the screen, long step = button at the bottom).
- A button that shifts when a secondary/skip link appears or disappears — the
  secondary slot is reserved height whether it is filled or not.
- A button that jumps when the keyboard opens. It stays anchored above the keyboard.
- A button that changes size when its title changes. The title is centred inside a
  fixed frame; width does not track the label.

The same rule applies to the rest of the chrome: back button fixed at the top-left,
progress bar fixed on the same baseline, both present on every data-collection step so
they never appear and disappear underfoot. The typed pages and Photo are the exception (onboarding 73):
no dashes before Interests, a white chevron on the typed pages (none on the welcome, which has nowhere to go back
to), and the back sits level with Photo's Skip. Back on the name page
logs out to the Welcome, as Instagram's does (launch-ready 25): the account stays, and Log in brings it back there.

**How to build it so it cannot drift.** The flow shell owns the chrome and the footer;
the step views are *content only* and must never draw their own CTA. One structure,
one footer, outside the step switch:

```swift
VStack(spacing: 0) {
    OnboardingTopBar(index: step.index, total: Step.total, onBack: back)   // fixed
    stepContent                                                            // the only thing that changes
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    OnboardingFooter(title: next.title, enabled: next.allowed, action: act(next.action))  // fixed
}
```

Step content that can overflow scrolls inside its own region — the footer is outside
the scroll view, so the button never rides the content. `OnboardingFlow`'s `bottom` is the
shape to copy: the one `OnboardingNextBar` at a fixed padding, with its fixed slot under it.

Slide only the question between steps; do not move the chrome — the chrome is not part of
the transition. Reduce Motion degrades the step change to a cross-fade.

**Verify it, don't assume it.** A rebuild lands with a test that walks every step and
asserts the CTA's frame is identical throughout — a UI test reading the button's frame
per step, or a frame-montage of the flow. A build is not done until that passes.

## The typed pages

The welcome, name, color, event, gender and birthday pages (BP app onboarding 73, Jesse's yes to mock v6 on
2026-12-24, BP app `references/typed-welcome/`; his Reference is Stella's opening). Each is black with a fade of the
picked color rising from the bottom (BP yellow until one is picked), white Inter Tight SemiBold 26 on a 34 pt line,
32 pt in and 262 pt down (110 on a phone under 700 pt tall). The question types itself a letter at a time
(`TypedScript`'s timings, drawn by one `TextRenderer` so the lines never reflow) with a soft tick for each letter;
a tap finishes it. Then the answer, the keyboard or wheel and the pill come in. Next fades the page out over 0.25 s
and the next starts typing 0.7 s later. The welcome is three pages (BP app onboarding 81, Jesse, 2026-12-30): "A
17-year-old from St. Joseph, MN had an idea to make a positive impact on his community. And decided to bring it to
fruition." holds 1.4 s and fades by itself; after 1.0 s of black BlockParty. fades in alone in the middle, 179 pt wide as
on the Splash screen, holds 1.4 s and fades; and the study types in its place. A tap shows the story or the name at once,
and a tap on either whole goes on. Reduce Motion and VoiceOver show all three as one page, whole, at once and silent.
Nothing typed here leaves the phone before Birthday has passed, so nothing an under-13 answers is sent. The gender
(four answers) and the color go up with the finishing stamp, private as the birthday is.

The kids page (BP app onboarding 75, Jesse's yes 2026-12-25, BP app `references/kids-question/`) asks "Do you have
kids?" with the gender page's pills, Yes and No, and "Only you see this."; under 18 goes past it. Its answer never
leaves the phone: Yes picks Families & kids on Interests (one of the three picks, and a pick that can be taken off),
and the Town feed lifts family Events for it (+3 for the Interest, and `private.age_fit` reads an adult with it as a
parent). No, a second tap or a birthday turned under 18 takes the pick off; No and Skip hide nothing.

## Frictionless rules

- **Fewest screens that still do the job.** Every step must name what the app does
  differently because of the answer. If nothing changes, cut the step. Two dated exceptions (Jesse, 2026-12-24,
  BP app onboarding 73): the typed welcome asks nothing, and the event question changes nothing until BP app
  onboarding 74 reads its answer; the color waits the same way on BP app backlog 133.
- **Never ask for what can be derived or deferred.** Anything the app can infer, or ask
  later in context, is not an onboarding question.
- **One tap per step wherever possible.** Typing is the most expensive input; reserve
  it for the phone number and its code, the name and the event you love (Bio left onboarding in BP app onboarding 55).
- **No dead ends.** Back always goes somewhere real, and a first step with nowhere to
  go back to shows no back button at all rather than a dead one. The alerts ask has none either: Apple's design guide
  gives the page before its question one way on, the question itself.
- **Progress is always visible** from Interests on, and always honest — the bar's total is the real number
  of steps, never padded to make the flow look shorter. One exception: a phone that has already answered Apple's
  alerts question skips the ask, the bar's last dash, and goes to Done one dash short.
- **Never block on the network.** Advance optimistically and reconcile in the
  background; a failed write surfaces later in context, it does not trap someone on
  step 3.
- **Permissions are asked in context, with the reason, at the moment they pay off** —
  never a stack of system prompts up front. The alerts ask is the one onboarding asks without its moment (Jesse,
  2026-12-07, BP app notifications 05): one page, then Apple's question, as the last step before Done.
- **No value wall.** The app shows something worth seeing before it asks for anything.
- **Resume where they left off.** Quitting mid-flow and relaunching returns to the same
  step with the same answers, never back to screen one.
- **Loading is a skeleton, never a spinner** (see CLAUDE.md / DESIGN.md). An onboarding
  step waiting on a fetch shows the shape of what is coming.
- **Dynamic Type and Reduce Motion are requirements, not polish.** The reference flow
  was audited as *not* supporting Dynamic Type; a rebuild does not inherit that. Text
  takes a role via `BlockPartyFont`, never a raw size, and every reveal degrades to a
  cross-fade.

## Bans

- No button that moves between steps, for any reason.
- No progress bar that jumps backwards or changes its total mid-flow.
- No screen whose only purpose is to announce a feature.
- No fabricated counts, seeded neighbours, or fake activity used to make the town look
  populated during onboarding.
- No system permission prompt before the user has seen why it matters.
- No step that cannot be completed without a network round-trip.
