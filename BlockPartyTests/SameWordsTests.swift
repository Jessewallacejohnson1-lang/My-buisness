import XCTest

/// One name for each action, and the app's spelling, in every word a person reads (BP app break-it 58: 44 and 47).
/// What VoiceOver speaks keeps "Block Party" as two words, so it says the name right; so does the note old calendar
/// copies carry (`CalendarSync.oldNote`), which is matched, never shown.
/// Its reach: one line at a time, so a `"""` block, an escaped quote, a spoken line that also holds shown words,
/// Info.plist and the server's own words (emails, notifications) go unread.
final class SameWordsTests: XCTestCase {
    /// Words the app no longer says, each with the one it says instead.
    private static let retired: [(old: String, now: String)] = [
        ("Create group", "Start a group"),
        ("Allow in Settings", "Open Settings"),
        ("Turn on in iPhone Settings", "Open Settings"),
        ("Turn it on in Settings", "Open Settings"),
        ("View on Map", "View on map"),
        ("Sync to Calendar", "Sync to calendar"),
        ("Find Groups", "Find groups"),
        ("No Groups", "No groups"),
        ("the Calendar", "the calendar"),
        ("neighbour", "neighbor"),
        ("Block Party", "BlockParty"),
    ]

    /// Lines whose words are spoken or matched, not read.
    private static let spoken = ["accessibilityLabel", "Announcement", "Spoken", "oldNote"]

    func testEveryWordAPersonReadsUsesTheOneName() throws {
        var found: [String] = []
        for (file, number, line) in try Self.codeLines() {
            if Self.spoken.contains(where: line.contains) { continue }
            for literal in Self.literals(in: line) {
                for word in Self.retired where literal.contains(word.old) {
                    found.append("\(file):\(number) says \"\(word.old)\", not \"\(word.now)\"")
                }
            }
        }
        XCTAssertTrue(found.isEmpty, found.joined(separator: "\n"))
    }

    // MARK: - Reading the app's code

    private static func codeLines() throws -> [(file: String, number: Int, line: String)] {
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("BlockParty")
        let walker = try XCTUnwrap(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        var lines: [(String, Int, String)] = []
        for case let url as URL in walker where url.pathExtension == "swift" {
            let text = try String(contentsOf: url, encoding: .utf8)
            for (i, line) in text.components(separatedBy: .newlines).enumerated()
            where !line.trimmingCharacters(in: .whitespaces).hasPrefix("//") {
                lines.append((url.lastPathComponent, i + 1, line))
            }
        }
        XCTAssertGreaterThan(lines.count, 10_000, "read too little of the app's code")
        return lines
    }

    /// The string literals on one line, a comment after the code left out.
    private static func literals(in line: String) -> [String] {
        let code = line.components(separatedBy: " // ").first ?? line
        let parts = code.components(separatedBy: "\"")
        return stride(from: 1, to: parts.count, by: 2).map { parts[$0] }
    }
}
