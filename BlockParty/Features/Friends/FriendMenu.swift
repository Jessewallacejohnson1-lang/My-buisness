//
//  FriendMenu.swift
//  Block Party — the friend sheet (BP app docs/plans/friends, ticket 04), from the ••• on a
//  friend's row, the ••• at the top right of anyone's page, and the Friends button: their
//  photo, name and since when, then Unfollow, Unfriend and Block for a friend, Block for anyone
//  else, and Report for anyone (BP app launch-ready 38). Unfollow (follows 02) keeps the friendship and asks nothing: one tap, and the sheet
//  closes. Unfriend and Block each ask once in Apple's alert over the sheet; saying yes closes
//  the sheet and `FriendsBook` acts. Nobody is told.
//
//  Reference: Facebook's friend sheet (BP app references/friends/fb-requests-4.jpg, 375pt at
//  1:1): the photo 31pt under the sheet's top, 48pt, 13pt to a 20pt bold name over a 17pt
//  grey line, 18pt to a full-width hairline, then 40pt grey circles 16pt apart with a 17pt
//  title 13pt from the circle. Apple's sheet carries it at the height it measures, so it drags
//  down with the finger. Mock Jesse said yes to on 2026-10-13:
//  https://claude.ai/artifact/RUmoV1bdCGHEnFhh97kykH
//

import SwiftUI

extension FriendsMetric {
    static let menuHeadTop: CGFloat = 31
    static let menuFace: CGFloat = 48
    static let menuGap: CGFloat = 13
    static let menuHeadBottom: CGFloat = 18
    static let menuCircle: CGFloat = 40
    static let menuRow: CGFloat = 56
    /// Hairline to the first circle, last circle to the sheet's foot: 16, less the row's own 8.
    static let menuRowsPad: CGFloat = 8
}

struct FriendMenu: View {
    let person: Neighbor
    /// Where you stood when the sheet opened: an Unfriend shouldn't rewrite the sheet as it
    /// slides away.
    @State private var relation: Neighbor.Relation
    @Environment(FriendsBook.self) private var book
    @Environment(RealLifeActions.self) private var actions
    @Environment(\.dismiss) private var dismiss
    /// The question up, and the last one asked, kept while the alert fades so its words don't change.
    @State private var asking: FriendsBook.Action?
    @State private var asked = FriendsBook.Action.block
    @State private var height: CGFloat = 240
    /// Report's reasons up; a report that didn't go says so over the sheet (one that went closes it: `ReportThanks`).
    @State private var reportAsked = false
    @State private var reportFailed = false
    /// A report on its way: a second pick waits, so a slow network can't send it twice.
    @State private var sending = false

    init(person: Neighbor, relation: Neighbor.Relation) {
        self.person = person
        _relation = State(initialValue: relation)
    }

    /// `friend-menu`: "Friends since October 2026" (this month for a friendship made since the
    /// last read); anyone else, "Neighbor since".
    private var line: String? {
        guard relation == .friends else { return person.sinceLine }
        return ProfileModel.since(from: person.friendsSince ?? Date.now.formatted(.iso8601)).map { "Friends since \($0)" }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: FriendsMetric.menuGap) {
                Avatar(avatarUrl: person.avatarUrl, size: FriendsMetric.menuFace, outlined: true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(person.displayName)
                        .font(.display(20))
                        .foregroundStyle(Hue.ink)
                        .lineLimit(1)
                    if let line {
                        Text(line)
                            .font(.sans(17))
                            .foregroundStyle(Hue.inkSecondary)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.horizontal, FriendsMetric.side)
            .padding(.top, FriendsMetric.menuHeadTop)
            .padding(.bottom, FriendsMetric.menuHeadBottom)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Rectangle().fill(Hue.hairline).frame(height: FriendsMetric.hairline)
            VStack(spacing: 0) {
                if relation != .blocked { followRow }
                ForEach(FriendsBook.menuChoices(for: relation), id: \.self) { row($0) }
                reportRow
            }
            .padding(.vertical, FriendsMetric.menuRowsPad)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .frame(maxHeight: .infinity, alignment: .top)
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Hue.surface)
        .task { if relation != .blocked { await actions.refreshFollow(follow) } }
        .onAppear { book.menuOnScreen = true }
        .onDisappear { book.menuOnScreen = false }
        // `unfriend-confirm` and `block-confirm`, in Apple's alert.
        .alert(asked == .block ? "Block \(person.firstName)?" : "Unfriend \(person.firstName)?",
               isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } }),
               presenting: asking) { action in
            Button(action == .block ? "Block" : "Unfriend", role: .destructive) {
                book.act(action, person)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: { action in
            if action == .block { Text("They won't be able to find you or add you. They won't be told.") }
        }
    }

    private var follow: FollowTarget { FollowTarget(type: .profile, id: person.id) }

    /// `friend-unfollow`: "Unfollow Sam", "Stay friends" under it, as Facebook's. Unfollowed, it
    /// offers Follow back. One tap, no question.
    private var followRow: some View {
        let following = actions.follow(follow, unread: true).isFollowing
        return Button {
            actions.toggleFollow(follow, unread: true)
            dismiss()
        } label: {
            HStack(spacing: FriendsMetric.menuGap) {
                Image(systemName: following ? "person.fill.badge.minus" : "person.fill.badge.plus")
                    .font(.glyph(17, weight: .semibold))
                    .foregroundStyle(Hue.ink)
                    .frame(width: FriendsMetric.menuCircle, height: FriendsMetric.menuCircle)
                    .background(Hue.fill, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(following ? "Unfollow" : "Follow") \(person.firstName)")
                        .font(.sans(17))
                        .foregroundStyle(Hue.ink)
                    if following && relation == .friends {
                        Text("Stay friends")
                            .font(.sans(13))
                            .foregroundStyle(Hue.inkSecondary)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, FriendsMetric.side)
            .frame(height: FriendsMetric.menuRow)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.row))
        .onAppear { actions.followOpened(follow) }
        .onDisappear { actions.followClosed(follow) }
    }

    /// `friend-report` (BP app launch-ready 38, mock https://claude.ai/artifact/9SxntgFmZbA4xTV1ggGSDc): "Report Sam",
    /// last and in ink as the rows above (Jesse's pick). The chat's six reasons in Apple's dialog over the sheet; once it
    /// went the sheet closes and `ReportThanks` rises at the bottom with Block (Jesse's pick A, BP app
    /// references/bp-taste-report-adjust). Someone already blocked can be reported too.
    private var reportRow: some View {
        Button { reportAsked = true } label: {
            HStack(spacing: FriendsMetric.menuGap) {
                Image(systemName: "exclamationmark.bubble.fill")
                    .font(.glyph(17, weight: .semibold))
                    .foregroundStyle(Hue.ink)
                    .frame(width: FriendsMetric.menuCircle, height: FriendsMetric.menuCircle)
                    .background(Hue.fill, in: Circle())
                    .accessibilityHidden(true)
                Text("Report \(person.firstName)")
                    .font(.sans(17))
                    .foregroundStyle(Hue.ink)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, FriendsMetric.side)
            .frame(height: FriendsMetric.menuRow)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.row))
        .confirmationDialog("Why are you reporting \(person.firstName)?", isPresented: $reportAsked,
                            titleVisibility: .visible) {
            ForEach(ReportReason.allCases.filter(\.hides)) { reason in
                Button(reason.label) { report(reason) }
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Couldn't send the report", isPresented: $reportFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(FeedStateCopy.retryMessage)
        }
    }

    private func report(_ reason: ReportReason) {
        guard !sending else { return }
        sending = true
        Task {
            defer { sending = false }
            do {
                try await CommunityAPI(.app).reportPerson(person.id, reason: reason)
                Haptics.success()
                book.thanked = person
                dismiss()
            } catch {
                Log.network("FriendMenu.report: \(error)")
                reportFailed = true
            }
        }
    }

    /// One choice: Facebook's grey circle and title, the whole row to the finger.
    private func row(_ action: FriendsBook.Action) -> some View {
        Button {
            asked = action
            asking = action
        } label: {
            HStack(spacing: FriendsMetric.menuGap) {
                Image(systemName: action == .block ? "hand.raised.fill" : "person.fill.xmark")
                    .font(.glyph(17, weight: .semibold))
                    .foregroundStyle(Hue.ink)
                    .frame(width: FriendsMetric.menuCircle, height: FriendsMetric.menuCircle)
                    .background(Hue.fill, in: Circle())
                    .accessibilityHidden(true)
                Text(action == .block ? "Block \(person.firstName)" : "Unfriend \(person.firstName)")
                    .font(.sans(17))
                    .foregroundStyle(Hue.ink)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, FriendsMetric.side)
            .frame(height: FriendsMetric.menuRow)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.row))
    }
}

/// The friend sheet, from a friend's •••, anyone's page and the Friends button (ticket 04), and
/// `friend-limit`, `friend-name-needed` and a Block that didn't go through, in Apple's alert, on
/// the app's root (follows 05).
private struct FriendSurfaces: ViewModifier {
    let book: FriendsBook
    let actions: RealLifeActions
    /// Edit profile, from a friend request refused for want of a name.
    @State private var addingName = false
    /// The last refusal said, kept while its alert fades so its words don't change.
    @State private var said: FriendsBook.Problem = .limit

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
            .sheet(item: Binding(get: { book.menu }, set: { book.menu = $0 })) { person in
                FriendMenu(person: person, relation: book.relation(person))
                    .environment(book)
                    .environment(actions)
            }
            .onChange(of: book.problem) { _, problem in if let problem { said = problem } }
            .overlay(alignment: .bottom) { ReportThanks(book: book) }
            .sheet(isPresented: $addingName) { AddNameSheet() }
    }
}

extension View {
    func friendSurfaces(_ book: FriendsBook, actions: RealLifeActions) -> some View {
        modifier(FriendSurfaces(book: book, actions: actions))
    }
}

/// After a report from someone's sheet (BP app launch-ready 38), Jesse's pick A on the BP taste mock
/// (https://claude.ai/artifact/A3fK6i3JXPCMGkWX31p7js, references/bp-taste-report-adjust, Instagram's note after a
/// report): the sheet closes and a glass note rises at the bottom, 12 pt from each side, 22 pt corners, an ink check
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
