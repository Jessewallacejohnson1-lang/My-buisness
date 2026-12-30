//
//  ClaimsReviewTests.swift
//  BlockPartyTests — Claims in Jesse's Review (BP app business-accounts 04): a Claim's words in the queue and on
//  Linked, how Review's read decodes, the owner's read of what Jesse decided, and what the pill and the bell say of it.
//

import XCTest
@testable import BlockParty

@MainActor
final class ClaimsReviewTests: XCTestCase {
    private func claim(rung: String? = nil, email: String? = nil, typed: String? = nil, phone: String? = nil,
                       proof: String? = nil, decided: String? = nil, who: String? = "Sam Rivera") -> ReviewClaim {
        ReviewClaim(id: "c1", state: proof == nil ? "waiting" : "linked", target: "cedar-street-salon-spa",
                    place: "Cedar Street Salon & Spa", phone: phone, who: who, typed: typed, rung: rung, codeEmail: email,
                    proof: proof, decidedAt: decided)
    }

    func testTheProofLineSaysWhatFailedThenWhatTheyTyped() {
        XCTAssertEqual(claim(rung: "skipped", typed: "cedar street").proofLine,
                       "Skipped the email code · typed \u{201C}cedar street\u{201D}")
        XCTAssertEqual(claim(rung: "ran_out", email: "dana@badhabitbeer.com").proofLine, "Code to dana@badhabitbeer.com ran out")
        XCTAssertEqual(claim(rung: "tries", email: "a@b.com").proofLine, "Code to a@b.com: 5 wrong tries")
        XCTAssertEqual(claim(rung: "live", email: "a@b.com").proofLine, "Code sent to a@b.com")
        XCTAssertEqual(claim(rung: "no_site", typed: "  ").proofLine, "No email of its own")
        XCTAssertEqual(claim().proofLine, "")
    }

    func testTheListedNumberReadsAndCalls() {
        XCTAssertEqual(claim(phone: "3203630200").phoneWords, "(320) 363-0200")
        XCTAssertEqual(claim(phone: "3203630200").call, URL(string: "tel:3203630200"))
        XCTAssertNil(claim(phone: nil).phoneWords)
        XCTAssertNil(claim(phone: "36302").call, "a number short of ten digits calls nothing")
    }

    func testTheFilingSearchIsForThePlacesName() {
        XCTAssertEqual(claim().filing?.absoluteString,
                       "https://mblsportal.sos.mn.gov/Business/BusinessSearch?BusinessName=Cedar%20Street%20Salon%20%26%20Spa&Status=Active&Type=Contains")
        XCTAssertEqual(claim().title, "Sam Rivera wants to run it")
        XCTAssertEqual(claim(who: nil).title, "Someone wants to run it")
    }

    func testLinkedSaysWhoHowAndWhen() {
        let now = DateHelpers.timestamp("2026-12-07T18:00:00Z")!
        XCTAssertEqual(claim(proof: "email", decided: "2026-12-03T18:00:00Z").linkedLine(now: now),
                       "Sam Rivera · email code · Dec 3")
        XCTAssertEqual(claim(proof: "jesse", decided: "2025-12-03T18:00:00Z").linkedLine(now: now),
                       "Sam Rivera · you approved · Dec 3, 2025")
        XCTAssertEqual(claim().removeTitle, "Remove Sam Rivera from Cedar Street Salon & Spa?")
        XCTAssertEqual(claim().removeMessage, "Cedar Street Salon & Spa can be claimed again, but not by Sam.")
    }

    func testReviewDecodesTheServersRows() async throws {
        let server = FakeServer()
        server.answers["rpc/review_claims"] = .init(body: """
            [{"id":"c1","state":"waiting","kind":"place","target":"own-cafe","place":"Own Cafe","logo":null,
              "phone":"3203630200","who":"Sam Rivera","typed":"own cafe","rung":"skipped","code_email":null,"proof":null,
              "created_at":"2026-12-07T16:00:00+00:00","decided_at":null},
             {"id":"c2","state":"linked","kind":"page","target":"p1","place":"Millstream Arts Festival","logo":null,
              "phone":null,"who":"Jordan Ruiz","typed":null,"rung":null,"code_email":null,"proof":"email",
              "created_at":"2026-12-01T16:00:00+00:00","decided_at":"2026-12-03T16:00:00+00:00"}]
            """)
        let api = ClaimAPI(db: Supabase(auth: FakeTokenProvider(userId: "admin"), send: server.send))
        let rows = try await api.review()
        XCTAssertEqual(rows.map(\.state), ["waiting", "linked"])
        XCTAssertEqual(rows[0].phoneWords, "(320) 363-0200")
        XCTAssertEqual(rows[1].kind, "page")
        try await api.decide("c1", "turned_down")
        XCTAssertEqual(server.lastBody as? [String: String], ["p_claim": "c1", "p_state": "turned_down"])
    }

    func testTheOwnerReadsWhatJesseDecidedWithEachPlacesNameAndLogo() async throws {
        let server = FakeServer()
        server.answers["place_claims"] = .init(body: """
            [{"id":"c1","kind":"place","target":"cedar-street-salon-spa","state":"linked","decided_at":"2026-12-07T17:58:00+00:00"}]
            """)
        server.answers["places"] = .init(body: """
            [{"entry_id":"cedar-street-salon-spa","name":"Cedar Street Salon & Spa"}]
            """)
        // Its mark by the one rule (codebase-health-4 01), not the map pin's `logo_url`.
        server.answers["rpc/place_mark"] = .init(body: #"{"url":"https://example.com/room.jpg","kind":"photo"}"#)
        let api = ClaimAPI(db: Supabase(auth: FakeTokenProvider(userId: "me"), send: server.send))
        let read = try await api.decided(now: DateHelpers.timestamp("2026-12-07T18:00:00Z")!)
        XCTAssertEqual(read.map(\.place), ["Cedar Street Salon & Spa"])
        XCTAssertEqual(read.first?.entry, "cedar-street-salon-spa")
        XCTAssertEqual(read.first?.linked, true)
        XCTAssertEqual(read.first?.logo, URL(string: "https://example.com/room.jpg"))
        XCTAssertEqual(read.first?.photo, true)
        let asked = server.requests.first?.url?.query?.removingPercentEncoding ?? ""
        XCTAssertTrue(asked.contains("state=in.(linked,turned_down)"), asked)
        XCTAssertTrue(asked.contains("or=(proof.is.null,proof.eq.jesse)"), "an email code's link is never news: \(asked)")
    }

    func testThePillAndTheBellSayItOnce() {
        let at = Date()
        let yours = HelloItem.Claim(id: "c1", entry: "cedar-street-salon-spa", place: "Cedar Street Salon & Spa",
                                    logo: nil, linked: true, at: at)
        let linked = HelloItem(what: .claim(yours), at: at)
        XCTAssertEqual(linked.message(town: [])?.text, "Cedar Street Salon & Spa is yours")
        XCTAssertEqual(linked.message(town: [])?.target, .place("cedar-street-salon-spa"))
        XCTAssertEqual(linked.row(town: []).words, "is yours. You can post as it now.")
        XCTAssertNil(linked.lead)
        XCTAssertEqual(linked.rank, 0, "it comes before finals and what you follow added")

        let no = HelloItem.Claim(id: "c1", entry: "bad-habit-brewing", place: "Bad Habit Brewing Company", logo: nil,
                                 linked: false, at: at)
        let down = HelloItem(what: .claim(no), at: at)
        XCTAssertEqual(down.message(town: [])?.text, "We couldn't confirm you run Bad Habit Brewing Company")
        guard case .mail(let mail)? = down.message(town: [])?.target else { return XCTFail("a turn-down opens an email") }
        XCTAssertEqual(mail.scheme, "mailto")
        XCTAssertEqual(down.lead, "We couldn't confirm you run")
        XCTAssertEqual(down.row(town: []).words, ". Write to blockparty.mn.app@gmail.com")
        XCTAssertNotEqual(linked.id, down.id)

        // codebase-health-4 01: its picture by the one rule, a photo round and filled, a logo on white.
        let url = URL(string: "https://x/p.jpg")!
        let photo = HelloItem(what: .claim(HelloItem.Claim(id: "c2", entry: "e", place: "P", logo: url, linked: true,
                                                            at: at, photo: true)), at: at)
        XCTAssertEqual(photo.row(town: []).picture, .place(url))
        XCTAssertEqual(photo.message(town: [])?.photo, true)
        let logo = HelloItem(what: .claim(HelloItem.Claim(id: "c3", entry: "e", place: "P", logo: url, linked: true, at: at)),
                             at: at)
        XCTAssertEqual(logo.row(town: []).picture, .logo(url), "saved before it: a logo, as it was")

        let inbox = HelloInbox(keep: UserDefaults(suiteName: "ClaimsReviewTests") ?? .standard)
        defer { UserDefaults().removePersistentDomain(forName: "ClaimsReviewTests") }
        inbox.add(.claim(yours), at: at)
        inbox.add(.claim(yours), at: at)
        XCTAssertEqual(inbox.items.filter { $0.id == linked.id }.count, 1, "read again, it's still one")
        inbox.forgetAccount()
        XCTAssertFalse(inbox.items.contains { $0.id == linked.id }, "another account never hears it")
    }

    /// business-accounts 21: a turned-down request reaches its owner, with why, and opens Add your business.
    func testATurnedDownRequestSaysWhyAndOpensAddYourBusiness() async throws {
        let server = FakeServer()
        let api = ClaimAPI(db: Supabase(auth: FakeTokenProvider(userId: "me"), send: server.send))
        let now = DateHelpers.timestamp("2026-12-18T18:00:00Z")!
        server.answers["place_proposals"] = .init(body: """
            [{"id":"p1","name":"Joe's Pizza","state":"declined","note":"Not a real place.","decided_at":"2026-12-17T18:00:00+00:00"}]
            """)
        let read = try await api.turnedDown(now: now)
        XCTAssertEqual(read, [HelloItem.Request(id: "p1", name: "Joe's Pizza", why: "Not a real place.",
                                                at: DateHelpers.timestamp("2026-12-17T18:00:00+00:00")!)])
        let asked = server.requests.last?.url?.query?.removingPercentEncoding ?? ""
        XCTAssertTrue(asked.contains("user_id=eq.me") && asked.contains("order=created_at.desc") && asked.contains("limit=1"),
                      "only your newest: \(asked)")

        // Sent again since, or answered yes: nothing. Over 7 days old: nothing.
        server.answers["place_proposals"] = .init(body: #"[{"id":"p2","name":"Joe's Pizza","state":"open","note":null,"decided_at":null}]"#)
        let sentAgain = try await api.turnedDown(now: now)
        XCTAssertEqual(sentAgain, [])
        server.answers["place_proposals"] = .init(body: """
            [{"id":"p1","name":"Joe's Pizza","state":"declined","note":"x","decided_at":"2026-12-10T18:00:00+00:00"}]
            """)
        let old = try await api.turnedDown(now: now)
        XCTAssertEqual(old, [])

        // The server's own notes in the owner's words; an agent's as written.
        XCTAssertEqual(ClaimAPI.why("someone runs it"), "This business already has an owner.")
        XCTAssertEqual(ClaimAPI.why("already here"), "It's already in BlockParty.")
        XCTAssertNil(ClaimAPI.why("  "))

        let item = HelloItem(what: .request(read[0]), at: read[0].at)
        XCTAssertEqual(item.message(town: [])?.text, "Your request to add Joe's Pizza wasn't approved")
        XCTAssertEqual(item.message(town: [])?.target, .addBusiness)
        XCTAssertEqual(item.lead, "Your request to add")
        XCTAssertEqual(item.row(town: []).name, "Joe's Pizza")
        XCTAssertEqual(item.row(town: []).words, " wasn't approved.\nNot a real place.", "a space after the bold name: a lead row puts none")
        XCTAssertEqual(item.row(town: []).picture, .logo(nil), "a new place has no logo: its initials circle")
        let bare = HelloItem(what: .request(HelloItem.Request(id: "p3", name: "A", why: nil, at: now)), at: now)
        XCTAssertEqual(bare.row(town: []).words, " wasn't approved.")
    }

    func testAnApprovedClaimLeavesTheQueue() async {
        let model = ModerationModel(preview: true)
        await model.load(CommunityAPI(Supabase(auth: FakeTokenProvider(userId: "admin"), send: FakeServer().send)))
        XCTAssertEqual(model.claims.count, 2)
        XCTAssertEqual(model.linked.count, 4)
        let first = model.claims[0]
        await model.decideClaim(CommunityAPI(.app), first, approve: true)
        XCTAssertFalse(model.claims.contains(first))
        let owner = model.linked[0]
        await model.removeClaim(CommunityAPI(.app), owner)
        XCTAssertEqual(model.linked.count, 3)
    }

    func testReportTheOwnerMailsJesseNamingThePlace() {
        let url = PhotoReport.wrongOwner(place: "Flour & Flower")
        XCTAssertEqual(url.scheme, "mailto")
        XCTAssertTrue(url.absoluteString.contains("Wrong%20owner%20on%20Flour%20%26%20Flower"), url.absoluteString)
    }
}
