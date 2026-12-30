//
//  ProfileModel.swift
//  Block Party — Your profile (BP app codebase-health-2 09): your name, photo, Interests and
//  onboarded date, read once and kept for every screen that shows or edits them: the You tab (your
//  Profile), the tab bar's photo, New post, Your code, Edit interests and the "add your name"
//  sheet. The root view makes it (it reads while onboarding is up) and hands it to the shell's
//  `AppSession`; screens find it in the environment. Every save goes through it, so it shows
//  everywhere at once, and only it writes the phone's copy of your name and Interests
//  (`Interests`). What you're Going to lives in `YouModel`, not here.
//

import AuthenticationServices
import SwiftUI

@MainActor @Observable
final class ProfileModel {
    // Identity
    var displayName = ""
    var avatarUrl: String?
    var interestIds: [String] = []
    var email: String?
    var sinceLabel: String?
    var isAdmin = false
    /// When this account finished onboarding, from its row (nil: not yet, or unread).
    private(set) var onboardedAt: String?
    /// Profile's bio, and the counts and groups `get_profile` sends (BP app references/profile-remake).
    /// Nil until read; an anonymous account has none.
    var bio = ""
    /// Your Instagram, Facebook and LinkedIn (BP app friends 10, you-tab 19), from your row.
    var links: [ProfileSite: URL] = [:]
    /// The color you picked in onboarding or Settings' Appearance (onboarding 73, settings-appearance 01), which your
    /// Profile and Notifications wear (BP app backlog 133); nil for none, and until your row is read.
    var color: OnboardingColor?
    /// Color writes that failed and put the last one back; each one shakes the row.
    private(set) var colorFailures = 0
    /// Your row has been read for this account, so `links` and `interestIds` are the server's.
    private(set) var rowRead = false
    /// How many Business & networking Events you're Going to or went to (BP app onboarding-fixes 08): 0 till read.
    private(set) var networkingGoing = 0
    /// LinkedIn is yours to add: you picked Business & networking, or went to two of its Events.
    var linkedInOffered: Bool { LinkedIn.offered(picked: interestIds, networkingGoing: networkingGoing) }
    var extras: ProfileExtras?
    /// `get_profile` has answered, or failed, for this account: till then a real account's Profile
    /// holds the counts' place with a skeleton (`countsLoading`), and never after a failure.
    private(set) var extrasAnswered = false
    /// The counts' read is out: a real account (the quiet one never asks), nothing answered yet.
    var countsLoading: Bool { canDescribe && extras == nil && !extrasAnswered }
    /// "Show my plans to friends" (town-feed 28): nil until the server row says. Till then the
    /// switch shows the default, On, greyed, and can't be changed.
    var plansToFriends: Bool?
    /// Counts writes that failed and flipped the switch back; each one shakes it.
    private(set) var plansFailures = 0
    /// "Show me to neighbors going" (inside-cards 36), as `plansToFriends`.
    var plansToNeighbors: Bool?
    private(set) var neighborsFailures = 0
    /// "Suggest me to people I may know" (daily-tab 22), as `plansToFriends`.
    var suggestMe: Bool?
    private(set) var suggestFailures = 0
    /// Delete account: a call out, whether the last one failed, and a count of failures, each of which
    /// shakes the button.
    private(set) var deletingAccount = false
    var deleteFailed = false
    private(set) var deleteFailures = 0
    /// Says "finish" because a failure can come partway: their posts may already be gone.
    static let deleteFailedLine = "Couldn't finish deleting your account. Try again."

    /// This account's row has been read, landed or failed: a sheet waiting on it opens, offline too.
    var loaded = false
    /// After a finish here, the answers the Town feed sorts by are on the account, or `answersWait`
    /// has passed: till then the flow's last screen stays up under the Done island, so the feed's
    /// first read has them (BP app onboarding 24). An account change leaves it: tabs that came up stay.
    private(set) var answersLanded = false
    /// Onboarding's answers that reached the account after the tabs came up (a slow signal, or the
    /// account came later), and new Interests from Settings: the Town feed reads again on each, sorted by them.
    private(set) var lateLandings = 0
    /// ponytail: a fixed wait; a slower signal gets the feed's second read instead.
    nonisolated static let answersWait: Duration = .seconds(2.5)

    /// The one client every read and write goes through, and the account it goes as.
    @ObservationIgnored private let supabase: Supabase
    private var auth: any TokenProviding { supabase.auth }
    private var profiles: ProfileAPI { ProfileAPI(supabase) }
    /// Where the phone's copy lives: `.standard`, or a test's own.
    @ObservationIgnored private let phone: UserDefaults
    @ObservationIgnored private let endSession: () async -> Void
    /// The switches' one write in place of the server's: set only by the DEBUG samples.
    @ObservationIgnored private var sampleWrite: (() async throws -> Void)?
    /// The switches with a write out, so taps queue behind it.
    @ObservationIgnored private var writing: Set<PartialKeyPath<ProfileModel>> = []
    /// The account what's shown belongs to.
    @ObservationIgnored private var account: String?
    /// The read out now, which a second ask joins rather than sending its own.
    @ObservationIgnored private var reading: (account: String?, turn: Int, task: Task<TownProfile?, Error>)?
    /// Moves on with every account change, and as each write goes and lands, so a read sent before
    /// it, or while it was out, never lands.
    @ObservationIgnored private var turn = 0

    // Default args are nil (not `.app`, `.shared`) so the main-actor singletons are only
    // touched inside this @MainActor init body — no cross-isolation warning.
    // `supabase` is the app's one client unless a test hands a fake (BP app codebase-health 22);
    // `signOut` ends the session.
    init(supabase: Supabase? = nil, phone: UserDefaults = .standard, signOut: (() async -> Void)? = nil) {
        self.supabase = supabase ?? .app
        self.phone = phone
        endSession = signOut ?? { await AuthStore.shared.signOut() }
        account = self.supabase.auth.userId
        // From the phone's copy at once, so nothing opens on "Add your name" and fades to it.
        displayName = Interests.displayName(phone) ?? ""
        avatarUrl = phone.string(forKey: Interests.avatarKey)
        bio = phone.string(forKey: Interests.bioKey) ?? ""
        interestIds = Interests.get(phone)
        #if DEBUG
        // `-town-samples`: the switches show on and their taps write nowhere, as Join's do;
        // `-town-offline`: every tap and Save fails as with no signal, and sends nothing, as the client says.
        if self.supabase.mode != .live {
            plansToFriends = true
            plansToNeighbors = true
            suggestMe = true
            sampleWrite = { [supabase = self.supabase] in try supabase.stillOffline() }
        }
        #endif
    }

    // MARK: - Read

    /// Your row, for every screen: at launch and for each new account (`RootView`), and on each
    /// visit to You. Asks made together share one request. True when it landed, row or none; false
    /// when it failed, or an account change or a write overtook it (what that wrote stands).
    @discardableResult
    func read() async -> Bool {
        let account = auth.userId
        // Another account than the one shown, with nothing having said so (onboarding is up, so the
        // shell isn't): the last one's goes first.
        if account != self.account {
            if self.account != nil { accountChanged() } else { self.account = account }
        }
        email = auth.email
        isAdmin = auth.isAdmin
        // The phone's copy until the row lands, so an edit opened offline never saves no Interests.
        if displayName.isEmpty { displayName = Interests.displayName(phone) ?? "" }
        if interestIds.isEmpty { interestIds = Interests.get(phone) }
        // Joined only while nothing has been written since it went: an older read never lands.
        let sent = turn
        let task: Task<TownProfile?, Error>
        if let out = reading, out.account == account, out.turn == sent {
            task = out.task
        } else {
            let profiles = profiles
            task = Task { try await profiles.getMyProfile() }
            reading = (account, sent, task)
        }
        let result = await task.result
        if reading?.task == task { reading = nil }
        guard auth.userId == account else { return false }
        loaded = true
        guard sent == turn, case .success(let found) = result else { return false }
        // No row yet (a new quiet account): nothing to show but what the phone has.
        guard let row = found else { return true }
        if let n = row.displayName, !n.isEmpty { displayName = n }
        avatarUrl = row.avatarUrl
        // The server row is authoritative — adopt its interests even when empty (a deliberate
        // clear elsewhere must sync, not get resurrected on Save). Old ids come back as the new
        // 21, so a Save never drops what someone picked before the list changed.
        interestIds = Interests.migrate(row.interests)
        onboardedAt = row.onboardedAt
        // Onboarding went away for a while; a row made then has only its own stamp.
        sinceLabel = ProfileModel.since(from: row.onboardedAt ?? row.createdAt)
        bio = row.bio ?? ""
        links = row.links
        color = row.color.flatMap(OnboardingColor.init(rawValue:))
        FriendsInvite.accountBirthday = row.birthday.flatMap { try? OnboardingAge.day.parse($0) }
        rowRead = true
        plansToFriends = row.plansToFriends ?? true
        plansToNeighbors = row.plansToNeighbors ?? true
        suggestMe = row.suggestMe ?? true
        keep()
        return true
    }

    /// You's visit: your row, then the counts and groups only a real account has (showing samples, the client's).
    func load() async {
        await read()
        guard supabase.mode != .live || canDescribe, let uid = try? supabase.userID else { return }
        // Your Business & networking Going, beside the counts, only while it could offer LinkedIn: the pick already does.
        let api = profiles
        let networking = interestIds.contains(LinkedIn.interest) ? nil : Task { try? await api.networkingGoing() }
        let read = try? await profiles.getProfile(uid)
        // Another account came while it was out: that one's own visit reads it.
        guard (try? supabase.userID) == uid else { return }
        if let read { extras = read }
        extrasAnswered = true
        guard let going = await networking?.value, (try? supabase.userID) == uid else { return }
        networkingGoing = going
    }

    /// Another account, or none (`AppSession`): nothing of the last one's stays on the page. The
    /// switches wait for the next one's row, unless the DEBUG samples' write stands in for the server.
    func accountChanged() {
        // The root view's read for this account already let the last one go (it can go out first).
        guard auth.userId != account else { return }
        turn += 1
        account = auth.userId
        checkOwed = false
        displayName = Interests.displayName(phone) ?? ""
        avatarUrl = nil
        interestIds = []
        email = nil
        sinceLabel = nil
        onboardedAt = nil
        isAdmin = false
        bio = ""
        links = [:]
        color = nil
        FriendsInvite.accountBirthday = nil
        rowRead = false
        networkingGoing = 0
        extras = nil
        extrasAnswered = false
        loaded = false
        if sampleWrite == nil {
            plansToFriends = nil
            plansToNeighbors = nil
            suggestMe = nil
        }
    }

    // MARK: - Onboarding's answers

    /// Onboarding finished: its name and Interests are yours on this phone at once, before any
    /// save reaches the account.
    private func answered(name: String?, interests: [String]) {
        if let name { displayName = name }
        if !interests.isEmpty { interestIds = interests }
        keep()
    }

    /// Onboarding's name, bio, photo and Interests on your row (BP app onboarding 18, 20, 35): only
    /// the answers given travel. Throws, keeping nothing, when the photo or the row is refused. A bio
    /// goes from a real account only, as Edit profile's does: till there is one, all of them wait on
    /// the phone with it, so it isn't lost.
    private func saveAnswers(name: String?, bio: String?, photo: Data?, interests: [String],
                             first: String? = nil, last: String? = nil) async throws {
        guard bio == nil || canDescribe else { throw BioWaits() }
        turn += 1
        var url: String?
        let bio = bio.map(Self.clampBio)
        if let photo { url = try await profiles.uploadPhoto(photo) }
        try await profiles.setNameAndPhoto(displayName: name, avatarUrl: url, bio: bio, interests: interests,
                                           first: first, last: last)
        // The name, bio and photo wait for the two checks (BP app break-it 33). They reached the server either
        // way, so they aren't sent again: with no answer yet, the next launch asks (`askWaitingCheck`).
        var held: SaveProblem?
        if name != nil || url != nil || bio != nil { held = await checked() }
        turn += 1   // and a read sent while it was out
        if !interests.isEmpty { interestIds = interests }
        switch held {
        case nil:
            if let name { displayName = name }
            if let bio { self.bio = bio }
            if let url { avatarUrl = url }
            keep()
        case .refused(let why): await unshow(why: why, name: name != nil)
        default: keep()
        }
    }

    /// A quiet account has onboarding's bio to send but can't take one yet.
    private struct BioWaits: Error {}

    // MARK: - The two checks (BP app break-it 33)

    /// The checks haven't answered on what waits (no answer, or the day's limit): Contacts' requests wait with it,
    /// since the server takes none from a person with no name.
    private var checkOwed = false
    /// The checks' no to something saved outside Edit profile, kept till Edit profile shows it.
    static let heldReasonKey = "bp.profileHeldReason"

    /// Asks the two checks about what a save just left waiting; nil when it shows now. A quiet account's name
    /// stays its own on the phone, where only it sees it: the checks answer a real account, at its first launch.
    private func checked() async -> SaveProblem? {
        guard canDescribe else { return nil }
        let problem: SaveProblem? = switch await profiles.checkProfile() {
        case .shown: nil
        case .refused(let why): .refused(why)
        case .limit: .limit
        case .noAnswer: .unchecked
        }
        checkOwed = problem == .limit || problem == .unchecked
        return problem
    }

    /// A no to something the phone already called yours (onboarding's answers, a quiet account's name): the phone
    /// goes back to what your row shows, and Edit profile says why when it next opens.
    private func unshow(why: String, name: Bool) async {
        phone.set(why, forKey: Self.heldReasonKey)
        if name { displayName = "" }
        keep()
        turn += 1
        _ = await read()
    }

    /// A launch: an edit of yours that still waits is read now: a check that got no answer, a quiet account's name
    /// now the account is real, or a save from another phone or an older build, which never asks.
    private func askWaitingCheck() async {
        guard canDescribe, await profiles.editWaits() else { return }
        switch await checked() {
        case nil:
            turn += 1
            _ = await read()
        case .refused(let why): await unshow(why: why, name: true)
        default: break
        }
    }

    /// The reason Edit profile owes you, once.
    func takeHeldReason() -> String? {
        defer { phone.removeObject(forKey: Self.heldReasonKey) }
        return phone.string(forKey: Self.heldReasonKey)
    }

    // MARK: - Onboarding's hand-off (BP app codebase-health-2 10)

    /// Onboarding finished here: its name and Interests are yours at once; then the stamp, which the
    /// tabs wait for (at most `answersWait`), then the name and photo, then Contacts' requests. A
    /// finish from the server's word needs nothing here: `arrived` saves what waits.
    @discardableResult
    func finished(_ onboarding: OnboardingStore) -> Task<Void, Never> {
        answered(name: onboarding.displayName, interests: onboarding.picks)
        return Task {
            if onboardedAt == nil {
                let wait = Task {
                    guard (try? await Task.sleep(for: Self.answersWait)) != nil else { return }
                    answersLanded = true
                }
                await stamp(onboarding)
                wait.cancel()
            }
            answersLanded = true
            await sendAnswers(onboarding)
        }
    }

    /// A launch's account, or a new one (`RootView`): your row, then what onboarding owes it: the
    /// stamp for a finish that never reached an account (offline, or before the quiet account), the
    /// server's word for a finish on another install (a reinstall skips onboarding), and the answers
    /// still waiting on the phone. Nothing before an account exists.
    func arrived(_ onboarding: OnboardingStore) async {
        guard auth.userId != nil, await read() else { return }
        // A quiet account kept from before onboarding 27 is on the Welcome, not in: its stamp
        // mustn't finish the flow for the account made next, nor that flow's stamp land on it.
        guard auth.hasAccount else { return }
        if onboardedAt == nil, onboarding.finished, !onboarding.arrivedBefore {
            await stamp(onboarding)
        } else if onboardedAt != nil {
            onboarding.serverSaysFinished()
        }
        await askWaitingCheck()
        // After the read, so a name typed in onboarding beats the one read before it saved.
        await sendAnswers(onboarding)
    }

    /// Signed out (`RootView`, with `OnboardingStore.reset()`): the next account's finish here waits
    /// for its own answers again.
    func forgetOnboarding() { answersLanded = false }

    /// The onboarded stamp with the birthday, the gender, the color and the picks. On the account, the birthday,
    /// gender and color leave the phone, so another account signing in here later can't take them.
    private func stamp(_ onboarding: OnboardingStore) async {
        let interests = onboarding.picks
        turn += 1
        guard (try? await profiles.markOnboarded(birthday: onboarding.birthday, gender: onboarding.gender,
                                                      color: onboarding.color, interests: interests)) != nil else { return }
        turn += 1   // and a read sent while it was out
        onboardedAt = DateHelpers.timestampString(Date())
        sinceLabel = ProfileModel.since(from: onboardedAt)
        if !interests.isEmpty {
            interestIds = interests
            keep()
        }
        if let day = onboarding.birthday { FriendsInvite.accountBirthday = day }
        if let picked = onboarding.color { color = OnboardingColor(rawValue: picked) }
        onboarding.birthday = nil
        onboarding.gender = nil
        onboarding.color = nil
        if !onboarding.finishedHere || answersLanded { lateLandings += 1 }
    }

    /// The name, photo and picks once the flow is done and an account exists; till then they wait
    /// on the phone (BP app onboarding 18, 20). Then Contacts' Add friend picks, after the name: the
    /// server refuses a request without one (onboarding 23). A quiet account can't send them; a real
    /// one later can.
    private func sendAnswers(_ onboarding: OnboardingStore) async {
        guard onboarding.finished else { return }
        await onboarding.saveAnswers { name, bio, photo in
            try await saveAnswers(name: name, bio: bio, photo: photo, interests: onboarding.picks,
                                  first: onboarding.first, last: onboarding.last)
        }
        // Not while your name waits for its check or was turned down: they go once a name shows (break-it 33).
        guard auth.hasAccount, !checkOwed, !displayName.isEmpty else { return }
        let community = CommunityAPI(supabase)
        await onboarding.sendRequests { _ = try await community.friendWrite(.add, $0) }
    }

    // MARK: - The phone's copy

    /// Your name, photo, bio and Interests on the phone, so screens have them at once and offline.
    private func keep() {
        phone.set(bio.isEmpty ? nil : bio, forKey: Interests.bioKey)
        phone.set(interestIds, forKey: Interests.interestsKey)
        phone.set(displayName.isEmpty ? nil : displayName, forKey: Interests.nameKey)
        phone.set(avatarUrl, forKey: Interests.avatarKey)
    }

    /// Signed out: the phone's copy goes, and the old un-scoped onboarded flag, so another account
    /// here never inherits this one's name or Interests.
    static func forget(_ phone: UserDefaults = .standard) {
        phone.removeObject(forKey: Interests.interestsKey)
        phone.removeObject(forKey: Interests.nameKey)
        phone.removeObject(forKey: Interests.avatarKey)
        phone.removeObject(forKey: Interests.bioKey)
        phone.removeObject(forKey: Interests.legacyOnboardedKey)
        phone.removeObject(forKey: heldReasonKey)
        phone.removeObject(forKey: OnboardingStore.interestsKey)   // picks from a flow this account finished
    }

    /// Only a real account has a bio, a cover, friends and a `get_profile` to read.
    var canDescribe: Bool { auth.hasAccount || LaunchFlags.has(.profileLinks) }

    // MARK: - Edit / save

    /// Persist an edit. Writes to the server FIRST and returns whether it succeeded — the
    /// local mirror + published state are committed only on success, so the editor
    /// can surface a real failure instead of falsely reporting "saved" and then
    /// silently reverting on the next load.
    /// Why a save didn't go through, as the line Edit profile shows and VoiceOver reads.
    nonisolated enum SaveProblem: Equatable {
        /// No session, or the server refused the token (a 401): only logging in fixes it.
        case signedOut
        /// Anything else: no signal, the server down, or its no.
        case other
        /// The two checks' no to the new name, photo or bio, in their words (BP app break-it 33).
        case refused(String)
        /// The checks gave no answer: it waits, and Save asks again.
        case unchecked
        /// 10 were checked in the last day.
        case limit

        /// The save's own error, sorted. A 401 is the session, whoever said it: the app's own
        /// "Your session ended" before anything is sent, or the server's.
        static func of(_ error: Error) -> SaveProblem {
            (error as? SupabaseError)?.status == 401 ? .signedOut : .other
        }

        var line: String {
            switch self {
            case .signedOut: "Couldn't save. Log in and try again."
            case .other: "Couldn't save. Check your connection and try again."
            case .refused(let why): why
            case .unchecked: "Couldn't check that. Try again."
            case .limit: "You've hit today's limit."
            }
        }
    }

    /// Saves Edit profile's edit, or the Interests alone; nil when the server took it, else why it didn't. Only what differs from
    /// what's shown travels, and a photo only when one was picked: a Save before your row was read
    /// (offline, a slow signal) never clears the photo, bio, name or Interests it hadn't read yet (break-it 02).
    func save(name: String? = nil, image: UIImage? = nil, interests: [String]? = nil,
              bio: String? = nil, links: [ProfileSite: URL?] = [:]) async -> SaveProblem? {
        turn += 1
        let newName = name.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .flatMap { $0 == displayName ? nil : $0 }
        let newInterests = interests == interestIds ? nil : interests
        let newBio = bio.map { Self.clampBio($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .flatMap { canDescribe && $0 != self.bio ? $0 : nil }
        let newLinks = canDescribe ? links.filter { $0.value != self.links[$0.key] } : [:]
        var newUrl: String?
        do {
            // A newly picked photo must upload successfully; otherwise we'd save a
            // profile that silently dropped the avatar the user chose.
            if let image, let data = Self.avatarJPEG(image) { newUrl = try await profiles.uploadPhoto(data) }
            try await profiles.upsert(displayName: newName, avatarUrl: newUrl, interests: newInterests,
                                      onboarded: false, bio: newBio, links: newLinks)
        } catch {
            Log.network("Profile.save: \(error)")
            return SaveProblem.of(error)
        }

        // A new name, photo or bio waits for the two checks before anyone sees it (BP app break-it 33), and Save
        // waits with it. Links, Interests, and a name or bio taken off, wait for nothing.
        var held: SaveProblem?
        if newName?.isEmpty == false || newUrl != nil || newBio?.isEmpty == false { held = await checked() }

        // Commit only what the server shows; a read sent while it was out never lands.
        turn += 1
        let shown = held == nil
        if let newName, shown || newName.isEmpty { displayName = newName }
        if let newUrl, shown { avatarUrl = newUrl }
        if let newInterests {
            interestIds = newInterests
            lateLandings += 1
        }
        if let newBio, shown || newBio.isEmpty { self.bio = newBio }
        for (site, link) in newLinks { self.links[site] = link }
        keep()
        return held
    }

    /// The name shown stops at onboarding's 80 letters for the first and last name.
    nonisolated static let nameLimit = 80

    /// A name as typed, stopped at `nameLimit` letters. The `saved` name is never cut: one already longer keeps its
    /// own length as the limit. Edit profile once cut it to 24 as it opened, and a save of only the bio sent the cut
    /// name (BP app break-it 37).
    nonisolated static func typedName(_ text: String, saved: String? = nil) -> String {
        String(text.prefix(max(nameLimit, saved?.count ?? 0)))
    }

    /// Nextdoor's 150 letters; the database holds the same line.
    nonisolated static let bioLimit = 150

    /// Letters as the database counts them (`char_length`, one per Unicode scalar): a family emoji
    /// is one to Swift but up to seven there, and a bio Swift let through was refused.
    nonisolated static func bioLength(_ text: String) -> Int { text.unicodeScalars.count }

    /// The bio cut to `bioLimit` the database's way, never mid-emoji.
    nonisolated static func clampBio(_ text: String) -> String {
        var out = "", used = 0
        for letter in text {
            used += letter.unicodeScalars.count
            guard used <= bioLimit else { break }
            out.append(letter)
        }
        return out
    }

    /// A wide photo as it uploads, a post's (`NewPost`): at most 1290 px wide (a 430 pt phone at 3x), as a JPEG.
    nonisolated static func coverJPEG(_ image: UIImage) -> Data? {
        let wide = image.size.width
        guard wide > 0 else { return nil }
        let k = min(1, 1290 / (wide * image.scale)) * image.scale
        let size = CGSize(width: (wide * k).rounded(.down), height: (image.size.height * k).rounded(.down))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }.jpegData(compressionQuality: 0.8)
    }

    /// The photo as it uploads: its middle square, at most 400 px a side, as a JPEG. Every
    /// avatar is a circle filled from the middle, and the largest, Edit Profile's 132 pt well,
    /// is 396 px at 3x; the full camera image was 4.7 MB (BP app backlog 03). Drawn, not
    /// cropped as a bitmap, so a photo taken with the phone turned stays upright, and a small
    /// one is never enlarged.
    nonisolated static func avatarJPEG(_ image: UIImage) -> Data? {
        let short = min(image.size.width, image.size.height)
        guard short > 0 else { return nil }
        let side = min(400, (short * image.scale).rounded(.down))
        let k = side / short
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let square = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            let w = image.size.width * k, h = image.size.height * k
            image.draw(in: CGRect(x: (side - w) / 2, y: (side - h) / 2, width: w, height: h))
        }
        return square.jpegData(compressionQuality: 0.85)
    }

    /// Log out: the phone's push token leaves the account first, while the call can still go as it (notifications 02).
    func signOut() async {
        await Push.forget(supabase: supabase, phone: phone)
        await endSession()
        await Push.clearBadge()
    }

    /// Settings' Delete account (BP app launch-ready 01; Apple 5.1.1(v)): the server takes the rows, the
    /// files and the account, and only then does the phone sign out. A failure stays signed in and says
    /// so, and another try finishes the job. True when the account is gone.
    /// An account made with Apple first asks Apple's sheet once more (`askApple`), and its fresh code goes with the
    /// delete so the server can take BlockParty off the phone's Sign in with Apple list (BP app onboarding 59). The
    /// sheet's X keeps the account and says nothing. Any other no from the sheet (no Apple Account on the phone)
    /// still deletes, without telling Apple: deleting must always work (Jesse, 2026-12-06).
    func deleteAccount(askApple: (() async throws -> Data?)? = nil) async -> Bool {
        deleteFailed = false
        var code: String?
        if let askApple {
            do {
                code = try await askApple().flatMap { String(data: $0, encoding: .utf8) }
            } catch let error as ASAuthorizationError where error.code == .canceled {
                return false
            } catch {
                Log.network("ProfileModel: Apple's sheet failed (\(error)), deleting without telling Apple")
            }
        }
        deletingAccount = true
        defer { deletingAccount = false }
        return await deleteAccount(appleCode: code) || deleteDidFail()
    }

    /// The one delete, for every screen that asks (BP app codebase-health-5 01): Settings above, "No account found"'s
    /// Log in another way and under 13's Close. Apple's code goes with it when there is one; a code Apple turns down
    /// (the server's 409: it is good for about 5 minutes) goes once more without it, so the account still goes. True
    /// when it is gone: `gone` runs, then the phone signs out. `gone` is the screen's own move, for one the plain
    /// reset at the sign-out (`RootView`) would beat. False leaves the account signed in, to try again, and what
    /// shows is the asking screen's.
    func deleteAccount(appleCode: String?, gone: () -> Void = {}) async -> Bool {
        do {
            do {
                try await supabase.invoke("delete-account", appleCode.map { ["apple_code": $0] } ?? [:])
            } catch where appleCode != nil && (error as? SupabaseError)?.status == 409 {
                try await supabase.invoke("delete-account", [:])
            }
        } catch {
            Log.network("ProfileModel: account not deleted: \(error)")
            return false
        }
        gone()
        await endSession()
        await Push.clearBadge()
        return true
    }

    private func deleteDidFail() -> Bool {
        deleteFailed = true
        deleteFailures += 1
        Haptics.error()
        AccessibilityNotification.Announcement(Self.deleteFailedLine).post()
        return false
    }

    /// The switch answers at once. One write at a time: taps made while one is out are sent
    /// as their latest value when it returns, so the server ends where the switch does. A
    /// write the server refuses flips the switch back, unless a newer tap moved it, then
    /// shakes it with an error buzz (taste.md, 2026-09-27), as the Calendar switch does.
    func setPlansToFriends(_ on: Bool) async {
        await flip(\.plansToFriends, to: on, failures: \.plansFailures, column: "plans_to_friends")
    }

    /// "Show me to neighbors going": the same switch, its own column.
    func setPlansToNeighbors(_ on: Bool) async {
        await flip(\.plansToNeighbors, to: on, failures: \.neighborsFailures, column: "plans_to_neighbors")
    }

    /// "Suggest me to people I may know": the same switch, its own column.
    func setSuggestMe(_ on: Bool) async {
        await flip(\.suggestMe, to: on, failures: \.suggestFailures, column: "suggest_me")
    }

    /// Your color, as the switches save: on the page at once, none clears it, and a refusal puts the last one back.
    /// It waits for no check: nobody's words are in it. A read sent before it, or while it was out, never lands.
    func setColor(_ pick: OnboardingColor?) async {
        await change(\.color, to: pick, failures: \.colorFailures) { [self] want in
            turn += 1
            defer { turn += 1 }
            try await profiles.upsert(displayName: nil, avatarUrl: nil, interests: nil, onboarded: false, color: .some(want))
        }
        // A tap before your row was read put that read off: your name, bio and switches still need it.
        if !rowRead { await read() }
    }

    private func flip(_ value: ReferenceWritableKeyPath<ProfileModel, Bool?>, to on: Bool,
                      failures: ReferenceWritableKeyPath<ProfileModel, Int>, column: String) async {
        guard self[keyPath: value] != nil else { return }
        await change(value, to: on, failures: failures) { [self] want in
            if let want { try await profiles.setSwitch(column, want) }
        }
    }

    private func change<Value: Equatable>(_ value: ReferenceWritableKeyPath<ProfileModel, Value>, to picked: Value,
                                          failures: ReferenceWritableKeyPath<ProfileModel, Int>,
                                          write: (Value) async throws -> Void) async {
        let shown = self[keyPath: value]
        guard shown != picked else { return }
        self[keyPath: value] = picked
        guard !writing.contains(value) else { return }
        writing.insert(value)
        defer { writing.remove(value) }
        var saved = shown
        // Another account's value is never this tap's to write.
        let owner = auth.userId
        while auth.userId == owner, self[keyPath: value] != saved {
            let want = self[keyPath: value]
            do {
                if let sampleWrite { try await sampleWrite() } else { try await write(want) }
                saved = want
            } catch {
                guard auth.userId == owner else { return }
                guard self[keyPath: value] == want else { continue }
                withAnimation(.easeInOut(duration: RealLifeActions.flip)) { self[keyPath: value] = saved }
                try? await Task.sleep(for: .seconds(RealLifeActions.flip))
                self[keyPath: failures] += 1
                Haptics.error()
                // The shake and the buzz are silent to VoiceOver; this says it.
                AccessibilityNotification.Announcement("Couldn't change that. Try again.").post()
                return
            }
        }
    }

    // MARK: - Helpers

    /// "July 2026" from an ISO onboarded_at (with or without fractional seconds).
    static func since(from iso: String?) -> String? {
        guard let iso, !iso.isEmpty else { return nil }
        guard let date = DateHelpers.timestamp(iso) else { return nil }
        let out = DateFormatter()
        out.locale = Locale(identifier: "en_US")
        out.dateFormat = "MMMM yyyy"
        return out.string(from: date)
    }
}
