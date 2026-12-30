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

    /// One people icon for one thing (BP app break-it 45): two people is Friends, three is Groups, a checked person is
    /// Following. Each place: its file, words on the icon's line or the one beside it, and the icon.
    private static let peopleIcons: [(file: String, words: String, icon: String)] = [
        ("RootView.swift", "case .friends:  return \"person", "person.2"),
        ("NewPost.swift", "Label(NewPostCopy.friends", "person.2"),
        ("NewPost.swift", "Image(systemName: model.draft.friendsOnly", "person.2"),
        ("NewEventPage.swift", "Label(NewPostCopy.friends", "person.2"),
        ("NewEventPage.swift", "Image(systemName: model.draft.friendsOnly", "person.2"),
        ("OnboardingFlow.swift", "case .friends:   \"person", "person.2"),
        ("CardTime.swift", "Text(NewPostCopy.friends)", "person.2"),
        ("PrivacyPage.swift", "\"Show my plans to friends\"", "person.2.fill"),
        ("NewEventPage.swift", "group.isPrivate ? \"lock.fill\"", "person.3.fill"),
        ("ProfilePage.swift", "case .groups: Image(", "person.3"),
        ("SearchModel.swift", "case .club:", "person.3"),
        ("YouPage.swift", "PhotoOr(group?.imageUrl", "person.3"),
        ("ModerationView.swift", "ReviewRow.groupTag(kind: club.kind)", "person.3"),
        ("TeamPage.swift", "case \"arts\": return", "person.3"),
        ("PrivacyPage.swift", "title: \"Following\"", "person.fill.checkmark"),
        ("PrivacyPage.swift", "\"Show me to neighbors going\"", "person.fill"),
    ]

    func testEachPeopleIconMeansOneThing() throws {
        let lines = try Self.codeLines()
        for place in Self.peopleIcons {
            let file = lines.filter { $0.file == place.file }
            let hits = file.indices.filter { file[$0].line.contains(place.words) }
            XCTAssertEqual(hits.count, 1, "\(place.file): \"\(place.words)\" should be on one line")
            guard let n = hits.first else { continue }
            let near = file[max(n - 1, 0)...min(n + 1, file.count - 1)].map(\.line).joined(separator: "\n")
            XCTAssertTrue(near.contains("\"\(place.icon)\""), "\(place.file):\(file[n].number) should show \(place.icon)")
        }
    }

    /// One look for one kind of question (BP app break-it 42): an ask before something that can't be undone comes in
    /// Apple's list (`confirmationDialog`), from the button or row that asked. The box in the middle (`alert`) only
    /// tells. Delete account keeps the box: on iOS 26.5 the list shows no Cancel, and the only button in sight would be
    /// the one that can't be undone. Remove business, two rows above it, asks in the same box (business-accounts 33,
    /// Jesse's yes to its mock, 2026-12-28).
    func testEveryQuestionAsksInTheListButDeleteAccountAndRemoveBusiness() throws {
        let lines = try Self.codeLines()
        let boxed = lines.filter { $0.line.contains(".alert(") && $0.line.contains("?\"") }
            .map { "\($0.file):\($0.number) \($0.line.trimmingCharacters(in: .whitespaces))" }
        XCTAssertEqual(boxed.count, 2, "a question in Apple's alert:\n" + boxed.joined(separator: "\n"))
        XCTAssertTrue(boxed.contains { $0.contains("\"Delete your account?\"") }, "Delete account lost its box")
        XCTAssertTrue(boxed.contains { $0.contains("\"Remove \\(place") }, "Remove business lost its box")

        let listed = lines.filter { $0.line.contains(".confirmationDialog(") }.flatMap { Self.literals(in: $0.line) }
        for question in ["Delete comment?", "Delete post?", "Leave this group?", "Leave this chat?"] {
            XCTAssertTrue(listed.contains(question), "\"\(question)\" doesn't ask in Apple's list")
        }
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
