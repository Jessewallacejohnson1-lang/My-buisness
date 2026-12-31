//
//  PollChoices.swift
//  Block Party
//
//  A poll's choices on its post card (BP app backlog 95, references/new-post-format/07-feed-poll.html; Jesse,
//  2026-12-21: "i agree"): grey boxes under the question; a tap votes, and the results show at once: the bars grow
//  to each choice's share, yours light blue with a check, the percent at the right. One vote, never taken back.
//

import SwiftUI

/// The polls answered this session, by post: a vote's answer outlives the card that sent it, so scrolling away and
/// back, or the same post on a Profile, shows the results.
@MainActor @Observable
final class PollVotes {
    static let shared = PollVotes()
    private(set) var answers: [String: TownPoll] = [:]
    /// Votes on their way: the choices hold still meanwhile.
    private(set) var sending: Set<String> = []
    /// The choice tapped, shown with its check the instant the finger lands (taste.md: reacts at once); the counts
    /// follow when the database answers.
    private(set) var picked: [String: Int] = [:]

    /// Another account's votes and answers aren't this one's.
    func accountChanged() {
        answers = [:]
        picked = [:]
    }

    /// A fresher read that already has your vote wins over this session's answer, so a refresh brings new counts.
    func poll(_ post: String, given: TownPoll) -> TownPoll { given.mine != nil ? given : answers[post] ?? given }

    /// Your vote, then the counts as the database has them. False when it didn't go: the choices are back.
    @discardableResult
    /// `send` stands in for the database in a test.
    func vote(_ post: String, choice: Int, animation: Animation? = nil,
              send: ((String, Int) async throws -> TownPoll)? = nil) async -> Bool {
        guard !sending.contains(post) else { return false }
        sending.insert(post)
        withAnimation(animation) { picked[post] = choice }
        defer { sending.remove(post) }
        do {
            let answer = try await (send ?? { try await CommunityAPI(.app).votePoll(post: $0, choice: $1) })(post, choice)
            withAnimation(animation) { answers[post] = answer; picked[post] = nil }
            return true
        } catch {
            withAnimation(animation) { picked[post] = nil }
            return false
        }
    }
}

struct PollChoices: View {
    let post: String
    let given: TownPoll
    /// Off in the share sheet's picture, the Posting card and for guests (Jesse's decision 2: guests read, they
    /// don't write): the choices draw, nothing votes.
    var votes = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var failures = 0

    private var poll: TownPoll { PollVotes.shared.poll(post, given: given) }
    private var results: Bool { poll.votes != nil }
    /// A tap still votes, and this isn't the share's picture.
    private var open: Bool { votes && poll.takesVote(.now) }

    enum Metric {
        static let box: CGFloat = 48
        static let corner: CGFloat = 12
        static let gap: CGFloat = 8
        static let inset: CGFloat = 14
        static let wrap: CGFloat = 12
        static let check: CGFloat = 18
        static let tallyTop: CGFloat = 10
        /// Under the question, and over the heart's row (the mock: 12 and 10).
        static let top: CGFloat = 12
        static let bottom: CGFloat = 10
    }

    var body: some View {
        let poll = poll, percents = poll.percents
        VStack(alignment: .leading, spacing: Metric.gap) {
            ForEach(Array(poll.choices.enumerated()), id: \.offset) { index, choice in
                // One view before and after the vote, so the bars grow in place rather than the rows fading across.
                let mine = (poll.mine ?? PollVotes.shared.picked[post]) == index
                Button { vote(index) } label: {
                    row(choice, percent: percents[index], mine: mine)
                }
                .buttonStyle(.press(.squish))
                .allowsHitTesting(open && !PollVotes.shared.sending.contains(post))
                .accessibilityLabel(choice)
                .accessibilityValue(results ? "\(percents[index]) percent" + (mine ? ", your vote" : "") : "")
                .accessibilityHint(open ? "Votes for this" : "")
                .accessibilityRemoveTraits(open ? [] : .isButton)
            }
            Text(poll.tally(.now))
                .contentTransition(.numericText())
                .font(.sans(13))
                .foregroundStyle(Hue.inkSecondary)
                .padding(.top, Metric.tallyTop - Metric.gap)
        }
        .turnBackShake(failures: failures, shakes: !reduceMotion)
    }

    /// Nextdoor's grey box; once the results show, the bar grows from the left to the choice's share.
    private func row(_ choice: String, percent: Int, mine: Bool) -> some View {
        HStack(spacing: 6) {
            Text(choice)
                .font(mine ? .sansSemibold(16) : .sans(16))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                // A long choice takes a second line; one line keeps the 48 pt box (backlog 158).
                .padding(.vertical, Metric.wrap)
            if mine {
                Image(systemName: "checkmark.circle.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(Hue.paper, Hue.ink)
                    .font(.glyph(Metric.check, weight: .regular))
                    .transition(.scale.combined(with: .opacity))
            }
            Spacer(minLength: 8)
            if results {
                Text("\(percent)%")
                    .font(.sansSemibold(16))
                    .monospacedDigit()
                    .transition(.opacity.animation(.easeOut(duration: 0.25).delay(0.15)))
            }
        }
        .foregroundStyle(Hue.ink)
        .padding(.horizontal, Metric.inset)
        .frame(maxWidth: .infinity, minHeight: Metric.box, alignment: .leading)
        .background(alignment: .leading) {
            Rectangle()
                .fill(mine ? Hue.pollMine : Hue.pollBar)
                .scaleEffect(x: results ? CGFloat(percent) / 100 : 0, anchor: .leading)
        }
        .background(Hue.composerBox)
        .clipShape(RoundedRectangle(cornerRadius: Metric.corner, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: Metric.corner, style: .continuous))
    }

    private func vote(_ choice: Int) {
        Haptics.light()
        Task {
            // The bars wait for the counts, hidden until you vote, then grow with the mock's 0.55 s overshoot; Reduce
            // Motion, at once.
            let grow: Animation? = reduceMotion ? nil : .spring(response: 0.55, dampingFraction: 0.72)
            if await !PollVotes.shared.vote(post, choice: choice, animation: grow) {
                Haptics.error()
                failures += 1
            }
        }
    }
}
