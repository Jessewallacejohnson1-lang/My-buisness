//
//  Report.swift
//  Block Party — one Report for a chat message, a comment, a person and a Town card (BP app codebase-health-5 09).
//  It owns the reasons question (Apple's dialog), the one-send guard, the thanks and the failure; each screen hands
//  it only its send (`ReportAsk`). The thanks is Report a person's glass note for all four (Jesse's pick A, launch-ready
//  38): Block where a neighbour wrote the thing. The failure is one alert, and the report it failed on stays.
//  The Town card keeps its own reasons sheet (wrong photo, wrong info, a note), on the same send, thanks and failure.
//

import SwiftUI

/// What's being reported, and the send its screen hands over.
struct ReportAsk: Identifiable {
    let id = UUID()
    /// "Why are you reporting Dale?"
    var question = "Why are you reporting this?"
    /// A line under the question.
    var message: String? = nil
    /// The neighbour who wrote it, for the thanks' Block; nil on News and an Event no neighbour posted as themself.
    var writer: Neighbor? = nil
    /// A person was reported ("them"), not a thing they wrote ("it").
    var person = false
    /// What the screen does too after the thanks' Block (a group chat takes their messages out).
    var blocked: (() -> Void)? = nil
    let send: (ReportReason) async throws -> Void

    /// Report a person, by name.
    static func person(_ person: Neighbor, message: String? = nil, blocked: (() -> Void)? = nil,
                       send: @escaping (ReportReason) async throws -> Void) -> ReportAsk {
        ReportAsk(question: "Why are you reporting \(person.firstName)?", message: message, writer: person,
                  person: true, blocked: blocked, send: send)
    }
}

/// One Report's state on one screen: the reasons up, a send on its way, the thanks, the failure.
@MainActor @Observable
final class Reporter {
    struct Thanks: Identifiable {
        let id = UUID()
        let writer: Neighbor?
        let line: String
        let blocked: (() -> Void)?
    }

    /// The report that didn't go, and the reason it was sent with.
    struct Failure {
        let ask: ReportAsk
        let reason: ReportReason
    }

    static let title = "Thanks for telling us"
    static let failedTitle = "Couldn't send the report"

    /// The reasons dialog is up for this.
    var asking: ReportAsk?
    /// A report on its way: a second tap waits, so a slow network can't send it twice.
    private(set) var sending = false
    var thanks: Thanks?
    var failed: Failure?
    /// A sheet that closes once its report goes thanks on the screen under it.
    @ObservationIgnored weak var thanksBelow: Reporter?

    /// Sends once: true when it went (thanks), false when it didn't (the failure, its reason kept) or one was on its way.
    @discardableResult
    func send(_ ask: ReportAsk, _ reason: ReportReason) async -> Bool {
        guard !sending else { return false }
        sending = true
        defer { sending = false }
        do {
            try await ask.send(reason)
            failed = nil
            Haptics.success()
            (thanksBelow ?? self).thanks = Thanks(
                writer: ask.writer, line: "Nobody is told you reported \(ask.person ? "them" : "it").",
                blocked: ask.blocked)
            return true
        } catch {
            Log.network("Report not sent: \(error)")
            Haptics.error()
            failed = Failure(ask: ask, reason: reason)
            return false
        }
    }
}

/// The reasons dialog, the failure alert and the thanks note, on the app's root and on each sheet that reports
/// (an alert can't rise from under a sheet).
private struct ReportSurfaces: ViewModifier {
    let given: Reporter?
    @State private var own = Reporter()
    private var reporter: Reporter { given ?? own }
    /// The last question, kept while the dialog fades so its words don't change.
    @State private var asked: ReportAsk?
    /// The failure's alert is up.
    @State private var failedShown = false

    /// How long the reasons dialog takes to go: an alert asked for sooner never shows (a report that fails at once,
    /// with no signal, 2026-12-26 run). Guessed, past iOS's dismissal of about 0.3 s.
    private static let dialogGoes: Duration = .milliseconds(500)

    func body(content: Content) -> some View {
        content
            .confirmationDialog((reporter.asking ?? asked)?.question ?? "",
                                isPresented: Binding(get: { reporter.asking != nil },
                                                     set: { if !$0 { reporter.asking = nil } }),
                                titleVisibility: .visible, presenting: reporter.asking) { ask in
                ForEach(ReportReason.allCases.filter(\.hides)) { reason in
                    Button(reason.label) { Task { await reporter.send(ask, reason) } }
                }
                Button("Cancel", role: .cancel) {}
            } message: { ask in
                if let message = ask.message { Text(message) }
            }
            .alert(Reporter.failedTitle, isPresented: $failedShown) {
                Button("OK", role: .cancel) { reporter.failed = nil }
            } message: {
                Text(FeedStateCopy.retryMessage)
            }
            .task(id: reporter.failed?.ask.id) {
                guard reporter.failed != nil else { return }
                try? await Task.sleep(for: Self.dialogGoes)
                if !Task.isCancelled { failedShown = reporter.failed != nil }
            }
            .onChange(of: reporter.asking?.id) { if let ask = reporter.asking { asked = ask } }
            .overlay(alignment: .bottom) { ReportThanks(reporter: reporter) }
            .environment(reporter)
    }
}

extension View {
    /// One Report's question, failure and thanks for everything inside (codebase-health-5 09); a sheet that reports
    /// hands its own `Reporter`, as it reads it itself.
    func reports(_ reporter: Reporter? = nil) -> some View {
        modifier(ReportSurfaces(given: reporter))
    }
}

/// After a report (BP app launch-ready 38), Jesse's pick A on the BP taste mock
/// (https://claude.ai/artifact/A3fK6i3JXPCMGkWX31p7js, references/bp-taste-report-adjust, Instagram's note after a
/// report): a glass note rises at the bottom, 12 pt from each side, 22 pt corners, an ink check
/// and two lines, Block in Apple's red at its right where a neighbour wrote the thing. It goes by itself after 4 s (it
/// stays while VoiceOver is on), and a swipe down sends it away. Letting it go is the no: Block is one tap.
struct ReportThanks: View {
    let reporter: Reporter
    @Environment(FriendsBook.self) private var book: FriendsBook?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var drag: CGFloat = 0
    /// Its 4 s ran out under a finger: it goes when the finger lifts.
    @State private var timedOut = false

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
            if let thanks = reporter.thanks {
                note(thanks)
                    .id(thanks.id)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    .task(id: thanks.id) {
                        timedOut = false
                        AccessibilityNotification.Announcement("\(Reporter.title). \(thanks.line)").post()
                        guard !voiceOver else { return }
                        try? await Task.sleep(for: Metric.stays)
                        guard !Task.isCancelled else { return }
                        // Never out from under a finger (taste.md, Motion: everything can be interrupted).
                        if drag == 0 { reporter.thanks = nil } else { timedOut = true }
                    }
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : Motion.sheet, value: reporter.thanks?.id)
        .padding(.horizontal, Metric.side)
        .padding(.bottom, Metric.bottom)
    }

    private func note(_ thanks: Reporter.Thanks) -> some View {
        HStack(spacing: Metric.gap) {
            Image(systemName: "checkmark")
                .font(.glyph(13, weight: .bold))
                .foregroundStyle(Hue.surface)
                .frame(width: Metric.check, height: Metric.check)
                .background(Hue.ink, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(Reporter.title)
                    .font(.sansBold(15))
                    .foregroundStyle(Hue.ink)
                Text(thanks.line)
                    .font(.sans(13))
                    .foregroundStyle(Hue.inkSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if let person = thanks.writer, let book, book.relation(person) != .blocked {
                Button("Block") {
                    book.act(.block, person)
                    thanks.blocked?()
                    reporter.thanks = nil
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
                if value.translation.height > Metric.dismiss || timedOut { reporter.thanks = nil }
                withAnimation(Motion.snappy) { drag = 0 }
            })
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape) { reporter.thanks = nil }
        // It waits under VoiceOver, so VoiceOver gets a way to send it off, as AgendaToast's "Not now".
        .accessibilityAction(named: "Close") { reporter.thanks = nil }
    }
}

extension FeedCardItem {
    /// Who posted it, for the thanks' Block (BP app break-it 60): its host when that is a neighbour's own page, which the
    /// server sends only for an Event a neighbour posted as themself (`private.card_host`), and never you. nil for an
    /// Event posted as a Place, an Organizer's page or a Group, a found one, and News.
    func writer(me: String?) -> Neighbor? {
        guard let host, host.targetType == .profile, host.targetId.lowercased() != me?.lowercased() else { return nil }
        return Neighbor(userId: host.targetId, displayName: host.name, avatarUrl: nil, since: nil, relation: .stranger,
                        mutualFriends: 0)
    }
}

extension TownPost.Person {
    /// A post's or a comment's writer, as the thanks' Block takes them.
    var neighbor: Neighbor {
        Neighbor(userId: id, displayName: name, avatarUrl: nil, since: nil, relation: .stranger, mutualFriends: 0)
    }
}
