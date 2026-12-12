//
//  TownFilesTests.swift
//  BlockPartyTests — the reads that are the same for everyone, answered from the town's files on the CDN (BP app
//  launch-ready 32), a signed-in reader's calendar from the file and their own parts, and the Event calendar's pill
//  reusing Search's read. Nothing leaves the phone: a fake answers Storage and the database.
//

import XCTest
@testable import BlockParty

@MainActor
final class TownFilesTests: XCTestCase {
    private let defaults = UserDefaults(suiteName: "TownFilesTests")!

    override func setUp() async throws {
        TownFiles.shared.forget()
        CommunityAPI.lastFeedChoice = .distantPast
        defaults.removePersistentDomain(forName: "TownFilesTests")
    }

    override func tearDown() async throws {
        TownFiles.shared.forget()
    }

    /// Storage's files and the database, as the phone sees them: files.json and each file by name, every database
    /// read answered `db` (or its own answer by path) and kept.
    private final class Town {
        var builtAt = Date()
        var named: [[String: Any]]
        var files: [String: String] = [:]
        var db: [String: String] = [:]
        var fileFails = false
        private(set) var dbReads: [String] = []
        private(set) var dbBodies: [String] = []
        private(set) var fileReads: [String] = []

        init(_ named: [[String: Any]]) { self.named = named }

        var send: Supabase.Send {
            Supabase.Send { @MainActor [self] request in
                let url = request.url!
                let ok = { (body: String, status: Int) in
                    (Data(body.utf8), HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!)
                }
                if url.path.contains("/object/public/town-files/") {
                    let name = url.lastPathComponent
                    fileReads.append(name)
                    if name == "files.json" {
                        let manifest: [String: Any] = ["built_at": DateHelpers.timestampString(builtAt), "files": named]
                        return ok(String(decoding: try JSONSerialization.data(withJSONObject: manifest), as: UTF8.self), 200)
                    }
                    if fileFails { return ok("{}", 500) }
                    return files[name].map { ok($0, 200) } ?? ok("{}", 404)
                }
                let path = url.path.components(separatedBy: "/rest/v1/").last ?? ""
                dbReads.append(path)
                dbBodies.append(request.httpBody.map { String(decoding: $0, as: UTF8.self) } ?? "")
                return ok(db[path] ?? "[]", 200)
            }
        }
    }

    private static let places: [String: Any] = ["file": "places.json", "method": "GET", "path": "places",
                                                "query": "select=*", "everyone": true]
    private static let groups: [String: Any] = ["file": "groups.json", "method": "POST", "path": "rpc/get_groups",
                                                "body": [String: Any](), "everyone": false]
    private static let calendar: [String: Any] = ["file": "calendar.json", "method": "POST",
                                                  "path": "rpc/get_town_calendar", "query": "limit=1000&offset=0",
                                                  "body": [String: Any](), "everyone": false]

    /// The app's client over `town`: signed out has no account and no token.
    private func api(_ town: Town, signedIn: Bool = false) -> CommunityAPI {
        let auth = FakeTokenProvider(userId: signedIn ? "u1" : nil)
        auth.throwOnToken = !signedIn
        return CommunityAPI(Supabase(auth: auth, send: town.send, files: true))
    }

    // MARK: - Which reads a file answers

    /// The Town feed under a roll (launch-ready 35): signed out, its roll's file answers, as the last roll's firsts
    /// stay off the read (the file was built not to lead with the roll before it); signed in, the database, with them.
    func testTheTownFeedsRollIsAnsweredFromItsFileSignedOut() async throws {
        let feed: [String: Any] = ["file": "feed-3.json", "method": "POST", "path": "rpc/get_town_feed",
                                   "body": ["p_news": true, "p_top_seed": 3], "everyone": false]
        let top: [String: Any] = ["p_top_seed": 3, "p_last_top": ["4FF6AD8A-14BC-4BB5-A8D9-52CE03DFD811"]]
        let town = Town([feed])
        town.files = ["feed-3.json": "[]"]
        _ = try await api(town).getTownFeed(top: top)
        XCTAssertEqual(town.fileReads, ["files.json", "feed-3.json"])
        XCTAssertTrue(town.dbReads.isEmpty)

        _ = try await api(town, signedIn: true).getTownFeed(top: top)
        XCTAssertEqual(town.dbReads, ["rpc/get_town_feed"])
        XCTAssertTrue(town.dbBodies[0].contains("p_last_top"), "signed in, the database avoids the last top itself")
    }

    func testAReadFilesJSONNamesIsAnsweredFromItsFileSignedOut() async throws {
        let town = Town([Self.places, Self.groups])
        town.files = ["places.json": #"[{"id":"p1","entry_id":"krewe","name":"Krewe"}]"#,
                      "groups.json": #"[{"id":"g1","name":"Book club","member_count":3,"joined":false,"status":"approved"}]"#]
        let groups = try await api(town).getGroups()
        XCTAssertEqual(groups.map(\.name), ["Book club"])
        XCTAssertEqual(town.dbReads, [], "signed out, a named read never reaches the database")
        XCTAssertEqual(town.fileReads, ["files.json", "groups.json"])
    }

    func testSignedInOnlyAReadThatAnswersEveryoneTheSameComesFromItsFile() async throws {
        let town = Town([Self.places, Self.groups])
        town.files = ["places.json": "[]", "groups.json": "[]"]
        let signedIn = api(town, signedIn: true)
        _ = try await signedIn.getPlaces()
        _ = try await signedIn.getGroups()
        XCTAssertEqual(town.dbReads, ["rpc/get_groups"], "Groups say whether you're in: the database's, signed in")
        XCTAssertEqual(town.fileReads, ["files.json", "places.json"])
    }

    func testAReadFilesJSONDoesNotNameExactlyGoesToTheDatabase() async throws {
        var other = Self.places
        other["query"] = "select=id"
        let town = Town([other])
        town.files = ["places.json": "[]"]
        _ = try await api(town).getPlaces()
        XCTAssertEqual(town.dbReads, ["places"])
    }

    func testAFilesJSONOver15MinutesOldSendsEveryReadToTheDatabase() async throws {
        let town = Town([Self.places])
        town.files = ["places.json": "[]"]
        town.builtAt = Date().addingTimeInterval(-TownFiles.maxAge - 1)
        _ = try await api(town).getPlaces()
        XCTAssertEqual(town.dbReads, ["places"], "the job stopped: the database again")
    }

    func testAFileThatCantBeReadGoesToTheDatabase() async throws {
        let town = Town([Self.places])
        town.fileFails = true
        _ = try await api(town).getPlaces()
        XCTAssertEqual(town.dbReads, ["places"])
    }

    func testFilesJSONIsReadOnceAMinuteHoweverManyReadsAsk() async throws {
        let town = Town([Self.places])
        town.files = ["places.json": "[]"]
        let reader = api(town)
        async let a = reader.getPlaces()
        async let b = reader.getPlaces()
        _ = try await (a, b)
        _ = try await reader.getPlaces()
        XCTAssertEqual(town.fileReads.filter { $0 == "files.json" }.count, 1)
        XCTAssertEqual(town.fileReads.filter { $0 == "places.json" }.count, 3)
    }

    func testATestsOwnClientNeverReadsFiles() async throws {
        let town = Town([Self.places])
        town.files = ["places.json": "[]"]
        _ = try await CommunityAPI(Supabase(auth: FakeTokenProvider(userId: nil), send: town.send)).getPlaces()
        XCTAssertEqual(town.fileReads, [])
        XCTAssertEqual(town.dbReads, ["places"])
    }

    /// Each read the town-files function keeps is one the app sends, byte for byte: a read requests.json spelled
    /// differently would never be answered from its file.
    func testEveryReadInRequestsJSONIsOneTheAppSends() async throws {
        let json = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("supabase/functions/town-files/requests.json")
        let wanted = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: json)) as? [[String: Any]])
        let server = FakeServer()
        let app = CommunityAPI(Supabase(auth: FakeTokenProvider(userId: nil), send: server.send))
        _ = try? await app.getPlaces()
        _ = try? await app.getPlacePhotos()
        _ = try? await app.getPlaceNames()
        _ = try? await app.schoolsAndActivities()
        _ = try? await app.getTownCalendar()
        _ = try? await app.getCalendarOrder()
        _ = try? await app.townPage(.town)
        _ = try? await app.townPage(.city)
        _ = try? await app.getGroups()
        _ = try? await app.getTownFeedLater()
        let top = TownTop(keep: defaults)
        for _ in 1...TownTop.rolls {
            top.roll()
            top.landed(["4FF6AD8A-14BC-4BB5-A8D9-52CE03DFD811"])
            _ = try? await app.getTownFeed(top: top.args)
        }
        let sent = server.requests.compactMap(TownFiles.key)
        // Read by its name (`activitiesNext`): one file of every local team's for the lists Search asks.
        for row in wanted where row["file"] as? String != "activities-next.json" {
            let entry = TownFiles.Entry(file: row["file"] as? String ?? "", method: row["method"] as? String ?? "",
                                        path: row["path"] as? String ?? "", query: row["query"] as? String,
                                        body: row["body"] as? NSObject, everyone: row["everyone"] as? Bool ?? false)
            XCTAssertTrue(sent.contains { TownFiles.matches(entry, $0) }, "\(entry.file): the app never sends this read")
        }
    }

    // MARK: - Files Search reads by name, signed in too

    /// A file files.json names, for a read matched by hand.
    private static func named(_ file: String, _ path: String) -> [String: Any] {
        ["file": file, "method": "POST", "path": path, "body": [String: Any](), "everyone": false]
    }

    func testSearchsTownAndCityTilesComeFromTheirFilesSignedInButNotThePage() async throws {
        let town = Town([Self.named("town-page.json", "rpc/town_page"), Self.named("city-page.json", "rpc/town_page")])
        town.files = ["town-page.json": #"{"id":"t","name":"St. Joseph","kind":"Town","events":[],"boards":[]}"#,
                      "city-page.json": #"{"id":"c","name":"City of St. Joseph","kind":"City","events":[],"boards":[]}"#]
        let reader = api(town, signedIn: true)
        let city = try await reader.searchPage(.city)
        XCTAssertEqual(city?.name, "City of St. Joseph")
        _ = try await reader.searchPage(.town)
        XCTAssertEqual(town.dbReads, [], "Search's tiles are the same for everyone")
        _ = try await reader.townPage(.town)
        XCTAssertEqual(town.dbReads, ["rpc/town_page"], "the page's own Events and follows are the reader's")
    }

    func testTheNextDaysComeFromTheirFileSignedInElseTheRead() async throws {
        let town = Town([Self.named("activities-next.json", "rpc/activities_next")])
        town.files = ["activities-next.json": #"[{"id":"hockey","date":"2026-12-15","time":"7 PM"},{"id":"coop","date":"2026-12-16"}]"#]
        let next = try await api(town, signedIn: true).activitiesNext(teams: ["tech"])
        XCTAssertEqual(next.map(\.id), ["hockey", "coop"], "every local team's: Search looks up the ones it shows")
        XCTAssertEqual(town.dbReads, [])
        town.files = [:]
        TownFiles.shared.forget()
        _ = try await api(town, signedIn: true).activitiesNext(teams: ["tech"])
        XCTAssertEqual(town.dbReads, ["rpc/activities_next"], "no file: the read, as before")
    }

    // MARK: - A signed-in reader's calendar: the file and their own parts

    private func card(_ id: String, _ title: String, day: String = "2026-12-14", extra: String = "") -> String {
        #"{"id":"\#(id)","title":"\#(title)","event_date":"\#(day)","start_time":"7 PM","going_count":0,"created_at":""\#(extra)}"#
    }

    func testSignedInTheCalendarIsTheFileWithTheReadersOwnParts() async throws {
        let town = Town([Self.calendar])
        town.files = ["calendar.json": "[" + [card("a", "Bingo night"), card("b", "Wine tasting"),
                                             card("c", "Choir show")].map { #"{"card":\#($0)}"# }.joined(separator: ",") + "]"]
        town.db["rpc/get_town_calendar_mine"] = #"""
        {"ids":["a","c","d"],
         "cards":{"d":\#(card("d", "My yard sale", day: "2026-12-15", extra: #","going":true"#))},
         "on":{"c":{"going":true,"going_count":4,"friends_going":[{"name":"Pal","photo":null}]}}}
        """#
        let events = try await api(town, signedIn: true).getTownCalendar()
        XCTAssertEqual(events.map(\.title), ["Bingo night", "Choir show", "My yard sale"], "the file's under-18 card left out")
        let choir = try XCTUnwrap(events.first { $0.id == "c" })
        XCTAssertEqual(choir.goingCount, 4)
        XCTAssertEqual(town.dbReads, ["rpc/get_town_calendar_mine"], "about 30 KB, not the whole calendar")
    }

    func testAFileABuildBehindOrNoPartsReadsTheWholeCalendar() async throws {
        let town = Town([Self.calendar])
        town.files = ["calendar.json": "[" + #"{"card":\#(card("a", "Bingo night"))}"# + "]"]
        town.db["rpc/get_town_calendar_mine"] = #"{"ids":["a","new"],"cards":{},"on":{}}"#
        town.db["rpc/get_town_calendar"] = "[" + [card("a", "Bingo night"), card("new", "Fish fry")]
            .map { #"{"card":\#($0)}"# }.joined(separator: ",") + "]"
        let reader = api(town, signedIn: true)
        let whole = try await reader.getTownCalendar()
        XCTAssertEqual(whole.map(\.title), ["Bingo night", "Fish fry"])
        XCTAssertEqual(town.dbReads, ["rpc/get_town_calendar_mine", "rpc/get_town_calendar"])

        town.db["rpc/get_town_calendar_mine"] = "null"
        _ = try await reader.getTownCalendar()
        XCTAssertEqual(town.dbReads.suffix(2), ["rpc/get_town_calendar_mine", "rpc/get_town_calendar"],
                       "a copy too old answers null: the whole calendar, built now")
    }

    func testTheMergeLaysTheReadersBitsOverTheFilesCard() throws {
        let file = Data(#"[{"card":{"id":"a","title":"Bingo","going":false,"going_count":2}}]"#.utf8)
        let parts = Data(#"{"ids":["a"],"cards":{},"on":{"a":{"going":true,"going_count":3}}}"#.utf8)
        let rows = try XCTUnwrap(CommunityAPI.mergedCalendarRows(file: file, parts: parts))
        let card = try XCTUnwrap((JSONSerialization.jsonObject(with: rows) as? [[String: Any]])?.first?["card"] as? NSDictionary)
        XCTAssertEqual(card, ["id": "a", "title": "Bingo", "going": true, "going_count": 3] as NSDictionary)
        XCTAssertNil(CommunityAPI.mergedCalendarRows(file: file, parts: Data("null".utf8)))
    }

    // MARK: - The Event calendar's pill and the reader's order

    func testThePillReusesARecentReadUntilANotInterestedOrAMinutePasses() async {
        let town = Town([])
        let model = SearchModel(supabase: Supabase(auth: FakeTokenProvider(), send: town.send), defaults: defaults)
        await model.loadCalendar()
        let reads = { town.dbReads.filter { $0 == "rpc/get_town_calendar" }.count }
        XCTAssertEqual(reads(), 1)
        await model.loadCalendar(fresh: SearchModel.calendarFresh)
        XCTAssertEqual(reads(), 1, "Search read it seconds ago")
        await model.loadCalendar(fresh: SearchModel.calendarFresh, now: .now.addingTimeInterval(SearchModel.calendarFresh))
        XCTAssertEqual(reads(), 2, "a minute on, the pill reads again")
        CommunityAPI.lastFeedChoice = .now.addingTimeInterval(1)
        await model.loadCalendar(fresh: SearchModel.calendarFresh)
        XCTAssertEqual(reads(), 3, "a Not interested since: read again")
        model.accountChanged()
        await model.loadCalendar(fresh: SearchModel.calendarFresh)
        XCTAssertEqual(reads(), 4, "another account: read again")
    }

    func testSignedInTheOrderComesInTheCalendarsOwnReadUnlessItIsKept() async throws {
        let town = Town([Self.calendar])
        town.files = ["calendar.json": "[" + #"{"card":\#(card("a", "Bingo night"))}"# + "]"]
        town.db["rpc/get_town_calendar_mine"] = #"{"ids":["a"],"cards":{},"on":{},"order":[{"id":"a","points":3.5,"fits":true}]}"#
        let model = SearchModel(supabase: Supabase(auth: FakeTokenProvider(), send: town.send, files: true), defaults: defaults)
        await model.loadCalendar()
        XCTAssertEqual(model.calendarOrder?.ranks["a"]?.points, 3.5)
        XCTAssertEqual(town.dbReads, ["rpc/get_town_calendar_mine"], "one read: the order rides along")
        XCTAssertTrue(town.dbBodies[0].contains(#""p_order":true"#))
        await model.loadCalendar()
        XCTAssertEqual(town.dbReads.count, 2)
        XCTAssertFalse(town.dbBodies[1].contains("p_order"), "an order under 5 minutes old isn't asked again")

        town.db["rpc/get_town_calendar_mine"] = "null"
        model.accountChanged()
        await model.loadCalendar()
        XCTAssertEqual(Array(town.dbReads.suffix(3)), ["rpc/get_town_calendar_mine", "rpc/get_town_calendar",
                                                       "rpc/get_calendar_order"], "parts that came apart: both alone")
    }

    func testTheReadersOrderIsKeptFiveMinutesAndGoesWithTheAccount() async {
        let town = Town([])
        town.db["rpc/get_calendar_order"] = #"[{"id":"a","points":2.5,"fits":true}]"#
        let model = SearchModel(supabase: Supabase(auth: FakeTokenProvider(), send: town.send), defaults: defaults)
        let orders = { town.dbReads.filter { $0 == "rpc/get_calendar_order" }.count }
        await model.loadCalendar()
        await model.loadCalendar()
        XCTAssertEqual(orders(), 1, "kept")
        XCTAssertEqual(model.calendarOrder?.ranks["a"]?.points, 2.5)
        model.accountChanged()
        await model.loadCalendar()
        XCTAssertEqual(orders(), 2, "another account's order is its own")
    }
}
