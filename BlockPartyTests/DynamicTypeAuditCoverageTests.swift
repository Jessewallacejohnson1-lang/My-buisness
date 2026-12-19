//
//  DynamicTypeAuditCoverageTests.swift
//  Block Party — an audit only covers what it opens.
//
//  `DynamicTypeAuditTests` (UI target) launches the app at accessibility text sizes
//  and lets iOS report what clips, truncates, or overlaps. It is only as good as
//  the list of screens it opens, and that list does not grow by itself. A screen
//  added next month that nobody adds to the walk is not "passing" — it is unseen,
//  which reads exactly the same in a green build and is the way this whole effort
//  quietly dies.
//
//  So every presented screen in the app is accounted for HERE, in one of two ways:
//  it is audited, or it is on the record as not yet audited with a reason. A new
//  `.sheet` or `.fullScreenCover` that is in neither fails this test. That is the
//  point — the failure is a prompt to make a decision, not busywork.
//
//  This runs in the unit target because it reads source, needs no simulator, and
//  finishes in milliseconds. It is a ledger, not a renderer.
//

import XCTest

final class DynamicTypeAuditCoverageTests: XCTestCase {

    /// Where a presented screen stands with the accessibility audit.
    enum Coverage {
        /// Opened by `DynamicTypeAuditTests`, under this surface id.
        case audited(surface: String)
        /// Not opened yet, and why. Shrinking this list is the work; nothing here
        /// is a permanent exemption, and an entry with a vague reason is a bug in
        /// the entry.
        case notYetAudited(reason: String)
    }

    /// Every `.sheet` / `.fullScreenCover` in the app, keyed `File.swift:$binding`
    /// — stable when lines move, and loud when a binding is renamed.
    static let ledger: [String: Coverage] = [
        // Was `.audited(surface: "you-profile")` until 2026-09-22, when the walk was
        // scoped to developed pages (Jesse). `ProfileView` is a real screen but is
        // still moving, and its unfinished states — "No plans yet", "a neighbor",
        // "Around town" — were what the auditor kept reporting. It goes back to
        // `.audited` the day the page is finished; the surface is parked in
        // `DynamicTypeAuditTests.notDevelopedYet`, ready to move one line.

        "EditProfileView.swift:$connectingLinkedIn": .notYetAudited(reason: "Connect LinkedIn (BP app friends 10): a logo, a title, a line and two buttons in a sheet sized to its content, so larger text grows it. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "ProfileView.swift:$addingLinkedIn": .notYetAudited(reason: "Connect LinkedIn (BP app friends 10, from Add your LinkedIn, onboarding-fixes 08): a logo, a title, a line and two buttons in a sheet sized to its content, so larger text grows it. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "BusinessPage.swift:$editing": .notYetAudited(reason: "Edit page (business-accounts 17): Apple's grouped form in a sheet that scrolls, so larger text wraps and scrolls; its Days and times sheet has a fixed height. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "InsightsPage.swift:$showingAbout": .notYetAudited(reason: "About Insights (business-accounts 11): a list of what each number counts in a sheet that scrolls, so larger text wraps and scrolls. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "OnboardingPhone.swift:$countryOpen": .notYetAudited(reason: "Phone's two countries in Apple's sheet (onboarding 44): a title and two rows. Its height is fixed, so larger text would scroll off. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "OnboardingPhone.swift:$whyOpen": .notYetAudited(reason: "Phone's What if my number changes? in Apple's sheet (onboarding 44): a title, two lines and Got it. Its height is fixed, so larger text would run off. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "ProfileView.swift:$changing": .notYetAudited(reason: "The Phone and Code steps from Settings (onboarding 17): the same screen as onboarding's, which isn't audited either. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "OnboardingProfile.swift:$camera": .notYetAudited(reason: "Apple's own camera (UIImagePickerController) for onboarding's photo: no text of ours to scale."),
        "GroupLink.swift:$showingCode": .notYetAudited(reason: "A Group's code from Invite friends (start-a-group 07): Your code's sheet (CodeSheet) with the Group's picture, name, kind, the QR code and Share. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "FriendsWaysIn.swift:$showingCode": .notYetAudited(reason: "Your code (friends 07): a photo, a name, a line, the QR code and two buttons in Apple's sheet, as tall as it measures. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "FriendsHomePage.swift:$newChat": .notYetAudited(reason: "The same New chat sheet as MessagesPage.swift:$picking, from the Friends tab's + New chat (friends 11). The audit waits until chat has a seed of its own."),
        "FriendsHomePage.swift:$starting": .notYetAudited(reason: "New group, then Invite friends (start-a-group 02): a photo well, a name field, Kind's chips that wrap, and friend rows. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "GroupPage.swift:$editing": .notYetAudited(reason: "Edit group (BP app start-a-group 04): Apple's grouped Form, whose rows grow and wrap by themselves; the picked members' row truncates its names. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "GroupPage.swift:$newEvent": .notYetAudited(reason: "New post's New event with the Group as host (BP app start-a-group 05): the same sheet as RootView.swift's New post, its host pill truncating a long Group name. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "GroupPage.swift:$inviting": .notYetAudited(reason: "Invite friends from a Group page's + Invite (BP app start-a-group 10): the Group's picture and name, friend rows with Invite, then Share link, Copy link and Code, in a sheet that scrolls, so larger text wraps and scrolls. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "GroupPage.swift:$settingMeets": .notYetAudited(reason: "Add when you meet (BP app start-a-group 05): Apple's grouped Form, whose rows grow and wrap by themselves. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "ProfileView.swift:$switching": .notYetAudited(reason: "Switch (BP app business-accounts 09): two one-line rows, you and your Place, in a sheet whose height is set for the default size; a long name truncates. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "OwnerSwitch.swift:$bound.switching": .notYetAudited(reason: "Switch from your Place's name on You (BP app business-accounts 14): the same sheet as ProfileView.swift:$switching. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "NewPost.swift:$switching": .notYetAudited(reason: "Switch from New post's name: the same sheet as ProfileView.swift:$switching. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "ProfileView.swift:$startingGroup": .notYetAudited(reason: "The same New group sheet as FriendsHomePage.swift:$starting, from the end of your Groups. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "ProfileView.swift:$showingCode": .notYetAudited(reason: "Your code from your Profile's share button (profile-middle): the same sheet as FriendsWaysIn.swift:$showingCode, a photo, a name, a line, the QR code and two buttons in Apple's sheet, as tall as it measures. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "YourCode.swift:$scanning": .notYetAudited(reason: "Scan a code (friends 07): Apple's own scanner (VisionKit) with our round X and a one-line pill; the camera-off note wraps. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "SearchNowMap.swift:$open": .notYetAudited(reason: "The same full-screen map as RootView.swift's, grown from Search's small map (BP app happening-now 09). Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "RootView.swift:$open.showMap": .notYetAudited(reason: "The full-screen map. Its text is the bubbles' time tags, one pill and the event card's four lines; the card's title is one line and truncates at the largest sizes. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "FriendMenu.swift:$addingName": .notYetAudited(reason: "Edit profile, from a friend request refused for want of a name: the same screen as ProfileView.swift:$editing, not yet audited either."),
        "FeedCardMenu.swift:$isPresented": .notYetAudited(reason: "A Town feed card's and the Event of the day poster's ••• sheet (one `FeedCardMenuSheet`, ticket 21). Three short lines and a row; its height follows its content. The admin's ten-row Score box has no scroll, so at the largest sizes it can run off the screen. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "FeedCardMenu.swift:$editingInterests": .notYetAudited(reason: "Edit profile, opened from the ••• sheet: the same screen as ProfileView.swift:$editing, not yet audited either."),
        "FeedPostCard.swift:$commentsOpen": .notYetAudited(reason: "A post's comments (BP app backlog 38): Apple's sheet at 70% and full, each comment's name line and words wrap, Reply is one short word, the box grows to five lines. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "TownNewsCard.swift:$commentsOpen": .notYetAudited(reason: "A News's comments (BP app news 03): the same sheet as FeedPostCard.swift:$commentsOpen. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "NewsPage.swift:$commentsOpen": .notYetAudited(reason: "A News's comments from its page or the bell (BP app news 03): the same sheet as FeedPostCard.swift:$commentsOpen. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "ProfileView.swift:$editing": .notYetAudited(reason: "Edit profile. A form at AX5 is exactly where truncation hurts — high priority."),
        "ProfileView.swift:$showAbout": .notYetAudited(reason: "About. Long copy."),
        "OnboardingSchools.swift:$opened": .notYetAudited(reason: "A school's pop-up on onboarding's Schools step (onboarding 61): the school page's crest, name, search and one-line activity rows, which truncate at the largest sizes. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "ProfilePage.swift:$showingPhoto": .notYetAudited(reason: "A profile's photo, whole, with only a close button: no text to grow."),
        "BusinessPage.swift:$showingPhotos": .notYetAudited(reason: "A business's cover photos, whole (`CoverPhotoViewer`), with only a close button: no text to grow."),
        "ProfileView.swift:$showModeration": .notYetAudited(reason: "Moderation. Long copy."),
        "EditProfileView.swift:$showInterests": .notYetAudited(reason: "Interest picker; a grid of chips, which is what breaks first at AX5."),
        "ModerationView.swift:$link": .notYetAudited(reason: "Safari view on a found event's page — system UI, scales on its own."),
        "TownNewsCard.swift:$link": .notYetAudited(reason: "Safari view on a town news post (town-feed 35) — system UI, scales on its own."),
        "RootView.swift:$creating": .notYetAudited(reason: "New post, from the Town bar's + (BP app post-screen): the name line wraps, the chips scroll sideways, the words grow; its Event chip's name field and Place row hold one line and truncate at the largest sizes; Tag friends and Place are Lists that wrap. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "MessagesPage.swift:$picking": .notYetAudited(reason: "New message (messages 02): a search and a list of friends, one line each; the group name field and the foot's button grow with the text. The audit waits until chat has a seed of its own."),
        "ShareSheet.swift:$center.showing": .notYetAudited(reason: "The share sheet (BP app share-sheet 01): Apple's sheet at Hypelist's measured height, a title, the story card (a picture, so its words don't grow), two rows of round buttons with one-line words that truncate at the largest sizes. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "ShareSheet.swift:$searchOpen": .notYetAudited(reason: "Send to, the share sheet's Search (BP app backlog 48): Apple's sheet over it with a search capsule, faces three across with one-line names that truncate at the largest sizes, and a message box and Send that rise once a face is picked. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "ChatPage.swift:$sendingEvent": .notYetAudited(reason: "Send an Event, a chat's + (messages 02): a title and a list of Events, a one-line title and a one-line date each, which truncate at the largest sizes; the sheet's short height is set for the default size and it opens to large. The audit waits until chat has a seed of its own."),
        "ChatPage.swift:$open": .notYetAudited(reason: "A chat's photo, whole, with only a close button: no text to scale."),
        "ChatRoomRow.swift:$gate.asking": .notYetAudited(reason: "A Going chat's one birthday ask (five-tabs 06 and 07): a headline, a line, onboarding's own field and Apple's wheel, as its birthday step."),
        "GroupPage.swift:$gate.asking": .notYetAudited(reason: "The same birthday ask as ChatRoomRow.swift:$gate.asking, from a Group page's Group chat tab (start-a-group 14)."),
        "EventGoing.swift:$open": .notYetAudited(reason: "Who's going (inside-cards 36): a headline, a line and a button at Luma's measured height, then a scrolling list of first names. Text-size checks wait for Jesse (MEMORY.md, 2026-09-24)."),
        "EventPage.swift:$showingPhotos": .notYetAudited(reason: "An Event's photos, whole (`CoverPhotoViewer`, card-opens-luma 04), with only a close button: no text to grow."),
        "TownNewsCard.swift:$photosOpen": .notYetAudited(reason: "A business News post's photos, whole (`CoverPhotoViewer`, post-card 02), with only a close button: no text to grow."),
        "EventPage.swift:$calendarShown": .notYetAudited(reason: "Apple's own add-to-Calendar sheet (EventKitUI), from the Event page's day row (event-page-formats 06) — system UI, scales on its own."),
    ]

    /// A new screen must be a deliberate decision, not a silent gap.
    func testEveryPresentedScreenIsAccountedFor() throws {
        let presented = try presentedScreens()
        let missing = presented.subtracting(Self.ledger.keys).sorted()

        XCTAssertTrue(missing.isEmpty, """
            These screens are presented by the app but are not in the audit ledger, \
            so nothing checks them at accessibility text sizes. Add each one to \
            `ledger` — `.audited` once `DynamicTypeAuditTests` opens it, or \
            `.notYetAudited` with a real reason:
            \(missing.map { "  • \($0)" }.joined(separator: "\n"))
            """)
    }

    /// A ledger that outlives the screens it describes stops being read.
    func testLedgerHasNoStaleEntries() throws {
        let presented = try presentedScreens()
        let stale = Set(Self.ledger.keys).subtracting(presented).sorted()

        XCTAssertTrue(stale.isEmpty, """
            These ledger entries no longer match any presentation in the app — the \
            screen was removed or its binding renamed. Delete or update them:
            \(stale.map { "  • \($0)" }.joined(separator: "\n"))
            """)
    }

    // MARK: - Scanning

    private func presentedScreens() throws -> Set<String> {
        let sources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("BlockParty")

        guard let walker = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil) else {
            XCTFail("Could not read \(sources.path) — the coverage ledger did not run")
            return []
        }

        // `.sheet(isPresented: $x)` / `.sheet(item: $x)` / `.fullScreenCover(…)`.
        let pattern = try NSRegularExpression(
            pattern: #"\.(?:sheet|fullScreenCover)\((?:isPresented|item):\s*\$([A-Za-z_][A-Za-z0-9_.]*)"#
        )

        var found: Set<String> = []
        for case let url as URL in walker where url.pathExtension == "swift" {
            let text = try String(contentsOf: url, encoding: .utf8)
            for line in text.components(separatedBy: .newlines) {
                let code = line.trimmingCharacters(in: .whitespaces)
                if code.hasPrefix("//") { continue }
                let range = NSRange(code.startIndex..., in: code)
                for match in pattern.matches(in: code, range: range) {
                    guard let binding = Range(match.range(at: 1), in: code) else { continue }
                    found.insert("\(url.lastPathComponent):$\(code[binding])")
                }
            }
        }
        return found
    }
}
