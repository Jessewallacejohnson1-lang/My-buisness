//
//  LinkedInCard.swift
//  Block Party — Connect LinkedIn (BP app friends 10, mock v3 `references/linkedin-networking/`, Reference:
//  Bump's Now Playing). A glass card, Apple's own sheet at the card's height, that drags down to close: the
//  LinkedIn logo, "Connect LinkedIn", one line, LinkedIn-blue Open LinkedIn, and under it the paste box with
//  Apple's Paste button (no "Allow Paste" alert), there from the start (Jesse at Check-in 1). A pasted link
//  saves at once: the button turns "Connected" and the card goes.
//
//  LinkedIn's logo is its own file from brand.linkedin.com, unchanged, and never beside words: the button
//  carries only "Open LinkedIn".
//

import SwiftUI

/// Mock v3's measures (Bump's card at 2x): 30 pt over the logo, 15 at the sides and foot, buttons 52 tall
/// with 14 pt corners, the close 30 pt 14 pt in.
private enum Metric {
    static let top: CGFloat = 30
    static let side: CGFloat = 15
    static let logo: CGFloat = 84
    static let logoTop: CGFloat = 10
    static let logoUnder: CGFloat = 22
    static let lineTop: CGFloat = 10
    static let lineSide: CGFloat = 18
    static let lineUnder: CGFloat = 24
    static let button: CGFloat = 52
    static let corner: CGFloat = 14
    static let boxGap: CGFloat = 10
    static let close: CGFloat = 30
    static let closeIn: CGFloat = 14
    static let check: CGFloat = 22
}

struct LinkedInCard: View {
    /// The link is on your profile: what the screen under the card shows changes with it.
    var saved: (URL) -> Void = { _ in }
    @Environment(\.dismiss) private var dismiss
    @State private var connected: URL?
    @State private var saving = false
    @State private var problem: String?
    @State private var wrongs = 0
    @State private var height: CGFloat = 420

    var body: some View {
        VStack(spacing: 0) {
            // LinkedIn's own file, unchanged; the heading says its name, so VoiceOver skips it.
            Image("LinkedInBug")
                .resizable()
                .scaledToFit()
                .frame(width: Metric.logo, height: Metric.logo)
                .shadow(color: Hue.linkedIn.opacity(0.35), radius: 9, y: 8)
                .padding(.top, Metric.logoTop)
                .padding(.bottom, Metric.logoUnder)
                .accessibilityHidden(true)
            Text("Connect LinkedIn")
                .font(.apple(26, weight: .medium))
                .foregroundStyle(Hue.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Neighbors into networking can see your profile.")
                .font(.apple(16))
                .foregroundStyle(Hue.inkSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Metric.lineSide)
                .padding(.top, Metric.lineTop)
                .padding(.bottom, Metric.lineUnder)
            openButton
            pasteBox.padding(.top, Metric.boxGap)
        }
        .padding(.top, Metric.top)
        .padding([.horizontal, .bottom], Metric.side)
        .overlay(alignment: .topTrailing) { close }
        // Its white box and ink words are drawn for light; dark mode waits for Jesse (MEMORY.md, 2026-09-24).
        .environment(\.colorScheme, .light)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .presentationDetents([.height(height)])
        .animation(.smooth(duration: 0.25), value: connected)
        .animation(.smooth(duration: 0.25), value: problem)
        #if DEBUG
        .task {
            guard let text = LaunchFlags.value(.linkedinPaste) else { return }
            try? await Task.sleep(for: .seconds(2))
            await pasted(text)
        }
        #endif
    }

    /// Opens your own page in LinkedIn's app, or Safari where you're signed in; never the in-app browser,
    /// which knows neither.
    private var openButton: some View {
        Button {
            Haptics.light()
            UIApplication.shared.open(LinkedIn.ownPage)
        } label: {
            HStack(spacing: 10) {
                if connected != nil {
                    Image(systemName: "checkmark")
                        .font(.glyph(12, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: Metric.check, height: Metric.check)
                        .background(Hue.now, in: Circle())
                        .transition(.scale.combined(with: .opacity))
                    Text("Connected")
                } else {
                    Text("Open LinkedIn")
                }
            }
            .font(.apple(18, weight: .medium))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: Metric.button)
            .background(connected == nil ? Hue.linkedIn : Hue.ink,
                        in: RoundedRectangle(cornerRadius: Metric.corner, style: .continuous))
        }
        .buttonStyle(.press(.squish))
        .disabled(connected != nil)
        .accessibilityHint(connected == nil ? "Opens your profile in LinkedIn to copy its link" : "")
    }

    /// The hint, or what went wrong, or the connected link, with Apple's Paste button at its right.
    private var pasteBox: some View {
        HStack(spacing: 10) {
            Text(boxWords)
                .font(.apple(16))
                .foregroundStyle(problem != nil ? Hue.hingeError : connected != nil ? Hue.ink : Hue.inkSecondary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, alignment: .leading)
            if connected == nil {
                PasteButton(payloadType: String.self) { strings in
                    let text = strings.first ?? ""
                    Task { @MainActor in await pasted(text) }
                }
                .buttonBorderShape(.capsule)
                .labelStyle(.titleAndIcon)
                .tint(Hue.ink)
                .disabled(saving)
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .frame(minHeight: Metric.button)
        .background(Hue.linkedInBox, in: RoundedRectangle(cornerRadius: Metric.corner, style: .continuous))
        .modifier(HingeShake(trigger: wrongs, way: (-7, 6, -4, 2), seconds: 0.32))
    }

    private var boxWords: String {
        if let problem { return problem }
        if let connected { return connected.absoluteString.replacingOccurrences(of: "https://www.", with: "") }
        return "In LinkedIn: Share, then Copy link."
    }

    /// Mock v3's ✕: 30 pt drawn, 44 to the finger. Not now; the card doesn't come back.
    private var close: some View {
        Button {
            Haptics.light()
            dismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.glyph(11, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: Metric.close, height: Metric.close)
                .background(Hue.linkedInClose, in: Circle())
                .frame(width: PageMetric.tapMin, height: PageMetric.tapMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
        .padding(Metric.closeIn - (PageMetric.tapMin - Metric.close) / 2)
        .accessibilityLabel("Not now")
    }

    private func pasted(_ text: String) async {
        guard let link = LinkedIn.profileLink(text) else {
            problem = "That's not a LinkedIn profile link."
            wrongs += 1
            Haptics.error()
            return
        }
        saving = true
        defer { saving = false }
        do {
            try await ProfileAPI(.app).setLinkedIn(link)
        } catch {
            problem = "Couldn't save. Try again."
            wrongs += 1
            Haptics.error()
            return
        }
        problem = nil
        connected = link
        saved(link)
        Haptics.success()
        try? await Task.sleep(for: .seconds(0.9))
        dismiss()
    }
}

extension View {
    /// Connect LinkedIn, once, the moment a real account picks Business & networking with no link yet
    /// (onboarding's Interests, Edit profile's). The card counts as asked as it shows.
    func linkedInAsk(picked: [String], link: String?, saved: @escaping (URL) -> Void = { _ in }) -> some View {
        modifier(LinkedInAsk(picked: picked, link: link, saved: saved))
    }
}

private struct LinkedInAsk: ViewModifier {
    let picked: [String]
    let link: String?
    let saved: (URL) -> Void
    @State private var showing = false

    func body(content: Content) -> some View {
        content
            .onChange(of: picked.contains(LinkedIn.interest)) { was, now in
                let auth = AuthStore.shared
                guard !was, now, LinkedIn.shouldAsk(picked: picked, link: link, realAccount: auth.hasAccount,
                                                     asked: LinkedIn.asked(auth.userId)) else { return }
                showing = true
            }
            .sheet(isPresented: $showing) {
                // Asked once it is on screen, not when it was meant to be.
                LinkedInCard(saved: saved).onAppear { LinkedIn.markAsked(AuthStore.shared.userId) }
            }
    }
}
