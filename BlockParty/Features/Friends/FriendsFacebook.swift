//
//  FriendsFacebook.swift
//  Block Party — Facebook on the Friends page (BP app docs/plans/friends, ticket 14). Someone who said Not now to
//  the Facebook step, or joined before Meta approved, connects Facebook from the ways-in card and sees their Facebook
//  friends already here. Reference: Instagram's Discover people, "Connect to Facebook" (BP app
//  references/link-facebook-later/mobbin/ig-1.jpg). Mock Jesse said yes to on 2026-12-14 ("yes to all 3"):
//  https://claude.ai/artifact/PSTpDtaCBNWxfXKj9xyfKe
//
//  The server keeps who is Facebook friends with whom here (`facebook-friends` writes the pairs each time it gets a
//  token, `get_facebook_friends` reads them), so the list grows as friends connect, with no Facebook token kept.
//

import AuthenticationServices
import SwiftUI

extension FriendsMetric {
    static let facebookLogo: CGFloat = 40
    static let facebookRowTop: CGFloat = 12
    static let facebookRowBottom: CGFloat = 14
    static let facebookPill: CGFloat = 32
    static let facebookPillWidth: CGFloat = 86
    /// A refusal's line stays this long: in place of "Find your friends", and under Disconnect Facebook.
    static let facebookLineHold: Duration = .seconds(4)
}

/// The ways-in card's Facebook row, under its round buttons. Not connected: Connect, the whole row a button (Instagram's),
/// spinning while Facebook's page is up and shaking on a no. Connected: Facebook friends, opening that page.
struct FacebookWayRow: View {
    @EnvironmentObject private var auth: AuthStore
    @Environment(\.webAuthenticationSession) private var webSignIn
    @Environment(\.hostOpener) private var opener
    @State private var busy = false
    @State private var refusal: String?
    @State private var shakes = 0

    var body: some View {
        Group {
            if auth.facebookLinked {
                NavigationLink(value: FriendsRoute.facebook) {
                    row(title: "Facebook friends", line: nil) {
                        Image(systemName: "chevron.right")
                            .font(.glyph(15, weight: .semibold))
                            .foregroundStyle(Hue.rowGlyph)
                    }
                }
            } else {
                Button(action: connect) {
                    row(title: "Connect to Facebook", line: refusal ?? "Find your friends") {
                        ZStack {
                            Text("Connect").opacity(busy ? 0 : 1)
                            if busy { ProgressView().tint(Hue.surface) }
                        }
                        .font(.displaySemi(14))
                        .foregroundStyle(Hue.surface)
                        .frame(minWidth: FriendsMetric.facebookPillWidth, minHeight: FriendsMetric.facebookPill)
                        .background(Capsule().fill(Hue.ink))
                        .noShake(shakes)
                    }
                }
                .disabled(busy)
                .accessibilityLabel("Connect to Facebook")
                .accessibilityHint(refusal ?? "Find your friends")
            }
        }
        .buttonStyle(.press(.row))
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: FriendsMetric.waysRadius,
                                          bottomTrailingRadius: FriendsMetric.waysRadius, style: .continuous))
        .task(id: refusal) {
            guard refusal != nil else { return }
            try? await Task.sleep(for: FriendsMetric.facebookLineHold)
            refusal = nil
        }
    }

    private func row(title: String, line: String?, @ViewBuilder trailing: () -> some View) -> some View {
        HStack(spacing: FriendsMetric.avatarGap) {
            Image("FacebookLogo")
                .resizable()
                .frame(width: FriendsMetric.facebookLogo, height: FriendsMetric.facebookLogo)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: FriendsMetric.lineGap) {
                Text(title)
                    .font(.sansSemibold(15))
                    .foregroundStyle(Hue.ink)
                if let line {
                    Text(line)
                        .font(.sans(13))
                        .foregroundStyle(refusal == nil ? Hue.inkSecondary : Hue.canceled)
                        .lineLimit(2)
                        .contentTransition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing()
        }
        .padding(.horizontal, FriendsMetric.side)
        .padding(.top, FriendsMetric.facebookRowTop)
        .padding(.bottom, FriendsMetric.facebookRowBottom)
        .contentShape(Rectangle())
        .overlay(alignment: .top) { Rectangle().fill(Hue.hairline).frame(height: FriendsMetric.hairline) }
    }

    /// Friends 09's link in Apple's sheet, then the Facebook friends page, which hands the server Facebook's answer.
    private func connect() {
        busy = true
        refusal = nil
        Task {
            let answer: AuthStore.SignInAnswer
            if await GoogleSignIn.noSignal() {
                answer = .refused(AuthStore.Words.offline)
            } else {
                answer = await auth.linkFacebook { page in
                    try await webSignIn.authenticate(using: page, callback: .customScheme(FacebookSignIn.scheme),
                                                     additionalHeaderFields: [:])
                }
            }
            switch answer {
            case .signedIn:
                busy = false
                Haptics.success()
                opener?.push(FriendsRoute.facebook)
            case .cancelled:
                busy = false
            case .refused(let line):
                busy = false
                refusal = line
                shakes += 1
                Haptics.error()
                AccessibilityNotification.Announcement(line).post()
            }
        }
    }
}

/// The Facebook friends already here, as the server keeps them.
@MainActor @Observable
final class FacebookFriendsList {
    enum State: Equatable { case loading, failed, ready([Neighbor]) }

    private(set) var state = State.loading
    private let read: () async throws -> [Neighbor]

    init(read: @escaping () async throws -> [Neighbor] = { try await CommunityAPI(.app).facebookFriends() }) {
        self.read = read
    }

    func load() async {
        if state == .failed { state = .loading }
        do {
            state = .ready(try await read())
        } catch {
            // Left mid-read: the next visit reads again rather than saying it failed.
            if Task.isCancelled { return }
            if case .ready = state { return }
            state = .failed
        }
    }
}

/// Facebook friends: the Contacts page's rows (Add friend, Request sent, Confirm, Friends), A to Z. None yet: the
/// Facebook "f", a line and Invite friends. Disconnect Facebook under the list, or at the screen's foot when nobody
/// shows, for an account with another way in.
struct FriendsFacebookPage: View {
    @State private var list = FacebookFriendsList()
    @State private var titleUnder = false
    @State private var asking = false
    @State private var disconnecting = false
    @State private var refusal: String?
    @State private var shakes = 0
    @EnvironmentObject private var auth: AuthStore
    @Environment(FriendsBook.self) private var book
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .top) {
            Hue.paper.ignoresSafeArea()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    Text("Facebook friends")
                        .font(.display(34))
                        .foregroundStyle(Hue.ink)
                        .frame(height: FriendsMetric.titleLine)
                        .padding(.horizontal, FriendsMetric.side)
                        .padding(.bottom, FriendsMetric.sectionBottom)
                        .accessibilityAddTraits(.isHeader)
                    content
                    if auth.facebookCanDisconnect && !empty { disconnect }
                }
                .padding(.top, PageMetric.bar)
            }
            .safeAreaInset(edge: .bottom) {
                if auth.facebookCanDisconnect && empty { disconnect }
            }
            .refreshable { await load() }
            .onScrollGeometryChange(for: Bool.self) { geo in
                geo.contentOffset.y + geo.contentInsets.top > FriendsMetric.titleLine
            } action: { _, under in
                titleUnder = under
            }
            FriendsTitleBar(title: "Facebook friends", titleUnder: titleUnder).accessibilitySortPriority(1)
        }
        .toolbar(.hidden, for: .navigationBar)
        .task { await load() }
        .task(id: refusal) {
            guard refusal != nil else { return }
            try? await Task.sleep(for: FriendsMetric.facebookLineHold)
            refusal = nil
        }
    }

    /// While this launch holds Facebook's token (a connect or a Facebook sign-in), the server gets Facebook's answer
    /// again first, so one failed write never leaves the list short for good; then what's kept is read.
    private func load() async {
        if let token = auth.facebookToken {
            _ = try? await Supabase.app.invoke("facebook-friends", ["facebook_token": token])
        }
        await list.load()
    }

    /// Read, and nobody to show: Disconnect sits at the screen's foot, as on the mock.
    private var empty: Bool { people?.isEmpty == true }

    /// The people read, less anyone you just blocked; nil until read.
    private var people: [Neighbor]? {
        guard case .ready(let found) = list.state else { return nil }
        if case .found(let people) = book.visible(.found(found)) { return people }
        return []
    }

    @ViewBuilder private var content: some View {
        switch list.state {
        case .loading:
            LoadingRows()
        case .failed:
            ContactsNote(title: nil, line: FeedStateCopy.retryMessage, button: "Try again") {
                Task { await load() }
            }
        case .ready:
            if let people, !people.isEmpty {
                ForEach(people) { ResultRow(person: $0) }
            } else {
                FacebookFriendsEmpty()
            }
        }
    }

    private var disconnect: some View {
        VStack(spacing: FriendsMetric.lineGap) {
            Button {
                asking = true
            } label: {
                ZStack {
                    Text("Disconnect Facebook").opacity(disconnecting ? 0 : 1)
                    if disconnecting { ProgressView() }
                }
                .font(.sansMedium(16))
                .foregroundStyle(Hue.canceled)
                .frame(maxWidth: .infinity, minHeight: PageMetric.tapMin)
                .contentShape(Rectangle())
                .noShake(shakes)
            }
            .buttonStyle(.press(.dim))
            .disabled(disconnecting)
            // On the button, so iOS 26 opens it from there.
            .confirmationDialog("Disconnect Facebook?", isPresented: $asking, titleVisibility: .visible) {
                Button("Disconnect", role: .destructive, action: unlink)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your Facebook friends list goes. Friends you added stay.")
            }
            if let refusal {
                Text(refusal)
                    .font(.sans(13))
                    .foregroundStyle(Hue.inkSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, FriendsMetric.side)
        .padding(.vertical, FriendsMetric.sectionTop)
    }

    /// Facebook off the account first, then its pairs: a failed unlink leaves the list as it was.
    private func unlink() {
        disconnecting = true
        refusal = nil
        Task {
            if let line = await auth.unlinkFacebook() {
                refusal = line
                disconnecting = false
                shakes += 1
                Haptics.error()
                AccessibilityNotification.Announcement(line).post()
                return
            }
            try? await CommunityAPI(.app).forgetFacebookFriends()
            disconnecting = false
            Haptics.success()
            dismiss()
        }
    }
}

/// None of your Facebook friends here yet: the usual case at first, since Facebook gives only friends who connected
/// it here too. Invite friends, as on the empty Friends page.
private struct FacebookFriendsEmpty: View {
    var body: some View {
        VStack(spacing: 0) {
            Image("FacebookLogo")
                .resizable()
                .frame(width: FriendsMetric.ghost, height: FriendsMetric.ghost)
                .accessibilityHidden(true)
            Text("No Facebook friends here yet")
                .font(.display(20))
                .foregroundStyle(Hue.ink)
                .multilineTextAlignment(.center)
                .padding(.top, FriendsMetric.emptyTitleTop)
                .accessibilityAddTraits(.isHeader)
            Text("They show up here when they connect Facebook.")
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
        .padding(.top, FriendsMetric.contactsNoteTop)
    }
}
