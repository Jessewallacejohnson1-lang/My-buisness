//
//  YourProfileTests.swift
//  BlockPartyTests — Your profile (BP app codebase-health-2 09): one model, one read, every save
//  shows at once, and only it writes the phone's copy. Reads go through the app's one client to
//  the fake server, so nothing leaves the phone, and the phone's copy is a store of the test's own.
//

import AuthenticationServices
import XCTest
@testable import BlockParty

@MainActor
final class YourProfileTests: XCTestCase {
    private lazy var auth = FakeTokenProvider(userId: "a")
    /// The two checks on a new name, photo or bio say yes here; `ProfileCheckTests` has their other answers.
    private lazy var server = {
        let server = FakeServer()
        server.answers["moderate-post"] = FakeServer.Answer(body: #"{"ok":true,"reason":""}"#)
        return server
    }()
    private lazy var phone: UserDefaults = {
        let name = "YourProfileTests.\(UUID().uuidString)"
        addTeardownBlock { UserDefaults(suiteName: name)?.removePersistentDomain(forName: name) }
        return UserDefaults(suiteName: name)!
    }()
    /// Holds each read of your row until the test lets it land.
    private let gate = Gate()
    /// Holds each save of your row (not the photo's upload) until the test lets it land.
    private let saves = Gate()

    private func row(_ who: String, photo: String) -> FakeServer.Answer {
        FakeServer.Answer(body: """
            [{"user_id":"\(who)","display_name":"Avery Lund","avatar_url":"\(photo)","interests":["coffee"],
              "onboarded_at":"2026-10-01T12:00:00Z","created_at":"2026-09-01T12:00:00Z"}]
            """)
    }

    /// The model on the fake server; `held` keeps every read of your row waiting on `gate`, and
    /// `savesHeld` every save of it on `saves`.
    private func model(held: Bool = false, savesHeld: Bool = false) -> ProfileModel {
        let server = server, gate = gate, saves = saves
        let send = Supabase.Send { @MainActor request in
            if request.url!.path.hasSuffix("town_profiles") {
                if held, request.httpMethod == "GET" { await gate.wait() }
                if savesHeld, request.httpMethod == "POST" { await saves.wait() }
            }
            return try await server.send.run(request)
        }
        return ProfileModel(supabase: Supabase(auth: auth, send: send), phone: phone, signOut: {})
    }

    private var reads: Int {
        server.requests.filter { $0.httpMethod == "GET" && $0.url!.path.hasSuffix("town_profiles") }.count
    }

    private func photo() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { _ in
            UIColor.gray.setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
    }

    /// A photo saved on You is the tab bar's at once: only the upload and the save go, no read.
    /// Another account's change takes it away in the same turn.
    func testASavedPhotoShowsWithNoNewRead() async {
        let profile = model()
        let problem = await profile.save(name: "Avery Lund", image: photo(), interests: ["coffee"])

        XCTAssertNil(problem)
        XCTAssertEqual(server.requests.map(\.httpMethod), ["POST", "POST", "POST"], "the upload, the save and its check")
        XCTAssertEqual(reads, 0, "no read")
        XCTAssertTrue(profile.avatarUrl?.contains("/avatars/a/avatar-") == true, "\(profile.avatarUrl ?? "nil")")

        auth.userId = "b"
        profile.accountChanged()
        XCTAssertNil(profile.avatarUrl, "a's photo")
    }

    /// The launch's read and You's visit, asked together, send one request.
    func testTwoReadsAskedTogetherSendOne() async {
        server.answers["town_profiles"] = row("a", photo: "photo-a")
        let profile = model(held: true)
        async let launch = profile.read()
        async let visit = profile.read()
        while gate.held == 0 { await Task.yield() }
        for _ in 0..<20 { await Task.yield() }
        gate.open()
        let landed = await (launch, visit)

        XCTAssertTrue(landed.0 && landed.1)
        XCTAssertEqual(reads, 1)
        XCTAssertEqual(profile.avatarUrl, "photo-a")
    }

    /// A read sent before a save never lands after it: the new photo stays.
    func testAReadASaveOvertookNeverLands() async {
        server.answers["town_profiles"] = row("a", photo: "photo-old")
        let profile = model(held: true)
        let read = Task { await profile.read() }
        while gate.held == 0 { await Task.yield() }

        _ = await profile.save(name: "Avery Lund", image: photo(), interests: ["coffee"])
        let saved = profile.avatarUrl
        gate.open()

        let landed = await read.value
        XCTAssertFalse(landed)
        XCTAssertEqual(profile.avatarUrl, saved)
        XCTAssertNotEqual(profile.avatarUrl, "photo-old")
    }

    /// A read sent while a save is out, answering after it with the row from before, never lands.
    func testAReadSentWhileASaveIsOutNeverLands() async {
        server.answers["town_profiles"] = row("a", photo: "photo-old")
        let profile = model(held: true, savesHeld: true)
        let save = Task { await profile.save(name: "Avery Lund", image: photo(), interests: ["coffee"]) }
        while saves.held == 0 { await Task.yield() }
        let read = Task { await profile.read() }
        while gate.held == 0 { await Task.yield() }

        saves.open()
        _ = await save.value
        let saved = profile.avatarUrl
        gate.open()

        let landed = await read.value
        XCTAssertFalse(landed)
        XCTAssertEqual(profile.avatarUrl, saved)
        XCTAssertNotEqual(profile.avatarUrl, "photo-old")
    }

    /// The root view's read for a new account can go out before the shell hears of the change: the
    /// shell's word then changes nothing, and the read still lands.
    func testTheShellsAccountChangeAfterTheReadKeepsIt() async {
        server.answers["town_profiles"] = row("b", photo: "photo-b")
        let profile = model(held: true)
        profile.avatarUrl = "photo-a"
        auth.userId = "b"
        let read = Task { await profile.read() }
        while gate.held == 0 { await Task.yield() }
        XCTAssertNil(profile.avatarUrl, "a's photo went with the read")

        profile.accountChanged()
        gate.open()

        let landed = await read.value
        XCTAssertTrue(landed)
        XCTAssertEqual(profile.avatarUrl, "photo-b")
    }

    /// A read the account changed under never lands (codebase-health 22): the last account's photo
    /// stays gone, and the next account's sheets wait for its own read.
    func testAReadTheAccountChangeOvertookNeverLands() async {
        server.answers["town_profiles"] = row("a", photo: "photo-a")
        let profile = model(held: true)
        let read = Task { await profile.read() }
        while gate.held == 0 { await Task.yield() }

        auth.userId = "b"
        profile.accountChanged()
        gate.open()

        let landed = await read.value
        XCTAssertFalse(landed)
        XCTAssertNil(profile.avatarUrl)
        XCTAssertFalse(profile.loaded, "b's row is still to read")
    }

    /// Another account read with nothing having said so (onboarding up, the shell not there yet):
    /// the last one's photo goes before the new one's answer, here an account with no row yet.
    func testAReadForAnotherAccountDropsTheLastFirst() async {
        server.answers["town_profiles"] = row("a", photo: "photo-a")
        let profile = model()
        await profile.read()
        XCTAssertEqual(profile.avatarUrl, "photo-a")

        auth.userId = "b"
        server.answers["town_profiles"] = FakeServer.Answer(body: "[]")
        let landed = await profile.read()

        XCTAssertTrue(landed, "no row yet is an answer")
        XCTAssertNil(profile.avatarUrl, "a's photo")
        XCTAssertNil(profile.onboardedAt)
    }

    /// No signal: the read fails, and a sheet waiting on it opens anyway, on the phone's Interests,
    /// so its Save can't send none.
    func testAFailedReadStillOpensTheSheets() async {
        phone.set(["coffee"], forKey: Interests.interestsKey)
        server.failure = URLError(.notConnectedToInternet)
        let profile = model()
        profile.accountChanged()

        let landed = await profile.read()

        XCTAssertFalse(landed)
        XCTAssertTrue(profile.loaded)
        XCTAssertEqual(profile.interestIds, ["coffee"])
    }

    /// Settings' Delete account (BP app launch-ready 01): the server is asked once, and the phone signs
    /// out only after it says yes.
    func testDeleteAccountSignsOutOnlyOnceTheServerSaysYes() async {
        var signOuts = 0
        let profile = ProfileModel(supabase: Supabase(auth: auth, send: server.send), phone: phone,
                                   signOut: { signOuts += 1 })

        let gone = await profile.deleteAccount()

        XCTAssertTrue(gone)
        XCTAssertEqual(signOuts, 1)
        XCTAssertEqual(server.requests.map { $0.url!.path }, ["/functions/v1/delete-account"])
        XCTAssertFalse(profile.deleteFailed)
        XCTAssertEqual(profile.deleteFailures, 0)
        XCTAssertFalse(profile.deletingAccount)
    }

    /// No signal: you stay signed in, the line shows and the button shakes; another try clears the
    /// line and finishes the job.
    func testAFailedDeleteStaysSignedInAndCanBeTriedAgain() async {
        var signOuts = 0
        let profile = ProfileModel(supabase: Supabase(auth: auth, send: server.send), phone: phone,
                                   signOut: { signOuts += 1 })
        server.failure = URLError(.notConnectedToInternet)

        let gone = await profile.deleteAccount()

        XCTAssertFalse(gone)
        XCTAssertEqual(signOuts, 0)
        XCTAssertTrue(profile.deleteFailed)
        XCTAssertEqual(profile.deleteFailures, 1)
        XCTAssertFalse(profile.deletingAccount)

        server.failure = nil
        let again = await profile.deleteAccount()

        XCTAssertTrue(again)
        XCTAssertEqual(signOuts, 1)
        XCTAssertFalse(profile.deleteFailed)
        XCTAssertEqual(profile.deleteFailures, 1)
    }

    /// An account made with Apple (BP app onboarding 59): Apple's sheet is asked first, and its fresh code goes with
    /// the delete. The sheet's X keeps the account with no line; any other no is a failed delete with nothing sent.
    func testAnAppleAccountsDeleteCarriesApplesFreshCode() async throws {
        var signOuts = 0
        let profile = ProfileModel(supabase: Supabase(auth: auth, send: server.send), phone: phone,
                                   signOut: { signOuts += 1 })

        let kept = await profile.deleteAccount(askApple: { throw ASAuthorizationError(.canceled) })
        XCTAssertFalse(kept)
        XCTAssertFalse(profile.deleteFailed, "the X says nothing")
        XCTAssertTrue(server.requests.isEmpty, "the X keeps the account")

        let gone = await profile.deleteAccount(askApple: { Data("apple-code".utf8) })
        XCTAssertTrue(gone)
        XCTAssertEqual(signOuts, 1)
        XCTAssertFalse(profile.deleteFailed)
        let request = try XCTUnwrap(server.requests.first)
        XCTAssertEqual(request.url?.path, "/functions/v1/delete-account")
        XCTAssertEqual(body(request), ["apple_code": "apple-code"])

        // No Apple Account on the phone: the sheet fails, and the delete still goes, without Apple's code.
        let stillGone = await profile.deleteAccount(askApple: { throw ASAuthorizationError(.failed) })
        XCTAssertTrue(stillGone)
        XCTAssertFalse(profile.deleteFailed)
        XCTAssertEqual(signOuts, 2)
        XCTAssertEqual(server.requests.count, 2)
        XCTAssertEqual(body(server.requests[1]), [:])
    }

    /// The one delete (BP app codebase-health-5 01), as Settings, "No account found" and under 13's Close ask it: Apple's
    /// code goes with it when there is one, and once the account is gone the screen's own move runs, then the phone
    /// signs out.
    func testTheOneDeleteSendsApplesCodeWhenThereIsOne() async {
        var steps: [String] = []
        let profile = ProfileModel(supabase: Supabase(auth: auth, send: server.send), phone: phone,
                                   signOut: { steps.append("sign out") })

        let gone = await profile.deleteAccount(appleCode: "apple-code") { steps.append("the screen's move") }
        XCTAssertTrue(gone)
        XCTAssertEqual(steps, ["the screen's move", "sign out"])

        let goneWithout = await profile.deleteAccount(appleCode: nil)
        XCTAssertTrue(goneWithout)
        XCTAssertEqual(steps.count, 3)

        XCTAssertEqual(server.requests.map { $0.url!.path }, Array(repeating: "/functions/v1/delete-account", count: 2))
        XCTAssertEqual(server.requests.map(body), [["apple_code": "apple-code"], [:]])
    }

    /// A code Apple turns down (it is good for about 5 minutes) is the server's 409: the delete goes once more
    /// without it, so the account still goes. With no code sent, a 409 is a no like any other.
    func testACodeAppleTurnsDownGoesAgainWithoutIt() async {
        var signOuts = 0
        let server = server
        server.answers["delete-account"] = FakeServer.Answer(status: 409, body: #"{"ok":false,"apple":"stale"}"#)
        let send = Supabase.Send { @MainActor request in
            // Only the try that carries the code is turned down.
            if request.httpBody.map({ String(decoding: $0, as: UTF8.self) }) == "{}" { server.answers["delete-account"] = nil }
            return try await server.send.run(request)
        }
        let profile = ProfileModel(supabase: Supabase(auth: auth, send: send), phone: phone, signOut: { signOuts += 1 })

        let gone = await profile.deleteAccount(appleCode: "old-code")

        XCTAssertTrue(gone)
        XCTAssertEqual(signOuts, 1)
        XCTAssertEqual(server.requests.map(body), [["apple_code": "old-code"], [:]])

        server.answers["delete-account"] = FakeServer.Answer(status: 409, body: #"{"ok":false}"#)
        let plain = ProfileModel(supabase: Supabase(auth: auth, send: server.send), phone: phone, signOut: { signOuts += 1 })
        let kept = await plain.deleteAccount(appleCode: nil)

        XCTAssertFalse(kept)
        XCTAssertEqual(signOuts, 1)
        XCTAssertEqual(server.requests.count, 3, "one try, no second")
    }

    /// Not gone, whichever screen asked (under 13's Close too: Jesse's pick A, 2026-12-23): no signal, the server's
    /// no, or a no on the try without Apple's code all leave the account signed in, to try again.
    func testADeleteThatDidNotGoStaysSignedIn() async {
        var signOuts = 0
        let profile = ProfileModel(supabase: Supabase(auth: auth, send: server.send), phone: phone,
                                   signOut: { signOuts += 1 })

        server.failure = URLError(.notConnectedToInternet)
        let offline = await profile.deleteAccount(appleCode: nil) { XCTFail("not gone: the screen stays") }
        XCTAssertFalse(offline)

        server.failure = nil
        server.answers["delete-account"] = FakeServer.Answer(status: 502, body: #"{"ok":false}"#)
        let refused = await profile.deleteAccount(appleCode: "apple-code")
        XCTAssertFalse(refused)
        XCTAssertEqual(server.requests.count, 2, "only a 409 goes again")

        server.answers["delete-account"] = FakeServer.Answer(status: 409, body: #"{"ok":false,"apple":"stale"}"#)
        let twice = await profile.deleteAccount(appleCode: "old-code")
        XCTAssertFalse(twice)
        XCTAssertEqual(server.requests.count, 4, "the try without the code is the last")

        XCTAssertEqual(signOuts, 0)
        XCTAssertFalse(profile.deleteFailed, "Settings' line is Settings' to show")

        server.answers["delete-account"] = nil
        let gone = await profile.deleteAccount(appleCode: nil)
        XCTAssertTrue(gone)
        XCTAssertEqual(signOuts, 1)
    }

    private func body(_ request: URLRequest) -> [String: String]? {
        request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: String]
    }

    /// The read keeps your name and Interests on the phone, so the next launch opens on them; signing
    /// out forgets them.
    func testThePhoneKeepsNameAndInterestsUntilSignOut() async {
        server.answers["town_profiles"] = row("a", photo: "photo-a")
        await model().read()

        let next = model()
        XCTAssertEqual(next.displayName, "Avery Lund")
        XCTAssertEqual(next.avatarUrl, "photo-a", "the round button's photo from the first frame (you-tab 17)")
        XCTAssertEqual(next.interestIds, ["coffee"])
        XCTAssertEqual(Interests.get(phone), ["coffee"])

        phone.set(["faith"], forKey: OnboardingStore.interestsKey)   // picks from a flow finished here
        ProfileModel.forget(phone)
        XCTAssertNil(Interests.displayName(phone))
        XCTAssertNil(phone.string(forKey: Interests.avatarKey))
        XCTAssertEqual(Interests.get(phone), [])
        XCTAssertEqual(OnboardingStore(defaults: phone).interests, [], "the next account's flow starts empty")
    }

    /// Onboarding's finish hands its name and picks over before any save, and the stamp shows the
    /// date it landed.
    func testOnboardingAnswersAreYoursAtOnce() async {
        let onboarding = OnboardingStore(defaults: phone)
        onboarding.name = "Avery"
        onboarding.interests = ["faith", "coffee"]
        onboarding.finish()
        let profile = model()

        let finishing = profile.finished(onboarding)
        XCTAssertEqual(profile.displayName, "Avery", "at once, before anything lands")
        XCTAssertEqual(Interests.get(phone), ["faith", "coffee"])
        XCTAssertEqual(Interests.displayName(phone), "Avery")

        await finishing.value
        XCTAssertNotNil(profile.onboardedAt)
        XCTAssertEqual(reads, 0)
    }

    /// A finished flow's Profile reaches the account (onboarding 35): the photo's upload, then one
    /// write with the name, the bio and the photo's address, on the row the display name and bio
    /// already live on. Nothing new is stored.
    func testAFinishedFlowSavesNameBioAndPhoto() async {
        let onboarding = OnboardingStore(defaults: phone)
        onboarding.name = " Avery Lund "
        onboarding.bio = " Coffee and lakes. "
        onboarding.photo = Data([1, 2, 3])
        onboarding.finish()
        let profile = model()

        await profile.finished(onboarding).value

        let uploads = server.requests.filter { $0.url!.path.contains("/storage/") }
        XCTAssertEqual(uploads.count, 1, "the photo goes up once")
        let rows = server.requests.filter { $0.httpMethod == "POST" && $0.url!.path.hasSuffix("town_profiles") }
            .compactMap { $0.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } }
        let saved = rows.first { $0["display_name"] != nil }
        XCTAssertEqual(saved?["display_name"] as? String, "Avery Lund")
        XCTAssertEqual(saved?["bio"] as? String, "Coffee and lakes.")
        XCTAssertTrue((saved?["avatar_url"] as? String)?.contains("/avatars/a/avatar-") == true)
        XCTAssertEqual(profile.displayName, "Avery Lund")
        XCTAssertEqual(profile.bio, "Coffee and lakes.")
        XCTAssertFalse(onboarding.answersPending)
    }

    /// The one save Edit profile sends, as the server got it.
    private var savedRow: [String: Any]? {
        server.requests.last { $0.httpMethod == "POST" && $0.url!.path.hasSuffix("town_profiles") }
            .flatMap { $0.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } }
    }

    /// Break-it 02: Save tapped before your row was read (offline, a slow signal), with only the name
    /// changed, sends the name alone: the photo, bio and Interests it never read stay on the account.
    func testASaveBeforeTheReadSendsOnlyWhatChanged() async {
        let profile = model()

        let problem = await profile.save(name: "Avery", image: nil, interests: profile.interestIds, bio: profile.bio)

        XCTAssertNil(problem)
        let row = savedRow
        XCTAssertEqual(row?["display_name"] as? String, "Avery")
        XCTAssertNil(row?["avatar_url"], "the photo never read stays")
        XCTAssertNil(row?["bio"], "the bio never read stays")
        XCTAssertNil(row?["interests"], "the Interests never read stay")
    }

    /// Break-it 37: a saved name past Edit profile's old 24 letters opens whole, and a save that changes only the
    /// bio sends no name, so the name stays as it was.
    func testALongSavedNameOpensWholeAndABioOnlySaveKeepsIt() async {
        let long = "Mary Elizabeth Schwartzberg"
        server.answers["town_profiles"] = FakeServer.Answer(body: """
            [{"user_id":"a","display_name":"\(long)","avatar_url":"photo-a","interests":["coffee"],
              "onboarded_at":"2026-10-01T12:00:00Z","created_at":"2026-09-01T12:00:00Z"}]
            """)
        let profile = model()
        await profile.read()
        let shown = ProfileModel.typedName(profile.displayName, saved: profile.displayName)
        XCTAssertEqual(shown, long, "Edit profile's box opens on the whole name")

        let problem = await profile.save(name: shown, image: nil, interests: ["coffee"], bio: "Coffee and lakes.")

        XCTAssertNil(problem)
        XCTAssertEqual(savedRow?["bio"] as? String, "Coffee and lakes.")
        XCTAssertNil(savedRow?["display_name"], "the name was not changed, so it is not sent")
        XCTAssertEqual(profile.displayName, long)
    }

    /// A new name stops at 80 letters, onboarding's limit; a saved name is never cut, however long, and a letter
    /// fixed in it keeps the rest.
    func testATypedNameStopsAt80Letters() {
        XCTAssertEqual(ProfileModel.typedName(String(repeating: "a", count: 81), saved: "Avery"),
                       String(repeating: "a", count: 80))
        XCTAssertEqual(ProfileModel.typedName("Mary Elizabeth Schwartzberg"), "Mary Elizabeth Schwartzberg")
        let old = String(repeating: "b", count: 100)
        XCTAssertEqual(ProfileModel.typedName(old, saved: old), old)
        XCTAssertEqual(ProfileModel.typedName("c" + old.dropFirst(), saved: old), "c" + old.dropFirst())
        XCTAssertEqual(ProfileModel.typedName(old + "c", saved: old), old, "it can't grow past its own length")
    }

    /// A bio cleared on purpose, once read, is still cleared; the photo stays.
    func testABioClearedAfterTheReadIsCleared() async {
        server.answers["town_profiles"] = FakeServer.Answer(body: """
            [{"user_id":"a","display_name":"Avery Lund","avatar_url":"photo-a","interests":["coffee"],
              "bio":"Coffee and lakes.","onboarded_at":"2026-10-01T12:00:00Z","created_at":"2026-09-01T12:00:00Z"}]
            """)
        let profile = model()
        await profile.read()
        XCTAssertEqual(profile.bio, "Coffee and lakes.")

        _ = await profile.save(name: "Avery Lund", image: nil, interests: ["coffee"], bio: "")

        XCTAssertTrue(savedRow?["bio"] is NSNull, "\(savedRow ?? [:])")
        XCTAssertNil(savedRow?["avatar_url"])
        XCTAssertEqual(profile.bio, "")
        XCTAssertEqual(profile.avatarUrl, "photo-a")
    }

    /// The bio is kept on the phone as the name and photo are, so You shows it offline; another
    /// account or a sign-out never gets it.
    func testThePhoneKeepsTheBio() async {
        server.answers["town_profiles"] = FakeServer.Answer(body: """
            [{"user_id":"a","display_name":"Avery Lund","avatar_url":"photo-a","interests":["coffee"],
              "bio":"Coffee and lakes.","onboarded_at":"2026-10-01T12:00:00Z","created_at":"2026-09-01T12:00:00Z"}]
            """)
        await model().read()

        let next = model()
        XCTAssertEqual(next.bio, "Coffee and lakes.", "offline, before any read")
        auth.userId = "b"
        next.accountChanged()
        XCTAssertEqual(next.bio, "")
        ProfileModel.forget(phone)
        XCTAssertNil(phone.string(forKey: Interests.bioKey))
    }

    /// Edit profile has no cover (BP app profile-left 01): a save uploads only the photo and its upsert
    /// carries no cover, so the one a neighbour picked before stays stored, untouched.
    func testASaveSendsNoCover() async {
        let profile = model()

        let problem = await profile.save(name: "Avery Lund", image: photo(), interests: ["coffee"], bio: "Coffee and lakes.")

        XCTAssertNil(problem)
        let uploads = server.requests.filter { $0.url!.path.contains("/storage/") }.map { $0.url!.lastPathComponent }
        XCTAssertEqual(uploads.count, 1, "the photo alone goes up")
        XCTAssertTrue(uploads.allSatisfy { $0.hasPrefix("avatar-") }, "\(uploads)")
        let saved = server.requests.filter { $0.httpMethod == "POST" && $0.url!.path.hasSuffix("town_profiles") }
            .compactMap { $0.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } }
            .first
        XCTAssertEqual(saved?["bio"] as? String, "Coffee and lakes.")
        XCTAssertNil(saved?["cover_url"], "no cover sent")
    }

    /// No bio typed: none is sent, so nothing already on the account is cleared.
    func testAFlowWithNoBioLeavesTheBioAlone() async {
        let onboarding = OnboardingStore(defaults: phone)
        onboarding.name = "Avery"
        onboarding.finish()

        await model().finished(onboarding).value

        let saved = server.requests.filter { $0.httpMethod == "POST" && $0.url!.path.hasSuffix("town_profiles") }
            .compactMap { $0.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } }
            .first { $0["display_name"] != nil }
        XCTAssertEqual(saved?["display_name"] as? String, "Avery")
        XCTAssertNil(saved?["bio"], "no bio typed, none sent")
    }

    /// A quiet account can't take a bio (only a real one has one), so a flow finished on one keeps the
    /// bio waiting on the phone, and it goes once a real account arrives (onboarding 35's review).
    func testABioWaitsOnThePhoneUntilARealAccountCanTakeIt() async {
        auth.isAnonymous = true
        let onboarding = OnboardingStore(defaults: phone)
        onboarding.name = "Avery"
        onboarding.bio = "Coffee and lakes."
        onboarding.finish()
        let profile = model()

        await profile.finished(onboarding).value
        XCTAssertTrue(onboarding.answersPending, "the bio still waits")

        auth.isAnonymous = false
        server.answers["town_profiles"] = row("a", photo: "photo-a")
        await profile.arrived(onboarding)

        let bios = server.requests.filter { $0.httpMethod == "POST" && $0.url!.path.hasSuffix("town_profiles") }
            .compactMap { $0.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } }
            .compactMap { $0["bio"] as? String }
        XCTAssertEqual(bios, ["Coffee and lakes."])
        XCTAssertFalse(onboarding.answersPending)
    }

    // MARK: - Onboarding's hand-off (codebase-health-2 10)

    private var stamps: [[String: Any]] {
        server.requests.filter { $0.httpMethod == "POST" && $0.url!.path.hasSuffix("town_profiles") }
            .compactMap { $0.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } }
            .filter { $0["onboarded_at"] != nil }
    }

    /// Onboarding finished before the quiet account existed (or offline): nothing goes, the tabs come
    /// up, and the account's arrival stamps it with the picks and takes the birthday off the phone.
    /// Landing after the tabs came up, it reads the Town feed again once, and the tabs stay up.
    func testAFinishMadeOfflineIsStampedWhenAnAccountArrives() async throws {
        auth.userId = nil
        let onboarding = OnboardingStore(defaults: phone)
        onboarding.interests = ["coffee", "faith"]
        onboarding.birthday = try OnboardingAge.day.parse("2001-10-24")
        onboarding.finish()
        let profile = model()

        await profile.finished(onboarding).value
        XCTAssertTrue(server.requests.isEmpty, "no account: nothing goes")
        XCTAssertTrue(profile.answersLanded, "the tabs come up")
        XCTAssertEqual(profile.lateLandings, 0)

        auth.userId = "a"
        profile.accountChanged()
        await profile.arrived(onboarding)

        XCTAssertEqual(stamps.count, 1)
        XCTAssertEqual(stamps.first?["interests"] as? [String], ["coffee", "faith"])
        XCTAssertEqual(stamps.first?["birthday"] as? String, "2001-10-24")
        XCTAssertNil(onboarding.birthday, "on the account, off the phone")
        XCTAssertEqual(profile.lateLandings, 1, "the Town feed reads again, sorted by them")
        XCTAssertTrue(profile.answersLanded, "the tabs stay up")

        await profile.arrived(onboarding)
        XCTAssertEqual(stamps.count, 1, "stamped once")
        XCTAssertEqual(profile.lateLandings, 1, "read again once")
    }

    /// Finished here with an account: the tabs wait for the stamp, which lands in time and isn't late.
    func testAFinishHereWaitsForTheStamp() async {
        let onboarding = OnboardingStore(defaults: phone)
        onboarding.interests = ["coffee"]
        onboarding.finish()
        XCTAssertTrue(onboarding.welcomeOwed, "the Done pill, after Town's first-visit page")
        let profile = model(savesHeld: true)

        let finishing = profile.finished(onboarding)
        while saves.held == 0 { await Task.yield() }
        XCTAssertFalse(profile.answersLanded, "the last screen stays up under the island")
        saves.open()
        await finishing.value

        XCTAssertTrue(profile.answersLanded)
        XCTAssertEqual(stamps.count, 1)
        XCTAssertEqual(profile.lateLandings, 0, "in time for the Town feed's first read")

        profile.forgetOnboarding()
        XCTAssertFalse(profile.answersLanded, "signed out: the next account's finish waits again")
    }

    /// A first launch, before the quiet account exists: nothing is read or stamped, so the launch's
    /// one read is the account's.
    func testNothingGoesBeforeAnAccountExists() async {
        auth.userId = nil
        let onboarding = OnboardingStore(defaults: phone)
        onboarding.finish()
        await model().arrived(onboarding)
        XCTAssertTrue(server.requests.isEmpty)
    }

    /// A reinstall: the account was stamped on another install, so onboarding finishes from the
    /// server's word on the Welcome and nothing is stamped again.
    func testAnAccountStampedElsewhereSkipsOnboarding() async {
        server.answers["town_profiles"] = row("a", photo: "photo-a")
        let onboarding = OnboardingStore(defaults: phone)
        let profile = model()

        await profile.arrived(onboarding)

        XCTAssertTrue(onboarding.finished)
        XCTAssertFalse(onboarding.finishedHere, "no Done island, no wait")
        XCTAssertEqual(stamps.count, 0)
        XCTAssertEqual(profile.lateLandings, 0)
    }

    /// A quiet account kept from before onboarding 27, stamped back then: the Welcome stays up and
    /// the account made next still answers every question (BP app onboarding 27 review).
    func testAQuietAccountsStampDoesntSkipOnboarding() async {
        auth.isAnonymous = true
        server.answers["town_profiles"] = row("a", photo: "photo-a")
        let onboarding = OnboardingStore(defaults: phone)

        await model().arrived(onboarding)

        XCTAssertFalse(onboarding.finished)
        XCTAssertEqual(stamps.count, 0)
    }
}

/// Holds each request that waits on it until `open`.
@MainActor
private final class Gate {
    private var waiting: [CheckedContinuation<Void, Never>] = []
    var held: Int { waiting.count }

    func wait() async { await withCheckedContinuation { waiting.append($0) } }

    func open() {
        waiting.forEach { $0.resume() }
        waiting = []
    }
}
