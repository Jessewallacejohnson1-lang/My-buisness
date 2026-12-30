//
//  GlassColorTests.swift
//  BlockPartyTests — the glass in your color (BP app backlog 133): your color comes with your row and goes with your
//  account, Appearance sends it alone and only when it changed, a neighbour's comes with `get_profile`, and white words read
//  on every color's fall, Yellow's and Silver's included.
//

import SwiftUI
import XCTest
@testable import BlockParty

@MainActor
final class GlassColorTests: XCTestCase {
    private lazy var auth = FakeTokenProvider(userId: "a")
    private let server = FakeServer()
    private lazy var phone: UserDefaults = {
        let name = "GlassColorTests.\(UUID().uuidString)"
        addTeardownBlock { UserDefaults(suiteName: name)?.removePersistentDomain(forName: name) }
        return UserDefaults(suiteName: name)!
    }()

    private func model() -> ProfileModel {
        ProfileModel(supabase: Supabase(auth: auth, send: server.send), phone: phone, signOut: {})
    }

    private func row(color: String?) -> FakeServer.Answer {
        FakeServer.Answer(body: """
            [{"user_id":"a","display_name":"Avery","interests":["coffee"],"onboarded_at":"2026-12-24T12:00:00Z",
              "color":\(color.map { "\"\($0)\"" } ?? "null")}]
            """)
    }

    /// The saves of your row, as JSON.
    private var saves: [[String: Any]] {
        server.requests.filter { $0.httpMethod == "POST" && $0.url!.path.hasSuffix("town_profiles") }
            .compactMap { $0.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } }
    }

    func testYourColorComesWithYourRowAndGoesWithTheAccount() async {
        server.answers["town_profiles"] = row(color: "blue")
        let profile = model()
        XCTAssertNil(profile.color, "nothing until the row lands")
        await profile.read()
        XCTAssertEqual(profile.color, .blue)
        let select = server.requests.first?.url?.query ?? ""
        XCTAssertTrue(select.contains("color"), "the read asks for it: \(select)")

        auth.userId = "b"
        profile.accountChanged()
        XCTAssertNil(profile.color, "a's color")
    }

    func testAColorNoLongerOfferedReadsAsNone() async {
        server.answers["town_profiles"] = row(color: "orange")
        let profile = model()
        await profile.read()
        XCTAssertNil(profile.color)
    }

    /// Appearance sends the color alone, and only when it changed; taking it off sends null, so the server clears it.
    func testAppearanceSendsTheColorAlone() async {
        server.answers["town_profiles"] = row(color: "blue")
        let profile = model()
        await profile.read()

        await profile.setColor(.blue)
        XCTAssertTrue(saves.isEmpty, "the same color stays home")

        await profile.setColor(.teal)
        XCTAssertEqual(saves.last?["color"] as? String, "teal")
        XCTAssertEqual(Set(saves.last?.keys.map { $0 } ?? []), ["user_id", "updated_at", "color"], "nothing else travels")
        XCTAssertEqual(profile.color, .teal)

        await profile.setColor(nil)
        XCTAssertTrue(saves.last?["color"] is NSNull, "\(saves.last ?? [:])")
        XCTAssertNil(profile.color)
    }

    func testARefusedColorGoesBackAndShakes() async {
        server.answers["town_profiles"] = row(color: "blue")
        let profile = model()
        await profile.read()

        server.failure = URLError(.notConnectedToInternet)
        await profile.setColor(.teal)

        XCTAssertEqual(profile.color, .blue, "the last one is back")
        XCTAssertEqual(profile.colorFailures, 1)
    }

    /// A color picked before your row was read (a slow signal) still gets the rest of the row after it.
    func testAColorPickedBeforeYourRowIsReadStillReadsIt() async {
        server.answers["town_profiles"] = row(color: "teal")
        let profile = model()

        await profile.setColor(.teal)

        XCTAssertTrue(profile.rowRead)
        XCTAssertEqual(profile.displayName, "Avery")
        XCTAssertEqual(profile.color, .teal)
    }

    /// Settings' Interests save sends the Interests alone, and Edit profile's save sends neither them nor the color
    /// (BP app settings-appearance 01), so neither page clears what the other holds.
    func testInterestsAndEditProfileSaveOnlyTheirOwn() async {
        server.answers["town_profiles"] = row(color: "blue")
        let profile = model()
        await profile.read()

        let interests = await profile.save(interests: ["coffee", "music"])
        XCTAssertNil(interests)
        XCTAssertEqual(saves.last?["interests"] as? [String], ["coffee", "music"])
        XCTAssertEqual(Set(saves.last?.keys.map { $0 } ?? []), ["user_id", "updated_at", "interests"], "nothing else travels")
        XCTAssertEqual(profile.interestIds, ["coffee", "music"])
        XCTAssertEqual(profile.lateLandings, 1, "the Town feed reads again, sorted by them")
        XCTAssertEqual(profile.displayName, "Avery")

        _ = await profile.save(name: "Avery Lund", image: nil, bio: "")
        XCTAssertEqual(saves.last?["display_name"] as? String, "Avery Lund")
        XCTAssertNil(saves.last?["interests"])
        XCTAssertNil(saves.last?["color"])
        XCTAssertEqual(profile.color, .blue)
        XCTAssertEqual(profile.lateLandings, 1, "a new name moves nothing in Town")
    }

    func testANeighboursColorComesWithTheirProfile() throws {
        let extras = try Supabase.decode(Data(#"[{"friends":3,"group_ids":[],"both_going":[],"color":"pink"}]"#.utf8), as: [ProfileExtras].self)
        XCTAssertEqual(extras.first?.color, "pink")
        let older = try Supabase.decode(Data(#"[{"friends":3,"group_ids":[],"both_going":[]}]"#.utf8), as: [ProfileExtras].self)
        XCTAssertNil(older.first?.color, "a get_profile from before still reads")
    }

    func testTheGlassWearsTheColorAndCutsOutItsMiddle() {
        XCTAssertNil(PageGlass.profile.color)
        let blue = PageGlass.profile.wearing(.blue)
        XCTAssertEqual(blue.color, .blue)
        XCTAssertEqual(blue.sub, PageGlass.profile.sub, "the words stay the glass's")
        XCTAssertEqual(PageGlass.profile.wearing(nil).gap, Hue.glassGroundMid)
    }

    /// The ticket's build check: white words on each color's fall, measured at its lightest, the top, read at 4.5 to
    /// 1 or better (WCAG AA for body text), and the glass's grey words at 3 to 1 (large text and parts).
    func testWhiteWordsReadOnEveryColorsFall() {
        let env = EnvironmentValues()
        func luminance(_ color: Color) -> Double {
            let c = color.resolve(in: env)
            return 0.2126 * Double(c.linearRed) + 0.7152 * Double(c.linearGreen) + 0.0722 * Double(c.linearBlue)
        }
        func contrast(_ a: Double, _ b: Double) -> Double { (max(a, b) + 0.05) / (min(a, b) + 0.05) }
        for color in OnboardingColor.allCases {
            for (index, stop) in GlassMetric.fallStops(color.hue).enumerated() {
                let ground = luminance(stop)
                XCTAssertGreaterThanOrEqual(contrast(1, ground), 4.5, "\(color) stop \(index)")
                let grey = luminance(stop.mix(with: Hue.glassInk, by: PageGlass.profile.sub, in: .device))
                XCTAssertGreaterThanOrEqual(contrast(grey, ground), 3, "\(color) stop \(index), grey words")
            }
        }
    }
}
