//
//  BusinessClaimTests.swift
//  BlockPartyTests — the business setup's steps as the server answers them (BP app business-accounts 03): the email
//  code links, a wrong code stays, a Place with no email of its own waits for Jesse, and an email that can't go waits
//  too. Plus what a business sign-up skips in onboarding.
//

import XCTest
@testable import BlockParty

@MainActor
final class BusinessClaimTests: XCTestCase {
    private let badHabit = PlaceMatch(entryId: "bad-habit-brewing", name: "Bad Habit Brewing", address: "25 College Ave N",
                                      logoUrl: nil, emailDomain: "badhabitbeer.com")

    private func flow(_ server: FakeServer, start: OwnerModel.Setup) -> ClaimFlow {
        ClaimFlow(api: ClaimAPI(db: Supabase(auth: FakeTokenProvider(userId: "me"), send: server.send)), start: start)
    }

    private func called(_ server: FakeServer) -> [String] {
        server.requests.compactMap { $0.url?.lastPathComponent }
    }

    func testFindThenTheEmailCodeLinks() async {
        let server = FakeServer()
        server.answers["rpc/match_places"] = .init(body: """
            [{"entry_id":"bad-habit-brewing","name":"Bad Habit Brewing","address":"25 College Ave N, St Joseph, MN",
              "logo_url":null,"email_domain":"badhabitbeer.com","phone_match":false}]
            """)
        server.answers["rpc/send_claim_code"] = .init(body: #""owner@badhabitbeer.com""#)
        server.answers["rpc/check_claim_code"] = .init(body: #""linked""#)
        let flow = flow(server, start: .find)
        flow.query = "bad habit"
        await flow.search()
        XCTAssertEqual(flow.matches?.map(\.entryId), ["bad-habit-brewing"])
        flow.pick(flow.matches![0])
        XCTAssertEqual(flow.step, .match, "Is this your business? first, with its picture and name")
        flow.confirm()
        XCTAssertEqual(flow.step, .confirm)
        flow.local = " Owner@badhabitbeer.com"
        await flow.send()
        XCTAssertEqual(flow.step, .code)
        XCTAssertEqual(flow.sentTo, "owner@badhabitbeer.com")
        XCTAssertEqual((server.lastBody as? [String: String])?["p_local"], "Owner", "only the part before the @ goes")
        flow.code = "123 456"
        await flow.check()
        XCTAssertEqual(flow.step, .linked)
        XCTAssertEqual(called(server), ["match_places", "match_pages", "claim_place", "send_claim_code", "check_claim_code"])
    }

    func testAnOrganizerPageIsFoundAndClaimedAsAPage() async throws {
        let server = FakeServer()
        server.answers["rpc/match_pages"] = .init(body: """
            [{"entry_id":"9f0c","name":"Millstream Arts Festival","address":"Arts festival","logo_url":null,
              "email_domain":null,"phone_match":false,"page":true}]
            """)
        let flow = flow(server, start: .find)
        flow.query = "millstream"
        await flow.search()
        let festival = try XCTUnwrap(flow.matches?.first)
        XCTAssertTrue(festival.isPage)
        flow.pick(festival)
        flow.back()
        XCTAssertEqual(flow.step, .find, "No goes back to the list")
        flow.pick(festival)
        flow.confirm()
        await flow.request()
        XCTAssertEqual(flow.step, .waiting)
        XCTAssertEqual(called(server).last, "claim_page")
        XCTAssertEqual((server.lastBody as? [String: String])?["p_page"], "9f0c")
    }

    func testAWrongCodeStaysAndShakes() async {
        let server = FakeServer()
        server.answers["rpc/check_claim_code"] = .init(body: #""wrong""#)
        let flow = flow(server, start: .place(badHabit))
        flow.code = "000000"
        await flow.check()
        XCTAssertEqual(flow.step, .confirm)
        XCTAssertEqual(flow.wrongs, 1)
        XCTAssertEqual(flow.line, "That code didn't work.")
    }

    func testNoEmailOfItsOwnSendsARequestThatWaits() async {
        let server = FakeServer()
        let flow = flow(server, start: .place(PlaceMatch(entryId: "salon", name: "Salon", address: nil, logoUrl: nil,
                                                         emailDomain: nil)))
        XCTAssertEqual(flow.step, .confirm, "a Place page's line starts at Confirm")
        await flow.request()
        XCTAssertEqual(flow.step, .waiting)
        XCTAssertEqual(called(server), ["claim_place"])
        XCTAssertNil((server.lastBody as? [String: Any])?["p_typed"], "nothing was typed from a Place page")
    }

    func testAnEmailThatCantGoWaitsForJesse() async {
        let server = FakeServer()
        server.answers["rpc/send_claim_code"] = .init(status: 400, body: #"{"message":"claim_email_failed: 500 down"}"#)
        let flow = flow(server, start: .place(badHabit))
        flow.local = "owner"
        await flow.send()
        XCTAssertEqual(flow.step, .waiting)
        XCTAssertNil(flow.line)
    }

    func testARefusalSaysWhyOnTheSameStep() async {
        let server = FakeServer()
        server.answers["rpc/claim_place"] = .init(status: 400, body: #"{"message":"claim_taken"}"#)
        let flow = flow(server, start: .place(badHabit))
        await flow.send()
        XCTAssertEqual(flow.step, .confirm)
        XCTAssertEqual(flow.line, "This business already has an owner.")
    }

    func testTheEmailBoxTakesThePartBeforeTheAt() {
        XCTAssertEqual(ClaimAPI.local(" jo hn@x.com"), "john")
        XCTAssertEqual(ClaimAPI.local("owner"), "owner")
    }

    // Onboarding: a business sign-up.

    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: "BusinessClaimTests")!
        defaults.removePersistentDomain(forName: "BusinessClaimTests")
    }

    private func day(_ s: String) -> Date { try! OnboardingAge.day.parse(s) }

    private func onBirthday(_ birthday: String) -> OnboardingStore {
        // A fresh phone each time: a store reads back the last one's saved step and birthday.
        defaults.removePersistentDomain(forName: "BusinessClaimTests")
        let store = OnboardingStore(defaults: defaults)
        store.open(.create)
        store.created()
        while store.step != .birthday { store.next() }
        store.birthday = day(birthday)
        store.next(now: day("2026-12-06"))
        return store
    }

    func testAnAdultIsAskedAfterBirthdayAndYesGoesInToTheSetupOnce() {
        let store = onBirthday("1990-05-01")
        XCTAssertTrue(store.askingBusiness)
        XCTAssertEqual(store.step, .birthday, "the page sits over Birthday, its dash still Birthday's")
        XCTAssertEqual(store.screen, .business)
        let yes = store.nextBar(form: AccountForm(), suggestions: nil)
        XCTAssertEqual(yes.title, "Yes")
        XCTAssertTrue(yes.allowed)
        store.answerBusiness(true)
        XCTAssertFalse(store.askingBusiness)
        XCTAssertEqual(store.step, .alerts, "no interests, places or friends: the alerts ask, then its page (notifications 05)")
        store.answeredAlerts()
        XCTAssertTrue(store.finished, "a business finds its page instead")
        XCTAssertTrue(OnboardingStore.takeSetup(defaults))
        XCTAssertFalse(OnboardingStore.takeSetup(defaults), "once")
    }

    func testNoGoesOnAsANeighbourAndIsNotAskedAgain() {
        let store = onBirthday("1990-05-01")
        store.answerBusiness(false, now: day("2026-12-06"))
        XCTAssertEqual(store.step, .interests)
        XCTAssertFalse(OnboardingStore.takeSetup(defaults))
        store.back()
        store.next(now: day("2026-12-06"))
        XCTAssertFalse(store.askingBusiness, "Back then Next asks nothing")
        XCTAssertEqual(store.step, .interests)
    }

    /// Sign-up asks 18 and up; 13 to 17 go on to Interests and can still run a page from the app (Jesse,
    /// 2026-12-07, BP app launch-ready 27). An Owner stays 13 or older.
    func testOnlyEighteenAndUpAreAsked() {
        XCTAssertTrue(onBirthday("2008-12-06").askingBusiness, "18 today")
        let teen = onBirthday("2008-12-07")
        XCTAssertFalse(teen.askingBusiness, "a day short of 18")
        XCTAssertEqual(teen.step, .interests)
        XCTAssertFalse(onBirthday("2012-05-01").askingBusiness)
    }

    func testBackFromThePageIsBirthdayAndNextAsksAgain() {
        let store = onBirthday("1990-05-01")
        store.notBusiness()
        XCTAssertFalse(store.askingBusiness)
        XCTAssertEqual(store.screen, .step(.birthday))
        XCTAssertFalse(store.forward)
        store.next(now: day("2026-12-06"))
        XCTAssertEqual(store.screen, .business, "not answered yet, so asked again")
        store.reset()
        XCTAssertNotEqual(store.screen, .business, "a fresh start drops the page")
    }

    func testUnder13StopsBeforeTheQuestion() {
        let store = onBirthday("2015-05-01")
        XCTAssertFalse(store.askingBusiness)
        XCTAssertTrue(store.tooYoung)
    }
}
