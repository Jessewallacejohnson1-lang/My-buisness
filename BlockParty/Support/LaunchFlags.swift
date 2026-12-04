import Foundation

/// The DEBUG launch arguments (`docs/debug-flags.md`), read in this one place. A Release build
/// reads none: every flag is off and every value nil, whatever the launch passed.
nonisolated enum LaunchFlags {
    /// Every flag the app reads. `LaunchFlagsTests` holds this list and the doc to each other.
    nonisolated enum Flag: String, CaseIterable {
        case appearance = "-appearance"
        case appearanceDemo = "-appearance-demo"
        case chatDraft = "-chat-draft"
        case townFeedPreview = "-town-feed-preview"
        case townFeedState = "-town-feed-state"
        case dailyHour = "-daily-hour"
        case dailySamples = "-daily-samples"
        case feedBarBack = "-feed-bar-back"
        case feedCardAutoplay = "-feed-card-autoplay"
        case feedCardGallery = "-feed-card-gallery"
        case feedRenderLog = "-feed-render-log"
        case feedScrollRun = "-feed-scroll-run"
        case feedScrollSweep = "-feed-scroll-sweep"
        case feedScrolled = "-feed-scrolled"
        case feedScrolledY = "-feed-scrolled-y"
        case forgetPhotos = "-forget-photos"
        case frameGapLog = "-frame-gap-log"
        case friendsFail = "-friends-fail"
        case friendsLimit = "-friends-limit"
        case friendsWords = "-friends-words"
        /// `-start-group <name>`: the Friends tab opens New group with that name and a bundled photo (BP app start-a-group 02).
        case startGroup = "-start-group"
        case groupAdmin = "-group-admin"
        case groupInvite = "-group-invite"
        case headerCollapsed = "-header-collapsed"
        case helloDrop = "-hello-drop"
        case helloDropHold = "-hello-drop-hold"
        case helloFinal = "-hello-final"
        case helloFollows = "-hello-follows"
        case helloJoined = "-hello-joined"
        case helloLater = "-hello-later"
        case helloMoment = "-hello-moment"
        case helloSeenDays = "-hello-seen-days"
        case helloWelcome = "-hello-welcome"
        case launchAt = "-launch-at"
        case launchPlay = "-launch-play"
        case mapBearing = "-map-bearing"
        case mapCenter = "-map-center"
        case mapNow = "-map-now"
        case mapOpenBubble = "-map-open-bubble"
        case leftOff = "-left-off"
        case mapPitch = "-map-pitch"
        case mapZoom = "-map-zoom"
        case newEventPhoto = "-new-event-photo"
        case newEventPlaces = "-new-event-places"
        case newPost = "-new-post"
        case newPostState = "-new-post-state"
        case newPostWords = "-new-post-words"
        case noticeSamples = "-notice-samples"
        case onboarding = "-onboarding"
        case onboardingFirstHere = "-onboarding-first-here"
        case onboardingNoIsland = "-onboarding-no-island"
        case onboardingNotYet = "-onboarding-not-yet"
        case googleRefused = "-google-refused"
        case openBusiness = "-open-business"
        case openCycle = "-open-cycle"
        case openEvent = "-open-event"
        case eventMorePlaces = "-event-more-places"
        case openFriends = "-open-friends"
        case openMap = "-open-map"
        case openNotifications = "-open-notifications"
        case openPage = "-open-page"
        case openProfile = "-open-profile"
        case openTab = "-open-tab"
        case openTeam = "-open-team"
        /// `-phone-sign-in`: phone sign-in as it looks once texts work (BP app onboarding 17).
        case phoneSignIn = "-phone-sign-in"
        case pillCycle = "-pill-cycle"
        case profileBottom = "-profile-bottom"
        case profileEdit = "-profile-edit"
        /// `-profile-adjust photo`: Edit profile's Adjust on a bundled photo (BP app backlog 32).
        case profileAdjust = "-profile-adjust"
        case profileEditInterests = "-profile-edit-interests"
        case profileModeration = "-profile-moderation"
        case profileSettings = "-profile-settings"
        case readAheadLog = "-read-ahead-log"
        case reviewQueueFail = "-review-queue-fail"
        case reviewQueuePreview = "-review-queue-preview"
        case scrollLog = "-scroll-log"
        case searchChip = "-search-chip"
        case searchFocus = "-search-focus"
        case searchWords = "-search-words"
        case sendFeedActions = "-send-feed-actions"
        case shareDemo = "-share-demo"
        case showSkeletons = "-show-skeletons"
        case skipOnboarding = "-skip-onboarding"
        case tabCycle = "-tab-cycle"
        case tabCycleWait = "-tab-cycle-wait"
        case tabsAtTap = "-tabs-at-tap"
        case tilt = "-tilt"
        case townBasketball = "-town-basketball"
        case townBasketballFinal = "-town-basketball-final"
        case townCancelled = "-town-cancelled"
        case townCollab = "-town-collab"
        case townGames = "-town-games"
        case townHockey = "-town-hockey"
        case townGroup = "-town-group"
        case townLevel = "-town-level"
        case townLive = "-town-live"
        case townMenuOpen = "-town-menu-open"
        case townPress = "-town-press"
        case townNews = "-town-news"
        case townNewsFlyer = "-town-news-flyer"
        case townNow = "-town-now"
        case townSoon = "-town-soon"
        case townPart = "-town-part"
        case townPartDay = "-town-part-day"
        case townPhoto = "-town-photo"
        /// `-town-game-photo <url>` (with `-town-games`): every sample game shows that photo as its team's action photo,
        /// credited "Saint John's Athletics" (BP app game-card 41).
        case townGamePhoto = "-town-game-photo"
        case townPosts = "-town-posts"
        case townOffline = "-town-offline"
        case townOfflineFor = "-town-offline-for"
        case townRefuse = "-town-refuse"
        case townServerFault = "-town-server-fault"
        case townSamples = "-town-samples"
        case townShootout = "-town-shootout"
        case townSignedOut = "-town-signed-out"
        case townSpots = "-town-spots"
        case townNoAbout = "-town-no-about"
        case townSoccer = "-town-soccer"
        case townVolleyball = "-town-volleyball"
        case uiTests = "-ui-tests"
        /// `-welcome-photo dogs|millstream`: the Welcome shows that photo, not one at random (BP app onboarding 54).
        case welcomePhoto = "-welcome-photo"
        case youFreeToday = "-you-free-today"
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
