//
//  OnboardingFlow.swift
//  Block Party — the first-launch onboarding (BP app docs/plans/onboarding, ticket 16): the
//  Welcome (Nextdoor's layout, ticket 25 mock), Log in or Create account (onboarding 27), then six typed pages on
//  black (`OnboardingTyped`, onboarding 73) and the tap steps on one fixed frame in Luma's look (onboarding 34, mock v8): the canvas,
//  back and the dashes on top, an icon circle over each question, and the one
//  Next pill 84 pt from the bottom with its slot under it. Only the question moves between
//  steps. Phone and its texted code are a screen of their own over it (`PhoneSignInScreen`, onboarding 17), behind
//  `PhoneSignIn`. Find your friends wears the Big art look (onboarding 43, 51), and Interests its
//  photo circles on the blue day sky with white chrome (48, 67); the other steps take theirs in tickets of their own.
//

import AuthenticationServices
import Contacts
import SwiftUI

/// The flow's steps in order. Phone and its texted code (SPEC steps 2 and 3) are not among them: they make the
/// account, as Log in does, on a screen over the Welcome that a relaunch never reopens (onboarding 17). The typed
/// pages come first (BP app onboarding 73): `greeting`, the typed welcome, which asks nothing; `name`, the one name
/// shown; `color`; `event`; `gender`; `birthday`. Then the tap steps, the photo first.
enum OnboardingStep: Int, CaseIterable {
    /// `facebook`: after an Apple, Google or email sign-up, the offer to link Facebook, which fills the steps after it;
    /// `facebookFriends`: the Facebook friends already here. Either is skipped when it has nothing to do (BP app friends
    /// 09, `OnboardingStore.skips`).
    case welcome, greeting, facebook, name, color, event, gender, birthday, photo, interests, follow, schools,
         facebookFriends, friends, contacts
    /// The ask before Apple's alerts question, the last step on every way to Done (BP app notifications 05).
    case alerts

    /// The dashes start at Interests: the typed pages, the business page and the Photo step have none (onboarding 73).
    static let firstDashed: OnboardingStep = .interests

    /// The dashes show on this step.
    var dashed: Bool { rawValue >= Self.firstDashed.rawValue }

    /// The Photo step: plain white, and its top row level with Skip (onboarding 57).
    var profilePart: Bool { self == .photo }

    /// A typed page: black, white letters typed out, Next 16 pt in and 58 pt up (onboarding 73).
    var typed: Bool {
        switch self {
        case .greeting, .name, .color, .event, .gender, .birthday: true
        default: false
        }
    }

    /// The step's question. The welcome's words are `TypedScript.welcome`; the color and event questions lead with
    /// the name (`OnboardingStore.typedQuestion`).
    var question: String {
        switch self {
        case .welcome:   "Love where\nyou live."
        case .greeting:  "Welcome to BlockParty"
        case .facebook:  "Find your Facebook friends"
        case .facebookFriends: "Facebook friends here"
        case .name:      "What should we call you?"
        case .color:     "Pick a color."
        case .event:     "What’s an event you love going to?"
        case .gender:    "What’s your gender?"
        case .photo:     "Add a profile picture"
        case .birthday:  "When’s your birthday?"
        case .interests: "What do you love doing?"
        case .follow:    "Follow 3 or more places\nyou like."
        case .schools:   "Follow any schools?"
        case .friends:   "Find your friends"
        case .contacts:  "Friends on BlockParty"
        case .alerts:    "Turn on notifications"
        }
    }

    /// The SF Symbol in the grey circle over the question, nearest mock v8's icons (onboarding 34). The
    /// Welcome draws no circle, nor do the typed pages, the Photo step or Follow 3.
    var symbol: String {
        switch self {
        case .welcome, .greeting, .facebook, .name, .color, .event, .gender, .birthday, .photo, .facebookFriends: "person"
        case .interests: "heart"
        case .follow:    "mappin.and.ellipse"
        case .schools:   "graduationcap"
        case .friends:   "person.2"
        case .contacts:  "person.2"
        case .alerts:    "bell"
        }
    }

    /// A step in the Big art look's soft colour at the top (onboarding 43, mock v2 `ART`); nil while the
    /// step keeps Luma's grey.
    var tint: Color? {
        switch self {
        case .facebook, .photo, .facebookFriends, .friends, .alerts: Hue.bigArtFriends
        default:        nil
        }
    }

    /// Interests sits on the blue day sky with white words and chrome (onboarding 48, 67), Follow 3 and Schools on
    /// its night (onboarding 50, 61); the others stay light.
    var deep: Bool { self == .interests || night }
    var night: Bool { self == .follow || self == .schools }

    /// The link in the slot under the Next bar, where the step has one.
    var slot: String? {
        self == .friends || self == .facebook || self == .alerts ? "Not now" : nil
    }
}

/// Which onboarding screen is up, as one value (BP app codebase-health-3 15): a step, Log in or Create account
/// (and Forgot password's steps) over the Welcome, or "Come back when you're 13" or the business page over Birthday.
/// Phone and its code are the flow view's own cover over the Welcome or Log in, not one of these.
enum OnboardingScreen: Hashable {
    case step(OnboardingStep)
    case account(OnboardingAccount)
    case tooYoung
    /// "Would you like to sign up for a business or organization account?", a page of its own after Birthday for 18
    /// and up, built like Instagram's Switch to professional (BP app launch-ready 27). Birthday's dash stays filled.
    case business

    /// The step, with nothing over it.
    var step: OnboardingStep? {
        if case .step(let step) = self { step } else { nil }
    }

    /// Interests' and Follow 3's deep backdrop, Follow 3's night, the Photo step's look, the typed pages' black and
    /// the dashes: the step's, none on the account screens, Under 13 or the business page.
    var deep: Bool { step?.deep ?? false }
    var night: Bool { step?.night ?? false }
    var profilePart: Bool { step?.profilePart ?? false }
    var typed: Bool { step?.typed ?? false }
    var dashes: Bool { step?.dashed == true }

    /// Plain white: Log in, Create account and the like, the Photo step and the business page (BP app
    /// launch-ready 30; Hinge's grey fade before, onboarding 57, launch-ready 25 and 26).
    var white: Bool {
        if case .account = self { true } else { profilePart || self == .business }
    }

    /// The colour at the top on a Big art step, and Under 13's grey; the account screens have none.
    var tint: Color? {
        switch self {
        case .step(let step): step.tint
        case .tooYoung: Hue.bigArtTooYoung
        case .account, .business: nil
        }
    }
}

/// What the Next pill says on the screen that is up, whether it may go on, the number its words roll, and
/// what a tap does (BP app codebase-health-3 15). Phone and its code draw their own pill.
struct OnboardingNext: Equatable {
    enum Action {
        /// Log in, Create account or a Forgot password step sends its boxes.
        case submit
        /// Under 13's Close: everything goes, the account too.
        case close
        /// The business page's Yes: the business setup.
        case business
        /// Find your friends: Apple's contacts prompt.
        case askContacts
        /// The Facebook step: Facebook's page, to link it to this account.
        case linkFacebook
        /// The ask's Next: Apple's alerts question, then Done (BP app notifications 05).
        case askAlerts
        /// Interests' circles burst, then the step moves on; at once under Reduce Motion.
        case burst
        case next
    }

    var title: String
    var allowed: Bool
    var count = 0
    var action = Action.next
}

/// Where the neighbour is in onboarding, saved on every change so a relaunch resumes there,
/// and whether they have finished it (then it never shows again).
@Observable
final class OnboardingStore {
    private(set) var step: OnboardingStep
    private(set) var finished: Bool
    /// Finished through the flow in this launch, not from the server's stamp: the Done island and
    /// the wait for the answers are for this one (onboarding 24). Never saved.
    private(set) var finishedHere = false
    /// The Done island is up: from a finish here until it closes. Never saved.
    var welcoming = false
    /// A business sign-up's Done waits for its setup to close, so the welcome drops last (BP app business-accounts 27).
    /// Never saved.
    private(set) var welcomeOwed = false
    /// Had the app before onboarding was switched on: in without it, so nothing to stamp (24).
    private(set) var arrivedBefore = false
    /// The way the last move went, so the next question slides in from the right side.
    private(set) var forward = true
    /// Under 18 by the birthday on the wheel; nobody with none.
    var under18: Bool { birthday.map { OnboardingAge.years(from: $0, to: .now) < 18 } ?? false }

    /// The birthday the wheel is on, nil until it turns (ticket 19). Kept on the device, and saved to
    /// the account with the onboarded stamp, so an under-13 who stops here leaves nothing behind.
    var birthday: Date? {
        didSet {
            defaults.set(birthday.map { OnboardingAge.day.format($0) }, forKey: Self.birthdayKey)
            FriendsInvite.onboardingBirthday = birthday
        }
    }
    /// The gender page's pick, "female", "male", "nonbinary" or "other" (Not listed), nil for none (onboarding 31,
    /// 73). Optional, kept and saved as the birthday is: on the device, then to the account with the onboarded stamp.
    var gender: String? {
        didSet { defaults.set(gender, forKey: Self.genderKey) }
    }
    /// "Pick a color"'s pick, an `OnboardingColor` by name, nil for none (onboarding 73). Kept and saved as the gender is.
    var color: String? {
        didSet { defaults.set(color, forKey: Self.colorKey) }
    }
    /// What was typed for "an event you love going to" (onboarding 73). Kept on the phone only, until `reset`: the
    /// agent that reads it is BP app onboarding 74.
    var eventAnswer: String {
        didSet { defaults.set(eventAnswer, forKey: Self.eventKey) }
    }
    /// "Come back when you're 13" is up over the birthday step.
    private(set) var tooYoung = false
    /// Log in or Create account is up over the Welcome (onboarding 27). Not saved: a relaunch opens on the Welcome,
    /// but for Enter the code while its code still works (`PendingCode`, BP app onboarding-fixes 01).
    private(set) var account: OnboardingAccount?
    /// Log in's Continue with Apple or Google found no finished account: "No account found" is up (onboarding 68).
    private(set) var noAccount: NoAccount?

    struct NoAccount: Identifiable, Equatable {
        let way: SignInWay
        /// Google's or Apple's name, for Create account's name boxes.
        let name: String?
        var id: SignInWay { way }
    }

    /// Profile's answers (tickets 18 and 35), kept on the phone until they reach `town_profiles`
    /// (`saveAnswers`): the first and last name Apple, Google or Facebook gave, which nobody sees but Search finds
    /// people by (BP app launch-ready 25; no longer asked, onboarding 73); the one name typed, the name shown; and the bio.
    var firstName: String { didSet { keep(firstName, Self.firstKey) } }
    var lastName: String { didSet { keep(lastName, Self.lastKey) } }
    var name: String { didSet { keep(name, Self.nameKey) } }
    var bio: String { didSet { keep(bio, Self.bioKey) } }
    /// The picked photo as it uploads (`ProfileModel.avatarJPEG`), nil until one is picked.
    var photo: Data? { didSet { keep(photo, Self.photoKey) } }
    /// Interests' picks (ticket 20), in the order made. Kept on the phone until the flow is done,
    /// then handed to Your profile (`ProfileModel.answered`), and reach the server with the name
    /// and photo.
    var interests: [String] { didSet { keep(interests, Self.interestsKey) } }
    /// The picks that reach Your profile and the account: under 18, the Fun & games circle saves no bars, as the
    /// feed shows them none (BP app backlog 20). Read at the hand-off, so a birthday put right later loses nothing.
    var picks: [String] { under18 ? interests.filter { $0 != "bars" } : interests }
    /// Follow 3's picks (ticket 22), in the order made. Kept on the phone: following needs a signed-up
    /// account, so the shell sends them once there is one (`takeFollows`).
    private(set) var follows: [FollowTarget] {
        didSet { defaults.set(try? JSONEncoder().encode(follows), forKey: Self.followsKey) }
    }
    /// Contacts' Add friend picks (ticket 23), people's ids in the order made. Kept on the phone: the
    /// server refuses a request from an account with no name, and the name waits here until the flow
    /// is done, so they go up after it (`sendRequests`).
    /// The business page after Birthday is up: "Would you like to sign up for a business or organization
    /// account?" (Jesse, 2026-12-06, business-accounts 03; a page since BP app launch-ready 27).
    private(set) var askingBusiness = false
    /// It was answered this time through, so Back then Next doesn't ask again.
    private var businessAnswered = false
    /// This phone has answered Apple's alerts question, here or before (a second account on the phone): Done comes
    /// with no ask. The flow reads it as it opens (BP app notifications 05).
    var alertsAnswered = false
    private(set) var requests: [String] {
        didSet { defaults.set(requests, forKey: Self.requestsKey) }
    }
    /// Facebook is linked to this account (signed in with it, or on the Facebook step): that step is skipped. Kept, so
    /// a relaunch doesn't offer it again (BP app friends 09).
    var facebookLinked: Bool { didSet { defaults.set(facebookLinked, forKey: Self.facebookKey) } }
    /// The Facebook friends already here, read once Facebook is linked; none skips their step. Not kept: Facebook's
    /// token lives in memory only, so a relaunch finds none.
    var facebookFriends: [FacebookFriend] = []
    /// Continue with Facebook is offered (Meta approved, or DEBUG `-facebook-sign-in`).
    var facebookOffered = FacebookSignIn.isOn
    /// The account already has Facebook as a way in, as the server says: back in after a Log out, the step stays
    /// skipped though this phone's answers went (BP app friends 14).
    var facebookOnAccount: () -> Bool = { AuthStore.shared.facebookLinked }
    /// An answer changed since the last save reached the server.
    private(set) var answersPending: Bool
    /// A save is out, so a second caller doesn't upload the photo again.
    private var saving = false

    private let defaults: UserDefaults
    private static let stepKey = "onboarding.step"
    private static let finishedKey = "onboarding.finished"
    private static let nameKey = "onboarding.name"
    private static let bioKey = "onboarding.bio"
    private static let firstKey = "onboarding.firstName"
    private static let lastKey = "onboarding.lastName"
    private static let photoKey = "onboarding.photo"
    private static let pendingKey = "onboarding.answersPending"
    private static let birthdayKey = "onboarding.birthday"
    private static let genderKey = "onboarding.gender"
    private static let colorKey = "onboarding.color"
    static let eventKey = "onboarding.eventAnswer"
    private static let followsKey = "onboarding.follows"
    private static let requestsKey = "onboarding.requests"
    private static let facebookKey = "onboarding.facebook"
    static let interestsKey = "onboarding.interests"
    /// The business setup waits for the app to come up (`takeSetup`).
    private static let setupKey = "onboarding.businessSetup"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Saved by name, so a step added or moved later still resumes on the right one. Someone saved on an old Name
        // step comes back to the name page, and so does one saved on the Photo step with no birthday: Photo sat before
        // Birthday then, and resuming past it would skip the under-13 check (onboarding 73).
        let birthday = defaults.string(forKey: Self.birthdayKey).flatMap { try? OnboardingAge.day.parse($0) }
        let saved = defaults.string(forKey: Self.stepKey).map {
            $0 == "profile" || $0 == "called" || ($0 == "photo" && birthday == nil) ? "name" : $0
        }
        step = OnboardingStep.allCases.first { "\($0)" == saved } ?? .welcome
        // An install that opened the tabs before onboarding was switched on (the hello pill's last
        // look) is already in: it never gets the flow (onboarding 24). DEBUG `-onboarding` shows it anyway.
        let before = !defaults.bool(forKey: Self.finishedKey)
            && defaults.double(forKey: HelloDrop.lastSeenKey) > 0 && !LaunchFlags.has(.onboarding)
        finished = defaults.bool(forKey: Self.finishedKey) || before
        firstName = defaults.string(forKey: Self.firstKey) ?? ""
        lastName = defaults.string(forKey: Self.lastKey) ?? ""
        name = defaults.string(forKey: Self.nameKey) ?? ""
        bio = defaults.string(forKey: Self.bioKey) ?? ""
        photo = defaults.data(forKey: Self.photoKey)
        answersPending = defaults.bool(forKey: Self.pendingKey)
        self.birthday = birthday
        FriendsInvite.onboardingBirthday = birthday
        gender = defaults.string(forKey: Self.genderKey)
        color = defaults.string(forKey: Self.colorKey)
        eventAnswer = defaults.string(forKey: Self.eventKey) ?? ""
        facebookLinked = defaults.bool(forKey: Self.facebookKey)
        // A flow begun before the picks had a key of their own kept them in the phone's copy.
        interests = defaults.stringArray(forKey: Self.interestsKey) ?? Interests.get(defaults)
        follows = Self.savedFollows(defaults)
        requests = defaults.stringArray(forKey: Self.requestsKey) ?? []
        arrivedBefore = before
        account = PendingCode.load(defaults)?.way
        #if DEBUG
        // `-facebook-sign-in -town-samples`: the sample neighbours stand in for Facebook friends here.
        if LaunchFlags.has(.facebookSignIn), Supabase.app.mode.samples {
            facebookFriends = Neighbor.samples.prefix(4).map {
                FacebookFriend(id: $0.userId, name: $0.displayName, avatarUrl: $0.avatarUrl, town: nil)
            }
        }
        #endif
    }

    /// Follow or unfollow on Follow 3, on the phone only; `twin` goes with it, as a school that is a place too.
    func toggleFollow(_ target: FollowTarget, with twin: FollowTarget? = nil) {
        let both = [target, twin].compactMap { $0 }
        if follows.contains(target) { follows.removeAll { both.contains($0) } } else { follows += both.filter { !follows.contains($0) } }
    }

    /// Add friend, or take it back, on Contacts, on the phone only.
    func toggleRequest(_ id: String) {
        if let i = requests.firstIndex(of: id) { requests.remove(at: i) } else { requests.append(id) }
    }

    /// The people ticked on Contacts: the Facebook friends picked a step before go too, but aren't counted here
    /// (BP app friends 09).
    var contactRequests: [String] {
        let facebook = Set(facebookFriends.map(\.id))
        return requests.filter { !facebook.contains($0) }
    }

    /// Contacts' one button (onboarding 37, mock v8): "Add 2 friends" as people are ticked, "Next" with none.
    var contactsButton: String {
        switch contactRequests.count {
        case 0: "Next"
        case 1: "Add 1 friend"
        case let n: "Add \(n) friends"
        }
    }

    /// Hands Contacts' requests to `send` once the flow is done and the name has reached the account,
    /// forgetting each the server answered, sent or refused. No answer (no signal, the server down)
    /// keeps the rest for the next save, which every launch makes.
    func sendRequests(_ send: (String) async throws -> Void) async {
        guard finished, !answersPending, !saving else { return }
        for id in requests {
            do { try await send(id) } catch let error where SupabaseHTTP.noAnswer(error) { return } catch {}
            requests.removeAll { $0 == id }
        }
    }

    /// Hands over the finished flow's follows and forgets them, once a signed-up account can send
    /// them; none while onboarding is still going.
    static func takeFollows(_ defaults: UserDefaults = .standard) -> [FollowTarget] {
        guard defaults.bool(forKey: finishedKey) else { return [] }
        let picks = savedFollows(defaults)
        defaults.removeObject(forKey: followsKey)
        return picks
    }

    private static func savedFollows(_ defaults: UserDefaults) -> [FollowTarget] {
        defaults.data(forKey: followsKey).flatMap { try? JSONDecoder().decode([FollowTarget].self, from: $0) } ?? []
    }

    /// A step with nothing to do: the Facebook step once Facebook is linked (or while Meta hasn't approved), the
    /// Facebook friends with none found (friends 09).
    func skips(_ step: OnboardingStep) -> Bool {
        switch step {
        case .facebook: facebookLinked || !facebookOffered || facebookOnAccount()
        case .facebookFriends: facebookFriends.isEmpty
        default: false
        }
    }

    /// The first question after the typed welcome: its Back signs out, as Instagram's does (launch-ready 25), so
    /// nobody goes back to the welcome.
    var firstQuestion: OnboardingStep {
        OnboardingStep.allCases.first { $0 != .welcome && $0 != .greeting && !skips($0) } ?? .name
    }

    /// The dashed steps this person will see, one dash each (a skipped one has none).
    private var dashedSteps: [OnboardingStep] { OnboardingStep.allCases.filter { $0.dashed && !skips($0) } }
    var barTotal: Int { dashedSteps.count }
    /// 1 to `barTotal` from Interests on; 0 before it, where no dashes show.
    var barIndex: Int { dashedSteps.filter { $0.rawValue <= step.rawValue }.count }

    /// The name shown, as typed on "What should we call you?", trimmed and at most 80 letters; nil while it holds
    /// nothing but spaces.
    var displayName: String? { Self.trimmed(name).map { ProfileModel.typedName($0) } }
    /// Apple, Google or Facebook gave a first or a last name.
    private var givenNames: Bool { Self.trimmed(firstName) != nil || Self.trimmed(lastName) != nil }
    /// The first and last name the account saves: Apple's, Google's or Facebook's when given, else the typed name
    /// split as Google's is, its first word and the rest (onboarding 73). Trimmed, and at most the 80 characters the
    /// server keeps (a longer one would refuse the whole save, photo and all).
    var first: String? {
        givenNames ? Self.trimmed(firstName).map { String($0.prefix(80)) } : Self.split(displayName).first
    }
    var last: String? {
        givenNames ? Self.trimmed(lastName).map { String($0.prefix(80)) } : Self.split(displayName).last
    }

    /// A full name's first word, and the rest when there is any.
    private static func split(_ full: String?) -> (first: String?, last: String?) {
        guard let parts = full?.split(separator: " ", maxSplits: 1), let first = parts.first else { return (nil, nil) }
        let rest = parts.count > 1 ? trimmed(String(parts[1])) : nil
        return (String(first.prefix(80)), rest.map { String($0.prefix(80)) })
    }

    /// The question a typed page types: "Hey Avery, pick a color." and "Avery, what's an event you love going to?"
    /// lead with the name's first word.
    func typedQuestion(_ step: OnboardingStep) -> String {
        switch step {
        case .color: TypedScript.colorQuestion(name: displayName)
        case .event: TypedScript.eventQuestion(name: displayName)
        default: step.question
        }
    }

    /// What was typed for the event, trimmed; nil with nothing but spaces.
    var event: String? { Self.trimmed(eventAnswer) }

    /// The screen that is up: Log in or Create account over the Welcome, Under 13 or the business page over Birthday,
    /// else the step.
    var screen: OnboardingScreen {
        if let account { return .account(account) }
        if askingBusiness { return .business }
        return tooYoung ? .tooYoung : .step(step)
    }

    /// The Next pill on `screen`: "Pick 2 more" until Interests has its 3, "Follow 2 more" until Follow 3 has,
    /// Contacts' "Add 2 friends". The account screens' Next reads their boxes in `form`; Follow 3's reads the
    /// places it shows, `suggestions` (nil while the read is out). DEBUG `-onboarding-not-yet` holds it grey,
    /// to show the shake.
    func nextBar(form: AccountForm, suggestions: [FollowSuggestion]?) -> OnboardingNext {
        var bar = switch screen {
        case .account(let way):
            OnboardingNext(title: way == .logIn && form.hasPhone ? "Next" : way.button,
                           allowed: form.canSubmit(way), action: .submit)
        case .tooYoung:
            OnboardingNext(title: "Close", allowed: true, action: .close)
        case .business:
            OnboardingNext(title: "Yes", allowed: true, action: .business)
        case .step(let step):
            stepNext(step, suggestions: suggestions)
        }
        #if DEBUG
        if LaunchFlags.has(.onboardingNotYet) { bar.allowed = false }
        #endif
        return bar
    }

    /// A step's Next. The name page waits for a name; color, the event and gender say Skip till answered; the photo
    /// step's Next waits for a photo, Skip going on without one (onboarding 55); Birthday for the wheel to turn;
    /// Interests for 3 circles, Follow 3 for 3 follows. Schools says Skip till a school or one of its activities is
    /// followed (onboarding 61).
    private func stepNext(_ step: OnboardingStep, suggestions: [FollowSuggestion]?) -> OnboardingNext {
        switch step {
        case .welcome, .greeting: return OnboardingNext(title: "Next", allowed: true)
        case .facebook: return OnboardingNext(title: "Continue with Facebook", allowed: true, action: .linkFacebook)
        case .facebookFriends: return OnboardingNext(title: "Next", allowed: true)
        case .name: return OnboardingNext(title: "Next", allowed: displayName != nil)
        case .color: return OnboardingNext(title: color == nil ? "Skip" : "Next", allowed: true)
        case .event: return OnboardingNext(title: event == nil ? "Skip" : "Next", allowed: true)
        case .gender: return OnboardingNext(title: gender == nil ? "Skip" : "Next", allowed: true)
        case .photo: return OnboardingNext(title: "Next", allowed: photo != nil)
        case .birthday: return OnboardingNext(title: "Next", allowed: birthday != nil)
        case .interests:
            return OnboardingNext(title: picksLeft > 0 ? "Pick \(picksLeft) more" : "Next", allowed: picksLeft == 0,
                                  count: picksLeft, action: .burst)
        case .follow:
            let follows = followsNeeded(suggestions)
            return OnboardingNext(title: follows > 0 ? "Follow \(follows) more" : "Next", allowed: follows == 0, count: follows)
        case .schools:
            let schools = Set((suggestions ?? []).filter(\.schoolLike).map(\.target))
            let any = follows.contains { $0.type == .activity || schools.contains($0) }
            return OnboardingNext(title: any ? "Next" : "Skip", allowed: true)
        case .friends: return OnboardingNext(title: "Next", allowed: true, action: .askContacts)
        case .contacts: return OnboardingNext(title: contactsButton, allowed: true, count: contactRequests.count)
        case .alerts: return OnboardingNext(title: "Next", allowed: true, action: .askAlerts)
        }
    }

    /// Circles still to pick on Interests (onboarding 48).
    private var picksLeft: Int { max(0, 3 - Interests.circlesPicked(interests)) }

    /// Follows still to make on Follow 3; none while the read is out, when it failed or when it found
    /// fewer than 3, so a neighbour on a weak signal is never stuck there (SPEC: never block on the network).
    private func followsNeeded(_ suggestions: [FollowSuggestion]?) -> Int {
        // A school followed on the step after doesn't count here (onboarding 61).
        guard let places = suggestions?.filter({ !$0.schoolLike }), places.count >= 3 else { return 0 }
        return max(0, 3 - FollowSuggestions.followed(places, follows))
    }

    private static func trimmed(_ text: String) -> String? {
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return words.isEmpty ? nil : words
    }

    /// Hands the name, bio and photo to `write` (the account's `town_profiles` row, with `first` and `last`) when
    /// any changed since it last succeeded. A failure, or no account yet, keeps them waiting on the phone for the
    /// next try.
    func saveAnswers(_ write: (_ name: String?, _ bio: String?, _ photo: Data?) async throws -> Void) async {
        let bio = Self.trimmed(bio)
        guard answersPending, !saving, displayName != nil || first != nil || last != nil || bio != nil || photo != nil
        else { return }
        saving = true
        defer { saving = false }
        do { try await write(displayName, bio, photo) } catch { return }
        answersPending = false
        defaults.set(false, forKey: Self.pendingKey)
    }

    func next(now: Date = .now) {
        if step == .birthday, let birthday, OnboardingAge.years(from: birthday, to: now) < 13 {
            forward = true
            tooYoung = true
            return
        }
        // 18 and up are asked once whether they run a business or an organization, on a page of its own (Jesse,
        // 2026-12-06: "on signup a pop up question asks if you would like to setup a organizer or buisness account";
        // 2026-12-07: "18 and up get asked if your under you can create in the app"). An Owner is still 13 or
        // older: 13 to 17 claim a page from the app (BP app launch-ready 27).
        if step == .birthday, !businessAnswered, let birthday, OnboardingAge.years(from: birthday, to: now) >= 18 {
            forward = true
            askingBusiness = true
            return
        }
        guard let after = OnboardingStep.allCases.first(where: { $0.rawValue > step.rawValue && !skips($0) }),
              after != .alerts else { return toDone() }
        move(to: after, forward: true)
    }

    /// Back a step. On the first question it is the flow's sign-out instead (launch-ready 25): the account stays, and
    /// Log in brings it back here. The ask goes back where it came from (BP app backlog 65): Contacts, Find your
    /// friends, or the business page a yes left.
    func back() {
        if step == .alerts, let from = beforeAlerts {
            beforeAlerts = nil
            if let before = from.step { return move(to: before, forward: false) }
            defaults.removeObject(forKey: Self.setupKey)
            businessAnswered = false
            askingBusiness = true
            return move(to: .birthday, forward: false)
        }
        guard step != firstQuestion,
              let before = OnboardingStep.allCases.last(where: { $0.rawValue < step.rawValue && !skips($0) }) else { return }
        move(to: before, forward: false)
    }

    /// Back from "Come back when you're 13" to the wheel.
    func notTooYoung() {
        forward = false
        tooYoung = false
    }

    /// Back from the business page to the wheel, unanswered: Next asks again.
    func notBusiness() {
        forward = false
        askingBusiness = false
    }

    /// The Welcome's Log in or Create account, or back to the Welcome (nil).
    func open(_ way: OnboardingAccount?) {
        account = way
        forward = way != nil
    }

    /// Back from Log in or Create account to the Welcome, or a step back through Forgot password; `way` where the
    /// screen knows better (a new account's code, back where it came from).
    func accountBack(to way: OnboardingAccount? = nil) {
        account = way ?? account?.back
        forward = false
    }

    /// "No account found"'s Create account: on to the first question with the account just made.
    func createAnyway() {
        guard let asked = noAccount else { return }
        noAccount = nil
        loggedIn(onboarded: false, name: asked.name)
    }

    /// "No account found"'s Log in another way, once the empty account is gone: Log in stays.
    func noAccountClosed() { noAccount = nil }

    /// The account is made: on to the first question.
    func created() {
        account = nil
        next()
    }

    /// Logged in: an account that finished onboarding (on any phone) goes straight in, any other
    /// picks up at the typed welcome, its empty name line filled with Google's `name` (onboarding 39, 73): its first
    /// word saved as the first name, the rest as the last. On Log in, Apple or Google (`way`, given only for an account with no
    /// profile row) asks first ("No account found", onboarding 68): Log in promised an old account, and GoTrue just
    /// made a new one.
    func loggedIn(onboarded: Bool, name google: String? = nil, way: SignInWay? = nil) {
        if !onboarded, account == .logIn, let way, way != .facebook {
            noAccount = NoAccount(way: way, name: google)
            return
        }
        account = nil
        if !onboarded, !givenNames, let google, let words = Self.trimmed(google) {
            let parts = Self.split(words)
            firstName = parts.first ?? ""
            lastName = parts.last ?? ""
            if displayName == nil { name = words }
        }
        if onboarded { markFinished() } else { next() }
    }

    /// Back to a clean Welcome: Close on "Come back when you're 13", and whenever the phone has no
    /// account (signed out, or the server turned its token down), so the next account starts from
    /// the beginning. Every answer is dropped, then every `onboarding.` key the device kept, and the
    /// tabs' last look, so the next account isn't taken for an install from before onboarding.
    /// The business page's answer. Yes: the account goes in and the business setup opens there, finding its Place or
    /// Organizer page, so the questions that tailor a neighbour's feeds are skipped. No thanks: on as a
    /// neighbour, as before.
    func answerBusiness(_ yes: Bool, now: Date = .now) {
        guard askingBusiness else { return }
        askingBusiness = false
        businessAnswered = true
        guard yes else { return next(now: now) }
        defaults.set(true, forKey: Self.setupKey)
        toDone(from: .business)
    }

    /// The business setup's turn, once: true when a sign-up just said yes (`OwnerModel.openSetupIfAsked`).
    static func takeSetup(_ defaults: UserDefaults = .standard) -> Bool {
        guard defaults.bool(forKey: setupKey) else { return false }
        defaults.removeObject(forKey: setupKey)
        return true
    }

    func reset() {
        firstName = ""
        lastName = ""
        name = ""
        bio = ""
        photo = nil
        birthday = nil
        gender = nil
        color = nil
        eventAnswer = ""
        facebookLinked = false
        facebookFriends = []
        follows = []
        requests = []
        interests = []
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("onboarding.") {
            defaults.removeObject(forKey: key)
        }
        defaults.removeObject(forKey: HelloDrop.lastSeenKey)
        answersPending = false
        tooYoung = false
        noAccount = nil
        askingBusiness = false
        businessAnswered = false
        // Log in stays up: someone on it is there to log in, as after backing out of a new password. So does Enter the
        // code: someone there is waiting for an email (the launch with no account resets).
        if account != .logIn && account?.takesCode != true { account = nil }
        welcoming = false
        welcomeOwed = false
        finished = false
        finishedHere = false
        arrivedBefore = false
        forward = false
        step = .welcome
    }

    /// "Not now" on Find your friends skips Contacts too (SPEC step 9), and sends nobody ticked there
    /// before going back.
    func skipFriends() {
        // The Facebook friends picked a step before still go.
        let facebook = Set(facebookFriends.map(\.id))
        requests.removeAll { !facebook.contains($0) }
        toDone()
    }

    /// Facebook linked (signed in with it, or on its step): what it gave fills every step still empty, the name, the
    /// photo, the birthday and gender; each stays on screen to change or go on (Jesse, friends 09).
    /// Interests are always asked.
    func fill(from facebook: FacebookProfile, photo picture: Data?) {
        facebookLinked = true
        if Self.trimmed(firstName) == nil, let name = facebook.first { firstName = name }
        if Self.trimmed(lastName) == nil, let name = facebook.last { lastName = name }
        if displayName == nil { name = [firstName, lastName].compactMap { Self.trimmed($0) }.joined(separator: " ") }
        if photo == nil, let picture { photo = picture }
        if birthday == nil, let day = facebook.birthday { birthday = day }
        if gender == nil, let sex = facebook.gender { gender = sex }
    }

    /// Apple's contacts prompt answered on Find your friends: allowed goes on to Contacts, refused ends
    /// the flow as Not now does, with no nag. Only from Find your friends: a second tap's answer lands
    /// too, and would otherwise skip Contacts.
    func answeredContacts(allowed: Bool) {
        guard step == .friends else { return }
        allowed ? next() : skipFriends()
    }

    /// Every way to Done (Contacts' Next, Not now, contacts refused, a business's yes) passes the ask first, once,
    /// while this phone hasn't answered Apple (BP app notifications 05: most neighbours skip Contacts).
    private func toDone(from: OnboardingScreen? = nil) {
        guard !alertsAnswered else { return finish() }
        beforeAlerts = from ?? .step(step)
        move(to: .alerts, forward: true)
    }

    /// Where the ask came from, for its Back; not kept, so after a relaunch Back goes to Contacts.
    private var beforeAlerts: OnboardingScreen?

    /// Not now on the ask: Done with Apple's question unasked. The app asks at the first moment alerts help
    /// (`PushAsk`, notifications 05; BP app backlog 65).
    func skipAlerts() {
        guard step == .alerts, !finishedHere else { return }
        finish()
    }

    /// Apple's alerts question answered on the ask, either way: Done. Only once, and only from the ask: a second
    /// tap's answer lands too.
    func answeredAlerts() {
        guard step == .alerts, !finishedHere else { return }
        alertsAnswered = true
        finish()
    }

    func finish() {
        finishedHere = true
        // A business's yes: the setup opens first, and its close plays the welcome (`setupClosed`).
        welcomeOwed = defaults.bool(forKey: Self.setupKey)
        welcoming = !welcomeOwed
        markFinished()
    }

    /// The business setup closed, a page found, sent or not: the welcome it held back drops now.
    func setupClosed() {
        guard welcomeOwed else { return }
        welcomeOwed = false
        welcoming = true
    }

    /// The server's `onboarded_at` says this account finished on another install. Taken only
    /// on the Welcome, so a slow read can't pull someone out halfway through.
    func serverSaysFinished() {
        // Forgot password's code signs the phone in before the new password is made: that screen
        // stays up, and its Log in goes in (`loggedIn`).
        guard step == .welcome, account?.resets != true else { return }
        markFinished()
    }

    private func markFinished() {
        finished = true
        defaults.set(true, forKey: Self.finishedKey)
    }

    private func keep(_ value: Any?, _ key: String) {
        defaults.set(value, forKey: key)
        answersPending = true
        defaults.set(true, forKey: Self.pendingKey)
    }

    private func move(to new: OnboardingStep, forward: Bool) {
        self.forward = forward
        step = new
        defaults.set("\(new)", forKey: Self.stepKey)
    }
}

/// Shut while a step slides in: Next, Skip and Not now take no tap till the slide ends, so a fast double tap answers
/// one step only. Next sits in one spot from step to step, and its second tap pressed the next step's button before
/// that step was seen: Apple's contacts or alerts question with no reason shown, or Schools skipped (BP app break-it
/// 17). A time, not a flag, so nothing can leave it shut.
struct SlideLock {
    private(set) var opens = Date.distantPast

    mutating func shut(for seconds: TimeInterval, from now: Date = .now) { opens = now.addingTimeInterval(seconds) }

    func open(at now: Date = .now) -> Bool { now >= opens }
}

struct OnboardingFlow: View {
    let store: OnboardingStore

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Your profile, read once Log in lands: its onboarded stamp says where the account goes.
    @Environment(ProfileModel.self) private var profile
    /// Log in's and Create account's boxes, kept while you go back to the Welcome and in again.
    @State private var form = AccountForm()
    /// Phone or its texted code is up, over the Welcome or Log in (onboarding 17). Never saved: a relaunch opens on
    /// the Welcome.
    @State private var phone: PhoneForm?
    /// Apple's web sign-in sheet, for Google's page (onboarding 39).
    @Environment(\.webAuthenticationSession) private var webSignIn
    /// Apple's Sign in with Apple sheet (onboarding 25).
    @Environment(\.authorizationController) private var authorization
    @AccessibilityFocusState private var questionFocused: Bool
    /// A typed page's line has the keyboard. Every move drops it first, so the keyboard slides down and the
    /// pill rides it, rather than the keyboard vanishing under the step change.
    @FocusState private var naming: NameBox?
    /// The typed page whose words have typed: its answer shows, and Next, the keyboard or the wheel come in
    /// (onboarding 73). The screen, not a flag, so a move to the next page starts it unanswered with no frame between.
    @State private var typedFor: OnboardingScreen?
    private var typedOver: Bool { typedFor == screen }
    /// The keyboard's top edge on screen, nil while it is down. The Next pill sits 12 pt over it, measured, not
    /// carried by the keyboard's safe area: on iOS 27 that left the pill under the keyboard (onboarding-fixes 09).
    @State private var keyboardTop: CGFloat?
    /// Where the Next pill's bottom edge sits on screen with no keyboard: the home indicator's safe area.
    @State private var barFloor: CGFloat = 0
    private var keyboardUp: Bool { keyboardTop != nil }
    /// Enter the code's block height, from the title to Send code again's letters (onboarding-fixes 10). Its own size,
    /// not a reading on screen: the splash scales the whole screen as it hands over, which skews those.
    @State private var codeBlock: CGFloat?
    @State private var screenHeight: CGFloat = 874
    @State private var screenWidth: CGFloat = 402
    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorScheme) private var colorScheme
    /// Schools' tiles and Follow 3's Places, schools and pages: nil while reading, empty if it failed.
    @State private var suggestions: [FollowSuggestion]?
    /// Next on Interests: its circles burst, then the step moves on (onboarding 48).
    @State private var bursting = false
    /// Shut by every move between steps, for its slide (`go`).
    @State private var sliding = SlideLock()
    /// Bumped by the Photo step's Add photo; the circle asks library or camera (onboarding 71).
    @State private var askPhoto = 0
    /// This launch's last Apple sign-in code, so deleting an account it just made takes BlockParty off Apple's list.
    @State private var appleCode: Data?
    /// "No account found"'s Log in another way is deleting the empty account; `noAccountLine` when it couldn't.
    @State private var deletingEmpty = false
    @State private var noAccountLine: String?
    /// Under 13's Close is deleting the account made before Birthday. When it couldn't: `closeFailed` shows Settings'
    /// line under Close, and each of `closeFailures` shakes it.
    @State private var closing = false
    @State private var closeFailed = false
    @State private var closeFailures = 0
    /// What "You already have an account" does once it has closed: Apple's and Google's sheets wait for it to go.
    @State private var afterTaken: (() -> Void)?
    /// Contacts' check, held here so back to Find your friends and on again spends no second one of
    /// the day's five. A quiet account can't ask (`match_contacts` wants a real one): it finds nobody.
    @State private var contacts = ContactsMatch { emails, phones in
        guard Supabase.app.mode.samples || AuthStore.shared.hasAccount else { return [] }
        return try await CommunityAPI(.app).matchContacts(emails: emails, phones: phones)
    }

    #if DEBUG
    /// `-town-samples`' answer to `match_contacts` (`SampleAnswers`): the sample neighbours you could add, found as
    /// the phone's first contacts, so Contacts shows people on Block Party with no account.
    /// `-onboarding-first-here` finds nobody, as a town's first neighbours would.
    static func sampleMatches(_ phones: [String]) -> [(code: String, neighbor: Neighbor)] {
        guard !LaunchFlags.has(.onboardingFirstHere) else { return [] }
        var seen = Set<String>()
        let people = (Neighbor.samples + Neighbor.sampleSuggestions)
            .filter { $0.relation == .stranger && seen.insert($0.displayName).inserted }
        return zip(phones, people.prefix(3)).map { (code: $0, neighbor: $1) }
    }

    /// `-town-samples` answers Contacts' check, so its answer counts as a real one (`firstHere`).
    static var samplesCheck: Bool { Supabase.app.mode.samples }
    #else
    static let samplesCheck = false
    #endif

    /// The Next pill's lift over the birthday wheel, above the home indicator's 34: 12 pt over the
    /// wheel's top, as over a keyboard (mock v8).
    private static let overWheel: CGFloat = OnboardingBirthdayWheel.height + 12 - 34
    /// What a scrolling step keeps clear: the pill and its slot, or the pill over the keyboard, and 16.
    private static let slotClear: CGFloat = OnboardingNextBar.height + 6 + 44 + 16
    private static let keyboardClear: CGFloat = 12 + OnboardingNextBar.height + 16

    /// The keyboard's top from its end frame, nil when it ends off the screen's bottom (going down, or undocked).
    static func keyboardTop(_ end: CGRect, screenHeight: CGFloat) -> CGFloat? {
        guard !end.isNull, end.height > 0, end.minY < screenHeight - 1 else { return nil }
        return end.minY
    }

    /// The pill's lift from its floor: 12 pt over the keyboard's top, or none while it is down.
    static func keyboardLift(top: CGFloat?, floor: CGFloat) -> CGFloat? {
        guard let top else { return nil }
        return max(floor - top, 0) + 12
    }

    /// Enter the code's block: from the title to Send code again's words, in the middle of the room between the
    /// BlockParty. name's letters and `floor`, the number pad's top; never closer to the name than today's 18
    /// (onboarding-fixes 10). The name is 37 pt tall in its 52 pt row.
    static func codeGap(top: CGFloat, block: CGFloat, floor: CGFloat) -> CGFloat {
        let letters = top + (OnboardingHeadingRow.height + 180 / BlockPartyWordmark.aspect) / 2
        let blockTop = (letters + floor - block) / 2
        return max(18, blockTop - top - OnboardingHeadingRow.height)
    }

    /// How far Enter the code's block draws below where it is laid out, 18 pt under the name.
    private var codeDrop: CGFloat { codeGap - 18 }

    /// Send code again's letters end 9 pt above its row's foot (`AccountFields.link`), measured on BP Build.
    private static let linkFoot: CGFloat = 9

    private var codeGap: CGFloat {
        guard store.account?.takesCode == true, let codeBlock else { return 18 }
        return Self.codeGap(top: headingTop, block: codeBlock,
                            floor: keyboardTop ?? screenHeight - (short ? 0 : 34))
    }

    private var bottomClear: CGFloat {
        // Enter the code's block sits over the number pad by itself, with Next in it.
        if store.account?.takesCode == true { return 0 }
        return keyboardUp ? Self.keyboardClear : Self.slotClear
    }

    /// The scheme the phone, or the app's own setting, asks for: what `colorScheme` was before Interests' white clock.
    private var ownScheme: ColorScheme {
        AppearanceStore.shared.choice.colorScheme ?? AppearanceStore.shared.phoneScheme
    }

    /// Out-quint over 0.34 s, the mock's question slide.
    private static let slideTime = 0.34
    private static let slide: Animation = Motion.outQuint(slideTime)

    var body: some View {
        // The question frame sits under the Welcome the whole time, so the Welcome fades off
        // the chrome rather than off a blank screen, and only the question slides in.
        ZStack {
            questions
                // Dark words on the account screens' and the Photo step's white, whatever the phone is set to; the
                // typed pages' keyboard and wheel dark on their black. The white clock's dark request on Interests
                // stays out of the words: they keep the phone's own scheme.
                .environment(\.colorScheme, screen.white ? .light : screen.typed ? .dark
                             : screen == .step(.interests) ? ownScheme : colorScheme)
                .accessibilityHidden(screen == .step(.welcome) || phone != nil)
            if screen == .step(.welcome) {
                OnboardingWelcome(form: form, apple: { signIn(.apple) }, google: { signIn(.google) },
                                  facebook: { signIn(.facebook) },
                                  start: go { [store] in
                                      if PhoneSignIn.isOn { phone = .signIn() } else { store.open(.create) }
                                  },
                                  logIn: go { [store] in store.open(.logIn) })
                    .accessibilityHidden(phone != nil)
                    .zIndex(1)
                    .transition(.opacity)
            }
            if let phone {
                PhoneSignInScreen(form: phone, close: go { [store] in
                    self.phone = nil
                    store.open(nil)
                }, done: { await loggedIn() })
                    .zIndex(2)
                    .transition(.opacity)
            }
        }
        // The whole screen's height, keyboard or not, for the iPhone SE's Birthday (onboarding 47).
        .onGeometryChange(for: CGFloat.self) { $0.size.height + $0.safeAreaInsets.top + $0.safeAreaInsets.bottom } action: {
            screenHeight = $0
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { screenWidth = $0 }
        .onChange(of: store.account, initial: true) { form.forgetSignInLine() }
        .onChange(of: store.tooYoung) { closeFailed = false }
        // A code sent: kept for its hour, so a relaunch comes back to it; any other screen forgets it.
        .onChange(of: store.account) { _, way in keepPendingCode(way) }
        .onChange(of: form.resendWait.sentAt) { _, sent in if sent != nil { keepPendingCode(store.account) } }
        // Back on Enter the code after a relaunch: its email, and Create account's password for after the code.
        .onAppear {
            guard let kept = PendingCode.load(), store.account == kept.way, form.mail.isEmpty else { return }
            form.resume(kept, password: PendingCode.password())
        }
        .sheet(item: Binding(get: { store.noAccount }, set: { if $0 == nil { store.noAccountClosed() } })) { asked in
            NoAccountSheet(way: asked.way, deleting: deletingEmpty, line: noAccountLine,
                           create: go { [store] in
                               noAccountLine = nil
                               store.createAnyway()
                           },
                           another: { Task { await deleteEmptyAccount() } })
        }
        // Create account's email already has an account (onboarding 69). Each way in turns the screen into Log in first,
        // so Apple or Google with no account here gets "No account found", not a new account. Only over Create account:
        // a slow answer that lands after Back stays shut, and coming back to Create account starts clean.
        .sheet(isPresented: Binding(get: { form.taken && store.account == .create }, set: { form.taken = $0 }),
               onDismiss: { afterTaken?(); afterTaken = nil }) {
            TakenEmailSheet(password: closeTaken(to: .logIn) { submitAccount() },
                            apple: closeTaken(to: .logIn) { signIn(.apple) },
                            google: closeTaken(to: .logIn) { signIn(.google) },
                            facebook: closeTaken(to: .logIn) { signIn(.facebook) },
                            forgot: closeTaken(to: .forgot) {})
        }
        .onChange(of: store.account) { _, way in if way == .create { form.taken = false } }
        // A dark clock on the white, whatever the phone is set to, as on Phone (the Photo step's too).
        .onChange(of: screen.white, initial: true) { _, white in
            AppearanceStore.shared.holdClock("account", white)
        }
        .onDisappear { AppearanceStore.shared.holdClock("account", false) }
        // A white clock over Interests' blue day sky (onboarding 67), which iOS inked black, and over the typed
        // pages' black (onboarding 73).
        .onChange(of: screen == .step(.interests) || screen.typed, initial: true) { _, dark in
            AppearanceStore.shared.holdWhiteClock(dark)
        }
        .onDisappear { AppearanceStore.shared.holdWhiteClock(false) }
        #if DEBUG
        .onAppear {
            guard let way = LaunchFlags.value(.onboardingAccount).flatMap(OnboardingAccount.init(rawValue:)) else { return }
            form.email = "sam.rivera@example.com"
            if LaunchFlags.has(.signUpTaken) { form.password = "joetown!" }
            store.open(way)
        }
        #endif
        // One read for Schools and for Follow 3, while the earlier steps are up.
        .task { await readSuggestions() }
        // The business question's logos, read while the steps before it are up (business-accounts 29).
        .task { _ = await QuestionLogoRows.readAhead().value }
        .task { await readAlertsAnswered() }
        // Reached Follow 3 or Schools with nothing read (no signal back then): read again.
        .onChange(of: store.step) { _, step in
            if step == .follow || step == .schools { readAgain() }
            bursting = false
        }
        // A pick lifts places into the first rows.
        .onChange(of: store.interests) { readAhead() }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
            let end = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect) ?? .null
            // A typed page's pill arrives with its keyboard, so its first spot is the one over the keyboard: moved
            // there with the keyboard's rise, it came up from behind the keys (onboarding 73).
            withAnimation(screen.typed && keyboardTop == nil ? nil : Motion.sheet) {
                keyboardTop = Self.keyboardTop(end, screenHeight: screenHeight)
            }
        }
    }

    private func readSuggestions() async {
        let events = try? await CommunityAPI(.app).upcomingTags()
        suggestions = (try? await FollowSuggestions.load(events: events ?? [])) ?? []
        readAhead()
    }

    private func readAhead() {
        FollowSuggestions.readAhead(suggestions ?? [], picked: store.interests, under18: store.under18,
                                    width: screenWidth, scale: displayScale)
    }

    /// Nothing read (no signal back then): read again.
    private func readAgain() {
        guard suggestions?.isEmpty == true else { return }
        suggestions = nil
        Task { await readSuggestions() }
    }

    /// A follow on Follow 3 or Schools. One under the college picks its interests (Campus life).
    private func toggleFollow(_ target: FollowTarget) {
        store.toggleFollow(target, with: suggestions?.first { $0.target == target }?.twin)
        let college = FollowSuggestions.collegeTargets(in: suggestions ?? [])
        guard college.contains(target), store.follows.contains(target) else { return }
        store.interests = Interests.withCollege(store.interests)
    }

    /// Every question step: the backdrop, the fixed top row and Next bar, and the one part
    /// that moves, the question.
    private var questions: some View {
        ZStack(alignment: .top) {
            // The step's colour glides to the next one's (mock v2); Reduce Motion changes it at once.
            OnboardingBackdrop(tint: screen.tint, deep: screen.deep, night: screen.night, white: screen.white,
                               typed: screen.typed, typedTint: OnboardingColor.tint(store.color))
                .animation(reduceMotion ? nil : BigArt.glide, value: screen.tint)
                .animation(reduceMotion ? nil : BigArt.glide, value: screen.deep)
                .animation(reduceMotion ? nil : BigArt.glide, value: screen.night)
                .animation(reduceMotion ? nil : BigArt.glide, value: screen.white)
                .animation(reduceMotion ? nil : BigArt.glide, value: screen.typed)
                // A pick turns the fade to its color over the mock's 0.4 s.
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.4), value: store.color)

            if screen != .step(.welcome) {
                question
                    .id(screen)
                    .transition(questionTransition)
                    // A page on its way out drops to the back of a ZStack, behind the backdrop, and is gone at once;
                    // a typed page keeps its place over it, so its fade shows.
                    .zIndex(screen.typed ? 1 : 0)
            }

            HStack(spacing: 4) {
                OnboardingBackChevron(color: screen.deep || screen.typed ? .white : Hue.ink, action: go { [store] in
                    // The code signed the phone in for its new password, and the first question's account is made
                    // (Instagram's back, launch-ready 25): back out of either is a sign-out, the account kept for
                    // Log in. The Welcome comes at once, before the sign-out lands (`RootView` resets again then).
                    if store.account == .newPassword || store.screen == .step(store.firstQuestion) { Task { await AuthStore.shared.signOut() } }
                    if store.screen == .step(store.firstQuestion) { store.reset() } else if store.account != nil { store.accountBack(to: store.account == .confirm ? form.codeFor : nil) } else if store.tooYoung { store.notTooYoung() } else if store.askingBusiness { store.notBusiness() } else { store.back() }
                })
                    // Not while Log in or Create account waits on the server: its answer moves on.
                    .disabled(form.busy || form.signingIn || closing)
                    // On the first question it signs out, so VoiceOver says so.
                    .accessibilityLabel(screen == .step(store.firstQuestion) ? "Log out" : "Back")
                    // None on the typed welcome: nothing is behind it but the account just made.
                    .opacity(screen == .step(.greeting) ? 0 : 1)
                    .allowsHitTesting(screen != .step(.greeting))
                    .accessibilityHidden(screen == .step(.greeting))
                OnboardingProgressBar(index: store.barIndex, total: store.barTotal, deep: screen.deep)
                    .opacity(screen.dashes ? 1 : 0)
                    .accessibilityHidden(!screen.dashes)
            }
            // Mock v8's top row: 44 pt tall from 54 pt down, the chevron at 6, the line 20 from the right. On the
            // Photo step it comes down level with Skip, the Reference's spot (onboarding 57).
            .frame(height: 44)
            .padding(.leading, 6)
            .padding(.trailing, FollowGridMetric.gutter)
            .padding(.top, screen.profilePart ? ProfilePicStep.rowTop : 54)
            .ignoresSafeArea(.container)
            // Over a typed page, which takes a tap anywhere.
            .zIndex(2)

            if store.step == .follow || store.step == .schools { foot(night: true).transition(.opacity) }
            if store.step == .contacts { foot(night: false).transition(.opacity) }

            // The Photo step's Skip pill, top right (onboarding 57): on without a photo.
            if screen == .step(.photo) {
                OnboardingSkipPill(action: once(go { [store] in store.next() }))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, ProfilePicStep.nextSide)
                    .padding(.top, ProfilePicStep.rowTop)
                    .ignoresSafeArea(.container)
                    .transition(.opacity)
            }
        }
        .overlay(alignment: .bottom) {
            // On the screen's bottom edge, the home indicator inside its panel: the pill's 12 pt is over the panel.
            VStack(spacing: 0) {
                if wheelUp {
                    OnboardingBirthdayWheel(date: birthday, now: .now, canvas: Hue.surface, homeBar: short ? 0 : 34)
                        .transition(.move(edge: .bottom))
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
            .ignoresSafeArea(.container, edges: .bottom)
        }
        // The wheel comes as a keyboard does, once the question has typed.
        .animation(reduceMotion ? .easeOut(duration: 0.2) : Self.slide, value: wheelUp)
        // The account screens' Next sits under their boxes, as Instagram's (launch-ready 30).
        .overlay(alignment: .bottom) {
            if store.account == nil {
                bottom
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .background(alignment: .bottom) {
                        Color.clear.frame(height: 0)
                            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { barFloor = $0 }
                    }
                    // Placed from the keyboard's measured top, not its safe area (onboarding-fixes 09).
                    .ignoresSafeArea(.keyboard)
            }
        }
    }

    /// The wheel's date: Jan 1, 2000 until it turns; nothing is picked till then (BP app backlog 65).
    private var birthday: Binding<Date> {
        Binding(get: { [store] in store.birthday ?? OnboardingAge.wheelStart }, set: { [store] in store.birthday = $0 })
    }

    /// The Birthday page's wheel is up: once its question has typed.
    private var wheelUp: Bool { screen == .step(.birthday) && typedOver }

    /// A typed page leaves whole over 0.25 s and the next one is simply there, its words still to type (onboarding 73,
    /// the Reference's page change); the tap steps slide their question in 36 pt.
    private var questionTransition: AnyTransition {
        if reduceMotion { return .opacity }
        if screen.typed {
            return .asymmetric(insertion: .identity,
                               removal: .opacity.animation(.linear(duration: TypedScript.leave)))
        }
        return .asymmetric(insertion: .offset(x: store.forward ? 36 : -36).combined(with: .opacity),
                           removal: .opacity.animation(.easeOut(duration: 0.12)))
    }

    /// The screen that is up: the store says which, and what it wears.
    private var screen: OnboardingScreen { store.screen }

    /// A phone under 700 pt tall (the iPhone SE): no home bar, and the typed words start higher.
    private var short: Bool { screenHeight < BigArt.shortScreen }

    /// Where a scrolling step meets the top row: what's behind it there fading out over 16 pt.
    private var scrollEdge: some View {
        OnboardingScrollEdge(color: store.account != nil ? Hue.bigArtFriends : screen.tint ?? Hue.onboardingCanvas,
                             top: scrollTop)
    }

    /// Where a scrolling step starts, and its heading's spot: Log in's title sits where the icon circle would, so
    /// both are higher there (onboarding 39).
    private var scrollTop: CGFloat { store.account == .logIn ? LogInMetric.scrollTop : FollowGridMetric.scrollTop }
    private var headingTop: CGFloat {
        if store.account == .logIn { return LogInMetric.titleTop }
        return screen.tint == nil ? FollowGridMetric.headingTop : BigArt.top
    }

    /// Over a list that scrolls under the Next bar, the backdrop comes back over the bottom
    /// 190 pt, clear at the top and solid from 38% down (the mock's foot). Follow 3's is Spotify's slower
    /// fade, clear 236 pt up and solid 80 pt up (onboarding 50).
    private func foot(night: Bool) -> some View {
        OnboardingBackdrop(night: night)
            .mask {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    LinearGradient(stops: [.init(color: .clear, location: 0),
                                           .init(color: .black, location: night ? 156 / 236 : 0.38)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: night ? 236 : 190)
                        // Solid on down behind a keyboard, whose glass would show the circles.
                        .overlay(alignment: .bottom) { Color.black.frame(height: 400).offset(y: 400) }
                }
                // Follow 3's rises with the keyboard, as its search types over the grid.
                .ignoresSafeArea(night ? .container : .all)
            }
            .allowsHitTesting(false)
    }

    private var question: some View {
        Group {
            switch screen {
            case .tooYoung:
                OnboardingTooYoung(focused: $questionFocused)
            case .business:
                BusinessAsk(focused: $questionFocused)
            case .step(let step) where step.typed:
                // The typed pages: the welcome, then five questions (onboarding 73).
                typedPage(step)
            case .step(.photo):
                OnboardingPhotoStep(store: store, headingFocused: $questionFocused, ask: askPhoto)
            case .step(.follow):
                // Follow 3's question scrolls away with its grid (onboarding 26); Spotify's look (50).
                OnboardingFollowGrid(suggestions: suggestions, interests: store.interests,
                                     under18: store.under18, follows: store.follows,
                                     focused: $questionFocused, toggle: { toggleFollow($0) })
            case .step(.schools):
                // The Town's schools in Follow 3's circles; one opens its activities to star (onboarding 61).
                OnboardingSchoolsGrid(suggestions: suggestions, follows: store.follows,
                                      focused: $questionFocused, toggle: { toggleFollow($0) })
            case .step(.interests):
                // 12 photo circles on the deep backdrop (onboarding 48, 61; friends 10).
                InterestCircles(picked: Binding(get: { store.interests }, set: { store.interests = $0 }),
                                bursting: bursting,
                                done: go { [store] in if store.step == .interests { store.next() } },
                                bottomClear: bottomClear,
                                focused: $questionFocused)
            case .step(.facebook):
                // Friends' faces with Facebook's badge over the ask (friends 09, mock v1); Next links Facebook.
                OnboardingFacebookAsk(focused: $questionFocused)
            case .step(.facebookFriends):
                OnboardingFacebookFriends(friends: store.facebookFriends, requests: store.requests,
                                          toggle: { [store] in store.toggleRequest($0) }) { heading }
                    .padding(.top, FollowGridMetric.scrollTop)
                    .ignoresSafeArea(.container)
            case .step(.friends):
                // Jesse's market drawing over the ask (onboarding 51), no icon circle.
                OnboardingFriendsAsk(focused: $questionFocused)
            case .step(.alerts):
                // The yellow bell and the ask, where Instagram's sign-up puts them (notifications 05).
                OnboardingAlertsAsk(focused: $questionFocused)
            case .step(.contacts):
                // Contacts' question scrolls away with its search and rows, as Interests' does (onboarding 37).
                OnboardingContactsList(model: contacts, requests: store.requests,
                                       toggle: { [store] in store.toggleRequest($0) }) {
                    VStack(alignment: .leading, spacing: 0) {
                        heading
                        // Only while there's someone to pick: nobody here leaves the Invite list alone.
                        if peopleHere { OnboardingSubline("Pick who to add. They get a friend request.") }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                // No fade at the top, as Follow 3: its search pins there (mock v8 `.pin`).
                .padding(.top, FollowGridMetric.scrollTop)
                .ignoresSafeArea(.container)
            default:
                // A step that reaches past the Next pill on a small phone or at a large text size (the
                // Birthday's gender row, onboarding 31; any step at the largest sizes, 34) scrolls clear
                // of it; where it fits it holds still.
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        heading
                        if store.account?.takesCode != true { answer }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // Enter the code measures its block as laid out, 18 pt under the name; the drop is drawn, not laid out.
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                        guard store.account?.takesCode == true else { return }
                        let first = codeBlock == nil
                        // A wrong code's line grows the block: it glides to its new middle with the line, not in one
                        // jump. The first measure lands at once: the block was hidden till then.
                        withAnimation(first || reduceMotion ? nil : .smooth(duration: 0.22)) {
                            codeBlock = height - OnboardingHeadingRow.height - 18 - Self.linkFoot
                        }
                        // Its first frame was hidden, so VoiceOver lands on the title once it shows.
                        if first { questionFocused = true }
                    }
                    .padding(.horizontal, FollowGridMetric.gutter)
                    .padding(.top, headingTop - scrollTop)
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.hidden)
                .contentMargins(.bottom, bottomClear, for: .scrollContent)
                // Under the top row it goes, as Interests' does; the bottom keeps the safe area, as the bar does.
                .padding(.top, scrollTop)
                .overlay(alignment: .top) { scrollEdge }
                .ignoresSafeArea(.container, edges: .top)
            }
        }
        .onAppear { questionFocused = true }
        .onChange(of: firstHere) { _, now in
            if now { AccessibilityNotification.Announcement("You're one of the first here").post() }
        }
    }

    /// A typed page: its words, then what the person answers with, which comes in once the words have typed.
    private func typedPage(_ step: OnboardingStep) -> some View {
        let welcome = step == .greeting
        let question = store.typedQuestion(step)
        let script = TypedScript.timed(welcome ? TypedScript.welcome : TypedScript.question(question),
                                       lead: welcome ? TypedScript.lead : TypedScript.pageLead)
        let typed = Binding(get: { typedOver }, set: { typedFor = $0 ? .step(step) : nil })
        let caret = OnboardingColor.tint(store.color)
        return OnboardingTypedPage(script: script, spoken: welcome ? TypedScript.welcomeSpoken : question,
                                   short: short, typed: typed, focused: $questionFocused) {
            switch step {
            case .name:
                // Google's, Apple's or Facebook's name fills it; 80 letters at most, as Edit profile's.
                TypedAnswerLine(text: Binding(get: { store.name }, set: { store.name = $0 }), hint: "Your name",
                                limit: ProfileModel.nameLimit, content: .name, capitals: .words, caret: caret,
                                box: .shown, typing: $naming, typed: typedOver,
                                submit: go { [store] in if store.displayName != nil { store.next() } })
            case .color:
                TypedColorGrid(pick: Binding(get: { store.color }, set: { store.color = $0 }))
            case .event:
                TypedAnswerLine(text: Binding(get: { store.eventAnswer }, set: { store.eventAnswer = $0 }),
                                hint: "A fish fry, a hockey game…", spoken: "An event you love going to", limit: 60,
                                content: nil, capitals: .sentences,
                                caret: caret, box: .event, typing: $naming, typed: typedOver,
                                submit: go { [store] in store.next() })
            case .gender:
                TypedGenderPills(pick: Binding(get: { store.gender }, set: { store.gender = $0 }))
            case .birthday:
                TypedBirthdayLine(date: store.birthday, now: .now)
            default:
                EmptyView()
            }
        }
    }

    /// The icon circle and the question under it (Luma's, onboarding 34).
    private var heading: some View {
        // Facebook friends here starts on its title, as in the mock: no circle (Jesse, friends 09 Check-in 2).
        OnboardingHeading(symbol: store.account.map(\.symbol) ?? (store.step == .facebookFriends ? nil : store.step.symbol),
                          wordmark: store.account?.wordmark == true,
                          question: store.account?.title ?? (firstHere ? "You're one of the first here" : store.step.question),
                          focused: $questionFocused, drop: codeDrop, moves: store.account?.takesCode == true) {
            // Enter the code's block moves as one under its title (onboarding-fixes 10).
            if store.account?.takesCode == true { answer }
        }
        // Enter the code's first frame, before its block is measured, would show it high, then jump.
        .opacity(store.account?.takesCode == true && codeBlock == nil ? 0 : 1)
        .animation(.easeInOut(duration: 0.2), value: firstHere)
    }

    /// Contacts' check found nobody on Block Party, so the question says so (Jesse at onboarding 23's
    /// Check-in 1). Only from a real check: a quiet account finds nobody because it can't ask, and a
    /// phone with no numbers or emails asks nobody.
    private var firstHere: Bool {
        guard store.step == .contacts, AuthStore.shared.hasAccount || Self.samplesCheck,
              case .ready(let onApp, let invite) = contacts.state else { return false }
        return onApp.isEmpty && !invite.isEmpty
    }

    /// Contacts' check found someone you could still add, so the line under the question says how.
    private var peopleHere: Bool {
        guard case .ready(let onApp, _) = contacts.state else { return false }
        return onApp.contains { $0.relation == .stranger }
    }

    /// What an account screen asks for, under its question; the steps draw their own.
    @ViewBuilder private var answer: some View {
        if let way = store.account {
            AccountFields(form: form, way: way, next: store.nextBar(form: form, suggestions: nil), submit: submitAccount,
                          apple: { signIn(.apple) }, google: { signIn(.google) }, facebook: { signIn(.facebook) },
                          forgot: go { [store] in store.open(.forgot) },
                          resend: { [store] in Task { await form.resend(store.account ?? .code, auth: .shared) } })
        }
    }

    /// The Next pill, 84 pt from the bottom with a fixed 44 pt slot under it, or 12 pt above an
    /// open keyboard or the wheel (the slot hides then), 20 pt in from each side (mock v8). On the typed pages
    /// it is 16 pt in from each side, 58 pt from the bottom, with no slot, and comes in only once the page's words
    /// have typed: put in the tree then, not dimmed, since glass ignores opacity (onboarding 73, swift-traps).
    /// Apple's yellow glass on every step (launch-ready 30).
    private var bottom: some View {
        let next = store.nextBar(form: form, suggestions: suggestions)
        let typedPart = screen.typed
        let onWheel = wheelUp
        // The business question's two pills, 12 pt apart (business-accounts 29, mock v4).
        let business = screen == .business
        return VStack(spacing: business ? BusinessAsk.gap : 6) {
            // The Facebook step's link spins on its pill and shakes it on a no, as the Welcome's pills do.
            let linking = screen == .step(.facebook)
            // Add photo, 12 pt over Next till a photo is in (onboarding 71, Jesse's pick A); Next holds its spot.
            if screen == .step(.photo) && store.photo == nil {
                OnboardingAddPhotoPill { askPhoto += 1 }
                    .padding(.bottom, 6)
                    .transition(.opacity)
            }
            if !typedPart || typedOver {
                OnboardingNextBar(title: next.title, count: next.count, allowed: next.allowed,
                                  busy: linking && form.asking == .facebook || closing,
                                  refused: (linking ? form.facebookRefusals : 0) + closeFailures,
                                  sliding: sliding, glass: true, blue: business, action: act(next.action))
                    .transition(reduceMotion ? .opacity : .offset(y: TypedMetric.rise).combined(with: .opacity))
            }
            if !keyboardUp && !onWheel && !typedPart { slot.frame(height: business ? OnboardingNextBar.height : 44) }
        }
        .animation(reduceMotion ? nil : Motion.outQuint(TypedMetric.riseTime), value: typedOver)
        // A typed page's words stop growing at xxLarge, so its pill's word does too.
        .dynamicTypeSize(typedPart ? ...DynamicTypeSize.xxLarge : ...DynamicTypeSize.accessibility5)
        .padding(.horizontal, typedPart ? TypedMetric.pillSide : FollowGridMetric.gutter)
        // Over the birthday wheel as over a keyboard.
        .padding(.bottom, onWheel ? Self.overWheel : 0)
        // The home indicator's 34 pt safe area is the mock's 34 under the slot; over an open keyboard,
        // 12 pt above its measured top.
        .padding(.bottom, Self.keyboardLift(top: keyboardTop, floor: barFloor)
                 ?? (typedPart && !onWheel ? TypedMetric.pillLift : 0))
        // No thanks 38 pt above the bottom edge: 4 over the home indicator's 34.
        .padding(.bottom, business ? BusinessAsk.footLift : 0)
    }

    /// No thanks on the business page, Not now on Find your friends (which skips Contacts too), else empty.
    @ViewBuilder private var slot: some View {
        if screen == .business {
            // Clear glass, as Log in's "Log in another way" (business-accounts 29).
            Button(action: once(go { [store] in store.answerBusiness(false) })) {
                Text("No thanks")
                    .font(.apple(17, weight: .semibold))
                    .foregroundStyle(Hue.ink)
                    .frame(maxWidth: .infinity, minHeight: OnboardingNextBar.height - OnboardingNextBar.glassMargins)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
        } else if screen == .tooYoung, closeFailed {
            // Under 13's Close couldn't delete the account (BP app codebase-health-5 01, Jesse's pick A): Settings'
            // words, drawn as "No account found"'s line.
            Text(ProfileModel.deleteFailedLine)
                .font(.apple(15))
                .foregroundStyle(Hue.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        } else if let title = screen.step?.slot {
            // The ask's Not now at the mock's 17 pt (BP app backlog 65).
            OnboardingLink(title: title, size: screen == .step(.alerts) ? 17 : 15, action: once(go { [store] in
                switch store.step {
                case .facebook: store.next()
                case .alerts: store.skipAlerts()
                default: store.skipFriends()
                }
            }))
        } else {
            Color.clear
        }
    }

    /// What a tap on Next does, as the store says.
    private func act(_ action: OnboardingNext.Action) -> () -> Void {
        switch action {
        case .submit: return submitAccount
        case .close: return { Task { await closeTooYoung() } }
        case .business: return go { [store] in store.answerBusiness(true) }
        case .askContacts: return askContacts
        case .linkFacebook: return linkFacebook
        case .askAlerts: return askAlerts
        // Interests' circles burst first, and move on when it's done; Reduce Motion goes at once.
        case .burst where !reduceMotion: return { bursting = true }
        case .burst, .next: return go { [store] in store.next() }
        }
    }

    /// Log in or Create account's Next, or a Forgot password step's. A new account goes on to the
    /// first question; a logged-in one (Log in, or the new password) reads Your profile first, and
    /// its onboarded stamp sends it straight in or to the first question. No answer from the read
    /// keeps the screen up with a line, to try again. The email's code sent goes on to the code, and
    /// the code taken to the new password. An email that still wants its code (onboarding 60) goes to it first, and
    /// the code then goes on as Create account or Log in would have.
    private func submitAccount() {
        guard let way = store.account else { return }
        Task {
            await form.submit(way, auth: .shared) {
                if way != .confirm, let after = form.codeFor, after == way {
                    go { [store] in store.open(.confirm) }()
                    return nil
                }
                switch way == .confirm ? form.codeFor ?? .create : way {
                case .logIn, .newPassword:
                    guard let texted = form.textedPhone else { return await loggedIn() }
                    go { phone = .signIn(texted: texted) }()
                case .create: go { [store] in store.created() }()
                case .forgot: go { [store] in store.open(.code) }()
                case .code: go { [store] in store.open(.newPassword) }()
                case .confirm: break
                }
                return nil
            }
        }
    }

    /// Enter the code keeps its email and when it went (and Create account's password); any other screen clears it.
    private func keepPendingCode(_ way: OnboardingAccount?) {
        guard let way, way.takesCode else { return PendingCode.clear() }
        #if DEBUG
        // A code screen opened by `-onboarding-account` had no code sent: kept, it would open the next launch (a later
        // UI test's) on Enter the code (onboarding-fixes 13, main red 2026-12-19). One an older build kept goes too.
        if LaunchFlags.has(.onboardingAccount) { return PendingCode.clear() }
        #endif
        PendingCode(way: way, codeFor: way == .confirm ? form.codeFor : nil, email: form.mail,
                    sentAt: form.resendWait.sentAt ?? .now)
            .save(password: way == .confirm ? form.password : nil)
    }

    /// Logged in (an email, a new password, a texted code or Google, which has a name): Your profile's onboarded stamp
    /// sends the account straight in or to the first question. A line when the read had no answer, to try again.
    private func loggedIn(name: String? = nil, way: SignInWay? = nil) async -> String? {
        guard await profile.read() else { return AuthStore.Words.offline }
        let onboarded = profile.onboardedAt != nil
        // Facebook fills a new account's steps only: someone logging back in waits on no Graph read.
        if way == .facebook, !onboarded { await fillFromFacebook() }
        go { [store] in
            phone = nil
            // Only an account with no profile row at all asks first: one GoTrue just made. A real neighbour's row with no
            // onboarded stamp (made while onboarding was off) never gets "No account found", whose Log in another way deletes.
            store.loggedIn(onboarded: onboarded, name: name, way: profile.rowRead ? nil : way)
        }()
        return nil
    }

    /// Continue with Apple or Google, on the Welcome and Log in (onboardings 25, 39). No signal is said before a sheet
    /// goes up: Google's would open on an error page, and Apple's says nothing of why. Signed in with no answer from
    /// Your profile, the sign-in goes again, so the Welcome never holds a half-made one.
    private func signIn(_ way: SignInWay) {
        Task {
            await form.signIn(way) {
                #if DEBUG
                // `-sign-in-refused taken|offline`: that no's shake and line, with no sheet and nothing sent.
                if let why = LaunchFlags.value(.signInRefused) {
                    try? await Task.sleep(for: .seconds(1))
                    return .refused(why == "offline" ? AuthStore.Words.offline : AuthStore.Words.taken)
                }
                // `-log-in-no-account`: signed in to a way with no finished account, nothing sent.
                if LaunchFlags.has(.logInNoAccount) { return .signedIn(name: nil) }
                #endif
                // Before either sheet: no signal says so at once.
                if await GoogleSignIn.noSignal() { return .refused(AuthStore.Words.offline) }
                switch way {
                case .apple:
                    return await AuthStore.shared.signInWithApple { request in
                        guard case .appleID(let credential) = try await authorization.performRequest(request) else {
                            return (nil, nil)
                        }
                        // Kept for "No account found"'s delete and under 13's Close, which hand it to Apple (good for
                        // about 5 minutes).
                        appleCode = credential.authorizationCode
                        return (credential.identityToken, credential.fullName)
                    }
                case .google:
                    return await AuthStore.shared.signInWithGoogle { page in
                        return try await webSignIn.authenticate(using: page, callback: .customScheme(GoogleSignIn.scheme),
                                                                additionalHeaderFields: [:])
                    }
                case .facebook:
                    let answer = await AuthStore.shared.signInWithFacebook { page in
                        try await webSignIn.authenticate(using: page, callback: .customScheme(FacebookSignIn.scheme),
                                                         additionalHeaderFields: [:])
                    }
                    return answer
                }
            } then: { name in
                #if DEBUG
                if LaunchFlags.has(.logInNoAccount) {
                    go { [store] in store.loggedIn(onboarded: false, name: name, way: way) }()
                    return nil
                }
                #endif
                let stuck = await loggedIn(name: name, way: way)
                if stuck != nil { Task { await AuthStore.shared.signOut() } }
                return stuck
            }
        }
    }

    /// A tap on "You already have an account": the sheet closes, the screen becomes `way`, then `then` runs.
    private func closeTaken(to way: OnboardingAccount, then: @escaping () -> Void) -> () -> Void {
        {
            afterTaken = { go { [store] in store.open(way) }(); then() }
            form.taken = false
        }
    }

    /// "No account found"'s Log in another way: the account the sign-in just made goes, the phone signs out and Log in
    /// stays. No answer keeps the sheet up, signed in, with the offline line, to try again.
    private func deleteEmptyAccount() async {
        guard !deletingEmpty else { return }
        noAccountLine = nil
        #if DEBUG
        if LaunchFlags.has(.logInNoAccount) { return go { [store] in store.noAccountClosed() }() }
        #endif
        deletingEmpty = true
        defer { deletingEmpty = false }
        guard await deleteAccount() else {
            noAccountLine = AuthStore.Words.offline
            Haptics.error()
            AccessibilityNotification.Announcement(AuthStore.Words.offline).post()
            return
        }
        go { [store] in store.noAccountClosed() }()
    }

    /// Under 13's Close: the account made before Birthday goes first, so "We didn't save anything you entered" is
    /// true on the server too, then every answer is dropped and the Welcome is back. Not gone (no signal): the screen
    /// stays, signed in, Close shakes and Settings' line shows under it, to try again (Jesse's pick A, BP app
    /// codebase-health-5 01). With no account there is nothing to delete.
    private func closeTooYoung() async {
        guard !closing else { return }
        #if DEBUG
        // `-town-offline` (with `-onboarding`, which makes no account): Close asks anyway, and gets no answer.
        let shot = if case .offline = Supabase.app.mode { true } else { false }
        #else
        let shot = false
        #endif
        guard AuthStore.shared.hasAccount || shot else { return go { [store] in store.reset() }() }
        closing = true
        defer { closing = false }
        closeFailed = false
        #if DEBUG
        // A second of the wait, as `-sign-in-refused` gives the pills, so Close's spinner can be shot.
        if shot { try? await Task.sleep(for: .seconds(1)) }
        #endif
        if await deleteAccount(gone: go { [store] in store.reset() }) { return }
        closeFailed = store.tooYoung
        closeFailures += 1   // the pill's shake buzzes
        AccessibilityNotification.Announcement(ProfileModel.deleteFailedLine).post()
    }

    /// The account this launch signed in goes, by the one delete (`ProfileModel`), with Apple's code from the sign-in
    /// when it was Apple's, so the phone's Sign in with Apple list drops BlockParty. The code is kept until the account
    /// is gone, so a try that never reached the server sends it again.
    private func deleteAccount(gone: () -> Void = {}) async -> Bool {
        let code = appleCode.flatMap { String(data: $0, encoding: .utf8) }
        guard await profile.deleteAccount(appleCode: code, gone: gone) else { return false }
        appleCode = nil
        return true
    }

    /// The Facebook step's Continue with Facebook: Facebook's page in Apple's sheet adds Facebook to this account, then
    /// fills the steps and reads the friends. Cancel or a no stays on the step, Not now under it going on.
    private func linkFacebook() {
        Task {
            await form.signIn(.facebook) {
                if await GoogleSignIn.noSignal() { return .refused(AuthStore.Words.offline) }
                let answer = await AuthStore.shared.linkFacebook { page in
                    try await webSignIn.authenticate(using: page, callback: .customScheme(FacebookSignIn.scheme),
                                                     additionalHeaderFields: [:])
                }
                if case .signedIn = answer { await fillFromFacebook() }
                return answer
            } then: { _ in
                go { [store] in store.next() }()
                return nil
            }
        }
    }

    /// What Facebook gave fills the empty steps, and the friends already here are read for their step. Each read
    /// gives up quietly (no signal, a refusal): that step is asked, or skipped (friends 09).
    private func fillFromFacebook() async {
        guard let token = AuthStore.shared.facebookToken else { store.facebookLinked = true; return }
        // The friends read starts first, beside the profile's, so it lands before Birthday more often.
        Task { [store] in
            guard let data = try? await Supabase.app.invoke("facebook-friends", ["facebook_token": token]) else { return }
            struct Answer: Decodable { let friends: [FacebookFriend] }
            // An answer after Birthday would add a dash mid-flow: too late, the step is skipped.
            guard store.step.rawValue < OnboardingStep.birthday.rawValue else { return }
            store.facebookFriends = (try? JSONDecoder().decode(Answer.self, from: data).friends) ?? []
        }
        let profile = await FacebookGraph.profile(token: token) ?? FacebookProfile()
        var picture: Data?
        if let url = profile.picture { picture = await FacebookGraph.photo(url) }
        store.fill(from: profile, photo: picture)
    }

    /// Find your friends' Next: Apple's contacts prompt, which answers at once when it was settled
    /// before. Allowed, all of them or some, goes on to Contacts; refused ends the flow, with no nag.
    private func askContacts() {
        Task {
            _ = try? await CNContactStore().requestAccess(for: .contacts)
            let status = CNContactStore.authorizationStatus(for: .contacts)
            let allowed = status == .authorized || status == .limited
            go { [store] in store.answeredContacts(allowed: allowed) }()
        }
    }

    /// The ask's Next: Apple's alerts question, which answers at once when it was settled before; either answer goes
    /// on to Done (notifications 05).
    private func askAlerts() {
        Task {
            await Push.ask()
            go { [store] in store.answeredAlerts() }()
        }
    }

    /// Whether this phone has answered Apple's alerts question, read as the flow opens: answered, no ask before Done.
    private func readAlertsAnswered() async {
        #if DEBUG
        // UI tests can't reset Apple's answer, so they never meet the ask.
        if LaunchFlags.has(.uiTests) { store.alertsAnswered = true; return }
        #endif
        if !(await Push.notAsked()) { store.alertsAnswered = true }
    }

    /// A move between steps, on the slide's timing. Next, Skip and Not now take no tap till it ends (`SlideLock`).
    private func go(_ move: @escaping () -> Void) -> () -> Void {
        {
            naming = nil
            // The slide's length with Reduce Motion too: its 0.2 s fade is shorter than a double tap.
            sliding.shut(for: Self.slideTime)
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : Self.slide) { move() }
        }
    }

    /// A tap on Skip, Not now or No thanks: nothing while a step slides in (`SlideLock`).
    private func once(_ action: @escaping () -> Void) -> () -> Void {
        { if sliding.open() { action() } }
    }
}

/// Step 1, Nextdoor's welcome in BP's words (ticket 25 mock, Jesse 2026-10-24): a St. Joseph
/// photo full bleed, the white wordmark and headline top left, the Terms line and Log in. Nextdoor's white pills, 56 pt
/// apart: Continue with Apple (onboarding 25) over Continue with Google (onboarding 39) over Continue with phone, or
/// Continue with email until texts work (`PhoneSignIn`, onboarding 17).
struct OnboardingWelcome: View {
    let form: AccountForm
    let apple: () -> Void
    let google: () -> Void
    let facebook: () -> Void
    let start: () -> Void
    let logIn: () -> Void

    /// The headline is Nextdoor's size, 32 on a 37 pt line (BP app `references/welcome-dogs/SPEC.md`,
    /// onboarding 54); the wordmark's letters end 20 pt over its caps (Jesse, 2026-11-22: "20").
    static let markTop: CGFloat = 109
    static let headlineTop: CGFloat = 150
    static let headlineSize: CGFloat = 32
    static let headlineLine: CGFloat = 37
    /// Inter Tight SemiBold's own line at 32 pt (ascent 31, descent 7.72, CoreText), which `headlineLine` spaces from.
    static let headlineNatural: CGFloat = 38.72

    /// The patio dogs at Bad Habit Brewing or the Millstream street fair, one at random for each new
    /// person (Jesse, 2026-11-22, onboarding 54). Both © Rubinski Visual for joetown.org, used with
    /// their OK (Millstream 2026-10-25, the dogs 2026-11-22).
    static let photos = (dogs: "welcome-dogs.jpg", millstream: "welcome-millstream.jpg")

    /// `-welcome-photo dogs|millstream` picks one for a screenshot; otherwise the coin does.
    static func pickPhoto(flag: String?, coin: Bool) -> String {
        switch flag {
        case "dogs": photos.dogs
        case "millstream": photos.millstream
        default: coin ? photos.dogs : photos.millstream
        }
    }

    /// Picked once a launch: Back from Create account or Log in makes a new Welcome, and it keeps the photo.
    private static let photoName = pickPhoto(flag: LaunchFlags.value(.welcomePhoto), coin: .random())

    /// Under the launch, the Welcome waits below the screen and slides up over the launch's still as one page, words
    /// and pills riding with it, as Ellie's opening does (Jesse, 2026-12-11, BP app onboarding 64). Once the launch
    /// is gone (Back from Log in, a sign-out) it is simply there.
    @State private var down = Self.slidesIn
    /// The launch's still under the page while it slides, kept for this Welcome: it hands the still over as it goes.
    @State private var still = Self.slidesIn
    /// The page's height, measured under the launch's still, which the slide starts from.
    @State private var height: CGFloat = 0
    private static var slidesIn: Bool {
        let stage = LaunchStage.shared
        return stage.plays && !stage.landed && !stage.finished && !stage.reduceMotion && stage.frozenAt == nil
    }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if still { LaunchStill() }
            page
        }
        .onAppear { if down { LaunchStage.shared.welcomeWaits = true } }
        .onDisappear { LaunchStage.shared.welcomeWaits = false }
        .onChange(of: LaunchStage.shared.landed, initial: true) { _, landed in
            guard landed, down else { return }
            withAnimation(.timingCurve(LaunchMotion.slideCurve, duration: LaunchMotion.welcomeSlide)) { down = false } completion: {
                still = false   // under the page, so it goes unseen; left in, it tinted the Welcome's fade to Log in
            }
        }
        // Large text grows the headline and pills, never into each other.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    /// The page: photo, words and pills, one piece.
    private var page: some View {
        ZStack(alignment: .topLeading) {
            photo
            header
            actions
        }
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
        // A plain offset: one in `visualEffect` held the page where the slide began laid out, 68 pt low, and
        // jumped as it ended (onboarding 64).
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .offset(y: down ? height : 0)
    }

    /// The white wordmark over the headline, 24 pt from the left. Nothing on the page moves on its own
    /// (Jesse, ui-review 01 point 8: "no animations for now for headline"; onboarding 64).
    private var header: some View {
        let mark = 180 / BlockPartyWordmark.aspect
        return VStack(alignment: .leading, spacing: 0) {
            BlockPartyWordmark(height: mark)
                .foregroundStyle(.white)
            headline
                .padding(.top, Self.headlineTop - Self.markTop - mark)
        }
        .padding(.horizontal, 24)
        .padding(.top, Self.markTop)
    }

    /// "Love where" / "you live." in Inter Tight SemiBold, slim like Nextdoor's (Jesse picked C, BP app
    /// launch-ready 24; Font Dubai from 2026-12-01), -1% tracking. One `Text` a line, so the lines sit 37 pt apart: a negative
    /// `lineSpacing` does nothing, and the font's own line would stand.
    private var headline: some View {
        VStack(alignment: .leading, spacing: Self.headlineLine - Self.headlineNatural) {
            ForEach(Array(OnboardingStep.welcome.question.split(separator: "\n").enumerated()), id: \.offset) { _, line in
                Text(line)
            }
        }
        .font(.displaySemi(Self.headlineSize))
        .tracking(-Self.headlineSize / 100)
        .foregroundStyle(.white)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    /// The two words are Apple's links in `Text` (launch-ready 02); the line's `openURL` takes them to the in-app browser.
    /// "Privacy Policy" holds a no-break space, so a 402 pt phone never splits the link across lines.
    /// Its last sentence is Apple's ask for permission before data goes to a third-party AI (5.1.2(i), launch-ready 22).
    private var terms: Text {
        func link(_ word: String, _ url: URL) -> Text {
            var words = AttributedString(word)
            words.link = url
            return Text(words).fontWeight(.semibold).underline()
        }
        return Text("By continuing, you agree to our \(link("Terms", Legal.terms)) and \(link("Privacy\u{00A0}Policy", Legal.privacy)). An AI checks posts before they go live.")
    }

    /// The pills, the Terms line and Log in, from the bottom up.
    private var actions: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                OnboardingWhitePill(title: "Continue with Apple", symbol: "apple.logo", busy: form.asking == .apple,
                                    refused: form.appleRefusals, glass: true, action: apple)
                    .disabled(form.asking.map { $0 != .apple } ?? false)
                OnboardingWhitePill(title: "Continue with Google", busy: form.asking == .google,
                                    refused: form.googleRefusals, glass: true, action: google)
                    .disabled(form.asking.map { $0 != .google } ?? false)
                // Third, under Apple and Google (Jesse, friends 09 mock v1), in Facebook-blue glass (friends 13);
                // only once Meta approves, Debug aside.
                if FacebookSignIn.isOn {
                    OnboardingWhitePill(title: "Continue with Facebook", logo: .facebookFWhite, busy: form.asking == .facebook,
                                        refused: form.facebookRefusals, glass: true, tint: Hue.facebookGlass,
                                        action: facebook)
                        .disabled(form.asking.map { $0 != .facebook } ?? false)
                }
                OnboardingWhitePill(title: PhoneSignIn.isOn ? "Continue with phone" : "Continue with email",
                                    symbol: PhoneSignIn.isOn ? "phone" : "envelope", glass: true, action: start)
                    .disabled(form.signingIn)
            }
            .padding(.horizontal, 24)
            terms
                .opacity(form.signInLine == nil ? 1 : 0)
                .accessibilityHidden(form.signInLine != nil)
                // Google's no, midway in the Terms line's place: the photo is darkest there, and nothing moves. 12 pt
                // wider each side, so it is one line where the Terms line is.
                .overlay {
                    if let line = form.signInLine {
                        Text("\(Image(systemName: "exclamationmark.circle.fill")) \(line)")
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, -12)
                            .transition(.opacity)
                    }
                }
                .font(.apple(13))
                .foregroundStyle(.white.opacity(0.88))
                .tint(.white.opacity(0.88))             // the links keep the line's white
                .environment(\.openURL, OpenURLAction { InAppBrowser.open($0); return .handled })
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
                .padding(.top, 18)
                .animation(reduceMotion ? nil : .smooth(duration: 0.22), value: form.signInLine)
            Button(action: logIn) { logInLine }
                .buttonStyle(.press(.dim))
                .disabled(form.signingIn)
                .padding(.top, 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, 61)
    }

    private var logInLine: some View {
        Text("Already have an account? \(Text("Log in").fontWeight(.semibold))")
            .font(.apple(15))
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }

    /// This person's photo (`photos`), full bleed, under Nextdoor's fades: a light one at the top
    /// for the headline, and a dark one from mid-screen down for the pills and small print.
    private var photo: some View {
        ZStack {
            Hue.welcomeScrim
                .overlay {
                    if let image = UIImage(named: Self.photoName) {
                        Image(uiImage: image).resizable().scaledToFill()
                    }
                }
                .clipped()
            LinearGradient(stops: [.init(color: Hue.welcomeScrim.opacity(0.45), location: 0),
                                   .init(color: Hue.welcomeScrim.opacity(0), location: 0.32)],
                           startPoint: .top, endPoint: .bottom)
            LinearGradient(stops: [.init(color: Hue.welcomeScrim.opacity(0), location: 0.45),
                                   .init(color: Hue.welcomeScrim.opacity(0.18), location: 0.58),
                                   .init(color: Hue.welcomeScrim.opacity(0.45), location: 0.70),
                                   .init(color: Hue.welcomeScrim.opacity(0.70), location: 0.84),
                                   .init(color: Hue.welcomeScrim.opacity(0.82), location: 1)],
                           startPoint: .top, endPoint: .bottom)
        }
        .accessibilityHidden(true)
    }
}

extension View {
    /// The Welcome's entrance: up 14 pt and in over 0.55 s, out-quint, after `delay`. Contacts' rows
    /// rise 8 pt over 0.32 s, 30 ms apart (mock v8).
    func rise(_ shown: Bool, delay: Double, by distance: CGFloat = 14, duration: Double = 0.55) -> some View {
        modifier(Rise(shown: shown, delay: delay, distance: distance, duration: duration))
    }
}

private struct Rise: ViewModifier {
    let shown: Bool
    let delay: Double
    let distance: CGFloat
    let duration: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content
            .opacity(shown || reduceMotion ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : distance)
            .animation(Motion.outQuint(duration).delay(delay), value: shown)
    }
}
