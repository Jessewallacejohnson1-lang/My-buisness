//
//  ProfileCheckTests.swift
//  BlockPartyTests — a name, photo or bio waits for the two checks before anyone sees it (BP app break-it 33):
//  Edit profile's Save waits for their answer, a no keeps what was shown and says why, and onboarding's answers
//  and Contacts' requests wait for it too. The fake server stands in for the row and for `moderate-post`.
//

import XCTest
@testable import BlockParty

@MainActor
final class ProfileCheckTests: XCTestCase {
    private lazy var auth = FakeTokenProvider(userId: "a")
    private lazy var server = FakeServer()
    private lazy var phone: UserDefaults = {
        let name = "ProfileCheckTests.\(UUID().uuidString)"
        addTeardownBlock { UserDefaults(suiteName: name)?.removePersistentDomain(forName: name) }
        return UserDefaults(suiteName: name)!
    }()

    private static let no = "That name isn't right for Block Party. Try another one."

    private func model() -> ProfileModel {
        ProfileModel(supabase: Supabase(auth: auth, send: server.send), phone: phone, signOut: {})
    }

    private func checks(_ status: Int = 200, ok: Bool = true, reason: String = "") {
        server.answers["moderate-post"] = FakeServer.Answer(status: status, body: #"{"ok":\#(ok),"reason":"\#(reason)"}"#)
    }

    /// The paths asked, in order, after the version: `town_profiles`, `moderate-post`.
    private var asked: [String] { server.requests.map { $0.url!.path.components(separatedBy: "/v1/").last ?? "" } }
    private var checksAsked: Int { asked.filter { $0 == "moderate-post" }.count }

    /// Both checks say yes: Save waited for them, and the new name is yours on the phone.
    func testSaveWaitsForTheChecksAndAYesShowsTheName() async {
        checks()
        let profile = model()

        let problem = await profile.save(name: "Avery Lund", image: nil, interests: [])

        XCTAssertNil(problem)
        XCTAssertEqual(asked, ["town_profiles", "moderate-post"])
        XCTAssertEqual(server.lastBody as? [String: Bool], ["profile": true])
        XCTAssertEqual(profile.displayName, "Avery Lund")
        XCTAssertEqual(Interests.displayName(phone), "Avery Lund")
    }

    /// A no: the line is the checks' own reason, the name and bio shown before stay, on the phone too, and the
    /// Interests saved with them are kept (they need no check).
    func testANoKeepsWhatWasShownAndSaysWhy() async {
        checks()
        let profile = model()
        _ = await profile.save(name: "Avery Lund", image: nil, interests: ["coffee"], bio: "Coffee and lakes.")
        checks(ok: false, reason: Self.no)

        let problem = await profile.save(name: "Bad Name", image: nil, interests: ["coffee", "faith"], bio: "Worse.")

        XCTAssertEqual(problem, .refused(Self.no))
        XCTAssertEqual(problem?.line, Self.no)
        XCTAssertEqual(profile.displayName, "Avery Lund")
        XCTAssertEqual(profile.bio, "Coffee and lakes.")
        XCTAssertEqual(Interests.displayName(phone), "Avery Lund")
        XCTAssertEqual(profile.interestIds, ["coffee", "faith"])
    }

    /// No answer from the checks, a newer save that outran them, the day's limit, and a no without words: each has
    /// its own line, and nothing new shows.
    func testNoAnswerTheLimitAndANoWithoutWords() async {
        let profile = model()
        for (status, want) in [(502, ProfileModel.SaveProblem.unchecked), (409, .unchecked), (429, .limit)] {
            checks(status, ok: false)
            let problem = await profile.save(name: "Avery Lund", image: nil, interests: [])
            XCTAssertEqual(problem, want, "\(status)")
        }
        XCTAssertEqual(ProfileModel.SaveProblem.unchecked.line, "Couldn't check that. Try again.")
        XCTAssertEqual(ProfileModel.SaveProblem.limit.line, "You've hit today's limit.")
        XCTAssertEqual(profile.displayName, "")

        checks(ok: false)
        let silent = await profile.save(name: "Avery Lund", image: nil, interests: [])
        XCTAssertEqual(silent?.line, "That can't be shown as it is.")
    }

    /// Interests alone, or a bio taken off, wait for nothing: no check is asked.
    func testInterestsAndAClearAskNoCheck() async {
        checks()
        let profile = model()
        _ = await profile.save(name: "", image: nil, interests: [], bio: "Coffee and lakes.")
        XCTAssertEqual(checksAsked, 1)

        let problem = await profile.save(name: "", image: nil, interests: ["coffee"], bio: "")

        XCTAssertNil(problem)
        XCTAssertEqual(checksAsked, 1, "none for the Interests or the cleared bio")
        XCTAssertEqual(profile.bio, "")
        XCTAssertEqual(profile.interestIds, ["coffee"])
    }

    /// A quiet account's name stays its own on the phone with no check (the checks answer only a real account),
    /// and is asked about at the first launch as a real one.
    func testAQuietAccountsNameIsCheckedOnceTheAccountIsReal() async {
        checks()
        auth.isAnonymous = true
        let profile = model()

        let problem = await profile.save(name: "Sam", image: nil, interests: [])
        XCTAssertNil(problem)
        XCTAssertEqual(profile.displayName, "Sam")
        XCTAssertEqual(checksAsked, 0)

        auth.isAnonymous = false
        await profile.arrived(OnboardingStore(defaults: phone))
        XCTAssertEqual(checksAsked, 1)
        await profile.arrived(OnboardingStore(defaults: phone))
        XCTAssertEqual(checksAsked, 1, "answered: not asked again")
    }

    /// A check that got no answer is asked again at the next launch; its no takes the name off the phone and
    /// waits for Edit profile, which shows it once.
    func testAnUnansweredCheckIsAskedAgainAtTheNextLaunch() async {
        checks(502, ok: false)
        auth.isAnonymous = true
        let quiet = model()
        _ = await quiet.save(name: "Bad Name", image: nil, interests: [])
        auth.isAnonymous = false
        let profile = model()
        XCTAssertEqual(profile.displayName, "Bad Name")

        await profile.arrived(OnboardingStore(defaults: phone))
        XCTAssertEqual(checksAsked, 1)
        XCTAssertEqual(profile.displayName, "Bad Name", "no answer yet")

        checks(ok: false, reason: Self.no)
        await profile.arrived(OnboardingStore(defaults: phone))
        XCTAssertEqual(checksAsked, 2)
        XCTAssertEqual(profile.displayName, "")
        XCTAssertNil(Interests.displayName(phone))
        XCTAssertEqual(profile.takeHeldReason(), Self.no)
        XCTAssertNil(profile.takeHeldReason(), "shown once")
    }

    /// Onboarding's name and photo wait for the checks, and Contacts' requests wait for the name: with no answer
    /// nothing is sent, and the next launch sends the answers again, then the requests.
    func testOnboardingsRequestsWaitForTheChecks() async {
        checks(502, ok: false)
        let onboarding = OnboardingStore(defaults: phone)
        onboarding.name = "Avery Lund"
        onboarding.toggleRequest("neighbour-1")
        onboarding.finish()
        let profile = model()

        await profile.finished(onboarding).value
        XCTAssertEqual(checksAsked, 1)
        XCTAssertEqual(onboarding.requests, ["neighbour-1"], "waiting for the name")
        XCTAssertFalse(asked.contains { $0.hasPrefix("rpc/") && $0.contains("friend") })

        checks()
        await profile.arrived(onboarding)
        XCTAssertEqual(onboarding.requests, [], "sent once the name shows")
        XCTAssertEqual(profile.displayName, "Avery Lund")
    }

    /// A no to onboarding's name: the phone stops calling it yours, the answers aren't sent again, and Edit profile
    /// has the reason.
    func testARefusedOnboardingNameLeavesThePhone() async {
        checks(ok: false, reason: Self.no)
        let onboarding = OnboardingStore(defaults: phone)
        onboarding.name = "Bad Name"
        onboarding.finish()
        let profile = model()

        await profile.finished(onboarding).value

        XCTAssertEqual(profile.displayName, "")
        XCTAssertNil(Interests.displayName(phone))
        XCTAssertEqual(checksAsked, 1)
        await profile.arrived(onboarding)
        XCTAssertEqual(checksAsked, 1, "the refused answers don't go again")
        XCTAssertEqual(profile.takeHeldReason(), Self.no)
    }
}
