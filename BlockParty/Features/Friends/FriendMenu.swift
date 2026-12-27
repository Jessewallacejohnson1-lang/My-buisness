//
//  FriendMenu.swift
//  Block Party — the friend menu: Apple's own menu from the ••• on a friend's row, the ••• at the top right of anyone's
//  page, and the Friends button, as on a Place, a Group, a chat and your own post (BP app break-it 49, Jesse's pick A
//  on the Same feel page, 2026-12-25: "yes can you run all of them"). Its rows are the friend sheet's of 2026-10-13,
//  which it replaces: Unfollow (or Follow), then Unfriend for a friend, then Block and Report, the last two red.
//  Unfollow (follows 02) keeps the friendship and asks nothing. Unfriend and Block each ask once in Apple's alert, and
//  Report asks why in Apple's dialog (BP app launch-ready 38), all on the app's root, since the menu closes on a pick.
//  Nobody is told.
//

import SwiftUI

/// The friend menu's rows, for a `Menu`'s content.
struct FriendMenu: View {
    let person: Neighbor
    @Environment(FriendsBook.self) private var book
    @Environment(RealLifeActions.self) private var actions

    var body: some View {
        let relation = book.relation(person)
        if relation != .blocked { followRow(friends: relation == .friends) }
        ForEach(FriendsBook.menuChoices(for: relation), id: \.self) { action in
            Button(role: action == .block ? .destructive : nil) {
                book.asking = FriendsBook.Question(action: action, person: person)
            } label: {
                Label(action == .block ? "Block \(person.firstName)" : "Unfriend \(person.firstName)",
                      systemImage: action == .block ? "hand.raised" : "person.fill.xmark")
            }
        }
        // `friend-report`: someone already blocked can be reported too.
        Button(role: .destructive) { book.reporting = person } label: {
            Label("Report \(person.firstName)", systemImage: "flag")
        }
    }

    /// `friend-unfollow`: "Unfollow Sam", "Stay friends" under it, as Facebook's. Unfollowed, it offers Follow back.
    /// One tap, no question. Before a read (their page reads it), a friend counts as followed and anyone else not.
    private func followRow(friends: Bool) -> some View {
        let follow = FollowTarget(type: .profile, id: person.id)
        let following = actions.follow(follow, unread: friends).isFollowing
        // A menu row reads its first Text as the title, a second as the line under it, and the Image as its icon.
        return Button { actions.toggleFollow(follow, unread: friends) } label: {
            Text("\(following ? "Unfollow" : "Follow") \(person.firstName)")
            if following && friends { Text("Stay friends") }
            Image(systemName: following ? "person.badge.minus" : "person.badge.plus")
        }
    }
}

/// The friend menu's questions (`unfriend-confirm`, `block-confirm`, Report's reasons), and `friend-limit`,
/// `friend-name-needed` and a Block that didn't go through, in Apple's alert, on the app's root (follows 05).
private struct FriendSurfaces: ViewModifier {
    let book: FriendsBook
    /// Edit profile, from a friend request refused for want of a name.
    @State private var addingName = false
    /// The last refusal said, kept while its alert fades so its words don't change.
    @State private var said: FriendsBook.Problem = .limit
    /// The last question and the last person reported, kept while they fade so their words don't change.
    @State private var asked: FriendsBook.Question?
    @State private var reported: Neighbor?
    /// A report that didn't go says so (one that went raises `ReportThanks`).
    @State private var reportFailed = false
    /// A report on its way: a second pick waits, so a slow network can't send it twice.
    @State private var sending = false

    func body(content: Content) -> some View {
        content
            .alert((book.problem ?? said).title,
                   isPresented: Binding(get: { book.problem != nil },
                                        set: { if !$0 { book.problem = nil } }),
                   presenting: book.problem) { problem in
                if problem == .nameNeeded {
                    Button("Cancel", role: .cancel) {}
                    Button("Add name") { addingName = true }
                } else {
                    Button("OK", role: .cancel) {}
                }
            } message: { problem in
                if let message = problem.message { Text(message) }
            }
            .alert(question.map { "\($0.action == .block ? "Block" : "Unfriend") \($0.person.firstName)?" } ?? "",
                   isPresented: Binding(get: { book.asking != nil }, set: { if !$0 { book.asking = nil } }),
                   presenting: book.asking) { question in
                Button(question.action == .block ? "Block" : "Unfriend", role: .destructive) {
                    book.act(question.action, question.person)
                }
                Button("Cancel", role: .cancel) {}
            } message: { question in
                if question.action == .block { Text("They won't be able to find you or add you. They won't be told.") }
            }
            .confirmationDialog("Why are you reporting \((book.reporting ?? reported)?.firstName ?? "them")?",
                                isPresented: Binding(get: { book.reporting != nil },
                                                     set: { if !$0 { book.reporting = nil } }),
                                titleVisibility: .visible, presenting: book.reporting) { person in
                ForEach(ReportReason.allCases.filter(\.hides)) { reason in
                    Button(reason.label) { report(person, reason) }
                }
                Button("Cancel", role: .cancel) {}
            }
            .alert("Couldn't send the report", isPresented: $reportFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(FeedStateCopy.retryMessage)
            }
            .onChange(of: book.problem) { _, problem in if let problem { said = problem } }
            .onChange(of: book.asking) { _, question in if let question { asked = question } }
            .onChange(of: book.reporting) { _, person in if let person { reported = person } }
            .overlay(alignment: .bottom) { ReportThanks(book: book) }
            .sheet(isPresented: $addingName) { AddNameSheet() }
    }

    private var question: FriendsBook.Question? { book.asking ?? asked }

    private func report(_ person: Neighbor, _ reason: ReportReason) {
        guard !sending else { return }
        sending = true
        Task {
            defer { sending = false }
            do {
                try await CommunityAPI(.app).reportPerson(person.id, reason: reason)
                Haptics.success()
                book.thanked = person
            } catch {
                Log.network("FriendMenu.report: \(error)")
                reportFailed = true
            }
        }
    }
}

extension View {
    func friendSurfaces(_ book: FriendsBook) -> some View {
        modifier(FriendSurfaces(book: book))
    }
}

/// After a report from someone's menu (BP app launch-ready 38), Jesse's pick A on the BP taste mock
/// (https://claude.ai/artifact/A3fK6i3JXPCMGkWX31p7js, references/bp-taste-report-adjust, Instagram's note after a
/// report): a glass note rises at the bottom, 12 pt from each side, 22 pt corners, an ink check
/// and two lines, Block in Apple's red at its right. It goes by itself after 4 s (it stays while VoiceOver is on), and
/// a swipe down sends it away. Letting it go is the no: Block is one tap.
struct ReportThanks: View {
    let book: FriendsBook
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var drag: CGFloat = 0
    /// Its 4 s ran out under a finger: it goes when the finger lifts.
    @State private var timedOut = false
    private static let title = "Thanks for telling us"
    private static let line = "Nobody is told you reported them."

    enum Metric {
        static let side: CGFloat = 12
        /// The mock's 104 pt from the screen's bottom, less the home bar's 34: over the tab bar.
        static let bottom: CGFloat = 70
        static let corner: CGFloat = 22
        static let padH: CGFloat = 16
        static let padV: CGFloat = 14
        static let gap: CGFloat = 12
        static let check: CGFloat = 28
        /// Block's word grows this far each way to the finger.
        static let reach: CGFloat = 12
        static let stays: Duration = .seconds(4)
        /// How far down a swipe sends it away.
        static let dismiss: CGFloat = 24
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            if let person = book.thanked {
                note(person)
                    .id(person.id)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    .task(id: person.id) {
                        timedOut = false
                        AccessibilityNotification.Announcement("\(Self.title). \(Self.line)").post()
                        guard !voiceOver else { return }
                        try? await Task.sleep(for: Metric.stays)
                        guard !Task.isCancelled else { return }
                        // Never out from under a finger (taste.md, Motion: everything can be interrupted).
                        if drag == 0 { book.thanked = nil } else { timedOut = true }
                    }
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : Motion.sheet, value: book.thanked?.id)
        .padding(.horizontal, Metric.side)
        .padding(.bottom, Metric.bottom)
    }

    private func note(_ person: Neighbor) -> some View {
        HStack(spacing: Metric.gap) {
            Image(systemName: "checkmark")
                .font(.glyph(13, weight: .bold))
                .foregroundStyle(Hue.surface)
                .frame(width: Metric.check, height: Metric.check)
                .background(Hue.ink, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(Self.title)
                    .font(.sansBold(15))
                    .foregroundStyle(Hue.ink)
                Text(Self.line)
                    .font(.sans(13))
                    .foregroundStyle(Hue.inkSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if book.relation(person) != .blocked {
                Button("Block") {
                    book.act(.block, person)
                    book.thanked = nil
                }
                .font(.sansSemibold(15))
                .foregroundStyle(Hue.report)
                .buttonStyle(.press(.dim))
                // 44 pt to the finger without making the note taller than its two lines.
                .contentShape(Rectangle().inset(by: -Metric.reach))
                .accessibilityLabel("Block \(person.firstName)")
            }
        }
        .padding(.horizontal, Metric.padH)
        .padding(.vertical, Metric.padV)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: Metric.corner, style: .continuous))
        .offset(y: max(0, drag))
        .gesture(DragGesture(minimumDistance: 4)
            .onChanged { drag = $0.translation.height }
            .onEnded { value in
                if value.translation.height > Metric.dismiss || timedOut { book.thanked = nil }
                withAnimation(Motion.snappy) { drag = 0 }
            })
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape) { book.thanked = nil }
        // It waits under VoiceOver, so VoiceOver gets a way to send it off, as AgendaToast's "Not now".
        .accessibilityAction(named: "Close") { book.thanked = nil }
    }
}
