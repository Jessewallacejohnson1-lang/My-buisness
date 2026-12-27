//
//  PageNote.swift
//  Block Party — a page that did not load, or has nothing: drawn once (BP app codebase-health-5 08).
//
//  Jesse's option A on the Same feel page (2026-12-25): in the middle of the page's free space, no icon, a title,
//  a grey line and a black pill. A page hands over four facts (is anything kept, did the last read fail, how to read
//  again, its empty words) and this file owns the rest: the full-page form, the quiet line inside a section, the words,
//  Try again, reading again by itself while the page is on screen, and keeping a list on screen when a refresh fails.
//  Models keep their own read rules.
//

import SwiftUI

/// What a page shows for its read.
nonisolated enum ReadShow: Equatable {
    case loading, failed, empty, shown

    /// - Parameters:
    ///   - kept: nil before any read has landed; else whether there is anything to show.
    ///   - failed: the last read failed.
    /// Anything kept stays on screen when a refresh fails; "did not load" is for a page with nothing.
    static func of(kept: Bool?, failed: Bool) -> ReadShow {
        if kept == true { return .shown }
        if failed { return .failed }
        return kept == nil ? .loading : .empty
    }
}

/// Reading again by itself while a read has failed: the Town feed's steps (town-feed 47), 2 s, then 4, 8, then every
/// 15 s, so a page comes back soon after signal does, with no pull or tap. Not NWPathMonitor: the simulator never
/// tells it signal came back, so no proof could run.
nonisolated enum ReadRetry {
    static func wait(after tries: Int) -> Duration {
        .seconds(min(2 << min(tries, 3), 15))
    }

    /// Waits, reads, and again, `tries` times or until cancelled (the page leaves, or the read lands and its
    /// `failed` turns false). `from`: the reads already made on this visit, so the steps go on from there.
    static func run(tries: Int = .max, from start: Int = 0, read: () async -> Void,
                    sleep: (Duration) async throws -> Void = { try await Task.sleep(for: $0) }) async {
        var done = 0
        while done < tries {
            do { try await sleep(wait(after: start + done)) } catch { return }
            guard !Task.isCancelled else { return }
            await read()
            done += 1
        }
    }
}

extension View {
    /// Reads again by itself while `failed` holds and this view is on screen (`ReadRetry`).
    func retryWhileFailed(_ failed: Bool, read: @escaping () async -> Void) -> some View {
        modifier(RetryWhileFailed(failed: failed, read: read))
    }
}

private struct RetryWhileFailed: ViewModifier {
    let failed: Bool
    let read: () async -> Void
    /// The reads made on this visit: a model that clears `failed` as each read starts restarts the task below, and
    /// the steps go on from here instead of back to 2 s.
    @State private var tries = 0

    func body(content: Content) -> some View {
        content
            .task(id: failed) {
                guard failed else { return }
                await ReadRetry.run(from: tries) {
                    tries += 1
                    // Its own task: the read clearing `failed` as it starts (or this view leaving for the loading rows)
                    // cancels the loop, and a cancelled read sets nothing, so the page kept its grey rows for good.
                    await Task { await read() }.value
                }
            }
            .onDisappear { tries = 0 }
    }
}

/// The words, so no page drifts a sentence at a time.
nonisolated enum PageNoteCopy {
    static let failedTitle = "Couldn’t load"
    /// A search that found nothing, the typed words in curly quotes, everywhere.
    static func noResults(_ words: String) -> String { "No results for “\(words.trimmingCharacters(in: .whitespaces))”" }
    /// A day or a list of Events with nothing.
    static let nothingPlanned = "Nothing planned"
}

/// A whole page that did not load, or has nothing: the title, its line and its button, in the middle of the page's
/// free space. On a coloured page, `tint` is the page's own ink.
struct PageNote: View {
    let title: String
    var line: String? = nil
    var button: String? = nil
    var action: (() async -> Void)? = nil
    /// The title and the pill; the line's grey, and the pill's words, go with it.
    var tint: Color = Hue.ink
    var lineInk: Color = Hue.inkSecondary
    var onTint: Color = Hue.surface
    /// Reads again by itself while on screen (`ReadRetry`): a page that did not load.
    var retries = false

    /// The page did not load: Couldn't load, the connection line, Try again, and reading again by itself unless the
    /// page already does (Town, which reads again over a kept list too).
    static func failed(retries: Bool = true, retry: @escaping () async -> Void) -> PageNote {
        PageNote(title: PageNoteCopy.failedTitle, line: FeedStateCopy.retryMessage, button: FeedStateCopy.retryAction,
                 action: retry, retries: retries)
    }

    /// The same on a school's dark page, in its own white.
    static func failedOnDark(retry: @escaping () async -> Void) -> PageNote {
        var note = failed(retry: retry)
        note.tint = Hue.nameOnDark
        note.lineInk = Hue.nameOnDark.opacity(0.6)
        // Fixed, as the page's white Follow pill: `ink` turns light on a dark page.
        note.onTint = Hue.onBrandDisc
        return note
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.displaySemi(20))
                .foregroundStyle(tint)
            if let line {
                Text(line)
                    .font(.sans(16))
                    .foregroundStyle(lineInk)
                    .padding(.top, PageNoteMetric.lineGap)
            }
            if let button, let action {
                Button {
                    Haptics.light()
                    Task { await action() }
                } label: {
                    Text(button)
                        .font(.displaySemi(16))
                        .foregroundStyle(onTint)
                        .padding(.horizontal, PageNoteMetric.pillSide)
                        .frame(height: PageNoteMetric.pill)
                        .background(tint, in: Capsule())
                }
                .buttonStyle(.press(.squish))
                .padding(.top, PageNoteMetric.buttonGap)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, PageNoteMetric.side)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .retryWhileFailed(retries) { await action?() }
    }
}

extension View {
    /// A `PageNote` inside a scroll: the scroll's visible height, the note in its middle.
    func fillsPage() -> some View {
        containerRelativeFrame(.vertical, alignment: .center)
    }
}

/// One part of a page that is otherwise fine did not load: one grey line, with Try again at its right.
struct SectionFailedLine: View {
    /// Main's grey line's own side (`FailedLine`, `FriendsMetric.side`).
    var side: CGFloat = FriendsMetric.side
    /// On a coloured page, its own ink.
    var ink: Color = Hue.ink
    var lineInk: Color = Hue.inkSecondary
    /// The line's own 15 pt (main's `FailedLine`), in Inter Tight as every button word (taste.md 2026-11-02);
    /// onboarding's words are all Apple's (taste/onboarding.md).
    var buttonFont: Font = .displaySemi(15)
    let retry: () async -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: PageNoteMetric.lineGap) {
            Text(FeedStateCopy.retryMessage)
                .font(.sans(15))
                .foregroundStyle(lineInk)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button(FeedStateCopy.retryAction) { Task { await retry() } }
                .font(buttonFont)
                .foregroundStyle(ink)
                .buttonStyle(.press(.dim))
                .contentShape(TapArea())
        }
        .padding(.horizontal, side)
        .frame(minHeight: PageMetric.tapMin)
        .retryWhileFailed(true, read: retry)
    }
}

/// A page's read, drawn: its rows when there are any, else loading, Couldn't load or its empty note.
struct PageRead<Content: View, Loading: View>: View {
    let kept: Bool?
    let failed: Bool
    let retry: () async -> Void
    var empty: PageNote? = nil
    @ViewBuilder var loading: () -> Loading
    @ViewBuilder var content: () -> Content

    var body: some View {
        let show = ReadShow.of(kept: kept, failed: failed)
        switch show {
        case .shown: content()
        case .loading: loading()
        case .failed: PageNote.failed(retry: retry).fillsPage()
        case .empty: empty?.fillsPage()
        }
    }
}

nonisolated enum PageNoteMetric {
    /// The mock's gaps: 6 pt from the title to its line, 18 pt from the line to the pill.
    static let lineGap: CGFloat = 6
    static let buttonGap: CGFloat = 18
    /// The pill: 44 pt high, 22 pt each side of its word.
    static let pill: CGFloat = 44
    static let pillSide: CGFloat = 22
    /// The mock's `.state`: 28 pt each side.
    static let side: CGFloat = 28
    /// A note that cannot fill its page (the Insights page, the review queue): this above it, the mock's `.state` top.
    static let inline: CGFloat = 44
}
