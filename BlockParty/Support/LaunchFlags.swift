import Foundation

/// The DEBUG launch arguments, read in this one place. A Release build reads none: every flag is off and every
/// value nil, whatever the launch passed. What holds for every flag, and the dead ones, is in `docs/debug-flags.md`.
nonisolated enum LaunchFlags {
    /// Every flag the app reads, its line above it (Xcode's Quick Help shows it). `LaunchFlagsTests` fails on a flag
    /// with no line.
    nonisolated enum Flag: String, CaseIterable {
        /// `-appearance system|light|dark` writes the kept appearance, the only way to set it since its switch went
        /// (2026-10-25); relaunch without the flag to prove it stuck.
        case appearance = "-appearance"
        /// `-appearance-demo` walks System, Light and Dark on a timer, so the repaint with no relaunch can be recorded.
        case appearanceDemo = "-appearance-demo"
        /// `-chat-draft <text>`: a chat opens with those words in its composer, ready for its arrow, since AXe can't
        /// type on the simulator (BP app five-tabs 05).
        case chatDraft = "-chat-draft"
        /// `-town-feed-preview` mounts `TownFeedScroll` full-screen over `TownFixtures`, no top bar, no auth and no
        /// network, in the fixtures' order (postings, then the events still on). Invented content; use `-open-tab town`
        /// for the screen as it ships.
        case townFeedPreview = "-town-feed-preview"
        /// `-town-feed-state mixed|postings|events|empty` (with `-town-feed-preview`) brings that state to the top:
        /// `postings` a 4:5 posting card, `events` the short overlay card, `empty` the onboarding state; nothing here
        /// can scroll to them.
        case townFeedState = "-town-feed-state"
        /// `-daily-hour <h>` (with `-daily-samples`) holds the Block Party tab's Town clock at that hour of today, for
        /// the samples of Event of the day (gone at 21 or later), the Agenda, Suggestions and Following.
        case dailyHour = "-daily-hour"
        /// `-daily-samples` shows the Block Party tab's sample Event of the day, Suggestions and Following, for design
        /// work; without it the tab shows today's real Event of the day only (daily-tab 14).
        case dailySamples = "-daily-samples"
        /// `-feed-bar-back` holds the bar out over a `-feed-scrolled` feed, so the floating bar's edge can be shot
        /// still.
        case feedBarBack = "-feed-bar-back"
        /// `-feed-card-autoplay` (with `-feed-card-gallery`) plays the gallery's first card on its own.
        case feedCardAutoplay = "-feed-card-autoplay"
        /// `-feed-card-gallery` shows the static feed-card states full-screen, past the sign-in gate, for regression
        /// work.
        case feedCardGallery = "-feed-card-gallery"
        /// `-feed-render-log` prints every body re-evaluation of the feed layers (`Self._printChanges`).
        case feedRenderLog = "-feed-render-log"
        /// `-feed-scroll-run` scrolls the Town feed down 700 pt a second, 30 times, from 5 s after launch, then back
        /// two steps, printing `scroll down` and `scroll back` (BP app tab-lag 03); with `-open-tab daily`, `search` or
        /// `friends` it scrolls that tab.
        case feedScrollRun = "-feed-scroll-run"
        /// `-feed-scroll-sweep` animates one 4-second scroll to 200 pt. With `-scroll-log`, run it after any change to
        /// the top bar's geometry: a healthy sweep is about 241 samples, 0 direction reversals, climbing 0 to 200.
        case feedScrollSweep = "-feed-scroll-sweep"
        /// `-feed-scrolled` starts the feed 420 pt down (add `-town-samples`: the real feed may be too short), the only
        /// way to photograph the top glass fade, which shows only over content.
        case feedScrolled = "-feed-scrolled"
        /// `-feed-scrolled-y <pt>` picks where the feed jumps to, without `-feed-scrolled` too, and jumps again once
        /// the live list is in: `900000` lands at the list's end, where the feed asks for more (town-feed 23).
        case feedScrolledY = "-feed-scrolled-y"
        /// `-forget-photos` empties the kept photos and logos at launch, so a `-read-ahead-log` count starts cold on a
        /// phone that can't be wiped.
        case forgetPhotos = "-forget-photos"
        /// `-frame-gap-log` counts dropped frames (CADisplayLink, the simulator's stand-in for Animation Hitches) and
        /// times each tap: a `TAP` line per lift with its longest freeze in 0.6 s, an `OPEN` line per screen opened,
        /// and the tab cycle's lines (BP app tab-lag 02).
        case frameGapLog = "-frame-gap-log"
        /// `-friends-fail` (with `-town-samples`) makes every Add friend, Cancel, Confirm and Delete fail: the hold,
        /// flip back and shake (friends 03).
        case friendsFail = "-friends-fail"
        /// `-friends-limit` (with `-town-samples`) makes Add friend hit the daily limit, Apple's alert (friends 03).
        case friendsLimit = "-friends-limit"
        /// `-friends-words <text>` opens the Friends tab with those words typed.
        case friendsWords = "-friends-words"
        /// `-start-group <name>`: the Friends tab opens New group with that name and a bundled photo, since nothing
        /// types on the simulator (BP app start-a-group 02).
        case startGroup = "-start-group"
        /// `-group-admin admin|member|private|waiting|edit|hand|close|event|meets` opens a sample Group's page with no
        /// read (inside New group with `-start-group`): yours to run, a member's, a private one, one on its checks,
        /// Edit group, its hand-over or Close question, its + or Edit when you meet (start-a-group 04 and 05).
        case groupAdmin = "-group-admin"
        /// `-group-invite list|code` (with `-start-group`) lands past Create on Invite friends for an invented Group,
        /// nothing written; `code` opens its Code sheet too (start-a-group 07).
        case groupInvite = "-group-invite"
        /// `-header-collapsed` pins the Town bar scrolled away: the wordmark, the map disc and the bell gone, the band
        /// left to the feed and its edge gradient. Pair with `-feed-scrolled` for content under it.
        case headerCollapsed = "-header-collapsed"
        /// `-hello-drop` shows the hello pill on every launch; any other launch flag keeps the day's hello away.
        case helloDrop = "-hello-drop"
        /// `-hello-drop-hold` keeps the hello pill 10 s, so a recorded tap lands on its message.
        case helloDropHold = "-hello-drop-hold"
        /// `-hello-final win|loss` drops Saint John's final against Gustavus 8 s after launch.
        case helloFinal = "-hello-final"
        /// `-hello-follows game|place` (with `-town-samples`; `-town-games` for a game) puts the first sample game, or
        /// the park concert, two hours from now and followed: the morning pill's lines 4 and 5 (hello-drop 09).
        case helloFollows = "-hello-follows"
        /// `-hello-joined` lets a forced hello pill check contacts who joined, which spends one of the Contacts page's
        /// 5 checks a day.
        case helloJoined = "-hello-joined"
        /// `-hello-later` is a later open, the day's hello already said: 8 s after launch a sample final and a sample
        /// contact who joined are found.
        case helloLater = "-hello-later"
        /// `-hello-moment <name>` (`firstEvent`, `tenthEvent`, `firstFriend`...) drops that moment's hello pill.
        case helloMoment = "-hello-moment"
        /// `-hello-seen-days <n>` acts as if the last open was that many days ago.
        case helloSeenDays = "-hello-seen-days"
        /// `-hello-welcome` shows the first open's welcome pill.
        case helloWelcome = "-hello-welcome"
        /// `-launch-at <ms>` holds the launch at that moment (`LaunchMotion.frame(at:)`); past its end the yellow is
        /// gone and taps reach the app, though a held launch never ends.
        case launchAt = "-launch-at"
        /// `-launch-play` plays the launch under `-ui-tests` too and shows it to XCUITest as the element `launch`
        /// (`LaunchBallTests`).
        case launchPlay = "-launch-play"
        /// `-map-bearing <deg>` starts the map's camera turned (the compass shows once turned).
        case mapBearing = "-map-bearing"
        /// `-map-center <lat>,<lon>` starts the map's camera there.
        case mapCenter = "-map-center"
        /// `-map-now HH:MM` pins the map's clock there at launch and lets it tick; `HH:MM+1` is that time tomorrow,
        /// with tomorrow's real Events as the map's today.
        case mapNow = "-map-now"
        /// `-map-open-bubble <n>` opens the card of the nth of today's bubbles (0 the soonest) once they've loaded.
        case mapOpenBubble = "-map-open-bubble"
        /// `-left-off` keeps the app opening where you left it (`LeftOff`, BP app backlog 21), which any other launch
        /// flag turns off, so a screenshot run starts plain.
        case leftOff = "-left-off"
        /// `-map-pitch <deg>` starts the map's camera tilted.
        case mapPitch = "-map-pitch"
        /// `-map-zoom <z>` starts the map's camera closer or further.
        case mapZoom = "-map-zoom"
        /// `-new-event-photo <file>[,<file>...]` gives New post those bundled photos (`rocktoberfest.jpg`) as if
        /// picked, in that order, and a chat's photo button that photo, since AXe can't reach Apple's picker (town-feed
        /// 46). It lets the hello pill drop, so an Event's pill can be recorded.
        case newEventPhoto = "-new-event-photo"
        /// `-new-event-places "A|B|C"` turns Event on in New post with those places picked, the first as Place
        /// (town-feed 54).
        case newEventPlaces = "-new-event-places"
        /// `-new-post` opens New post at launch, signed in or not; a post only goes up with an account (town-feed 29).
        case newPost = "-new-post"
        /// `-new-post-state posting|notposted|waiting` shows a sample post's faded card on top of Town in that state.
        case newPostState = "-new-post-state"
        /// `-new-post-words <words>` types New post's words, the cursor at their end, so words ending in `@b` show the
        /// `@` row (town-feed 60; your friends are the samples under `-town-samples`).
        case newPostWords = "-new-post-words"
        /// `-notice-samples` fills the bell's screen and the hello pill's memory with sample changes, and Marlene's
        /// post naming you 5 minutes ago (town-feed 60).
        case noticeSamples = "-notice-samples"
        /// `-onboarding` shows onboarding as a first launch would, on any install. Its step and finished flag are kept
        /// in `UserDefaults` (`-onboarding.step 0 -onboarding.finished NO` starts it on the Welcome).
        case onboarding = "-onboarding"
        /// `-onboarding-first-here` (with `-town-samples`) has Contacts' check find nobody, so only the Invite list
        /// shows under "You're one of the first here" (onboarding 37).
        case onboardingFirstHere = "-onboarding-first-here"
        /// `-onboarding-no-island` drops the Done welcome from the top, as on a phone without a Dynamic Island.
        case onboardingNoIsland = "-onboarding-no-island"
        /// `-onboarding-not-yet` holds onboarding's Next bar grey, so its shake can be recorded.
        case onboardingNotYet = "-onboarding-not-yet"
        /// `-google-refused taken|offline` answers Continue with Google with that no a second after the tap, with no
        /// page and nothing sent (onboarding 39).
        case googleRefused = "-google-refused"
        /// `-open-business <place id>` (with `-open-tab search`) opens that business's page once Search has read it;
        /// its logo can take about 20 s to land.
        case openBusiness = "-open-business"
        /// `-open-cycle` (from Town) opens each screen a tap opens in turn every 3 s and goes back 1.5 s later, each
        /// timed as `-frame-gap-log` times a tap, writing nothing (no open counted, no chat opened, the bell's dot
        /// kept).
        case openCycle = "-open-cycle"
        /// `-open-event <id>` pushes that Event's page once the Town feed has it (`e1` to `e7` under `-town-samples`,
        /// or a live Event's id).
        case openEvent = "-open-event"
        /// `-event-more-places "A|B"` gives the opened Event page those places after its first (town-feed 54).
        case eventMorePlaces = "-event-more-places"
        /// `-open-friends` opens the Friends tab.
        case openFriends = "-open-friends"
        /// `-open-map` raises the map, a full-screen cover with its own close X: the only headless way into it.
        case openMap = "-open-map"
        /// `-open-notifications` raises the screen behind the bell. Pair with `-open-tab town`.
        case openNotifications = "-open-notifications"
        /// `-open-page town|city` pushes the Town's own page or its City's (follows 04); under `-town-samples` each
        /// page's first Event carries a hearted card with 12 hearts (inside-cards 27).
        case openPage = "-open-page"
        /// `-open-profile` opens the You tab, your Profile (BP app five-tabs 03).
        case openProfile = "-open-profile"
        /// `-open-tab town|blockparty|friends|search|you` opens that tab (`daily` is the Block Party tab).
        case openTab = "-open-tab"
        /// `-open-team <uuid>` pushes that local school's page (school-activities 02).
        case openTeam = "-open-team"
        /// `-phone-sign-in` shows phone sign-in as it is once texts work: the Welcome's Continue with phone, Log in's
        /// phone number and Settings' Phone number; only a number Supabase expects gets past Phone (BP app onboarding
        /// 17).
        case phoneSignIn = "-phone-sign-in"
        /// `-pill-cycle` (with `-open-tab search`) taps Search's pills in turn every 2.5 s, each timed as
        /// `-frame-gap-log` times a tap (BP app tab-lag 02).
        case pillCycle = "-pill-cycle"
        /// `-profile-bottom` opens You's Settings, scrolled to Log out.
        case profileBottom = "-profile-bottom"
        /// `-profile-edit` opens Edit profile on the You tab.
        case profileEdit = "-profile-edit"
        /// `-profile-adjust photo` (with `-profile-edit`) opens Adjust on a bundled photo as if just picked (BP app
        /// backlog 32).
        case profileAdjust = "-profile-adjust"
        /// `-profile-edit-interests` opens Edit profile's interest picker at launch.
        case profileEditInterests = "-profile-edit-interests"
        /// `-profile-moderation` opens the admin Review queue at launch.
        case profileModeration = "-profile-moderation"
        /// `-profile-settings` opens You's Settings.
        case profileSettings = "-profile-settings"
        /// `-read-ahead-log` prints a line each time a photo, face or logo comes on, with its address: `READY` drawn in
        /// its first frame, `BLANK` still loading, so a scroll's blanks can be counted.
        case readAheadLog = "-read-ahead-log"
        /// `-review-queue-fail` (with `-review-queue-preview`) makes every decision fail, so the row coming back with a
        /// shake can be recorded.
        case reviewQueueFail = "-review-queue-fail"
        /// `-review-queue-preview` shows the admin Review queue over the City's real found Events with no account (its
        /// only real entry is an admin's profile).
        case reviewQueuePreview = "-review-queue-preview"
        /// `-scroll-log` prints every offset and progress sample a scroll reports (see `-feed-scroll-sweep`).
        case scrollLog = "-scroll-log"
        /// `-search-chip all|calendar|businesses|sports|schools|events` (with `-open-tab search`) opens on that filter.
        case searchChip = "-search-chip"
        /// `-search-focus` (with `-open-tab search`) opens on the recents, as after a tap on the field.
        case searchFocus = "-search-focus"
        /// `-search-words <text>` (with `-open-tab search`) opens with those words typed.
        case searchWords = "-search-words"
        /// `-send-feed-actions` lets a simulator send its Town feed views, opens and taps to the live tables
        /// (feed-learns 02). Use it only with a throwaway proof account signed in.
        case sendFeedActions = "-send-feed-actions"
        /// `-share-demo` opens the share sheet on the Town feed's first Event with a photo, once the feed is in (BP app
        /// share-sheet 01).
        case shareDemo = "-share-demo"
        /// `-show-skeletons` shows each tab's loading skeleton full-screen, past the sign-in gate.
        case showSkeletons = "-show-skeletons"
        /// `-skip-onboarding` skips onboarding, which a first launch shows; eyes.py adds it to every launch without
        /// `-onboarding`.
        case skipOnboarding = "-skip-onboarding"
        /// `-tab-cycle` steps through the tab bar every 1.4 s, wrapping, so the tab motion can be recorded.
        case tabCycle = "-tab-cycle"
        /// `-tab-cycle-wait <s>` holds `-tab-cycle`'s first step that long after launch (BP app tab-lag 05).
        case tabCycleWait = "-tab-cycle-wait"
        /// `-tabs-at-tap` makes each tab's page at its first tap, as before tab-lag 05: the before of the same build.
        case tabsAtTap = "-tabs-at-tap"
        /// `-tilt <x>,<y>` holds the phone's lean there (-1 to 1 each), for Search's logo shine (`PhoneTilt`).
        case tilt = "-tilt"
        /// `-town-basketball` (with `-town-games`) puts CSB vs Loras's basketball in SJU vs Gustavus's place (game-card
        /// 09); with `-town-live` it plays from late in the 2nd quarter through bonus and overtime to 52-48.
        case townBasketball = "-town-basketball"
        /// `-town-basketball-final` (with `-town-games`) puts Saint Ben's 54-61 Simpson final in SJU vs Gustavus's
        /// place, with its 61 real scoring plays behind Show all and both teams' player stats (game-card 34, 35).
        case townBasketballFinal = "-town-basketball-final"
        /// `-town-cancelled` (with `-town-samples`) calls off the first sample card, the City Council card and You's
        /// Rocktoberfest, so the app opens on the called-off alert until its OK (watch-every-place 12).
        case townCancelled = "-town-cancelled"
        /// `-town-collab` (with `-town-samples`) makes the first sample card The House Food and Tap's with Milk & Honey
        /// Ciders, real ids and logos: two marks, their menu and two host rows (town-feed 58).
        case townCollab = "-town-collab"
        /// `-town-games` (with `-town-samples`) puts four game cards first: SJU vs Gustavus to come, and the finals SJU
        /// 33-23 Concordia, Sartell 6-0 Sauk Rapids-Rice and Sartell 2-2 Anoka (game-card 02).
        case townGames = "-town-games"
        /// `-town-hockey` (with `-town-games`) puts SJU vs St. Olaf's hockey in SJU vs Gustavus's place (game-card 09);
        /// with `-town-live` it plays a power play each, a major and overtime to 3-2.
        case townHockey = "-town-hockey"
        /// `-town-group` (with `-town-samples`) makes the first sample card the St. Joe Rod and Gun Club's, its real
        /// id, so its Join and its Group page in Search are one (rsvp-and-groups 07).
        case townGroup = "-town-group"
        /// `-town-level` (with `-town-games`) puts Pierz vs Cathedral in SJU vs Gustavus's place: a long level on the
        /// card and a team with no logo yet (game-card 16).
        case townLevel = "-town-level"
        /// `-town-live` (with `-town-samples -town-games`) puts SJU vs Gustavus on today and replays its score every 4
        /// s, through the realtime path, to its final; You lists it, Going (game-card 05, 07).
        case townLive = "-town-live"
        /// `-town-menu-open` (with `-town-samples`) opens the first sample card's Report sheet a second after launch,
        /// for a screenshot nothing here can tap to (inside-cards 24).
        case townMenuOpen = "-town-menu-open"
        /// `-town-press <id>` (with `-town-samples`) holds that Town card pressed a second after launch, its picture
        /// grown and the screen dimmed, since a simulator's held touch opens the menu (framed-card 01).
        case townPress = "-town-press"
        /// `-town-news` (with `-town-samples`) adds six sample News as the feed places them (town-feed 35): JoeTown's
        /// merch with its photo after the second card, the rest after the last Event, The Wandering Cow's hearted.
        case townNews = "-town-news"
        /// `-town-news-flyer` (with `-town-samples`) puts WELL & Company's Black Friday News first, its own graphic and
        /// three pictures, in place of `-town-news`'s (town-feed 77).
        case townNewsFlyer = "-town-news-flyer"
        /// `-town-now` (with `-town-samples`) starts the first photo card and white card an hour ago, so both say Now
        /// (inside-cards 26).
        case townNow = "-town-now"
        /// `-town-soon` (with `-town-samples`) starts the same two cards and You's coffee 20 minutes after launch, so
        /// they count down, "In 20 min" (happening-now 01, 07).
        case townSoon = "-town-soon"
        /// `-town-part` (with `-town-samples`) gives the same two cards an artist talk begun 10 minutes ago, "Now ·
        /// Artist talk", and every Event page five parts on three days (happening-now 04, 06).
        case townPart = "-town-part"
        /// `-town-part-day` (with `-town-samples`) gives every Event page five parts all today, so its Schedule is the
        /// list (event-schedule 02).
        case townPartDay = "-town-part-day"
        /// `-town-photo <url>` (with `-town-samples` or `-daily-samples`) dresses the first sample card and the Block
        /// Party tab's samples in that photo, for a pale or busy one no sample has (inside-cards 26).
        case townPhoto = "-town-photo"
        /// `-town-game-photo <url>` (with `-town-games`) gives every sample game that photo as its team's action photo,
        /// credited "Saint John's Athletics" (BP app game-card 41).
        case townGamePhoto = "-town-game-photo"
        /// `-town-posts` (with `-town-samples`) adds two invented neighbours' posts after the first card: Marlene's
        /// four photos that swipe, with @ names and a tag, and Sam's long words to fold (town-feed 29, 46, 60).
        case townPosts = "-town-posts"
        /// `-town-offline` shows the samples as a list kept from a last visit with every call failing before it is
        /// sent, so the offline pill and failed saves can be photographed; it makes no account. It beats
        /// `-town-samples`.
        case townOffline = "-town-offline"
        /// `-town-offline-for <s>` (with `-town-offline`) is a first launch offline with no kept list: "Try again"
        /// shows, then the samples come in after that many seconds (town-feed 47).
        case townOfflineFor = "-town-offline-for"
        /// `-town-refuse` (with `-town-samples`) has the server say no to every Join, RSVP, Follow, heart and other
        /// write, so the hold, turn back and shake can be recorded (rsvp-and-groups 01, 06).
        case townRefuse = "-town-refuse"
        /// `-town-server-fault` (with `-town-offline`) fails every read as the server's 500: "Couldn't refresh feed."
        /// (town-feed 68).
        case townServerFault = "-town-server-fault"
        /// `-town-samples` answers every screen from the samples (`TownFixtures`): nothing goes out as an account and
        /// every write is answered on the phone (codebase-health-3 07).
        case townSamples = "-town-samples"
        /// `-town-shootout` (with `-town-games`) puts Saint Ben's 1-1 Macalester, won 5-4 on penalty kicks, in SJU vs
        /// Gustavus's place; with `-town-live` it plays the end of overtime (game-card 15).
        case townShootout = "-town-shootout"
        /// `-town-signed-out` (with `-town-samples`) shows the screens as someone with no account sees them: no heart
        /// and no Join (inside-cards 22).
        case townSignedOut = "-town-signed-out"
        /// `-town-spots` (with `-town-samples`) gives each sample its own day, place and map spot, and answers the
        /// map's `eventSpots` from `TownFixtures.spots` (inside-cards 19).
        case townSpots = "-town-spots"
        /// `-town-no-about` (with `-town-samples`) leaves every sample without its About, so an Event page is short
        /// (inside-cards 19).
        case townNoAbout = "-town-no-about"
        /// `-town-soccer` (with `-town-games`) puts SJU vs Augsburg's soccer in SJU vs Gustavus's place (game-card 09);
        /// with `-town-live` it plays from the 38th minute through halftime to 2-1.
        case townSoccer = "-town-soccer"
        /// `-town-volleyball` (with `-town-games`) puts CSB vs Carleton's volleyball in SJU vs Gustavus's place
        /// (game-card 09); with `-town-live` it plays from late in the third set to a 3-2 final.
        case townVolleyball = "-town-volleyball"
        /// `-ui-tests` marks a UI test run: no account made, no kept tap sent (`AuthStore.isTestRun`), onboarding and
        /// the launch skipped, and the Town bar without its blur, whose animation stalls XCUITest.
        case uiTests = "-ui-tests"
        /// `-welcome-photo dogs|millstream`: the Welcome shows that photo, not one at random (BP app onboarding 54).
        case welcomePhoto = "-welcome-photo"
        /// `-you-free-today` (with `-town-samples`) moves today's two You samples two days on, so the Agenda shows the
        /// next plan, "In 2 days" (you-tab 11).
        case youFreeToday = "-you-free-today"
        /// `-whole-flyer <url>` (with `-daily-samples`) dresses every Block Party tab sample in that flyer, shown
        /// whole, and the Event page it opens (event-photos 16).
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
        if arguments.contains(Flag.townSamples.rawValue) {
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
