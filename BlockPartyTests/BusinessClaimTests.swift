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
        XCTAssertEqual(flow.step, .match, "Is this yours? first, with its picture and name")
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

    /// five-tabs 17: an Owner reopened on Insights keeps it until the Claim is read, answered or failed, and an
    /// account change asks again.
    func testTheClaimCountsAsReadOnceAsked() async {
        let server = FakeServer()
        server.answers["place_claims"] = .init(status: 500, body: "")
        let owner = OwnerModel(supabase: Supabase(auth: FakeTokenProvider(userId: "me"), send: server.send), search: searched())
        XCTAssertFalse(owner.read)
        await owner.refresh()
        XCTAssertTrue(owner.read, "a failed read still counts: no Insights tab waits forever")
        owner.accountChanged()
        XCTAssertFalse(owner.read)
    }

    /// business-accounts 15: the Place you run shows its Town card's mark (`place_mark`) in Switch, New post and a post
    /// on its way, not Search's logo, which Holistic Flower Farm lacks; a page shows its photo; no answer, the letter.
    func testThePlaceYouRunShowsItsCardsMark() async {
        let server = FakeServer()
        server.answers["place_claims"] = .init(body: #"[{"target":"holistic-flower-farm","state":"linked","kind":"place"}]"#)
        server.answers["rpc/place_mark"] = .init(body: #"{"url":"https://x/holistic-logo.png","kind":"logo","hue":null}"#)
        let owner = OwnerModel(supabase: Supabase(auth: FakeTokenProvider(userId: "me"), send: server.send), search: searched())
        await owner.refresh()
        let logo = PlacePicture(url: URL(string: "https://x/holistic-logo.png")!, kind: .logo)
        XCTAssertEqual(owner.mark, logo)
        XCTAssertEqual((server.lastBody as? [String: String])?["p_entry"], "holistic-flower-farm")
        owner.asPlace = true
        defer { owner.asPlace = false }
        XCTAssertEqual(owner.actingAs?.mark, logo, "New post and the post on its way take it")

        server.answers["rpc/place_mark"] = .init(body: "null")
        await owner.refresh()
        XCTAssertEqual(owner.linked?.target, "holistic-flower-farm", "no picture keeps the Place")
        XCTAssertNil(owner.mark, "its letter")
        server.answers["place_claims"] = .init(body: #"[{"target":"holistic-flower-farm","state":"waiting","kind":"place"}]"#)
        server.answers["rpc/place_mark"] = .init(body: #"{"url":"https://x/holistic-logo.png","kind":"logo","hue":null}"#)
        await owner.refresh()
        XCTAssertNil(owner.mark, "waiting: never posts as it")
        XCTAssertEqual(owner.mine?.face, logo, "but You shows it while Jesse checks")

        // codebase-health-4 01: a page you run reads its mark by the one rule too (`page_mark`), a logo or a photo.
        server.answers["place_claims"] = .init(body: #"[{"target":"9f0c","state":"linked","kind":"page"}]"#)
        server.answers["town_pages"] = .init(body: #"[{"name":"Millstream Arts Festival"}]"#)
        server.answers["rpc/page_mark"] = .init(body: #"{"url":"https://x/fest-logo.png","kind":"logo","hue":30}"#)
        await owner.refresh()
        XCTAssertEqual(owner.mark?.url, URL(string: "https://x/fest-logo.png"))
        XCTAssertEqual(owner.mark?.kind, .logo)
        XCTAssertEqual((server.lastBody as? [String: String])?["p_page"], "9f0c")
        XCTAssertEqual(owner.linked?.name, "Millstream Arts Festival")
        server.answers["rpc/page_mark"] = .init(body: #"{"url":null,"kind":null}"#)
        await owner.refresh()
        XCTAssertNil(owner.mark, "no picture: its letter")
    }

    /// codebase-health-4 01: the setup's Find draws a match's picture by its kind, so a logo only in a Place's photos is
    /// a logo, not a photo cut to a circle; no picture, its letter.
    func testAMatchsPictureKeepsItsKind() throws {
        let rows = try Supabase.decode(Data(#"[{"entry_id":"a","name":"A","logo_url":"https://x/a.png","picture_kind":"logo"},{"entry_id":"b","name":"B","logo_url":"https://x/b.jpg","picture_kind":"photo"},{"entry_id":"c","name":"C","logo_url":null,"picture_kind":null}]"#.utf8), as: [PlaceMatch].self)
        XCTAssertEqual(rows.map { $0.picture?.kind }, [.logo, .photo, nil])
        XCTAssertEqual(rows[0].picture?.url, URL(string: "https://x/a.png"))
    }

    /// Backlog 20: Find puts a name that starts with what was typed over one that only holds it, else keeps the order.
    func testFindPutsANameThatStartsWithTheTypedLettersFirst() {
        let rows = ["Heartland Door Sales", "St. Joseph Off-Sale Liquor", "Sal's Bar & Grill", "Salon Élan"].map {
            PlaceMatch(entryId: $0, name: $0, address: nil, logoUrl: nil, emailDomain: nil)
        }
        XCTAssertEqual(ClaimAPI.ranked(rows, typed: "sal ").map(\.name),
                       ["Sal's Bar & Grill", "Salon Élan", "Heartland Door Sales", "St. Joseph Off-Sale Liquor"])
        XCTAssertEqual(ClaimAPI.ranked(rows, typed: "salon elan").map(\.name).first, "Salon Élan", "accents aside")
        XCTAssertEqual(ClaimAPI.ranked(rows, typed: "").map(\.name), rows.map(\.name))
    }

    /// business-accounts 14: switched to your Place, You is its page; switched back or waiting, your Profile; a Place
    /// Search hasn't read waits while Search reads, then falls back to your Profile; an Organizer's is its page.
    func testSwitchedToYourPlaceYouShowsItsPage() async throws {
        let server = FakeServer()
        server.answers["place_claims"] = .init(body: #"[{"target":"bad-habit-brewing","state":"linked","kind":"place"}]"#)
        server.answers["rpc/place_mark"] = .init(body: "null")
        let search = searched()
        let owner = OwnerModel(supabase: Supabase(auth: FakeTokenProvider(userId: "me"), send: server.send), search: search)
        await owner.refresh()

        XCTAssertEqual(owner.youShows, .profile, "not switched: your Profile")
        owner.asPlace = true
        defer { owner.asPlace = false }
        XCTAssertEqual(owner.youShows, .loading, "Search still reading")
        search.show([POI]())
        XCTAssertEqual(owner.youShows, .profile, "Search has no page for it")
        search.show([poi("bad-habit-brewing", "Bad Habit Brewing")])
        let place = try XCTUnwrap(search.items.first { $0.entryId == "bad-habit-brewing" })
        XCTAssertEqual(owner.youShows, .place(place))
        let coldStart = OwnerModel(supabase: Supabase(auth: FakeTokenProvider(userId: "me"), send: server.send), search: search)
        XCTAssertEqual(coldStart.youShows, .loading, "switched on this phone, Claim not read yet: never your Profile first")

        server.answers["place_claims"] = .init(body: #"[{"target":"bad-habit-brewing","state":"waiting","kind":"place"}]"#)
        await owner.refresh()
        XCTAssertEqual(owner.youShows, .profile, "waiting: never switched")

        server.answers["place_claims"] = .init(body: #"[{"target":"9f0c","state":"linked","kind":"page"}]"#)
        server.answers["town_pages"] = .init(body: #"[{"name":"Millstream Arts Festival","picture":null}]"#)
        await owner.refresh()
        owner.asPlace = true
        XCTAssertEqual(owner.youShows, .page(id: "9f0c", name: "Millstream Arts Festival"))
    }

    /// business-accounts 31: Settings' top card is your Place while You shows its page, else you; and after Log out while
    /// switched, the next account, with no Place, opens on its own Profile.
    func testSettingsShowsYourPlaceWhileSwitchedAndTheNextAccountItsOwn() async {
        let server = FakeServer()
        server.answers["place_claims"] = .init(body: #"[{"target":"bad-habit-brewing","state":"linked","kind":"place"}]"#)
        server.answers["rpc/place_mark"] = .init(body: "null")
        let search = searched()
        search.show([poi("bad-habit-brewing", "Bad Habit Brewing")])
        let owner = OwnerModel(supabase: Supabase(auth: FakeTokenProvider(userId: "me"), send: server.send), search: search)
        await owner.refresh()
        XCTAssertNil(owner.pageAs, "not switched: you")
        owner.asPlace = true
        defer { UserDefaults.standard.removeObject(forKey: OwnerModel.asPlaceKey) }
        XCTAssertEqual(owner.pageAs?.name, "Bad Habit Brewing")
        search.show([POI]())
        XCTAssertNil(owner.pageAs, "Search has no page for it: You is your Profile")

        owner.accountChanged()
        server.answers["place_claims"] = .init(body: "[]")
        server.answers["place_proposals"] = .init(body: "[]")
        await owner.refresh()
        search.show([poi("bad-habit-brewing", "Bad Habit Brewing")])
        XCTAssertEqual(owner.youShows, .profile)
        XCTAssertNil(owner.pageAs)
        XCTAssertFalse(owner.asPlace, "nor does it post as the last account's Place")
    }

    /// business-accounts 33: Settings' Remove business lets go of the Place on the server, and only then are you yourself
    /// again; a failure keeps the Place, and claiming it again later doesn't open switched to it.
    func testRemoveBusinessLetsGoOnlyOnceTheServerSaysYes() async throws {
        let server = FakeServer()
        let claim = #"[{"target":"bad-habit-brewing","state":"linked","kind":"place"}]"#
        server.answers["place_claims"] = .init(body: claim)
        server.answers["rpc/place_mark"] = .init(body: "null")
        let owner = OwnerModel(supabase: Supabase(auth: FakeTokenProvider(userId: "me"), send: server.send), search: searched())
        await owner.refresh()
        owner.asPlace = true
        defer { UserDefaults.standard.removeObject(forKey: OwnerModel.asPlaceKey) }

        server.answers["rpc/unlink_place"] = .init(status: 500, body: #"{"message":"down"}"#)
        do {
            try await owner.cancel()
            XCTFail("the server said no")
        } catch {}
        XCTAssertTrue(owner.asPlace, "a failure keeps the Place, still switched to it")

        server.answers["rpc/unlink_place"] = .init(body: "")
        try await owner.cancel()
        XCTAssertEqual(called(server).last, "unlink_place")
        XCTAssertNil(owner.mine)
        XCTAssertEqual(owner.youShows, .profile)
        XCTAssertNil(UserDefaults.standard.string(forKey: OwnerModel.asPlaceKey))

        await owner.refresh()
        XCTAssertEqual(owner.linked?.target, "bad-habit-brewing", "claimed again")
        XCTAssertFalse(owner.asPlace, "yourself until you switch")
    }

    func testRemoveNamesABusinessOrAnOrganization() {
        XCTAssertEqual(SettingsPage.removeWords(.place), "Remove business")
        XCTAssertEqual(SettingsPage.removeWords(.page), "Remove organization")
    }

    /// codebase-health-4 05: OwnerModel answers who the account acts as and what the shell shows. A waiting Claim gets
    /// the business shell and acts as you; linked and switched, the Place with its name and picture; signed out, nobody's
    /// Place; another account on this phone, itself; an Organizer page you run, the page.
    func testOwnerModelAnswersWhoYouActAs() async {
        let server = FakeServer()
        server.answers["place_claims"] = .init(body: #"[{"target":"bad-habit-brewing","state":"waiting","kind":"place"}]"#)
        server.answers["rpc/place_mark"] = .init(body: #"{"url":"https://x/bad-habit.png","kind":"logo","hue":null}"#)
        let search = searched()
        search.show([poi("bad-habit-brewing", "Bad Habit Brewing")])
        let owner = OwnerModel(supabase: Supabase(auth: FakeTokenProvider(userId: "me"), send: server.send), search: search)
        defer { UserDefaults.standard.removeObject(forKey: OwnerModel.asPlaceKey) }
        XCTAssertEqual(owner.bar, Tab.bar(business: false), "nothing read yet: a neighbour's bar")
        await owner.refresh()
        XCTAssertEqual(owner.bar, Tab.bar(business: true), "a waiting Claim: the business shell")
        owner.asPlace = true
        XCTAssertNil(owner.actingAs, "waiting: acts as you")
        XCTAssertNil(owner.yours, "waiting: no Place in Switch")
        XCTAssertEqual(owner.youShows, .profile)
        XCTAssertEqual(owner.claimName, "Bad Habit Brewing", "its name from Search while Jesse checks")
        XCTAssertEqual(owner.claim(place: "bad-habit-brewing")?.state, .waiting, "its page says Waiting at once")
        XCTAssertNil(owner.claim(place: "the-middy"))

        server.answers["place_claims"] = .init(body: #"[{"target":"bad-habit-brewing","state":"linked","kind":"place"}]"#)
        await owner.refresh()
        owner.asPlace = true
        let logo = PlacePicture(url: URL(string: "https://x/bad-habit.png")!, kind: .logo)
        XCTAssertEqual(owner.actingAs, PostingAs(kind: .place, id: "bad-habit-brewing", name: "Bad Habit Brewing", mark: logo),
                       "linked and switched: the Place, its name and picture")
        XCTAssertEqual(owner.yourItem?.entryId, "bad-habit-brewing", "Insights' and You's page")
        XCTAssertEqual(owner.pageAs, owner.actingAs, "You, the round button and Settings agree with New post")
        XCTAssertNil(owner.runs(page: "bad-habit-brewing"), "a Place is no Organizer page")
        owner.asPlace = false
        XCTAssertNil(owner.actingAs, "switched back: you")
        XCTAssertEqual(owner.yours?.name, "Bad Habit Brewing", "Switch still lists it")

        // Signed out while switched: nobody's Place, a neighbour's bar.
        owner.asPlace = true
        owner.accountChanged()
        XCTAssertNil(owner.actingAs)
        XCTAssertNil(owner.yours)
        XCTAssertNil(owner.claimName)
        XCTAssertEqual(owner.bar, Tab.bar(business: false))
        // Another account on this phone acts as itself, though the switch is kept by the Place's id.
        server.answers["place_claims"] = .init(body: "[]")
        server.answers["place_proposals"] = .init(body: "[]")
        await owner.refresh()
        XCTAssertNil(owner.actingAs, "another account acts as itself")
        XCTAssertEqual(owner.youShows, .profile)
        XCTAssertEqual(owner.bar, Tab.bar(business: false))

        // An Organizer page you run: its own Post and Insights, and New post as it.
        server.answers["place_claims"] = .init(body: #"[{"target":"9f0c","state":"linked","kind":"page"}]"#)
        server.answers["town_pages"] = .init(body: #"[{"name":"Millstream Arts Festival"}]"#)
        server.answers["rpc/page_mark"] = .init(body: "null")
        await owner.refresh()
        XCTAssertEqual(owner.runs(page: "9f0c")?.target, "9f0c")
        XCTAssertNil(owner.runs(page: "another-page"))
        XCTAssertNil(owner.yourItem, "a page has no Search item")
        owner.asPlace = true
        XCTAssertEqual(owner.actingAs, PostingAs(kind: .page, id: "9f0c", name: "Millstream Arts Festival"))
    }

    /// Search, with no Places read yet (`show` reads them).
    private func searched() -> SearchModel {
        SearchModel(supabase: Supabase(auth: FakeTokenProvider(userId: "me"), send: FakeServer().send),
                    defaults: UserDefaults(suiteName: "BusinessClaimTests")!)
    }

    private func poi(_ entry: String, _ name: String) -> POI {
        POI(id: entry, placeId: nil, name: name, lat: 0, lon: 0, family: .business, primaryType: "brewery", types: [],
            address: nil, logoUrl: nil, entryId: entry)
    }

    func testDeleteAccountSaysTheBusinesssPageStaysOnlyWhileSwitched() {
        XCTAssertEqual(SettingsPage.deleteLine(place: true),
                       "Your profile, posts, messages and photos will be erased. Your business's page stays. This can't be undone.")
        XCTAssertEqual(SettingsPage.deleteLine(place: false),
                       "Your profile, posts, messages and photos will be erased. This can't be undone.")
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

    /// business-accounts 21: a Claim waits while your request is open, naming it, so You never shows both.
    func testAClaimWaitsWhileYourRequestIsOpen() async {
        let server = FakeServer()
        server.answers["rpc/claim_place"] = .init(status: 400, body: #"{"message":"claim_proposal_open"}"#)
        server.answers["place_proposals"] = .init(body: #"[{"name":"Joe's Pizza"}]"#)
        let flow = flow(server, start: .place(badHabit))
        await flow.request()
        XCTAssertEqual(flow.step, .confirm)
        XCTAssertEqual(flow.line, "Your request to add Joe's Pizza is still waiting.")
        flow.local = "owner"
        server.answers["place_proposals"] = .init(status: 500, body: #"{"message":"boom"}"#)
        await flow.send()
        XCTAssertEqual(flow.line, "Your request is still waiting.", "its name unread: the words alone")
    }

    func testTheEmailBoxTakesThePartBeforeTheAt() {
        XCTAssertEqual(ClaimAPI.local(" jo hn@x.com"), "john")
        XCTAssertEqual(ClaimAPI.local("owner"), "owner")
    }

    func testFindKeepsWhatItAnsweredAndAFailedReadShowsNoOldMatches() async {
        let server = FakeServer()
        server.answers["rpc/match_places"] = .init(body: """
            [{"entry_id":"bad-habit-brewing","name":"Bad Habit Brewing","address":"25 College Ave N",
              "logo_url":null,"email_domain":null,"phone_match":false}]
            """)
        let flow = flow(server, start: .find)
        flow.query = "bad "
        await flow.search()
        XCTAssertEqual(flow.answered, "bad", "back from a match shows these at once, no second wait")
        server.answers["rpc/match_places"] = .init(status: 500, body: "{}")
        flow.query = "bad h"
        await flow.search()
        XCTAssertNil(flow.matches, "the last letters' matches never rise in again under the new ones")
        XCTAssertNil(flow.answered)
        XCTAssertEqual(flow.line, "No connection. Try again.")
    }

    func testFindSaysHiAndMarksTheTypedLetters() {
        XCTAssertEqual(ClaimFlow.hello("Sam Rivera"), "Hi Sam,")
        XCTAssertNil(ClaimFlow.hello(""), "no name: the question alone")
        let sals = "Sal's Bar & Grill", cedar = "Cedar Street Salon & Spa"
        XCTAssertEqual(ClaimFlow.typed(in: sals, " sal ").map { String(sals[$0]) }, "Sal")
        XCTAssertEqual(ClaimFlow.typed(in: cedar, "SAL").map { String(cedar[$0]) }, "Sal")
        XCTAssertNil(ClaimFlow.typed(in: sals, "zz"))
        XCTAssertNil(ClaimFlow.typed(in: sals, "  "))
    }

    // From sign-up: the kind first, then its name (business-accounts 27).

    func testSignUpAsksTheKindFirstAndNextWaitsForARow() {
        let flow = flow(FakeServer(), start: .kind)
        XCTAssertEqual(flow.step, .kind)
        XCTAssertFalse(flow.kindPicked, "nothing picked: Next is butter")
        flow.kindNext()
        XCTAssertEqual(flow.step, .kind, "Next waits for a row")
        flow.pickKind(page: false)
        flow.kindNext()
        XCTAssertEqual(flow.step, .find)
        XCTAssertEqual(flow.findTitle, "What's the business name?")
    }

    func testAnOrganizationsNameAndAddSkipsItsKindQuestion() async {
        let flow = flow(FakeServer(), start: .kind)
        flow.pickKind(page: true)
        flow.kindNext()
        XCTAssertEqual(flow.findTitle, "What's the organization name?")
        flow.query = "Millstream Arts Festival"
        flow.add()
        XCTAssertEqual(flow.step, .add(.intro))
        XCTAssertEqual(flow.addSteps, [.name, .links], "the kind was asked already")
        await flow.addNext()
        XCTAssertEqual(flow.step, .add(.name), "intro to the name, no What are you adding?")
        XCTAssertTrue(flow.addPage)
    }

    func testFindsBackGoesToTheKindAndKeepsThePick() {
        let flow = flow(FakeServer(), start: .kind)
        flow.pickKind(page: true)
        flow.kindNext()
        flow.backToKind()
        XCTAssertEqual(flow.step, .kind)
        XCTAssertTrue(flow.kindPicked && flow.addPage, "the organization stays ticked")
    }

    func testTheAppsAddYourBusinessKeepsTodaysStart() {
        let flow = flow(FakeServer(), start: .find)
        XCTAssertFalse(flow.kindAsked)
        XCTAssertEqual(flow.findTitle, "What's the name?")
        XCTAssertEqual(flow.addSteps.first, .kind, "Add still asks what it is")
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
        // 18 and up meet the kids page; from the photo on to Schools, then the business page (BP app onboarding 76).
        guard !store.tooYoung else { return store }
        while store.step != .schools { store.next(now: day("2026-12-06")) }
        store.next(now: day("2026-12-06"))
        return store
    }

    func testAnAdultIsAskedAfterSchoolsAndYesGoesInToTheSetupOnce() {
        let store = onBirthday("1990-05-01")
        XCTAssertTrue(store.askingBusiness)
        XCTAssertEqual(store.step, .schools, "the page sits over Schools, right before friends (BP app onboarding 76)")
        XCTAssertEqual(store.screen, .business)
        let yes = store.nextBar(form: AccountForm(), suggestions: nil)
        XCTAssertEqual(yes.title, "Yes")
        XCTAssertTrue(yes.allowed)
        store.answerBusiness(true)
        XCTAssertFalse(store.askingBusiness)
        XCTAssertEqual(store.step, .alerts, "past the friends steps: the alerts ask, then its page (notifications 05, onboarding 76)")
        store.answeredAlerts()
        XCTAssertTrue(store.finished, "a business finds its page instead")
        XCTAssertFalse(store.welcoming, "the welcome waits for the setup (business-accounts 27)")
        XCTAssertTrue(store.welcomeOwed)
        XCTAssertTrue(OnboardingStore.takeSetup(defaults))
        XCTAssertFalse(OnboardingStore.takeSetup(defaults), "once")
        XCTAssertFalse(store.firstVisitNext, "Town's first-visit page never comes up over the setup (BP app intro-sheets 02)")
        store.setupClosed()
        XCTAssertFalse(store.welcoming, "the setup closed: Town's first-visit page comes next")
        XCTAssertTrue(store.firstVisitNext)
        store.firstVisitSeen()
        XCTAssertTrue(store.welcoming, "the welcome drops last")
        XCTAssertFalse(store.welcomeOwed)
        store.welcoming = false
        store.setupClosed()
        store.firstVisitSeen()
        XCTAssertFalse(store.welcoming, "only once")
    }

    /// A neighbour's welcome waits for Town's first-visit page alone (BP app intro-sheets 02).
    func testANeighboursFinishWelcomesAfterTownsFirstVisitPage() {
        let store = onBirthday("1990-05-01")
        store.answerBusiness(false, now: day("2026-12-06"))
        store.finish()
        XCTAssertFalse(store.welcoming)
        XCTAssertTrue(store.firstVisitNext, "no setup in its way")
        store.firstVisitSeen()
        XCTAssertTrue(store.welcoming)
        XCTAssertFalse(store.welcomeOwed)
    }

    func testNoGoesOnAsANeighbourAndIsNotAskedAgain() {
        let store = onBirthday("1990-05-01")
        store.answerBusiness(false, now: day("2026-12-06"))
        XCTAssertEqual(store.step, .friends, "the friends steps come after the business page (BP app onboarding 76)")
        XCTAssertFalse(OnboardingStore.takeSetup(defaults))
        store.back()
        XCTAssertEqual(store.step, .schools)
        store.next(now: day("2026-12-06"))
        XCTAssertFalse(store.askingBusiness, "Back then Next asks nothing")
        XCTAssertEqual(store.step, .friends)
    }

    /// Sign-up asks 18 and up; 13 to 17 go on from Schools to the friends steps and can still run a page from the app (Jesse,
    /// 2026-12-07, BP app launch-ready 27). An Owner stays 13 or older.
    func testOnlyEighteenAndUpAreAsked() {
        XCTAssertTrue(onBirthday("2008-12-06").askingBusiness, "18 today")
        let teen = onBirthday("2008-12-07")
        XCTAssertFalse(teen.askingBusiness, "a day short of 18")
        XCTAssertEqual(teen.step, .friends)
        XCTAssertFalse(onBirthday("2012-05-01").askingBusiness)
    }

    func testBackFromThePageIsSchoolsAndNextAsksAgain() {
        let store = onBirthday("1990-05-01")
        store.notBusiness()
        XCTAssertFalse(store.askingBusiness)
        XCTAssertEqual(store.screen, .step(.schools), "unanswered, as before (BP app onboarding 76)")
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

    // MARK: - Not here? Add it (business-accounts 05)

    func testNotHereAddsWithFindsWordsAndWaits() async {
        let server = FakeServer()
        server.answers["rpc/propose_place"] = .init(body: #""5e0c""#)
        server.answers["moderate-post"] = .init(status: 202, body: #"{"ok":false,"reason":"Waiting."}"#)
        let flow = flow(server, start: .find)
        flow.query = "Joetown Winter Rock "
        await flow.search()
        flow.add()
        XCTAssertEqual(flow.step, .add(.intro))
        XCTAssertEqual(flow.addName, "Joetown Winter Rock", "Find's words become its name")
        XCTAssertFalse(flow.addAllowed, "a business gives its street")
        flow.addPage = true
        XCTAssertTrue(flow.addAllowed, "an Organizer's page has no street")
        flow.addWebsite = "joetownrocks.com"
        flow.addInstagram = "joetownrocks"
        await flow.propose()
        XCTAssertEqual(flow.step, .asked, "a split or no answer: an agent looks")
        let body = server.requests.first { $0.url?.lastPathComponent == "propose_place" }?.httpBody
            .flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
        XCTAssertEqual(body?["p_kind"] as? String, "page")
        XCTAssertEqual(body?["p_website"] as? String, "joetownrocks.com")
        XCTAssertEqual(body?["p_instagram"] as? String, "joetownrocks")
        XCTAssertTrue(body?["p_category"] is NSNull, "an Organizer's page has no category")
        XCTAssertEqual(called(server).suffix(2), ["propose_place", "moderate-post"])
        XCTAssertEqual(server.lastBody as? [String: String], ["ask": "5e0c"], "the check reads that ask")
        flow.back()
        flow.addName = "Joetown Winter Rock Festival"
        flow.add()
        XCTAssertEqual(flow.addName, "Joetown Winter Rock Festival", "back and again keeps what was typed")
        flow.back()
        flow.query = "Cold Spring Bakery"
        flow.add()
        XCTAssertEqual(flow.addName, "Cold Spring Bakery", "a new search fills the name again")
    }

    func testTwoYesesMakeThePageAndYouRunIt() async {
        let server = FakeServer()
        server.answers["rpc/propose_place"] = .init(body: #""5e0c""#)
        server.answers["moderate-post"] = .init(body: #"{"ok":true,"reason":"","target":"brand-new-bakery-5e0c"}"#)
        let flow = flow(server, start: .find)
        flow.add()
        flow.addName = " Brand New Bakery"
        flow.addStreet = "1 Main St"
        await flow.propose()
        XCTAssertEqual(flow.step, .linked)
        XCTAssertEqual(flow.picked?.entryId, "brand-new-bakery-5e0c", "See your page opens the new Place")
        XCTAssertEqual(flow.picked?.name, "Brand New Bakery")
        XCTAssertFalse(flow.picked?.isPage ?? true)
    }

    func testTwoNoesSayWhyOnAdd() async {
        let server = FakeServer()
        server.answers["rpc/propose_place"] = .init(body: #""5e0c""#)
        server.answers["moderate-post"] = .init(body: #"{"ok":false,"reason":"Use the business's own name."}"#)
        let flow = flow(server, start: .find)
        flow.add()
        flow.addName = "lol test"
        flow.addStreet = "1 Main St"
        await flow.propose()
        XCTAssertEqual(flow.step, .add(.links), "fix it and send again")
        XCTAssertEqual(flow.line, "Use the business's own name.")
    }

    func testANameWeHaveOpensItsClaim() async {
        let server = FakeServer()
        server.answers["rpc/propose_place"] = .init(status: 400, body: #"{"message":"proposal_exists"}"#)
        server.answers["rpc/match_places"] = .init(body: #"[{"entry_id":"bad-habit-brewing","name":"Bad Habit Brewing Company","address":"25 College Ave N"}]"#)
        let flow = flow(server, start: .find)
        flow.add()
        flow.addName = "Bad Habit Brewing Company"
        flow.addStreet = "25 College Ave N"
        await flow.propose()
        XCTAssertEqual(flow.step, .match, "Is this yours?")
        XCTAssertEqual(flow.picked?.entryId, "bad-habit-brewing")
    }

    func testANearMatchIsNotTakenForTheNameWeHave() async {
        let server = FakeServer()
        server.answers["rpc/propose_place"] = .init(status: 400, body: #"{"message":"proposal_exists"}"#)
        server.answers["rpc/match_places"] = .init(body: #"[{"entry_id":"bad-habit-brewing","name":"Bad Habit Brewing Company","address":"25 College Ave N"}]"#)
        let flow = flow(server, start: .find)
        flow.add()
        flow.addName = "Bad Habit"
        flow.addStreet = "25 College Ave N"
        await flow.propose()
        XCTAssertEqual(flow.step, .add(.links))
        XCTAssertEqual(flow.line, "It's already in BlockParty.")
    }

    func testASecondSendNamesTheFirstRequestAndPointsToYou() async {
        let server = FakeServer()
        server.answers["rpc/propose_place"] = .init(status: 400, body: #"{"message":"proposal_open"}"#)
        server.answers["place_proposals"] = .init(body: #"[{"name":"Own Cafe Downtown","kind":"place"}]"#)
        let flow = flow(server, start: .find)
        flow.add()
        flow.addName = "Own Cafe"
        flow.addStreet = "1 Main St"
        await flow.propose()
        XCTAssertEqual(flow.step, .add(.links))
        XCTAssertEqual(flow.line, "You already asked us to add Own Cafe Downtown.")
        XCTAssertTrue(flow.pointsToRequest, "See your request, under the line")

        // The first request's read fails: today's words, and the link still goes to You.
        server.answers["place_proposals"] = .init(status: 500, body: #"{"message":"boom"}"#)
        await flow.propose()
        XCTAssertEqual(flow.line, "You already asked us to add one.")
        XCTAssertTrue(flow.pointsToRequest)

        // Any other no has no link.
        server.answers["rpc/propose_place"] = .init(status: 400, body: #"{"message":"proposal_limit"}"#)
        await flow.propose()
        XCTAssertEqual(flow.line, "Too many tries today. Try again tomorrow.")
        XCTAssertFalse(flow.pointsToRequest)
    }

    func testAnOpenRequestShowsOnYouUntilAClaimOrAnAnswer() async {
        let server = FakeServer()
        server.answers["place_proposals"] = .init(body: #"[{"name":"Joetown Winter Rock Festival","kind":"page"}]"#)
        let owner = OwnerModel(supabase: Supabase(auth: FakeTokenProvider(userId: "me"), send: server.send), search: searched())
        await owner.refresh()
        XCTAssertEqual(owner.asked, "Joetown Winter Rock Festival")
        XCTAssertFalse(owner.business, "a request alone keeps the tab bar a neighbour's")
        let read = server.requests.last?.url?.query ?? ""
        XCTAssertTrue(read.contains("state=eq.open") && read.contains("user_id=eq.me"), "only your own open one: \(read)")

        server.failure = URLError(.notConnectedToInternet)
        await owner.refresh()
        XCTAssertNotNil(owner.asked, "no signal keeps it")
        server.failure = nil

        server.answers["place_claims"] = .init(body: #"[{"target":"9f0c","state":"waiting","kind":"page"}]"#)
        await owner.refresh()
        XCTAssertNil(owner.asked, "an agent's yes made a waiting Claim: the Claim fills the row")

        server.answers["place_claims"] = .init(body: "[]")
        server.answers["place_proposals"] = .init(body: "[]")
        await owner.refresh()
        XCTAssertNil(owner.asked, "turned down: the row goes")

        server.answers["place_proposals"] = .init(body: #"[{"name":"Own Cafe","kind":"place"}]"#)
        await owner.refresh()
        owner.accountChanged()
        XCTAssertNil(owner.asked, "another account never sees it")
    }

    func testABusinessAnswersEveryQuestionAndNextWaitsForEach() async {
        let server = FakeServer()
        server.answers["rpc/propose_place"] = .init(body: #""5e0c""#)
        server.answers["moderate-post"] = .init(status: 202, body: #"{"ok":false,"reason":"Waiting."}"#)
        let flow = flow(server, start: .find)
        flow.add()
        await flow.addNext()
        XCTAssertEqual(flow.step, .add(.kind))
        await flow.addNext()
        XCTAssertEqual(flow.step, .add(.name))
        await flow.addNext()
        XCTAssertEqual(flow.step, .add(.name), "no name yet: Next waits")
        flow.addName = "Own Cafe"
        await flow.addNext()
        XCTAssertEqual(flow.step, .add(.category))
        await flow.addNext()
        XCTAssertEqual(flow.step, .add(.category), "no category yet")
        flow.addCategory = "coffee_shop"
        await flow.addNext()
        XCTAssertEqual(flow.step, .add(.place))
        await flow.addNext()
        XCTAssertEqual(flow.step, .add(.place), "no street yet")
        flow.addStreet = "1 Main St"
        flow.addShowStreet = false
        await flow.addNext()
        XCTAssertEqual(flow.step, .add(.links))
        XCTAssertEqual(flow.addSteps.count, 5)
        await flow.addNext()
        XCTAssertEqual(flow.step, .asked, "Send on the links")
        let body = server.requests.first { $0.url?.lastPathComponent == "propose_place" }?.httpBody
            .flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
        XCTAssertEqual(body?["p_category"] as? String, "coffee_shop")
        XCTAssertEqual(body?["p_show_street"] as? Bool, false, "a home's street stays off its page")
    }

    func testAnOrganizerSkipsTheCategoryAndTheStreetAndBackGoesToFind() async {
        let flow = flow(FakeServer(), start: .find)
        flow.query = "Joetown Winter Rock Festival"
        flow.add()
        await flow.addNext()
        flow.addPage = true
        await flow.addNext()
        await flow.addNext()
        XCTAssertEqual(flow.step, .add(.links), "no category, no street")
        XCTAssertEqual(flow.addSteps, [.kind, .name, .links])
        flow.addBack()
        XCTAssertEqual(flow.step, .add(.name))
        flow.addBack()
        flow.addBack()
        XCTAssertEqual(flow.step, .add(.intro))
        flow.addBack()
        XCTAssertEqual(flow.step, .find)
    }

    /// "I didn't get the code" waits a minute after each code (BP app onboarding-fixes 07): ten taps send one.
    func testTenTapsOfIDidntGetTheCodeInAMinuteSendOne() async {
        let server = FakeServer()
        server.answers["rpc/claim_place"] = .init(body: #""waiting""#)
        server.answers["rpc/send_claim_code"] = .init(body: #""owner@badhabitbeer.com""#)
        let flow = flow(server, start: .place(badHabit))
        flow.local = "owner"
        await flow.send()
        XCTAssertEqual(flow.step, .code)
        XCTAssertTrue(flow.resendWait.waiting, "greyed out for the first code's minute")
        for _ in 0..<10 { await flow.resend() }
        XCTAssertEqual(called(server).filter { $0 == "send_claim_code" }.count, 1, "Send's code only")
        flow.resendWait.start(from: Date().addingTimeInterval(-ResendWait.wait))
        for _ in 0..<10 { await flow.resend() }
        XCTAssertEqual(called(server).filter { $0 == "send_claim_code" }.count, 2, "one more once the minute is up")
        XCTAssertEqual(flow.line, "Sent again.")
    }

    func testCategoriesAreEachKindOnceByItsWords() {
        let words = SearchModel.categories.map(\.word)
        XCTAssertEqual(words.count, Set(words).count)
        XCTAssertTrue(SearchModel.categories.contains { $0 == ("florist", "Florist") })
        XCTAssertFalse(words.contains(""), "catch-alls name nothing")
    }
}
