//
//  LaunchFlagsTests.swift
//  Block Party — the DEBUG launch flags have one reader, and docs/debug-flags.md lists
//  exactly the flags it knows (codebase-health 21).
//

import XCTest
@testable import BlockParty

final class LaunchFlagsTests: XCTestCase {

    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()      // BlockPartyTests
        .deletingLastPathComponent()      // repo root

    /// The launch's mode, which only the one client acts on: offline wins when both are passed, on every screen;
    /// `-town-refuse`, `-town-server-fault` and `-town-offline-for` are read with it.
    func testOfflineBeatsSamples() {
        let now = Date()
        XCTAssertEqual(LaunchFlags.mode(for: ["-open-tab", "town", "-town-samples"]), .samples(refuse: false))
        XCTAssertEqual(LaunchFlags.mode(for: ["-town-samples", "-town-refuse"]), .samples(refuse: true))
        XCTAssertEqual(LaunchFlags.mode(for: ["-town-offline"]), .offline(back: .distantFuture, fault: false, kept: true))
        XCTAssertEqual(LaunchFlags.mode(for: ["-town-samples", "-town-offline"]), .offline(back: .distantFuture, fault: false, kept: true))
        XCTAssertEqual(LaunchFlags.mode(for: ["-town-offline", "-town-samples", "-town-server-fault"]),
                       .offline(back: .distantFuture, fault: true, kept: true))
        XCTAssertEqual(LaunchFlags.mode(for: ["-town-offline", "-town-offline-for", "8"], now: now),
                       .offline(back: now.addingTimeInterval(8), fault: false, kept: false), "a first launch keeps nothing")
        XCTAssertEqual(LaunchFlags.mode(for: []), .live)
    }

    /// A flag's value is the argument after it, once per time it's passed; a flag last in
    /// the list has none.
    func testValuesAreTheArgumentAfterTheFlag() {
        let arguments = ["BlockParty", "-map-zoom", "14", "-open-tab", "you", "-map-zoom", "16", "-tilt"]
        XCTAssertEqual(LaunchFlags.values(.mapZoom, in: arguments), ["14", "16"])
        XCTAssertEqual(LaunchFlags.values(.openTab, in: arguments), ["you"])
        XCTAssertEqual(LaunchFlags.values(.tilt, in: arguments), [])
        XCTAssertEqual(LaunchFlags.values(.dailyHour, in: arguments), [])
    }

    /// Every flag the app reads is in docs/debug-flags.md, and every flag documented there
    /// (above its "Dead flags" list) is one the app reads. Dotted names such as
    /// `-onboarding.step` are UserDefaults keys, not flags.
    func testEveryFlagIsDocumentedAndEveryDocumentedFlagIsRead() throws {
        let doc = try String(contentsOf: Self.root.appendingPathComponent("docs/debug-flags.md"), encoding: .utf8)
        let live = doc.components(separatedBy: "## Dead flags").first ?? doc
        let spans = live.matches(of: /`([^`]+)`/).map { String($0.1) }
        let documented = Set(spans.flatMap { span in
            span.matches(of: /(?:^|[^\w-])(-[a-z][a-z0-9.\-]*[a-z0-9])/).map { String($0.1) }
        }.filter { !$0.contains(".") })
        let read = Set(LaunchFlags.Flag.allCases.map(\.rawValue))

        XCTAssertEqual(read.subtracting(documented).sorted(), [], "read by the app but not in docs/debug-flags.md")
        XCTAssertEqual(documented.subtracting(read).sorted(), [],
                       "in docs/debug-flags.md but read by nothing: move it to the Dead flags list")
    }

    /// Only the one client reads the launch's mode and makes a client (and AuthStore, whose sign-in calls and quiet
    /// account sit under it): every screen asks it, so none can go around samples or offline (codebase-health-3 07).
    func testOnlyTheClientReadsTheModeOrMakesAClient() throws {
        let sources = Self.root.appendingPathComponent("BlockParty")
        let walker = try XCTUnwrap(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        var offenders: [String] = []
        let allowed: Set = ["SupabaseHTTP.swift", "AuthStore.swift", "LaunchFlags.swift"]
        for case let url as URL in walker where url.pathExtension == "swift" && !allowed.contains(url.lastPathComponent) {
            let text = try String(contentsOf: url, encoding: .utf8)
            for (index, line) in text.components(separatedBy: .newlines).enumerated()
            where line.contains("LaunchFlags.mode") || line.contains("Supabase(auth:") {
                offenders.append("\(url.lastPathComponent):\(index + 1)")
            }
        }
        XCTAssertEqual(offenders, [], "ask the session's client or Supabase.app, and its mode")
    }

    /// No screen reads the launch arguments itself: it asks `LaunchFlags`, so every screen
    /// resolves samples and offline the same way and Release reads none.
    func testOnlyLaunchFlagsReadsTheArguments() throws {
        let sources = Self.root.appendingPathComponent("BlockParty")
        let walker = try XCTUnwrap(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        var offenders: [String] = []
        for case let url as URL in walker where url.pathExtension == "swift" && url.lastPathComponent != "LaunchFlags.swift" {
            let text = try String(contentsOf: url, encoding: .utf8)
            for (index, line) in text.components(separatedBy: .newlines).enumerated()
            where line.contains(".arguments") {
                offenders.append("\(url.lastPathComponent):\(index + 1)")
            }
        }
        XCTAssertEqual(offenders, [], "read flags with LaunchFlags.has, .value or .mode")
    }
}
