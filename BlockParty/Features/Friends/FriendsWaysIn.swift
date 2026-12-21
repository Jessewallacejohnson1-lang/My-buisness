//
//  FriendsWaysIn.swift
//  Block Party — ways to bring friends in, on the Friends page (BP app docs/plans/friends,
//  ticket 05). Under the search, a white card of round buttons, Lapse's "find friends
//  elsewhere" measured at 3x (BP app references/friends-tab-ideas/refs/lapse-add-friends.jpg):
//  52pt circles 80pt apart from the left, the word under each. With no friends and no
//  requests, the page under it shows three grey faces, one line and Invite friends.
//  Mock Jesse said yes to on 2026-10-22: https://claude.ai/artifact/VMjT4AVQBogeL47oJhG9Sh
//
//  Every button sends one message with the website (Jesse: blockpartymn.com). Your code (ticket
//  07, `YourCode.swift`) carries your own link; the others send it too once Apple's paid developer
//  account turns on app links (BP app backlog 10).
//

import SwiftUI
import UIKit

extension FriendsMetric {
    static let waysTop: CGFloat = 14
    static let waysRadius: CGFloat = 16
    static let waysPadTop: CGFloat = 16
    static let waysPadBottom: CGFloat = 14
    static let waysPadSide: CGFloat = 8
    /// Lapse's circle and the width each button takes, measured.
    static let wayCircle: CGFloat = 52
    static let waySlot: CGFloat = 80
    /// Snapchat's ghost and Instagram's camera in their circles (the mock's 28 pt).
    static let wayBrandGlyph: CGFloat = 28
    static let wayLabelTop: CGFloat = 8
    /// "Copied" shows this long (Invite friends' Copy link, start-a-group 07).
    static let copiedHold: Duration = .seconds(1.5)
    /// Snapchat, Instagram and Facebook say "Copied" this long before their app opens (friends 21). Picked.
    static let copiedBeforeOpen: Duration = .seconds(0.6)
    /// The empty page, from the approved draft.
    static let emptyTop: CGFloat = 56
    static let ghost: CGFloat = 64
    static let ghostOverlap: CGFloat = 14
    static let ghostRing: CGFloat = 3
    static let emptyTitleTop: CGFloat = 20
    static let emptyLineTop: CGFloat = 6
    static let inviteTop: CGFloat = 24
    static let invite: CGFloat = 50
    static let inviteSide: CGFloat = 32
}

/// What every way in sends.
enum FriendsInvite {
    static let link = URL(string: "https://blockpartymn.com")!
    /// The sender's own birthday, private (BP app friends 27): the account's, from its row (`ProfileModel`), else
    /// onboarding's while it's still on the phone. The person who gets the text never sees an age.
    static var accountBirthday: Date?
    static var onboardingBirthday: Date?
    /// The words alone, in a voice that fits the sender's Age: Apple's share sheet sends them beside the link, so the
    /// link isn't twice.
    static var words: String {
        words(age: (accountBirthday ?? onboardingBirthday).map { OnboardingAge.years(from: $0, to: .now) })
    }
    /// Messages gets one text, the words and the website.
    static var message: String { words + " blockpartymn.com" }

    /// One line for each span of Age (Jesse's yes to the mock, BP app friends 27). No birthday, or under 13, which
    /// onboarding never lets in: the line everyone had before.
    nonisolated static func words(age: Int?) -> String {
        switch age ?? 0 {
        case 13...17:
            "ok this app is lowkey actually good 😭 every game and thing going on in "
                + Town.nickname.lowercased().replacing(".", with: "")
        case 18...24: "YO check out this app called BlockParty. it has local events! 🎉"
        case 25...39: "Have you seen BlockParty? Everything going on in \(Town.nickname) in one app. Events, clubs, neighbors 🙌"
        case 40...59:
            "Hi! I've been using BlockParty to keep up with \(Town.nickname). Events, clubs and town news all in one "
                + "place. Thought you'd like it."
        case 60...:
            "Hello! I joined BlockParty, a free app for \(Town.everyday). It shows the town's events, clubs and church "
                + "news. Here is the link to get it:"
        default: "Join me on BlockParty, \(Town.everyday)'s events, clubs and neighbors in one app."
        }
    }
}

/// The card of round buttons on the Friends page: Messages, Snapchat, Instagram and Facebook, "the apps people use"
/// (Jesse, friends 21; it took Copy link, Contacts and Your code's places: Contacts is the faces row's, Your code is on
/// Profile). Messages shows only where the phone can send texts, as the share row's does. Under them, once Facebook is
/// on, Instagram's Connect to Facebook row (friends 14, `FacebookWayRow`).
struct FriendsWaysCard: View {
    /// The app whose button was just tapped: its word says "Copied" until the app opens.
    @State private var copied: FriendsInviteApp?

    var body: some View {
        VStack(spacing: 0) {
            ways
            if FacebookSignIn.isOn { FacebookWayRow() }
        }
        .background {
            RoundedRectangle(cornerRadius: FriendsMetric.waysRadius, style: .continuous)
                .fill(Hue.surface)
                .shadow(color: .black.opacity(0.05), radius: 10, y: 4)
                .overlay {
                    RoundedRectangle(cornerRadius: FriendsMetric.waysRadius, style: .continuous)
                        .strokeBorder(Hue.hairline, lineWidth: FriendsMetric.hairline)
                }
        }
        .padding(.horizontal, FriendsMetric.side)
        .padding(.top, FriendsMetric.waysTop)
    }

    private var ways: some View {
        HStack(spacing: 0) {
            if MessagesComposer.canSend {
                way("Messages", fill: Color(uiColor: .systemGreen)) {
                    Image(systemName: "message.fill").font(.glyph(24, weight: .regular)).foregroundStyle(.white)
                } action: {
                    FriendsInvitePresenter.messages()
                }
            }
            way(copied == .snapchat ? "Copied" : "Snapchat", fill: Hue.snapchat) {
                Image("SnapchatGhost").resizable().scaledToFit().frame(width: FriendsMetric.wayBrandGlyph)
            } action: { send(.snapchat) }
            way(copied == .instagram ? "Copied" : "Instagram", fill: .clear) {
                Image("InstagramMark").resizable().scaledToFit().frame(width: FriendsMetric.wayBrandGlyph - 2)
                    .foregroundStyle(.white)
                    .frame(width: FriendsMetric.wayCircle, height: FriendsMetric.wayCircle)
                    .background(Circle().fill(Hue.instagram))
            } action: { send(.instagram) }
            way(copied == .facebook ? "Copied" : "Facebook", fill: Hue.surface) {
                Image("FacebookLogo").resizable().scaledToFit()
            } action: { send(.facebook) }
        }
        .padding(.top, FriendsMetric.waysPadTop)
        .padding(.bottom, FriendsMetric.waysPadBottom)
        .padding(.horizontal, FriendsMetric.waysPadSide)
    }

    /// The link copied, "Copied" under the button for a beat so the paste waiting in the app is no surprise, then the app.
    private func send(_ app: FriendsInviteApp) {
        app.copy()
        copied = app
        Task {
            try? await Task.sleep(for: FriendsMetric.copiedBeforeOpen)
            app.open()
            copied = nil
        }
    }

    /// One button, sharing the card's width evenly with the others (the mock's four).
    private func way(_ word: String, fill: Color = Hue.fill, @ViewBuilder glyph: () -> some View,
                     action: @escaping () -> Void) -> some View {
        Button(action: action) { WayFace(word: word, fill: fill, glyph: glyph).frame(maxWidth: .infinity) }
            .buttonStyle(.press(.squish))
    }
}

/// Snapchat, Instagram and Facebook: the invite's link copied, then the app opened, for a paste into a chat there. An
/// app that isn't on the phone gets Apple's share sheet with the same words. Later (Snap Kit, a Meta app ID), Snapchat
/// and Instagram can open with the invite in place.
@MainActor
enum FriendsInviteApp: Equatable {
    case snapchat, instagram, facebook

    var scheme: URL {
        switch self {
        case .snapchat: URL(string: "snapchat://")!
        case .instagram: URL(string: "instagram://app")!
        case .facebook: URL(string: "fb://")!
        }
    }

    func copy() {
        UIPasteboard.general.url = FriendsInvite.link
        Haptics.light()
    }

    func open() {
        UIApplication.shared.open(scheme) { opened in
            if !opened { FriendsInvitePresenter.shareSheet() }
        }
    }
}

/// One round way in: the glyph on its circle, the word under it, in its 80 pt slot. The Friends card's, and
/// Invite friends' (start-a-group 07).
struct WayFace<Glyph: View>: View {
    let word: String
    var fill: Color = Hue.fill
    let glyph: Glyph

    init(word: String, fill: Color = Hue.fill, @ViewBuilder glyph: () -> Glyph) {
        self.word = word
        self.fill = fill
        self.glyph = glyph()
    }

    var body: some View {
        VStack(spacing: FriendsMetric.wayLabelTop) {
            glyph
                .frame(width: FriendsMetric.wayCircle, height: FriendsMetric.wayCircle)
                .background(Circle().fill(fill))
            Text(word)
                .font(.sansMedium(13))
                .foregroundStyle(Hue.ink)
                .lineLimit(1)
                // The word swaps at once; only the glyph turns (the review: a cross-fade smeared them).
                .animation(nil, value: word)
        }
        .frame(width: FriendsMetric.waySlot)
        .contentShape(Rectangle())
    }
}

/// No friends and no requests: three grey faces, one line, and Invite friends (Apple's share sheet).
struct FriendsEmptyInvite: View {
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: -FriendsMetric.ghostOverlap) {
                ForEach(0..<3, id: \.self) { _ in
                    Image(systemName: "person.fill")
                        .font(.glyph(28, weight: .regular))
                        .foregroundStyle(Hue.inkSecondary.opacity(0.55))
                        .frame(width: FriendsMetric.ghost, height: FriendsMetric.ghost)
                        .background(FaceShape().fill(Hue.hairline))
                        .overlay(FaceShape().strokeBorder(Hue.paper, lineWidth: FriendsMetric.ghostRing))
                }
            }
            .accessibilityHidden(true)
            Text("No friends yet")
                .font(.display(20))
                .foregroundStyle(Hue.ink)
                .padding(.top, FriendsMetric.emptyTitleTop)
                .accessibilityAddTraits(.isHeader)
            Text("Invite your neighbors to BlockParty.")
                .font(.sans(15))
                .foregroundStyle(Hue.inkSecondary)
                .multilineTextAlignment(.center)
                .padding(.top, FriendsMetric.emptyLineTop)
            ShareLink(item: FriendsInvite.link, message: Text(FriendsInvite.words)) {
                Label("Invite friends", systemImage: "square.and.arrow.up")
                    .font(.displaySemi(17))
                    .foregroundStyle(Hue.surface)
                    .frame(maxWidth: .infinity)
                    .frame(height: FriendsMetric.invite)
                    .background(Capsule().fill(Hue.ink))
            }
            .buttonStyle(.press(.squish))
            .padding(.top, FriendsMetric.inviteTop)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, FriendsMetric.inviteSide)
        .padding(.top, FriendsMetric.emptyTop)
    }
}

/// Messages: Apple's message composer with the message filled in, to `phone` when Contacts gives
/// one. Where the phone can't text, Contacts' Invite opens Apple's share sheet with the same words.
@MainActor
enum FriendsInvitePresenter {
    static func messages(to phone: String? = nil) {
        guard let top = topController() else { return }
        if MessagesComposer.canSend {
            MessagesComposer.present(from: top, text: FriendsInvite.message, image: nil, recipients: phone.map { [$0] } ?? [])
        } else {
            shareSheet()
        }
    }

    /// Apple's share sheet with the invite's words.
    static func shareSheet() {
        guard let top = topController() else { return }
        let sheet = UIActivityViewController(activityItems: [FriendsInvite.message], applicationActivities: nil)
        sheet.popoverPresentationController?.sourceView = top.view
        top.present(sheet, animated: true)
    }

    private static func topController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        var top = scene?.keyWindow?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }
}
