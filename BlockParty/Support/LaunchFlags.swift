import Foundation

/// The DEBUG launch arguments, read in this one place. A Release build reads none: every flag is off and every
/// value nil, whatever the launch passed. What holds for every flag, and the dead ones, is in `docs/debug-flags.md`.
nonisolated enum LaunchFlags {
    /// Every flag the app reads, its line above it (Xcode's Quick Help shows it). `LaunchFlagsTests` fails on a flag
    /// with no line.
    nonisolated enum Flag: String, CaseIterable {
        /// `-appearance system|light|dark` makes the same kept write a tap on the appearance choice would make, through
        /// the real setter, Settings' Appearance page's. Relaunch without
        /// the flag to prove the choice stuck.
        case appearance = "-appearance"
        /// `-appearance-demo` walks the appearance through Dark, Light and System on a timer (1.8 s, 3.4 s and 5 s
        /// after launch), through the real setter, so the whole app's live repaint with no relaunch can be recorded.
        /// Each step is a kept write, so the run leaves the choice on System.
        case appearanceDemo = "-appearance-demo"
        /// `-away-soon` makes 5 seconds away count as the hour after which the Splash screen plays again and Town
        /// opens on a new top five (`TownTop.after`), so that open can be recorded (BP app backlog 138).
        case awaySoon = "-away-soon"
        /// `-business-setup` (with `-town-samples`) opens the business setup at Find your business once the app is up,
        /// as the app's Add your business does; `-business-setup kind` at Business or organization?, as a business
        /// sign-up does (business-accounts 27); `-business-setup <entry>` opens it at Confirm it's yours for that Place, as its
        /// page's "Is this yours?" does (business-accounts 03). The samples answer it: "bad habit" finds Bad
        /// Habit Brewing with an email at badhabitbeer.com, a salon has none; the code 123456 links, any other is wrong.
        case businessSetup = "-business-setup"
        /// `-claim waiting|linked|turned_down` (with `-town-samples`): this account's Claim on Bad Habit Brewing waits
        /// for Jesse's check, or is linked, so its page, You and the tab bar show it (business-accounts 03); linked or
        /// turned down, Jesse decided it two minutes ago, so the hello pill and the bell say so; `taken`: someone else runs
        /// it, so its page's ••• can report the owner (business-accounts 04); `asked`: no Claim, but an Add your business
        /// request left open for an agent, so You shows it and a second Send is refused (business-accounts 19); `page`: you
        /// run the sample Organizer page, the Millstream Arts Festival, linked, so Switch and You show it (business-accounts 14);
        /// any other word: a Place's registry id, which you run, linked, such as one with no logo (town-feed 103).
        case claim = "-claim"
        /// `-insights-audience` (with `-claim linked`): Bad Habit Brewing's Insights with 214 followers and a made-up
        /// audience, to see the Audience tab past 100 followers, which no Place has yet (business-accounts 11).
        case insightsAudience = "-insights-audience"
        /// `-business-find <name>` (with `-business-setup`) types the name into Find your business, since AXe can't.
        case businessFind = "-business-find"
        /// `-business-add intro|kind|name|category|place|links|links-filled|links-paste` (with `-business-setup`) opens Add your business at
        /// that question, its name from `-business-find` or the Joetown Winter Rock Festival, and from the map on a
        /// category and a street filled in (business-accounts 05); `links-filled` has a website and an Instagram link
        /// in, for their checks, and `links-paste` puts an Instagram link on the clipboard for Paste, since
        /// `simctl pbcopy` leaves the simulator's empty (business-accounts 22).
        case businessAdd = "-business-add"
        /// `-chat-draft <text>`: a chat opens with those words in its composer, ready for its arrow, since AXe can't
        /// type on the simulator (BP app five-tabs 05). Add `-new-event-photo <file>` to make the chat's photo button
        /// send that bundled photo, since AXe can't reach Apple's picker.
        case chatDraft = "-chat-draft"
        /// `-going-chat`: an Event page's Going chat reads as open to you without asking the server, so with
        /// `-town-samples` its button comes up once you Attend (BP app inside-cards 39); nothing opens it for real.
        case goingChat = "-going-chat"
        /// `-chat-samples` (with `-town-samples` or `-daily-samples`) gives the Friends tab's Chats and Going chats six
        /// invented chats with the sample neighbours and the Daily samples' Events: a Group chat, two Going chats, two
        /// with one friend and a group of friends, three of them unread (BP app friends 11). Nothing writes.
        case chatSamples = "-chat-samples"
        /// `-town-feed-preview` mounts `TownFeedScroll` full-screen over `TownFixtures`, with no top bar, no auth and
        /// no network, so both card shapes and the order can be screenshotted. The order is the fixtures' own:
        /// postings, then the events still on (the finished sample event is absent). Pick what comes first with
        /// `-town-feed-state`. Fixture content is invented; only the town is real. To photograph the feed where it
        /// ships, use `-open-tab town`.
        case townFeedPreview = "-town-feed-preview"
        /// `-town-feed-state mixed|postings|events|empty` (with `-town-feed-preview`) picks what the preview shows:
        /// `mixed` (the default) all fixtures, postings then events; `postings` only postings, a 4:5 posting card on
        /// top; `events` only events, the short overlay card on top; `empty` nothing, the onboarding state. It is not a
        /// convenience: nothing here can scroll, so without it only what comes first can be screenshotted.
        case townFeedState = "-town-feed-state"
        /// `-daily-hour <h>` holds the Town clock at that hour of today (a decimal such as 19.5 works), so morning and
        /// evening can be shot at any time. The Town feed's Event of the day poster runs on it. With `-daily-samples`
        /// the samples follow it: Event of the day 8 to 12, 16 to 17 and 19 to 21, and at 21 or later it is gone.
        case dailyHour = "-daily-hour"
        /// `-birthday <yyyy-mm-dd>` (with `-town-samples`) answers your own row with that birthday, so Invite friends and
        /// Messages send the line for that Age (BP app friends 27).
        case birthday = "-birthday"
        /// `-glass-color <name>` (with `-town-samples`) answers your own row with that color (one of onboarding's nine,
        /// lowercase), and every sample neighbour's `get_profile` with pink, so the glass in your color shows (BP app
        /// backlog 133).
        case glassColor = "-glass-color"
        /// `-daily-samples` puts samples in place of the day's live reads, for design work: three sample Events of the
        /// day (each day of the week gets them, for the Town poster and the You Agenda), the Friends tab's Friends are
        /// going (three Events with invented friends) and the friends' faces under its week. Without it only what is
        /// real shows, as the App Store build does: today's real Event of the day (`get_event_of_the_day`, from the
        /// morning job's standouts, daily-tab 14). `-daily-hour`, `-whole-flyer` and `-town-photo` work on these
        /// samples. It shows samples as `-town-samples` does, so every other screen shows its own and nothing leaves the
        /// phone (codebase-health-3 26).
        case dailySamples = "-daily-samples"
        /// `-sample-covers` (with `-daily-samples`) makes every Daily sample's photo its place's cover, not a photo of the
        /// Event, so the spots that drop a cover (the pills, Friends' cards, Going chats, a chat's Event card, Search's
        /// card of a friend going) can be shot on samples (BP app town-feed 111).
        case sampleCovers = "-sample-covers"
        /// `-feed-bar-back` holds the Town bar out over a `-feed-scrolled` feed, so the floating bar's edge can be shot
        /// still.
        case feedBarBack = "-feed-bar-back"
        /// `-feed-card-autoplay` (with `-feed-card-gallery`) plays the gallery's first card on its own.
        case feedCardAutoplay = "-feed-card-autoplay"
        /// `-feed-card-gallery` shows the static feed-card states full-screen, past the sign-in gate, so the card can
        /// be checked headlessly for regression work; `-feed-card-autoplay` plays its first card.
        case feedCardGallery = "-feed-card-gallery"
        /// `-feed-render-log` prints every body re-evaluation of the feed layers (`Self._printChanges`), so a console
        /// capture shows whether per-frame updates stay inside a card.
        case feedRenderLog = "-feed-render-log"
        /// `-feed-scroll-run` scrolls the Town feed down 700 pt every second, 30 times, from 5 s after launch, as a
        /// brisk thumb does, then back up two of those steps (BP app tab-lag 03), printing `ReadAhead: scroll down` and
        /// `ReadAhead: scroll back` as each part starts and `ReadAhead: run done` at the end. With `-open-tab friends`,
        /// or `search` it scrolls that tab's page instead (`scrollRun()`), only the tab on screen. Pair with
        /// `-read-ahead-log` (and `-forget-photos` for a cold start) to count a scroll's blank photos.
        case feedScrollRun = "-feed-scroll-run"
        /// `-feed-scroll-sweep` animates one linear 4-second scroll of the Town feed to 200 pt, 0.6 s after it appears.
        /// With `-scroll-log`, which prints every offset and progress sample, run the pair after any change to the top
        /// bar's geometry: a healthy sweep is about 241 samples with 0 direction reversals, climbing 0 to 200. A
        /// bar-height and inset feedback loop shows as nearly every sample reversing (1420 in 1422) with the feed
        /// frozen at 1 pt.
        case feedScrollSweep = "-feed-scroll-sweep"
        /// `-feed-scrolled` starts the Town feed 420 pt down (add `-town-samples`: the real feed may be too short to
        /// scroll that far). It is the only way to photograph the top glass fade, since that soft scroll-edge effect
        /// shows only with content under the bar. `-feed-scrolled-y` picks another spot; `-feed-bar-back` and
        /// `-header-collapsed` pair with it.
        case feedScrolled = "-feed-scrolled"
        /// `-feed-scrolled-y <pt>` picks where the feed's jump lands (and jumps on its own, without `-feed-scrolled`),
        /// so a state inside the 44 pt fade band can be held still. It jumps again once the live list is in, so
        /// `-feed-scrolled-y 900000` lands at the list's end, where the Town feed asks for what comes after it,
        /// the mix (town-feed 92).
        case feedScrolledY = "-feed-scrolled-y"
        /// `-dead-photos` makes every photo link dead (the app's card photo view and the Share card read none, bundled
        /// ones too), so a still shows what each screen draws where its picture can't load (codebase-health-5 04).
        /// Logos have their own reads and still load.
        case deadPhotos = "-dead-photos"
        /// `-forget-photos` empties the kept photos and logos (the feed's photo cache and the logo cache) at launch, so
        /// a `-read-ahead-log` count of `READY` and `BLANK` lines starts cold on a phone that can't be wiped (tab-lag
        /// 03).
        case forgetPhotos = "-forget-photos"
        /// `-frame-gap-log` counts dropped display frames with CADisplayLink (a gap over 1.5 times the refresh
        /// interval), the simulator's stand-in for Instruments' Animation Hitches, which refuses the simulator; it sees
        /// main-thread stalls, not GPU commit hitches, so the true hitch check stays on a device. Every line starts
        /// `FrameGapLog:`. It prints `DROP gap=… budget=…` per drop and a total (`N frames, M drops, worst X ms`) every
        /// 300 frames. It also times each tap: one `TAP <name> worst=… stall=…` line per finger lift, the longest
        /// freeze in the 0.6 s after it and all the time lost to freezes there (BP app tab-lag 02); each screen a tap
        /// opens prints `OPEN <name> +N ms`, from the tap to the first frame that shows it, a `MOVE` line when that
        /// screen starts to move, and a finger's TAP line takes that screen's name (`touch-event`). Each tab switch
        /// prints `switch <from> -> <to>`, ending ` (first build)` when the page is made at the tap, and each tab made
        /// early prints `BUILT <tab>`; the launch's end prints the time since the process started and the app's memory
        /// in MB, and `-tab-cycle`'s first step prints the memory (tab-lag 05). `-pill-cycle` and `-open-cycle` time
        /// their taps with it.
        case frameGapLog = "-frame-gap-log"
        /// `-friends-fail` (with `-town-samples`) makes every friend write fail (Add friend, Cancel, Confirm, Delete,
        /// and also Unfriend, Block and Unblock) and every hidden suggestion, so the hold, flip back and shake can be
        /// recorded (friends 03).
        case friendsFail = "-friends-fail"
        /// `-friends-limit` (with `-town-samples`) makes Add friend hit the daily limit, so Apple's alert shows
        /// (friends 03).
        case friendsLimit = "-friends-limit"
        /// `-friends-none` (with `-town-samples -open-tab friends`) gives the sample page no friends, no requests and no
        /// friends going, keeping the sample suggestions: the Friends page a new neighbour sees (friends 21).
        case friendsNone = "-friends-none"
        /// `-start-group <name>` opens the Friends tab's Start a group sheet with that name typed and a bundled photo
        /// picked, since nothing types on the simulator (BP app start-a-group 02, 12); add `-open-friends` to start on
        /// that tab. Add `-group-invite` to push Invite friends inside the sheet, or `-group-admin` to open the sample
        /// Group's page inside it.
        case startGroup = "-start-group"
        /// `-group-admin admin|member|private|waiting|requests|empty|outsider|asker|edit|hand|close|event|meets|chat|chat-empty|chat-long|teen` opens a
        /// sample Group's page (Joetown Sewing Circle) with no read (start-a-group 04; with `-start-group`, inside that
        /// sheet once New group is up): `admin` yours to run, its two Invited faces shown (start-a-group 13); `member` a
        /// member's, its Admin the first sample neighbour; `private` a member's private Group; `waiting` one still on its
        /// checks, which ask before you leave; `requests` yours, private, with 2 Join requests; `empty` yours with nothing
        /// planned (Coming up's week); `outsider` a public one you're not in (Join group); `asker` a private one you're
        /// not in (Ask to join); `edit` Edit group open over it; `hand` Edit
        /// group on the Admin row's hand-over question; `close` on Close group's question. The sample neighbours are
        /// its members, two of them (Junie and Dale) picked under Members I pick. Its Calendar (start-a-group 05) has
        /// invented Tuesday get-togethers at 6:30 PM for four months and two Events (Holiday quilt swap and Mending
        /// clinic); `event` opens its + (New event with the Group as host) and `meets` opens Edit when you meet, on its
        /// Tuesdays at 6:30 PM. As `admin`, a long press on an Event in the picked day's list offers Remove event,
        /// which takes it off the page only. A member's Group chat tab (start-a-group 14), reading and sending nothing: `chat`
        /// opens on it with six invented messages (its dot on Details, unread till the tab opens), `chat-empty` with none
        /// (the Group started today 9:40 AM), `teen` has no tab (the chat hidden), and `waiting`'s tab says it opens once
        /// the Group is checked.
        case groupAdmin = "-group-admin"
        /// `-group-invite list|code` (with `-start-group`) pushes Invite friends inside the Start a group sheet, nothing
        /// sent (start-a-group 12). `code` also opens Code at once wherever the Group page's invite ways show
        /// (`GroupInviteWays`, start-a-group 07).
        case groupInvite = "-group-invite"
        /// `-header-collapsed` pins the Town bar to its scrolled-away state: the house, the wordmark, the bell and your picture
        /// gone, the band left to the feed and its soft edge gradient, and the tab bar resting small as on a scroll
        /// down. Nothing here can scroll, so without it that state can't be screenshotted; pair with `-feed-scrolled`
        /// for content under the band. It wins over `-feed-bar-back`.
        case headerCollapsed = "-header-collapsed"
        /// `-hello-crowd town|place|plain|all` (with `-town-samples -claim linked`): 14 s after launch the pill reads
        /// your Events' crowds and drops one (business-accounts 28): Bad Habit Brewing's town record (212 Going), its
        /// own record (148) or a plain thank-you (64); `all` reads all three, the oldest dropping and the rest behind
        /// the bell. The pill's memory starts empty, as `-hello-later`'s; the day's hello stays away.
        case helloCrowd = "-hello-crowd"
        /// `-hello-attended music|game|food|market|church|trivia|kids|fundraiser|learn|festival|race|plain`: 8 s after
        /// launch the pill says the week's first Event you went to (BP app backlog 83), the Town feed's first Event of
        /// that kind (else its first) standing in for one you went to; the day's hello stays away.
        case helloAttended = "-hello-attended"
        /// `-hello-drop` shows the hello pill on every launch, 8 s after launch so a recording that starts after launch
        /// (eyes.py settles 6 s) sees it drop. Any other launch flag keeps the day's hello away (except
        /// `-new-event-photo`), so other runs' frames stay as they were. `-hello-welcome` shows the first open's
        /// welcome instead.
        case helloDrop = "-hello-drop"
        /// `-hello-drop-hold` keeps the hello pill's message on screen 10 s instead of 4 s, so a recorded tap lands on
        /// it. Add a flag that drops the pill (such as `-hello-drop`), since this flag alone keeps it away.
        case helloDropHold = "-hello-drop-hold"
        /// `-hello-final win|loss` drops Saint John's final against Gustavus, won or lost, 8 s after launch; the day's
        /// hello stays away.
        case helloFinal = "-hello-final"
        /// `-hello-follows game|place` (with `-town-samples`; `-town-games` for a game) puts the first sample game (its
        /// first team followed) or the park concert (`e1`, its host followed) two hours from now today, with no friends
        /// Going: the morning pill's lines 4 and 5 (hello-drop 09). Add `-hello-drop` to see the pill, since any launch
        /// flag keeps it away.
        case helloFollows = "-hello-follows"
        /// `-hello-joined` lets a forced hello pill (`-hello-drop` or `-hello-welcome`) check contacts who joined;
        /// without it a forced pill skips that check, since each one spends one of the Contacts page's 5 checks a day.
        case helloJoined = "-hello-joined"
        /// `-hello-later` is a later open, the day's hello already said: 8 s after launch a sample final and a sample
        /// contact who joined (Sam Rivera) are found at once; the final drops, and the contact waits behind the bell
        /// for the hour between pills (hello-drop 05). The pill's memory starts empty on each such launch, so only the
        /// run's own pills count against the 3 a day.
        case helloLater = "-hello-later"
        /// `-hello-seen-days <n>` acts as if the last open was that many days ago, so the hello pill's greeting reads
        /// that gap (3 or more days says "Welcome back") and the Town cards added in the last n days count as not yet
        /// seen, so recent news and finals show. It does not make the pill drop by itself: pair it with `-hello-drop`
        /// (or another forced pill), since any launch flag keeps the day's hello away.
        case helloSeenDays = "-hello-seen-days"
        /// `-hello-welcome` drops the very first open's welcome pill ("Welcome to Block Party"), whatever this phone
        /// has seen (its last open is ignored, though `-hello-seen-days` still sets one over it), on every launch, like
        /// `-hello-drop`, so it shows even though other launch flags keep the hello away.
        case helloWelcome = "-hello-welcome"
        /// `-launch-at <ms>` holds the launch (BP app references/robinhood-opening) at that moment, in milliseconds: in
        /// the hold, in the fall into the Post button's +, or in the fade (`LaunchMotion.frame(at:)`), so a still of any
        /// frame can be taken. It plays the launch under `-ui-tests` too. Past the launch's end the yellow is gone and
        /// taps reach the app, though a held launch never ends. Like every launch, it does not play when the app
        /// reopens where you left it (`-left-off`).
        case launchAt = "-launch-at"
        /// `-launch-play` plays the launch under `-ui-tests` too, where it is otherwise skipped so no test waits it
        /// out, and exposes it to XCUITest as the element `launch` (`LaunchBallTests`). It still does not play when the
        /// app reopens where you left it (`-left-off`).
        case launchPlay = "-launch-play"
        /// `-map-bearing <deg>` starts the map's camera turned that many degrees, for screenshots; the compass shows
        /// once it is turned. The map opens only with `-open-map` (or a tap on its button).
        case mapBearing = "-map-bearing"
        /// `-map-center <lat>,<lon>` starts the map's camera on that spot instead of the town's center, for
        /// screenshots; an Event asked for still opens over its own spot. The map opens only with `-open-map` (or a tap
        /// on its button).
        case mapCenter = "-map-center"
        /// `-map-now HH:MM` pins the map's clock to that time today at launch and lets it tick on, so a live bubble and
        /// a countdown can be recorded at any hour; `-map-now HH:MM+1` is that time tomorrow, with tomorrow's real
        /// Events as the map's today, for a recording once today's are over. A value it can't read leaves the real
        /// clock. The map opens only with `-open-map` (or a tap on its button).
        case mapNow = "-map-now"
        /// `-map-open-bubble <n>` opens the card of the nth of today's bubbles on the map (0 the soonest) once they
        /// have loaded, for screenshots of the card; a number past the last bubble opens nothing. Pair with
        /// `-open-map`.
        case mapOpenBubble = "-map-open-bubble"
        /// `-left-off` keeps on reopening where you left off for a proof: back within 10 minutes of iOS shutting the
        /// app down (not swiping it away), the launch doesn't play and the app opens as you left it, on the same tab,
        /// Event page and feed position (`LeftOff`, BP app backlog 21). Any other launch flag turns that off, so a
        /// screenshot run starts plain, and a `-ui-tests` run never reopens where it left off, even with this flag.
        case leftOff = "-left-off"
        /// `-map-pitch <deg>` starts the map's camera tilted that many degrees, for screenshots. The map opens only
        /// with `-open-map` (or a tap on its button).
        case mapPitch = "-map-pitch"
        /// `-map-zoom <z>` starts the map's camera at that zoom level, closer or further than its usual opening zoom,
        /// for screenshots; an Event asked for still flies in from its own zoom. The map opens only with `-open-map`
        /// (or a tap on its button).
        case mapZoom = "-map-zoom"
        /// `-new-event-photo <file>[,<file>...]` gives New post a bundled photo (`rocktoberfest.jpg`) as if picked, or
        /// several comma-separated (`welcome-millstream.jpg,rocktoberfest.jpg`) as if picked in that order (town-feed
        /// 46), since AXe's taps can't reach Apple's photo picker, which runs in its own process. Given one file, it
        /// also makes a chat's photo button send that bundled photo at once (BP app five-tabs 05); given several, the
        /// chat keeps Apple's picker. It lets the hello pill drop, as a launch with no flag does, so the pill a new
        /// Event's Share drops can be recorded.
        case newEventPhoto = "-new-event-photo"
        /// `-new-event-places "A"` opens New post (with `-new-post`) on New event, filled in as the mock's typed-out
        /// Event: "Holiday Lights Walk" at the first place, with its About (BP app backlog 93).
        case newEventPlaces = "-new-event-places"
        /// `-new-post` opens New post at launch (BP app references/post-screen, town-feed 29), signed in or not; a post
        /// only goes up with an account. Pair with `-new-event-photo`, `-new-post-words` and `-new-event-places` to
        /// fill it, since nothing here can pick photos or type.
        case newPost = "-new-post"
        /// `-new-poll "Question^Choice 1^Choice 2…"` (with `-new-post`) opens New post on its Poll, typed in, since AXe
        /// can't type on BP Build; `-new-poll ""` opens it empty (BP app backlog 95). `^`, not `|`: eyes.py's scenario
        /// lines split on `|`.
        case newPoll = "-new-poll"
        /// `-new-post-state posting|notposted|waiting` shows a sample post's card ("Burger night at Sal's. Who's in?"
        /// with the Rocktoberfest photo) on top of Town in that state: `posting` faded with a spinner and "Posting…",
        /// `waiting` faded with "Waiting for review", `notposted` at full strength with "This post didn't go up", and a
        /// tap on it reopens New post with the reason "Keep it kind."; any other word shows posting.
        case newPostState = "-new-post-state"
        /// `-new-post-words <words>` (with `-new-post`) types New post's words, since AXe can't type on BP Build, and
        /// puts the cursor at their end, so words ending in `@b` show the `@` row (town-feed 60; your friends are the
        /// sample ones under `-town-samples`). Opening a post to edit, it replaces that post's words too.
        case newPostWords = "-new-post-words"
        /// `-post-answer yes|no` makes New post's Post save nothing and the check answer as told without being asked, so
        /// the Post button's check and "You posted" (yes; its tap finds no post and opens Town), or its shake and "Your
        /// post didn't go up" (no, "Keep it kind."), are recorded with no live data (BP app backlog 64). `yes:<kind>`
        /// answers yes with the post check's kind (`pet`, `sadNews`...), so its line is recorded (backlog 74).
        case postAnswer = "-post-answer"
        /// `-notice-samples` fills the bell's screen and the hello pill's memory with the sample changes (a moved
        /// Kennedy volleyball game, Apollo's Fall Concert and more) and Marlene's sample post naming you 5 minutes ago,
        /// which opens on its own page (town-feed 60), kept apart from the phone's real ones. Pair it with
        /// `-open-notifications` and `-open-tab town` to screenshot the bell's screen, whose only real way in is a tap.
        case noticeSamples = "-notice-samples"
        /// `-onboarding` shows onboarding as a first launch would, even on an install that opened the tabs before, and
        /// under `-ui-tests` too. It lets the run past the account gate with no account (it reads signed out). Its saved step and
        /// finished flag live in `UserDefaults` (`onboarding.step`, `onboarding.finished`), so `-onboarding.step 0
        /// -onboarding.finished NO` starts it on the Welcome on a test runner that keeps the app's data.
        case onboarding = "-onboarding"
        /// `-onboarding-first-here` (with `-town-samples`, whose Contacts check otherwise finds the sample neighbours
        /// you could add as the phone's first contacts, with no account and no read) has the check find nobody, as a
        /// town's first neighbours would, so every bubble is a contact to invite (onboarding 37, 52).
        case onboardingFirstHere = "-onboarding-first-here"
        /// `-onboarding-not-yet` holds onboarding's Next bar grey on every step, so its shake can be recorded.
        case onboardingNotYet = "-onboarding-not-yet"
        /// `-onboarding-account create|logIn|forgot|code|confirm|newPassword` (with `-onboarding`) opens that account
        /// screen over the Welcome, its email box filled with sam.rivera@example.com, with nothing sent, so Enter the code
        /// can be shot without an emailed code (BP app launch-ready 30).
        case onboardingAccount = "-onboarding-account"
        /// `-sign-in-refused taken|offline` answers Continue with Apple or Google (on the Welcome and on Log in) with
        /// that no a second after the tap, with its shake and line, no sheet and nothing sent (onboardings 25, 39):
        /// `offline` gives the offline line, any other word the taken line.
        case signInRefused = "-sign-in-refused"
        /// `-log-in-no-account` (with `-onboarding -onboarding-account logIn`): Continue with Apple or Google answers as
        /// a way with no finished account, so "No account found" opens over Log in (BP app onboarding 68); no sheet,
        /// nothing signed in or sent, and Log in another way only closes it.
        case logInNoAccount = "-log-in-no-account"
        /// `-sign-up-taken` (with `-onboarding -onboarding-account create`): Create account's password is filled and its
        /// Next answers as an email that already has an account, so "You already have an account" opens (BP app
        /// onboarding 69); nothing is sent.
        case signUpTaken = "-sign-up-taken"
        /// `-open-business <place id>` (with `-open-tab search`) pushes that Place's page once Search has read its places,
        /// so a place-photos check needs no scrolling; the id is its
        /// `places.id` or its Google `place_id`, with or without `p:`, and a place with no page of its own opens nothing. Its logo, read from the
        /// network, can take about 20 s to land on its disc.
        case openBusiness = "-open-business"
        /// `-open-cycle` (from Town) opens each screen a tap opens in turn every 3 s and goes back 1.5 s later, each
        /// timed as `-frame-gap-log` times a tap (its `TAP` and `OPEN` lines take the screen's name): a blank page and
        /// a second pushed from it, an Event page (a different Town card each round), the bell, the map, a Profile
        /// (your first friend or suggestion; skipped, after `FrameGapLog: open cycle has no person for a Profile`, when
        /// there is none), a Place's page (the first business with a page; skipped when there is none), Messages, the
        /// Town page and Settings on You, then round again. It waits up to 30 s for Town's cards and prints
        /// `FrameGapLog: open cycle found no Town cards` if none come. Its opens write nothing: no Event open counted,
        /// no chat opened, the bell's dot and the hello pill left as they were.
        case openCycle = "-open-cycle"
        /// `-open-event <id>` pushes that Event's page as its link does, once the Splash screen is over (`e1` to `e7`
        /// under `-town-samples`, or a live Event's id), so a photo check needn't scroll for it: the Town feed is read
        /// once more when it lacks it, and an Event still missing opens Town, letting go of any page opened before it
        /// (codebase-health-4 07). Under
        /// `-town-samples` the samples are `e1` the park concert, `e2` the Farmers Market, `e3` the trail cleanup, `e4`
        /// the organ recital, `e5` the council meeting, `e6` the choral concert, `e7` the pancake breakfast
        /// (`-town-spots` adds their days and places).
        case openEvent = "-open-event"
        /// `-event-more-places "A|B"` gives any neighbour's own Event page opened (for example with `-open-event`; never a
        /// game's or a found one's) those places after its first, as a neighbour's Event at several places shows them,
        /// without reading them from the server (town-feed 54).
        case eventMorePlaces = "-event-more-places"
        /// `-event-weather` gives the small map of any Event page that would show weather, and Search's map card
        /// (happening-now 12), a sample hour (snow, 22°) and a
        /// drawn Apple Weather mark without asking WeatherKit, which a simulator build without the app's signature can't
        /// reach (BP app inside-cards 38): for frames of the look only, never for the number.
        case eventWeather = "-event-weather"
        /// `-open-friends` opens the Friends tab, the middle tab. For a real account it finds neighbours on the live
        /// database; `-town-samples` gives it sample neighbours on town photos instead (two asking you, three friends,
        /// one you asked, and a BP-yellow dot on the Friends tab), and `-town-offline` makes every search and friends
        /// read fail. With `-town-samples`, `-friends-fail` makes every
        /// Add friend, Cancel, Confirm and Delete fail and `-friends-limit` makes Add friend hit the daily limit.
        case openFriends = "-open-friends"
        /// `-open-map` raises the map on launch, a full-screen cover with its own close X (BP app
        /// references/map-reset); its real ways in are taps (Search's small map, an Event page's map), so
        /// this is the only headless way into it. The `-map-*` flags set its camera, clock and open card.
        case openMap = "-open-map"
        /// `-open-notifications` raises the screen behind the bell, whose only real way in is a tap; `-notice-samples`
        /// fills it with sample changes. Pair with `-open-tab town`.
        case openNotifications = "-open-notifications"
        /// `-open-page town|city` pushes the Town's own page or its City's, as a tap on the house at the top of a tab does
        /// (follows 04); `-open-page <uuid>` any other page by its id, an Organizer's drawn as a Place's (business-accounts 08). Under `-town-samples` both read samples: the first Event of each (Shop Small Crawl on the
        /// Town's, City Council Meeting on the City's, also the City Council board's meeting) carries a hearted card
        /// with 12 hearts, so its Event page shows the heart red from the row's card alone (inside-cards 27).
        case openPage = "-open-page"
        /// `-open-profile` pushes your Profile over Town (BP app five-tabs 03, you-tab 17), as `-open-tab you` does. Add
        /// `-profile-settings` (Settings), `-profile-bottom` (Settings scrolled to Log out), `-profile-edit`,
        /// or `-profile-moderation`. Under `-town-samples` its Calendar and Agenda show the
        /// sample plans, your counts show 24 friends and 9 following, the share circle, Edit profile and the round map
        /// beside the picture (no "+ Add bio": the sample run has no account), and a sample neighbour's page shows a bio
        /// ("Dad of two. Coach at the rink in winter."), 12 friends, its sample mutual count, 6 following and the
        /// Town's first two groups, and a sample friend (Marlene Ostendorf) the choir concert and the market under
        /// Going; under `-town-offline` the plans without the counts. A Profile has no cover.
        case openProfile = "-open-profile"
        /// `-open-tab town|insights|friends|search|you` opens the app on that tab (`insights` only on an Owner's bar;
        /// any other value, or no flag, opens Town). `town` is the Town feed
        /// inside `TownView`'s scroll under `TownBar`: it reads `get_town_feed` (the Town's approved Events, found ones
        /// included, in the database's order) in DEBUG as in release, so with none to show it shows the empty state.
        /// `friends` opens the Friends tab, its week on top (five-tabs 17). `search` opens Search, whose places load
        /// signed out too, with the public key: with nothing typed it shows the map, with the Town feed's real Events
        /// (read there when Search opens first), and the five tiles; groups are the Town's real ones
        /// (`get_groups`, read signed out too), found by typing under All, and a group's result opens its Group page,
        /// whose Join group follows the samples and offline flags (under `-town-samples` it writes nowhere); typed
        /// words find real neighbours, or the sample ones under `-town-samples`, and the schools and their activities,
        /// an activity with its star (under `-town-samples` a star follows nowhere); recents start from the mockup's
        /// five until something is searched. `you` opens Town with your Profile pushed over it, as `-open-profile` does
        /// (you-tab 17: You left the bar for the round button). `-open-tab map` is dead: the map is no longer a tab.
        case openTab = "-open-tab"
        /// `-open-team <uuid>` pushes the page of the local school with that id (school-activities 02).
        case openTeam = "-open-team"
        /// `-phone-sign-in` shows phone sign-in as it is once texts work (BP app onboarding 17): the Welcome's Continue
        /// with phone, Log in's phone number and Settings' Phone number, in place of Continue with email, Log in with
        /// an email and no number in Settings. Its texts are real. `-phone-sign-in stand-in` sends none: 000 000 0000
        /// can't be texted, 000000 is a wrong code, and any other goes on to the first question (onboarding 82).
        case phoneSignIn = "-phone-sign-in"
        /// `-facebook-sign-in` shows Continue with Facebook (the Welcome, Log in, and the Facebook step after another
        /// sign-up) before Meta approves the app (BP app friends 09). Only the Meta app's testers get past Facebook.
        case facebookSignIn = "-facebook-sign-in"
        /// `-facebook-linked` (with `-facebook-sign-in`) reads the account as connected to Facebook (BP app friends 14):
        /// the Friends page's row says Facebook friends and opens that page, read live, with Disconnect Facebook at its
        /// foot, and onboarding skips the Facebook step. For a proof account, which has no Facebook: Disconnect there
        /// answers with an error.
        case facebookLinked = "-facebook-linked"
        /// `-pill-cycle` (with `-open-tab search`) puts Search's field in use, so its pills show over the recents (BP app
        /// backlog 89), and taps them in turn every 2.5 s, from the second pill and
        /// wrapping, so the phone can be measured with no hand on it (BP app tab-lag 02). Each is timed as
        /// `-frame-gap-log` times a finger's tap, with the screen held at 120 Hz: a `FrameGapLog: TAP pill-<pill>
        /// worst=<ms>ms stall=<ms>ms` line (`<pill>` is the pill's name as `-search-chip` takes it), the longest freeze
        /// in the 0.6 s after the tap and all the time lost to freezes there. The first tap starts the frame log
        /// itself, so the TAP lines (and its DROP lines) print without `-frame-gap-log`.
        case pillCycle = "-pill-cycle"
        /// `-profile-bottom` (with `-open-tab you` or `-open-profile`) opens You's Settings, as `-profile-settings`
        /// does, and scrolls it to the Log out row 0.7 s after it shows, so the bottom of Settings can be
        /// screenshotted. Log out and Delete account show only for a real signed-in account (a proof login), not for
        /// a run with no account or a samples run, so without one there is nothing to scroll to.
        case profileBottom = "-profile-bottom"
        /// `-profile-edit` (with `-open-tab you` or `-open-profile`) opens the Edit profile sheet over your Profile at
        /// launch. `-profile-adjust` needs it.
        case profileEdit = "-profile-edit"
        /// `-profile-adjust photo` (with `-profile-edit`) opens Adjust over Edit profile on a bundled photo
        /// (`millstream-arts-festival.jpg`) as if just picked, since AXe can't reach Apple's picker (BP app backlog
        /// 32).
        case profileAdjust = "-profile-adjust"
        /// `-profile-interests` (with `-profile-settings`) opens Settings' Interests sheet at launch, so its chrome
        /// outside onboarding can be screenshotted.
        case profileInterests = "-profile-interests"
        /// `-profile-appearance` (with `-profile-settings`) opens Settings' Appearance page over it at launch.
        case profileAppearance = "-profile-appearance"
        /// `-profile-links none|one|all` (with `-town-samples`) counts the samples' account as a real one, with a name, a bio
        /// and no link, Instagram's or all three, so Edit profile and your Profile show them (BP app you-tab 19).
        case profileLinks = "-profile-links"
        /// `-linkedin-row` (with `-town-samples`) counts the samples' account as a real one for your Profile's Add your
        /// LinkedIn, which the samples' two Business & networking Going offer (BP app onboarding-fixes 08).
        case linkedinRow = "-linkedin-row"
        /// `-linkedin-paste <text>` pastes those words 2 s after any Connect LinkedIn card opens, as its Paste would:
        /// Apple's Paste button takes no simulated tap (friends 10).
        case linkedinPaste = "-linkedin-paste"
        /// `-profile-moderation` (with `-open-tab you` or `-open-profile`) opens the admin Review queue over your
        /// Profile at launch. It reads the live queue, so it shows entries only for an admin's account;
        /// `-review-queue-preview` shows the queue with no account.
        case profileModeration = "-profile-moderation"
        /// `-profile-settings` opens your Profile and its Settings over it, on the stack from the first frame as a page
        /// put back is. `-profile-bottom` also scrolls it to Log out.
        case profileSettings = "-profile-settings"
        /// `-push-ask going|message|friend` opens the ask before Apple's notifications question (`PushAskSheet`) for that
        /// moment 2 s after launch, with a sample Event or neighbour, so it can be shot without an Attend, a message or an
        /// Add friend; Continue still brings Apple's own ask (BP app wordmark-joins 02).
        case pushAsk = "-push-ask"
        /// `-read-ahead-log` prints one line each time a photo or logo comes on screen, with its address: `ReadAhead:
        /// READY <kind> <url>` when it is drawn in its first frame, `ReadAhead: BLANK <kind> <url>` when it still has
        /// to load, so a scroll's blanks can be counted (BP app tab-lag 03). `<kind>` is `photo` for every picture the
        /// app's card photo view draws (Town's cards, Search, Profiles and chats, faces included)
        /// or `logo` for game cards' school logos and the place logos on Search, Groups and the other screens that show
        /// them. Pair it with `-feed-scroll-run`, whose `ReadAhead: scroll down`, `scroll back` and `run done` lines
        /// mark the run's parts, and add `-forget-photos` to start the count cold on a phone that can't be wiped.
        case readAheadLog = "-read-ahead-log"
        /// `-review-queue-fail` (with `-review-queue-preview`) makes every decision fail, about 400 ms after the tap,
        /// as a server 500, so the row coming back (it flips back first, then shakes) can be recorded.
        case reviewQueueFail = "-review-queue-fail"
        /// `-review-queue-preview` shows the admin Review queue full-screen, past the sign-in gate, with no account and
        /// no reads (its only real entry is an admin's profile, which a clean simulator can't reach), over fixed items:
        /// a neighbour's Event the check didn't answer, an everyday post, a post with three bundled photos, found
        /// Events copied from the City's, three reported Events (a made-up scam, the first real report and a post
        /// edited after its report), a reported message and a neighbour's new Group; the other items' pictures come from
        /// the live places bucket. A decision takes about 400 ms and writes nowhere; an item's Event page, and the
        /// Group's page, open with the preview's own actions.
        /// Add `-review-queue-fail` to make every decision fail.
        case reviewQueuePreview = "-review-queue-preview"
        /// `-scroll-log` prints `SCROLLLOG offset=<pt> hidden=<true|false>` for every offset the Town feed's scroll
        /// reports, with whether the bar is away. Pair it with `-feed-scroll-sweep` and run the pair after any change
        /// to the top bar's geometry: a healthy sweep is about 241 samples with 0 direction reversals, climbing 0 to
        /// 200; a bar-height and inset feedback loop shows as a reversal on nearly every sample, the feed frozen at 1
        /// pt.
        case scrollLog = "-scroll-log"
        /// `-search-chip all|calendar|businesses|sports|schools|events` (with `-open-tab search`) pushes that pill's tile
        /// page (BP app backlog 89): `businesses` is the logo wall, `sports` the sports' discs on the dark page and
        /// `schools` the schools' discs there (school-search 04 and 10), `calendar` the Event calendar, a year of live
        /// public Events from `get_town_calendar`, or You's invented ones under `-town-samples` (BP app five-tabs 10).
        /// With `-search-focus` or `-search-words` it picks that pill over the recents or results instead.
        case searchChip = "-search-chip"
        /// `-search-tile-words <text>` (with `-search-chip`) opens that tile's page with those words typed in its own
        /// field, on what they find there (BP app backlog 137).
        case searchTileWords = "-search-tile-words"
        /// `-search-focus` (with `-open-tab search`) opens Search on the recents, as after a tap on the field
        /// (`-search-words` opens that way too).
        case searchFocus = "-search-focus"
        /// `-search-words <text>` (with `-open-tab search`) opens Search with those words typed, on their results,
        /// since nothing types on BP Build.
        case searchWords = "-search-words"
        /// `-search-waiting none|request|requests|notice|friend|friends|suggested` (with `-open-tab search` and samples:
        /// `-daily-samples -notice-samples` have them all) shows that one thing under Search's field in place of the
        /// first in line; several with commas between take turns, 3 s each, so the tiles are seen making room (BP app
        /// backlog 148). `friend` is an Event one friend is going to, `friends` one several are.
        case searchWaiting = "-search-waiting"
        /// `-send-feed-actions` lets a simulator send its Town feed views, opens and taps (and which News went by) to
        /// the live tables after all (BP app feed-learns 02); without it a simulator sends none, so it stays out of the
        /// weekly numbers. Use it only with a throwaway proof account signed in.
        case sendFeedActions = "-send-feed-actions"
        /// `-share-demo [<words>]` opens the share sheet (BP app share-sheet 01) on the Town feed's first Event with a
        /// photo, once the feed is in (it waits about 10 s at most), else on a plain Farmers Market. With words after
        /// it, it takes the first Event with a photo whose title holds them, for each picture shape (BP app framed-card
        /// 05), or first a News whose headline holds them, photo or not (framed-card 07).
        case shareDemo = "-share-demo"
        /// `-show-skeletons` shows the loading skeletons full-screen, past the sign-in gate: Comments, the Review queue
        /// and Edit profile, the ones a screen shows while it reads. Loading is a skeleton, never a spinner, and this
        /// flag is the way to see them.
        case showSkeletons = "-show-skeletons"
        /// `-skip-onboarding` skips onboarding, which a first launch shows (BP app onboarding 24), and lets the run
        /// past the Welcome with no account; `-ui-tests` without `-onboarding` skips it too. eyes.py adds it to every
        /// launch whose flags don't hold `-onboarding`. With no kept account the run reads signed out.
        case skipOnboarding = "-skip-onboarding"
        /// `-tab-cycle` steps forward through the tab bar, from the second tab, 1.4 s after the app's tabs appear (or
        /// after `-tab-cycle-wait`) and every 1.4 s after, wrapping, so the tab motion can be recorded with no tap
        /// automation. With `-frame-gap-log`, each switch prints `FrameGapLog: switch <from> -> <to>`, ending ` (first
        /// build)` when the page is made at the tap, each tab made early prints `FrameGapLog: BUILT <tab>`, the
        /// launch's end prints `FrameGapLog: launch over +<ms>ms, <MB> MB` (the time since the process started and the
        /// app's memory) and the cycle's first step `FrameGapLog: cycle starts, <MB> MB`.
        case tabCycle = "-tab-cycle"
        /// `-tab-cycle-wait <s>` holds `-tab-cycle`'s first step that many seconds (1.4 without it), so the cycle
        /// starts once the tabs are built early (BP app tab-lag 05).
        case tabCycleWait = "-tab-cycle-wait"
        /// `-tabs-at-tap` makes each tab's page at its first tap, as before tab-lag 05, rather than one at a time after
        /// the launch: the before of the same build. With `-frame-gap-log` each first visit's switch line ends ` (first
        /// build)`.
        case tabsAtTap = "-tabs-at-tap"
        /// `-tilt <x>,<y>` holds the phone's lean there (-1 to 1 each), since the simulator has no motion sensor:
        /// Search's logo shine sits where that tilt puts it (`PhoneTilt`). A value that isn't two numbers is ignored.
        case tilt = "-tilt"
        /// `-town-basketball` (with `-town-games`) puts CSB vs Loras's basketball in SJU vs Gustavus's place, the court
        /// lines behind it (game-card 09). With `-town-live` it plays from late in the 2nd quarter, a step every 4
        /// seconds: the quarter bar filling, Bonus under Saint Ben's at Loras's 5th foul, cleared at the 3rd, Bonus
        /// under Loras, then overtime's OT part, to a 52-48 final; its scoring plays show the newest 5.
        case townBasketball = "-town-basketball"
        /// `-town-basketball-final` (with `-town-games`) puts Saint Ben's 54-61 final against Simpson (2026-11-14) in
        /// SJU vs Gustavus's place, with its 61 real scoring plays: its page lists the newest 5 over "Show all 61",
        /// which opens every play and turns to "Show less" (game-card 34), and both teams' real player stats under them
        /// (game-card 35). Leave `-town-live` off: it has no replay for this game and only starts the card today with
        /// its score emptied.
        case townBasketballFinal = "-town-basketball-final"
        /// `-town-cancelled` (with `-town-samples`) calls off the first sample card (the red Canceled pill and a
        /// black-and-white photo on it and on its Event page), the photo-less City Council card (the red pill in its
        /// Event page's bar) and Rocktoberfest, three days on, in the You samples, so the You tab leaves it out and the
        /// app opens on the called-off alert until its OK is tapped; an eyes run reinstalls, which forgets the OK
        /// (watch-every-place 12).
        case townCancelled = "-town-cancelled"
        /// `-town-collab` (with `-town-samples`) makes the first sample card The House Food and Tap's, made with Milk &
        /// Honey Ciders (town-feed 58): both places' real ids and saved logos, read from the network, so the card's two
        /// stacked marks, the menu a tap on them opens and the Event page's two host rows show.
        case townCollab = "-town-collab"
        /// `-town-game-no-place` (with `-town-games`) puts the first sample game at no one place, its place line a town
        /// alone, "St. Peter", so its page's place row shows plain, with no arrow and no press (BP app no-one-place 01).
        case townGameNoPlace = "-town-game-no-place"
        /// `-town-games` (with `-town-samples`) puts four game cards first (game-card 02): SJU vs Gustavus to come, and
        /// the finals SJU 33-23 Concordia, Sartell 6-0 Sauk Rapids-Rice and Sartell's 2-2 tie with Anoka, the schools'
        /// saved logos read from the network. The sport flags (`-town-volleyball`, `-town-soccer`,
        /// `-town-basketball-final`, `-town-basketball`, `-town-hockey`, `-town-shootout`, `-town-level`) put another
        /// game in SJU vs Gustavus's place; given more than one, the first in that order wins. `-town-live` plays the
        /// first game, SJU vs Gustavus or the volleyball, soccer, basketball, hockey or shootout one; it has no replay
        /// for `-town-basketball-final` or `-town-level`.
        case townGames = "-town-games"
        /// `-town-hockey` (with `-town-games`) puts SJU vs St. Olaf's hockey in SJU vs Gustavus's place, the rink's
        /// lines behind it (game-card 09). With `-town-live` it plays, a step every 4 seconds, through a power play
        /// each, a major whose bar goes at 2:00 and overtime to a 3-2 final, the shots under the logos and the bar
        /// under them.
        case townHockey = "-town-hockey"
        /// `-town-group` (with `-town-samples`) makes the first sample card (`e1`) the St. Joe Rod and Gun Club's, with
        /// the real group's id, so the small Join beside its name and the club's Group page in Search are one entry
        /// (rsvp-and-groups 07); with `-town-refuse` that Join is refused too.
        case townGroup = "-town-group"
        /// `-town-level` (with `-town-games`) puts Pierz vs Cathedral in SJU vs Gustavus's place: a long level on the
        /// card ("Girls Basketball · 7th Grade") and a team with no logo yet (game-card 16).
        case townLevel = "-town-level"
        /// `-town-live` (with `-town-samples -town-games`) puts SJU vs Gustavus on today, started an hour ago (never
        /// before midnight) with no score, and replays its score, scoring plays and down and distance every 4 seconds,
        /// through the same path a realtime update takes, to its final (game-card 05, 07, 08); the plays' names are
        /// made up. You lists the same game, Going (its card says Going too), so its Event page opens from You as well
        /// (codebase-health-2 08). With `-town-volleyball`, `-town-soccer`, `-town-basketball`, `-town-hockey` or
        /// `-town-shootout` it replays that game instead.
        case townLive = "-town-live"
        /// `-town-live-row` (with `-town-live`) leaves the replayed game off Going, so it plays in the Town feed's list
        /// as a regular game's small row (BP app game-card 48).
        case townLiveRow = "-town-live-row"
        /// `-agenda-games` (with `-town-samples`) puts four sample games on You's Agenda today (BP app backlog 47): CSB v
        /// Simpson's final, an hour and a half ago, SJU v Augsburg live with two friends going, Sartell v Anoka's 2–2
        /// final (Anoka has no logo) and SJU v Gustavus later tonight, so one still shows every state of the game card.
        case agendaGames = "-agenda-games"
        /// `-town-menu-open` (with `-town-samples`) opens the first sample card's Report sheet a second after launch,
        /// what Report in a held card's menu opens (inside-cards 24), for a screenshot on the phone, which nothing here
        /// can tap or hold.
        case townMenuOpen = "-town-menu-open"
        /// `-town-news` (with `-town-samples`) adds six of the social watch's News posts (ids `n1` to `n6`) as the feed
        /// places them (town-feed 35): JoeTown's new merch after the second card, on the photo card with its post's own
        /// photo read from the network (town-feed 53), and the rest after the last Event: The Wandering Cow's (as one
        /// that shares your interests), the City of St. Joseph's, White Peony Boutique's, Neighbors Route 75's and
        /// Stearns County's, the places' logos read from the network (JoeTown and Stearns County have none, so they
        /// show their first letter). You've hearted The Wandering Cow's (inside-cards 22): its heart is red, and You's
        /// Liked lists it after the sample Events under `-town-samples` with or without this flag. Past "You're all
        /// caught up", Bo-Diddley's ad comes after 7 Events in each round (town-feed 108).
        case townNews = "-town-news"
        /// `-town-warnings 1|2` (with `-town-samples -open-tab friends`) puts that many live warnings on top of the
        /// Community tab (BP app friends 35): a dense fog advisory until 11 AM today, then a wind chill warning until
        /// Friday 6 PM.
        case townWarnings = "-town-warnings"
        /// `-town-news-flyer` (with `-town-samples`) puts WELL & Company's Black Friday News ("Black Friday Glow
        /// Offers") first, as the photo step saved it (town-feed 77): its post's own graphic on the card, so the card
        /// shows no headline, and its three pictures, read from the network, for the News page to swipe. It goes in
        /// place of `-town-news`'s posts.
        case townNewsFlyer = "-town-news-flyer"
        /// `-town-news-plain` (with `-town-news-flyer`) takes WELL & Company's pictures off its post, so it draws as a News
        /// with no photo (post-card 03) whose saved read still brings its place's id: its name opens the place's page and
        /// its grey line the post (post-card 12).
        case townNewsPlain = "-town-news-plain"
        /// `-town-news-title` (with `-town-samples`) puts two News with no photo and no words of their own first (BP app
        /// backlog 169): Kennedy's, whose title leads its line, and the Meat Market's, whose line says its title already.
        case townNewsTitle = "-town-news-title"
        /// `-town-now` (with `-town-samples`) starts the first sample card (`e1`, Music in Millstream Park, a photo
        /// card) and the photo-less City Council meeting (`e5`, a white card) an hour ago, so both say Now behind the
        /// green dot under their titles (inside-cards 26). Between midnight and 1 AM they start at 12:00 AM, so they
        /// stay on today.
        case townNow = "-town-now"
        /// `-town-soon` (with `-town-samples`) starts the first sample card (`e1`) and the photo-less City Council card
        /// (`e5`) 20 minutes after launch, so both count down under their titles, "In 20 min" (happening-now 01), and
        /// starts You's coffee sample (Coffee with the bike club) 20 minutes after launch too, so the Agenda, the Event
        /// calendar and Search count down (happening-now 07). When both are passed, `-town-now` wins on the two cards;
        /// the coffee still counts down.
        case townSoon = "-town-soon"
        /// `-town-today` (with `-town-samples`) starts five more samples later today, half an hour apart from the next
        /// half hour, each for a reason about you (an Interest, a friend, a follow, what you open): with the park concert
        /// six, so the Town feed's "Today / Sunday ›" shows its five and the Today page lists all six (BP app town-feed 96).
        case townToday = "-town-today"
        /// `-town-part` (with `-town-samples`) gives the first sample card (`e1`) and the photo-less City Council card
        /// (`e5`) an artist talk that began 10 minutes before launch, so both read "Now · Artist talk" behind the green
        /// dot (happening-now 04). Any Event page but a game's opened under it, sample or live, lists five sample parts in its
        /// Schedule: an opening that ended 2 hours ago (faded), the talk "Now", a reception "In 20 min", a film night
        /// tomorrow and the Student Showcase the day after, with the ended one behind "See all", since four are still
        /// to come (happening-now 06). They fall on three days, so the Schedule is the day row (event-schedule 02),
        /// opening on today. `-town-part-day` wins on the Event page when both are passed.
        case townPart = "-town-part"
        /// `-town-part-day` gives any Event page opened but a game's, sample or live, five parts all today instead (it wins over
        /// `-town-part`), so the Schedule is the list: one ended (faded, the Luminary walk), one "Now" (Santa arrives),
        /// one "In 20 min" (Carolers) and two later (Letters to Santa, Live music) (event-schedule 02). A part not
        /// wholly on today is left out: late in the evening the later ones that would run past midnight, and just after
        /// midnight the earlier ones that began the day before. Use it with `-town-samples` to open a sample Event
        /// page.
        case townPartDay = "-town-part-day"
        /// `-late-rows <seconds>` (with `-town-part`, `-town-part-day` or `-going-chat`) holds the Schedule's sample parts
        /// and the Going chat's open read that many seconds after the Event page opens (or you Attend), as a slow
        /// network brings them, so a recording can scroll About up first and see whether it holds still (card-opens-luma 02).
        case lateRows = "-late-rows"
        /// `-town-photo <url>` (with `-town-samples` or `-daily-samples`) dresses the first sample card (`e1`) and the
        /// Event of the day samples, the poster's too, in that photo as the Event's own (not shown
        /// whole), for a pale or busy photo no sample has, such as checking the time under the title on a pale gallery
        /// photo (inside-cards 26). `-whole-flyer` wins over it on the first card and on the Event of the day samples.
        case townPhoto = "-town-photo"
        /// `-town-game-photo <url>` (with `-town-games`) gives every sample game that photo as its team's action photo,
        /// credited "Saint John's Athletics": the card fills with it and the game's page opens with it (game-card 41).
        case townGamePhoto = "-town-game-photo"
        /// `-town-posts` (with `-town-samples`) adds two invented neighbours' posts after the first card (town-feed
        /// 29): Marlene's with four 4:3 photos, downtown first, that swipe (town-feed 46), its words naming @Sam Rivera
        /// and @Bad Habit Brewing (the real place's id, so it opens its page once Search has read it) and tagging
        /// #JoeTownNights (town-feed 60), and Sam's words alone at Millstream Park, tagging Ana, Friends only, long
        /// enough to fold with See more, with #sledding in its first line, so a tag's tap can be seen not to unfold it.
        /// Every Profile shows the two as its own (backlog 71), yours as Jesse's; without the flag a Profile has none.
        case townPosts = "-town-posts"
        /// `-town-posts-yours` (with `-town-posts`) makes Marlene's post yours, so its ••• and hold open your own menu,
        /// Take out of Community in it (friends 24), and a hold on each of its comments offers Delete (break-it 42). With `-town-posts` alone her post is a picked Community story: it
        /// shows "In Community" and sits among the Community tab's stories.
        case townPostsYours = "-town-posts-yours"
        /// `-town-posts-place <name>` (with `-town-posts`) has Marlene's post posted as a Place of that name (Bad Habit
        /// Brewing's real id), and its Comments show the box though the sample run has no account, so the box's
        /// words for a Place's post can be shot: "Add a comment for Bad Habit Brewing" (BP app break-it 26).
        case townPostsPlace = "-town-posts-place"
        /// `-comment-posting` (with `-town-samples`) ends every post's and News's sample comments with one of yours
        /// still with the check, "Posting…" and faded, tagging #JoeTownNights, so its plain tag can be shot (BP app
        /// break-it 61). It never answers. The sample News "New Joetown merch" has three comments too, Kim's tagging
        /// #JoetownMerch, which no post carries.
        case commentPosting = "-comment-posting"
        /// `-town-neighbor-event` (with `-town-samples`) has the first sample Event posted by a neighbour as themself, Marlene
        /// Ostendorf, as `private.card_host` sends one, so Report's thanks after it shows Block (BP app break-it 60).
        case townNeighborEvent = "-town-neighbor-event"
        /// `-town-friends-event` (with `-town-samples`) makes four samples Friends Events, as `private.event_cards` sends
        /// one: the first and the photo-less council meeting (small cards, an Event page with a photo and with none), the
        /// trail cleanup (its age gives way to the mark, and it starts at 10:30 AM, a time as long as a card says) and
        /// the organ recital (a big card), so the Friends mark shows on each; with `-daily-samples`, the Event of the
        /// day samples too, for the poster (BP app backlog 113).
        case townFriendsEvent = "-town-friends-event"
        /// `-town-offline` shows the same samples as the list kept from a last visit, with every call failing before it
        /// is sent, so the Town bar's offline pill can be photographed. Edit profile's Save fails the same way, sending
        /// nothing, so its "Couldn't save" line shows; every Join, heart and save gets no answer, so it stays
        /// tapped and keeps trying, with no shake (town-feed 24); Friends' searches and friends reads fail, and so do
        /// You's Liked and every Profile's counts. Like `-town-samples`, it makes no account, offers Join and the heart
        /// with no account, and Your code shows the sample owner. It beats `-town-samples` on every screen when both
        /// are passed. Add `-town-offline-for` or `-town-server-fault` to change how it fails. With `-onboarding`, under
        /// 13's Close asks its delete though there is no account, and after a second gets no answer, so its spinner, its
        /// shake and "Couldn't finish deleting your account" can be shot (BP app codebase-health-5 01).
        case townOffline = "-town-offline"
        /// `-town-offline-for <s>` (with `-town-offline`) is a first launch offline with no kept list: the Town feed's
        /// "Try again" shows, and every screen's reads succeed with the samples once that many seconds have passed, so
        /// the feed coming in on its own can be recorded (town-feed 47).
        case townOfflineFor = "-town-offline-for"
        /// `-town-refuse` (with `-town-samples`) has the server say no to every Join, RSVP, Join group, Follow, heart
        /// and other write the client answers, so the hold, the turn back and the shake can be recorded
        /// (rsvp-and-groups 01, 06); with `-town-group` the first card's Join is refused too.
        case townRefuse = "-town-refuse"
        /// `-town-server-fault` (with `-town-offline`) makes every call, reads and writes, fail as the server's 500
        /// instead of no connection, so the Town bar's pill says "Couldn't refresh feed." (town-feed 68).
        case townServerFault = "-town-server-fault"
        /// `-town-samples` makes every screen show its samples: nothing leaves the phone, every write is answered on
        /// the phone (codebase-health-3 07) and every read in the server's own shape (`SampleAnswers`, 24), the reads open
        /// to everyone as the live server answered on the day they were saved, so Search's places and the Town's Groups
        /// stay real (five Groups carry sample members and faces, friends 17); `-town-offline` beats it when both are
        /// passed.
        /// The Town feed reads `TownFixtures.feedRows`: the sample Events `e1` to `e7` (for `-open-event`), no
        /// postings, views and opens going nowhere; the Farmers Market sample (`e2`) carries a photo saved of its
        /// place, so the credit chip and Report photo show on fixed data. Join and the heart succeed and write nowhere,
        /// and both are offered with no account. In Search, typed words find the sample neighbours, a star follows
        /// nowhere, a Group's Join writes nowhere and the calendar filter shows You's invented Events. Onboarding's
        /// Contacts check finds the sample neighbours you could add as the phone's first contacts (onboarding 37). You's Calendar and Agenda show the sample plans, and Liked lists them hearted with The
        /// Wandering Cow's sample News. Your Profile shows 24 friends, 9 following and 3
        /// followers, the share circle, Edit profile and the round map beside the picture, with no "+ Add bio" (only a
        /// real account has a bio), and Your code shows the sample owner (Jordan Ahn); a sample neighbour's page shows
        /// a bio ("Dad of two. Coach at the rink in winter."), 12 friends, its sample mutual count, 6 following, 4
        /// followers, the Town's first two groups under Groups, and for a sample friend (Marlene Ostendorf) the choir
        /// concert and the market under Going. The Friends tab shows
        /// sample neighbours on town photos (two asking you, three friends, one you asked) and a BP-yellow dot on the
        /// tab, and New post's @ row lists the sample friends. Pair it with `-feed-scrolled`, since the real feed may
        /// be too short to scroll that far.
        case townSamples = "-town-samples"
        /// `-town-first-visit` (with `-skip-onboarding`) owes Town's first-visit page as a sign-up finished on this
        /// phone does, so it comes up over Town once the Event of the day holds still (BP app intro-sheets 02). No
        /// Done island follows its Got it: no sign-up finished.
        case townFirstVisit = "-town-first-visit"
        /// `-town-shootout` (with `-town-games`) puts Saint Ben's 1-1 Macalester, won 5-4 on penalty kicks, in SJU vs
        /// Gustavus's place: the line under Final on its page and in Final's place on its card, Macalester faded
        /// (game-card 15); with `-town-live` it plays the end of overtime to that final, the line and the fade coming
        /// in with it. It also turns `-hello-final`'s Saint John's final into 1-1, won 5-4 on penalties.
        case townShootout = "-town-shootout"
        /// `-town-signed-out` (with `-town-samples`) shows the screens as someone with no account sees them, whatever
        /// account the simulator kept: no heart on any card and no Join (inside-cards 22). No real person gets past the
        /// Welcome without an account.
        case townSignedOut = "-town-signed-out"
        /// `-town-spots` (with `-town-samples`) gives each sample its own day, place line and card spot, and answers
        /// the map's `CommunityAPI.eventSpots` from `TownFixtures.spots` with no read (inside-cards 19): the park
        /// concert (`e1`) today at Millstream Park, the market (`e2`) in two days, the organ recital (`e4`) moved to
        /// next week, the trail cleanup (`e3`) at Sauk Centre's trailhead 50 km out, the choral concert (`e6`) over,
        /// the council meeting (`e5`) Online at no one place (no Map button) and the pancake breakfast (`e7`) with no
        /// spot yet (its Map opens Apple Maps). So the Event page's small map, the full map it opens and the map from
        /// the Town bar show them.
        case townSpots = "-town-spots"
        /// `-town-no-about` (with `-town-samples`) leaves every sample without its About, so an Event page is short:
        /// with `-town-spots -open-event e1`, its small map opens on a page that couldn't scroll before it grew
        /// (inside-cards 19).
        case townNoAbout = "-town-no-about"
        /// `-town-soccer` (with `-town-games`) puts SJU vs Augsburg's soccer in SJU vs Gustavus's place, the minute
        /// ring on its center circle (game-card 09); with `-town-live` it plays from the 38th minute through a goal,
        /// halftime (HT in the ring) and two second-half goals to a 2-1 final, a step every 4 seconds, its scorers
        /// under the teams kept past the final.
        case townSoccer = "-town-soccer"
        /// `-town-volleyball` (with `-town-games`) puts CSB vs Carleton's volleyball in SJU vs Gustavus's place, its
        /// sets in chips under the logos (game-card 09); with `-town-live` it plays from late in the third set through
        /// a fifth to a 3-2 final, a step every 4 seconds, its sets kept past the final.
        case townVolleyball = "-town-volleyball"
        /// `-ui-tests` marks a UI test run: the app lets it in with no account and makes none, and sends no tap kept
        /// from before and no Town feed views (`AuthStore.isTestRun`); it skips onboarding unless `-onboarding` is
        /// passed, and skips the launch so no test waits it out unless `-launch-play` is passed; and the Town bar runs
        /// without its blur, whose paused animation would hold every XCUITest step to its 60 s idle timeout; and photos
        /// skip Vision's look for faces (`FeedCardImageLoader.load`), centred instead: on the simulator's CPU, a page of
        /// them held XCUITest's every look for up to 25 s (BP app calendar-month-turn-flake, 2026-12-06). Skeletons hold still
        /// with no sweep (`Shimmer`): one left sweeping kept the app busy and timed the photo tests' looks out (town-feed 87).
        case uiTests = "-ui-tests"
        /// `-welcome-photo dogs|millstream` shows that Welcome photo, where each new person otherwise gets one at
        /// random, for a screenshot; the Welcome keeps it for the whole launch (onboarding 54).
        case welcomePhoto = "-welcome-photo"
        /// `-you-free-today` (with `-town-samples`) moves today's two You samples (Coffee with the bike club and the
        /// book club) two days on, so today is empty and the You tab's Agenda shows the next plan under its line, "In 2
        /// days" (you-tab 11).
        case youFreeToday = "-you-free-today"
        /// `-you-empty` (with `-town-samples`) answers You's Going and Liked reads with nothing, so each tab shows its
        /// empty line and its Find button (BP app you-tab 16).
        case youEmpty = "-you-empty"
        /// `-store-shots <folder url>` (with `-town-samples`) sets the App Store screenshots (BP app launch-ready 19): your
        /// picture and each neighbour's from that folder (`me.jpg`, `marlene.jpg`), and Going opens on tomorrow's trivia
        /// night. With `-town-posts`, Town opens on a neighbour's post with hearts and comments (`post.jpg`), then
        /// JoeTown's. With `-open-friends`, JoeTown's new merch is alone in Community, its words one line: its date clears
        /// the tab bar and no second post peeks from behind it. A `rows.json` in the folder answers the
        /// reads it names instead (`TownFixtures.storeAnswer`).
        case storeShots = "-store-shots"
        /// `-whole-flyer <url>` dresses samples in that flyer, shown whole, for a flyer no Event in the Town feed shows
        /// today; add `#<width over height>` to the URL as one number (such as `#0.8`) for its shape, square without
        /// one. With `-daily-samples`, every Event of the day sample and the Event page it opens wear it (event-photos
        /// 16); with `-town-samples`, the first Town card (`e1`) wears it whole (town-feed 57); it wins over
        /// `-town-photo` in both places. The bell's sample Bad Habit Brewing added-Event row (`-notice-samples`) then
        /// opens that first sample with the flyer as its thumbnail (event-photos 18). Your sample plans' Rocktoberfest
        /// wears it too, for Going chats, the Event calendar and the Agenda (event-photos 39).
        case wholeFlyer = "-whole-flyer"
    }

    /// Whether the launch passed the flag.
    static func has(_ flag: Flag) -> Bool { arguments.contains(flag.rawValue) }

    /// The argument after the flag (`-open-tab you` gives "you"), or nil without it.
    static func value(_ flag: Flag) -> String? { values(flag).first }

    /// The argument after each time the flag is passed, for a repeatable one.
    static func values(_ flag: Flag) -> [String] { values(flag, in: arguments) }

    static func values(_ flag: Flag, in arguments: [String]) -> [String] {
        zip(arguments, arguments.dropFirst()).filter { $0.0 == flag.rawValue }.map(\.1)
    }

    /// Every argument the launch passed, for a table tested on its own list as `mode(for:)` is (`Opener.launchOpens`).
    static var passed: [String] { arguments }

    /// Whether the launch passed any flag at all (a screenshot or a UI test run).
    static var any: Bool { arguments.dropFirst().contains { $0.hasPrefix("-") } }

    /// How the launch stages the network, which only the one client acts on (`Supabase.app`): `-town-offline`
    /// beats `-town-samples` on every screen, since offline is the samples kept from a last visit with every read
    /// failing.
    static var mode: Supabase.Mode { mode(for: arguments) }

    static func mode(for arguments: [String], now: Date = Date()) -> Supabase.Mode {
        #if DEBUG
        if arguments.contains(Flag.townOffline.rawValue) {
            let seconds = values(.townOfflineFor, in: arguments).first.flatMap(Double.init)
            return .offline(back: seconds.map { now.addingTimeInterval($0) } ?? .distantFuture,
                            fault: arguments.contains(Flag.townServerFault.rawValue), kept: seconds == nil)
        }
        if arguments.contains(Flag.townSamples.rawValue) || arguments.contains(Flag.dailySamples.rawValue) {
            return .samples(refuse: arguments.contains(Flag.townRefuse.rawValue))
        }
        #endif
        return .live
    }

    private static let arguments: [String] = {
        #if DEBUG
        ProcessInfo.processInfo.arguments
        #else
        []
        #endif
    }()
}
