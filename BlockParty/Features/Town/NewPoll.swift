//
//  NewPoll.swift
//  Block Party
//
//  New post's Poll (BP app backlog 95, references/new-post-format/02-poll.html; Jesse, 2026-12-20: "keep ours"): the
//  card under your name, with its x, how long it runs, the question in Nextdoor's type and 2 to 6 choices in its grey.
//  The question is the post's words; Public or Friends goes beside your name.
//

import SwiftUI

/// A poll as New post holds it: its choices as typed, and how many days it runs.
struct PollDraft: Codable, Hashable {
    var choices = ["", ""]
    var days = TownPoll.startLength

    /// The choices as they go out: trimmed, the empty ones left out, each once (the database's rule).
    var kept: [String] {
        var seen = Set<String>()
        return choices.map { String($0.trimmingCharacters(in: .whitespacesAndNewlines).prefix(TownPoll.choiceLimit)) }
            .filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
    }

    var canAdd: Bool { choices.count < TownPoll.most }

    /// "1 day", "3 days", "1 week".
    static func length(_ days: Int) -> String { days == 7 ? "1 week" : days == 1 ? "1 day" : "\(days) days" }
}

/// The Poll tile's mark, as 01-new-post.html draws it: three ink bars of 17, 11 and 20 pt, 4.4 tall, 2.4 apart, in a
/// 22 by 20 box. SF Symbols has no bars this plain (its `chart.bar.doc.horizontal` reads as a page).
struct PollGlyph: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 2.4) {
            ForEach([17.0, 11.0, 20.0], id: \.self) { width in
                Capsule().frame(width: width, height: 4.4)
            }
        }
        .frame(width: 22, height: 20, alignment: .leading)
        .foregroundStyle(Hue.ink)
        .accessibilityHidden(true)
    }
}

enum NewPollCopy {
    static let tile = "Poll"
    static let question = "Ask a question"
    static func choice(_ n: Int) -> String { "Choice \(n)" }
    static let add = "Add choice"
    static let remove = "Remove poll"
    static let length = "How long it runs"
    static let noPhotos = "Polls go up without photos."
    static let noPlace = "Polls go up without a place."
    static let noPhotosOrPlace = "Polls go up without photos or a place."
}

/// The poll's card (02-poll.html, at 1 CSS px = 1 pt): an outlined box with the x at its top left and the length at its
/// top right, then the question and the choices, Add choice under them.
struct NewPollCard: View {
    @Binding var question: String
    @Binding var poll: PollDraft
    let remove: () -> Void

    private enum Field: Hashable { case question, choice(Int) }
    @FocusState private var focus: Field?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Button(action: remove) {
                    Image(systemName: "xmark")
                        .font(.glyph(Metric.removeGlyph, weight: .semibold))
                        .foregroundStyle(Hue.ink)
                        .frame(width: Metric.remove, height: Metric.remove)
                        .background(Hue.composerBox, in: Circle())
                        .frame(width: NewPostMetric.tap, height: NewPostMetric.tap)
                        .contentShape(Circle())
                }
                .buttonStyle(.press(.squish))
                .accessibilityLabel(NewPollCopy.remove)
                .padding(.leading, Metric.removeLeading - (NewPostMetric.tap - Metric.remove) / 2)
                Spacer(minLength: 8)
                length
                    .padding(.trailing, Metric.lengthTrailing)
            }
            .padding(.top, Metric.removeTop - (NewPostMetric.tap - Metric.remove) / 2)

            TextField(text: $question, prompt: Text(NewPollCopy.question).foregroundStyle(Hue.composerHint), axis: .vertical) {
                Text(NewPollCopy.question)
            }
            .font(.composer(Metric.question))
            .foregroundStyle(Hue.ink)
            .focused($focus, equals: .question)
            .accessibilityIdentifier("new-poll-question")
            .submitLabel(.next)
            .onSubmit { focus = .choice(0) }
            .onChange(of: question) { _, typed in
                // Return moves on, never into the question; past 250 letters it stops (Nextdoor's).
                let line = typed.replacingOccurrences(of: "\n", with: "")
                if line != typed { question = line; focus = .choice(0); return }
                if typed.count > TownPoll.questionLimit { question = String(typed.prefix(TownPoll.questionLimit)) }
            }
            .padding(.horizontal, Metric.inset)
            .padding(.top, Metric.overQuestion)
            .padding(.bottom, Metric.choicesTop)
            .background { GeometryReader { room in questionRoom(room.frame(in: .global)) } }

            VStack(spacing: Metric.choiceGap) {
                ForEach(poll.choices.indices, id: \.self) { index in
                    choiceField(index)
                }
            }
            .padding(.horizontal, Metric.inset)

            if poll.canAdd {
                Button(action: add) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus").font(.glyph(Metric.plus, weight: .semibold))
                        Text(NewPollCopy.add).font(.displaySemi(15))
                    }
                    .foregroundStyle(Hue.ink)
                    .padding(.leading, 11)
                    .padding(.trailing, 14)
                    .frame(height: Metric.add)
                    .background(Hue.composerBox, in: Capsule())
                    .padding(.vertical, (NewPostMetric.tap - Metric.add) / 2)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.press(.squish))
                .padding(.leading, Metric.inset)
                .padding(.top, Metric.addTop - (NewPostMetric.tap - Metric.add) / 2)
                .transition(.opacity)
            }
        }
        .padding(.bottom, Metric.bottom)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: Metric.corner, style: .continuous).strokeBorder(Hue.chipEdge, lineWidth: 1))
        .animation(reduceMotion ? nil : Motion.smooth, value: poll.choices.count)
        // The question has the keyboard as the card opens (the mock's caret).
        .onAppear { if question.isEmpty { focus = .question } }
    }

    /// The room over and under the question's words takes the tap too: they are 32 pt tall, so a finger a few points
    /// off did nothing and the keyboard stayed in the choice (Jesse, 2026-12-29: "I kept pressing it"). The cursor goes
    /// to the letter nearest the finger. A tap on the words stays the field's own.
    private func questionRoom(_ frame: CGRect) -> some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture(coordinateSpace: .global).onEnded { tap in
                let words = frame.inset(by: UIEdgeInsets(top: Metric.overQuestion, left: Metric.inset,
                                                         bottom: Metric.choicesTop, right: Metric.inset)).insetBy(dx: 1, dy: 1)
                let near = CGPoint(x: min(max(tap.location.x, words.minX), words.maxX),
                                   y: min(max(tap.location.y, words.minY), words.maxY))
                if !Self.putCursor(near) { focus = .question }
            })
            .accessibilityHidden(true)
    }

    /// The cursor in the text view at `point`, in the window: false when none is there.
    private static func putCursor(_ point: CGPoint) -> Bool {
        let window = UIApplication.shared.connectedScenes.lazy.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        var view = window?.hitTest(point, with: nil)
        while let over = view, !(over is UITextView) { view = over.superview }
        guard let field = view as? UITextView, field.becomeFirstResponder() else { return false }
        if let spot = field.closestPosition(to: field.convert(point, from: nil)) {
            field.selectedTextRange = field.textRange(from: spot, to: spot)
        }
        return true
    }

    /// Apple's menu: 1 day, 3 days, 1 week.
    private var length: some View {
        Menu {
            Picker(NewPollCopy.length, selection: $poll.days) {
                ForEach(TownPoll.lengths, id: \.self) { Text(PollDraft.length($0)).tag($0) }
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "clock").font(.glyph(Metric.clock, weight: .medium))
                Text(PollDraft.length(poll.days)).font(.apple(14, weight: .semibold))
                Image(systemName: "chevron.down").font(.glyph(Metric.chevron, weight: .bold)).accessibilityHidden(true)
            }
            .foregroundStyle(Hue.ink)
            .padding(.horizontal, 11)
            .frame(height: Metric.lengthHeight)
            .background(Hue.composerBox, in: Capsule())
            .padding(.vertical, (NewPostMetric.tap - Metric.lengthHeight) / 2)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(NewPollCopy.length)
        .accessibilityValue(PollDraft.length(poll.days))
    }

    private func choiceField(_ index: Int) -> some View {
        TextField(text: $poll.choices[index], prompt: Text(NewPollCopy.choice(index + 1)).foregroundStyle(Hue.composerHint)) {
            Text(NewPollCopy.choice(index + 1))
        }
        .font(.apple(17))
        .foregroundStyle(Hue.ink)
        .focused($focus, equals: .choice(index))
        .accessibilityIdentifier("new-poll-choice-\(index + 1)")
        .submitLabel(index + 1 < poll.choices.count ? .next : .done)
        .onSubmit { focus = index + 1 < poll.choices.count ? .choice(index + 1) : nil }
        .onChange(of: poll.choices[index]) { _, typed in
            if typed.count > TownPoll.choiceLimit { poll.choices[index] = String(typed.prefix(TownPoll.choiceLimit)) }
        }
        .padding(.horizontal, Metric.choiceInset)
        .frame(height: Metric.choice)
        .background(Hue.composerBox, in: RoundedRectangle(cornerRadius: Metric.choiceCorner, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: Metric.choiceCorner, style: .continuous))
        // The whole box takes the keyboard, not only the line of words.
        .simultaneousGesture(TapGesture().onEnded { focus = .choice(index) })
    }

    private func add() {
        guard poll.canAdd else { return }
        Haptics.light()
        poll.choices.append("")
        focus = .choice(poll.choices.count - 1)
    }

    /// 02-poll.html's card, in its own points.
    enum Metric {
        static let corner: CGFloat = 20
        static let inset: CGFloat = 16
        static let remove: CGFloat = 26
        static let removeGlyph: CGFloat = 10
        static let removeLeading: CGFloat = 12
        static let removeTop: CGFloat = 14
        static let lengthHeight: CGFloat = 30
        static let lengthTrailing: CGFloat = 12
        static let clock: CGFloat = 14
        static let chevron: CGFloat = 9
        static let question: CGFloat = 26
        static let questionTop: CGFloat = 58
        /// From the x's 44 pt tap room to the question.
        static let overQuestion = questionTop - (removeTop + remove + (NewPostMetric.tap - remove) / 2)
        /// The mock's Details line went (Jesse, 2026-12-22): the choices sit its 14 pt gap under the question.
        static let choicesTop: CGFloat = 14
        static let choice: CGFloat = 56
        static let choiceCorner: CGFloat = 14
        static let choiceInset: CGFloat = 16
        static let choiceGap: CGFloat = 8
        static let add: CGFloat = 36
        static let addTop: CGFloat = 10
        static let plus: CGFloat = 13
        static let bottom: CGFloat = 62
    }
}
