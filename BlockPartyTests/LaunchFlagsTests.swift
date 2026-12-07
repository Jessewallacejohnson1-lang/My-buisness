//
//  LaunchFlagsTests.swift
//  Block Party — the DEBUG launch flags have one reader, and each flag its line above its case
//  (codebase-health 21, codebase-health-3 17).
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
        XCTAssertEqual(LaunchFlags.mode(for: ["-daily-samples"]), .samples(refuse: false), "Daily's samples leave nothing")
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

    /// Every flag has its line: a `///` comment right above its case that starts with the flag's own name, which
    /// Xcode's Quick Help shows, in place of a second copy in a document (codebase-health-3 17).
    func testEveryFlagHasItsLine() throws {
        let source = try String(contentsOf: Self.root.appendingPathComponent("BlockParty/Support/LaunchFlags.swift"),
                                encoding: .utf8)
        let lines = source.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        let bare = LaunchFlags.Flag.allCases.filter { flag in
            guard var top = lines.firstIndex(where: { $0.hasSuffix("= \"\(flag.rawValue)\"") }) else { return true }
            while top > 0, lines[top - 1].hasPrefix("///") { top -= 1 }
            let name = "/// `\(flag.rawValue)"
            return !lines[top].hasPrefix(name + "`") && !lines[top].hasPrefix(name + " ")
        }
        XCTAssertEqual(bare.map(\.rawValue), [], "write the flag's line above its case, starting with the flag")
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
