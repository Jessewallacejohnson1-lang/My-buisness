//
//  EditSheet.swift
//  Block Party — one way every sheet that edits closes and saves (BP app codebase-health-5 10; Jesse's pick A of
//  break-it 40 on the Same feel page, 2026-12-25): Start a group's X at the left, the title, and the yellow round check
//  at the right, grey until something changes. The shell holds a save in flight (a second tap does nothing), its
//  spinner, the swipe block, "Discard?" in New post's words when a change would be lost, and the shake when a save
//  fails, its reason read out. Sheets in a NavigationStack take `.editSheet(...)`; New post and Photo adjust, which
//  draw their own top, take `EditSheetTop`.
//

import SwiftUI

/// A save turned down, with the words the sheet shows for it.
struct EditSheetRefused: Error {
    let reason: String
}

/// "Discard?": New post's own question, Apple's list at the bottom.
struct EditSheetDiscard: Equatable {
    let title: String
    let why: String

    static let changes = EditSheetDiscard(title: PostEditCopy.discard, why: PostEditCopy.discardWhy)
    static let post = EditSheetDiscard(title: NewPostCopy.discard, why: NewPostCopy.discardWhy)
    static let group = EditSheetDiscard(title: "Discard group?", why: "If you leave now, you'll lose this group.")
}

/// What the shell decides, apart from what it draws, so a test reads it.
@Observable
final class EditSheetSave {
    private(set) var saving = false
    private(set) var failures = 0
    /// The last refusal's words, nil once saved.
    private(set) var reason: String?
    /// "Discard?" is up.
    var asking = false

    static let notSaved = "Couldn't save. Try again."

    /// A change, or a save going, holds the sheet against a swipe down.
    static func blocksSwipe(changed: Bool, saving: Bool) -> Bool { changed || saving }

    /// The X: nothing to lose closes at once, a change asks first; mid-save it does nothing.
    func close(changed: Bool, leave: () -> Void) {
        guard !saving else { return }
        if changed { asking = true } else { leave() }
    }

    /// Runs `work` once: a tap while it runs does nothing. True once it saved; a throw keeps the sheet as it was.
    @discardableResult
    func save(_ work: () async throws -> Void) async -> Bool {
        guard !saving else { return false }
        saving = true
        defer { saving = false }
        do {
            try await work()
            reason = nil
            return true
        } catch {
            reason = (error as? EditSheetRefused)?.reason
            failures += 1
            Haptics.error()
            // A lost connection has no words on the sheet; VoiceOver still hears why the check shook.
            AccessibilityNotification.Announcement(reason ?? Self.notSaved).post()
            return false
        }
    }
}

/// Start a group's measurements, shared by every sheet's top.
enum EditSheetMetric {
    static let glyph: CGFloat = 17
    /// A drawn top's round buttons (New post, Photo adjust): Apple's 44 pt.
    static let round: CGFloat = 44
    /// A drawn top's buttons sit this far in from the sides (the Same feel page's strip).
    static let side: CGFloat = 16
    static let title: CGFloat = 18
}

/// Start a group's yellow round check: grey until there's something to save, the spinner inside it while saving.
/// The check stays under the spinner, so a failed save's shake plays on it as it comes back.
struct EditSheetCheck: View {
    let ready: Bool
    let saving: Bool
    let failures: Int
    let label: String
    /// Drawn outside a bar (New post, Photo adjust): Apple's 44 pt.
    var drawn = false
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(role: .confirm, action: action) {
            ZStack {
                Image(systemName: "checkmark")
                    .font(.glyph(EditSheetMetric.glyph, weight: .semibold))
                    .foregroundStyle(ready || saving ? Hue.onBrandDisc : Hue.surface)
                    .opacity(saving ? 0 : 1)
                if saving { ProgressView().tint(Hue.onBrandDisc) }
            }
            .frame(width: drawn ? EditSheetMetric.round - 16 : nil, height: drawn ? EditSheetMetric.round - 16 : nil)
        }
        // A tint on the role alone stays Apple's blue (2026-12-16), as Start a group's.
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.circle)
        // Music's grey check until it's ready (mock 1a, measured #CDCDCB): disabled glass alone washes out.
        .tint(ready || saving ? Hue.brandDisc : Hue.control)
        .disabled(!ready)
        .turnBackShake(failures: failures, shakes: !reduceMotion)
        .accessibilityLabel(saving ? "Saving" : label)
    }
}

/// The title between the X and the check: Start a group's.
private struct EditSheetTitle: View {
    let text: String
    var onDark = false

    var body: some View {
        Text(text)
            .font(.display(EditSheetMetric.title))
            .foregroundStyle(onDark ? Color.white : Hue.ink)
            .lineLimit(1)
            .accessibilityAddTraits(.isHeader)
    }
}

/// "Discard?" over a sheet: Discard closes, Keep editing stays.
private struct EditSheetAsk: ViewModifier {
    @Binding var asking: Bool
    let discard: EditSheetDiscard
    let leave: () -> Void

    func body(content: Content) -> some View {
        content.confirmationDialog(discard.title, isPresented: $asking, titleVisibility: .visible) {
            Button(NewPostCopy.discardButton, role: .destructive, action: leave)
            Button(NewPostCopy.keepEditing, role: .cancel) {}
        } message: { Text(discard.why) }
    }
}

/// The shell for a sheet in a NavigationStack: put it on the stack's first page.
private struct EditSheetBar: ViewModifier {
    let title: String
    let changed: Bool
    let canSave: Bool
    let discard: EditSheetDiscard
    let saveLabel: String
    let save: () async throws -> Void

    @State private var state = EditSheetSave()
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        content
            // What lands is what was sent.
            .disabled(state.saving)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { state.close(changed: changed) { dismiss() } }
                        .disabled(state.saving)
                        .accessibilityLabel("Close")
                        // On the X, so "Discard?" points at it, as New post's does.
                        .modifier(EditSheetAsk(asking: $state.asking, discard: discard) { dismiss() })
                }
                ToolbarItem(placement: .principal) { EditSheetTitle(text: title) }
                ToolbarItem(placement: .confirmationAction) {
                    EditSheetCheck(ready: canSave, saving: state.saving, failures: state.failures, label: saveLabel) {
                        Task { await state.save(save) }
                    }
                }
            }
            .interactiveDismissDisabled(EditSheetSave.blocksSwipe(changed: changed, saving: state.saving))
            .background(EditSheetSwipeAsk { state.close(changed: changed) { dismiss() } })
    }
}

extension View {
    /// X, title and check in the bar, the swipe held while `changed`, "Discard?" on the X. `save` closes the sheet
    /// itself once done; a throw (an `EditSheetRefused` carries its words) keeps it open and shakes the check.
    func editSheet(_ title: String, changed: Bool, canSave: Bool, discard: EditSheetDiscard = .changes,
                   saveLabel: String = "Save", save: @escaping () async throws -> Void) -> some View {
        modifier(EditSheetBar(title: title, changed: changed, canSave: canSave, discard: discard, saveLabel: saveLabel,
                              save: save))
    }
}

/// The same X, title and check for a sheet that draws its own top (New post, Photo adjust), and its "Discard?".
/// Its owner keeps the save, which already guards a second tap (New post's model).
struct EditSheetTop: View {
    var title: String?
    let changed: Bool
    let ready: Bool
    let saving: Bool
    let failures: Int
    let label: String
    var discard: EditSheetDiscard = .changes
    /// On a black screen (Photo adjust): white X and title over a lighter glass.
    var onDark = false
    /// Swipes from the left edge held back (`swipesAway`): each asks, as the X does.
    var tries = 0
    let leave: () -> Void
    let save: () -> Void

    /// The X's rule, the bar's own: its owner keeps the save.
    @State private var shell = EditSheetSave()

    private func close() {
        guard !saving else { return }
        shell.close(changed: changed, leave: leave)
    }

    var body: some View {
        HStack(spacing: 0) {
            Button(role: .close, action: close) {
                Image(systemName: "xmark")
                    .font(.glyph(EditSheetMetric.glyph, weight: .semibold))
                    .foregroundStyle(onDark ? Color.white : Hue.ink)
                    .frame(width: EditSheetMetric.round, height: EditSheetMetric.round)
                    // Photo adjust's glass, lit 22% white so it shows on black.
                    .glassEffect(onDark ? .regular.tint(.white.opacity(0.22)).interactive() : .regular.interactive(),
                                 in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(saving)
            .accessibilityLabel("Close")
            .modifier(EditSheetAsk(asking: $shell.asking, discard: discard, leave: leave))
            Spacer(minLength: 8)
            EditSheetCheck(ready: ready, saving: saving, failures: failures, label: label, drawn: true, action: save)
        }
        .overlay {
            // Read first: an overlay is read last.
            if let title { EditSheetTitle(text: title, onDark: onDark).accessibilitySortPriority(1) }
        }
        .background(EditSheetSwipeAsk(ask: close))
        .onChange(of: tries) { close() }
    }
}

/// A swipe down on a held sheet asks "Discard?" too, as the X does (Jesse, 2026-12-25: "closed or swiped"). SwiftUI
/// only holds the sheet, so this hears UIKit's try through the sheet's presentation controller and hands every other
/// call on to SwiftUI's own delegate. A full-screen cover never gets the try: its swipe from the edge asks
/// through `tries`.
struct EditSheetSwipeAsk: UIViewControllerRepresentable {
    let ask: () -> Void

    func makeUIViewController(context: Context) -> Probe { Probe() }
    func updateUIViewController(_ probe: Probe, context: Context) {
        probe.relay.ask = ask
        probe.listen()
    }

    final class Probe: UIViewController {
        let relay = Relay()

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            listen()
        }

        /// SwiftUI can set its delegate again on an update; this puts the relay back in front of it.
        func listen() {
            var top: UIViewController = self
            while let parent = top.parent { top = parent }
            guard let sheet = top.presentationController, sheet.delegate !== relay else { return }
            relay.swiftUI = sheet.delegate
            sheet.delegate = relay
        }
    }

    final class Relay: NSObject, UIAdaptivePresentationControllerDelegate {
        var ask: () -> Void = {}
        weak var swiftUI: UIAdaptivePresentationControllerDelegate?

        func presentationControllerDidAttemptToDismiss(_ controller: UIPresentationController) {
            swiftUI?.presentationControllerDidAttemptToDismiss?(controller)
            ask()
        }

        override func responds(to selector: Selector!) -> Bool {
            super.responds(to: selector) || (swiftUI?.responds(to: selector) ?? false)
        }

        override func forwardingTarget(for selector: Selector!) -> Any? { swiftUI }
    }
}
