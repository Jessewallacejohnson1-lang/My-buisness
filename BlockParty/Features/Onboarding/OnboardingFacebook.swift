//
//  OnboardingFacebook.swift
//  Block Party — onboarding's two Facebook steps (BP app friends 09, mock v1 `references/facebook-friends/`): the
//  offer to link Facebook after an Apple, Google or email sign-up, and the Facebook friends already here. The flow
//  lays the Next pill ("Continue with Facebook", or Next) and Not now under them.
//

import SwiftUI

/// Mock v1 at 402 pt, measured from the screen's top.
private enum FacebookMetric {
    /// Four town photos of people (Jesse: people or action shots) in a loose ring, Facebook's badge on the last (each: left, top, size).
    static let faces: [(x: CGFloat, y: CGFloat, size: CGFloat, photo: String)] = [
        (42, 220, 118, "interest-arts-music.jpg"), (142, 170, 128, "interest-campus-life.jpg"),
        (242, 230, 118, "interest-sports.jpg"), (132, 300, 112, "millstream-arts-festival.jpg"),
    ]
    static let ring: CGFloat = 5
    static let badge = (x: CGFloat(226), y: CGFloat(328), size: CGFloat(56))
    /// The question's top, under the faces.
    static let wordsTop: CGFloat = 480
    static let face: CGFloat = 52
    static let pill = CGSize(width: 104, height: 34)
}

/// The offer: town faces with Facebook's badge, "Find your Facebook friends" and "And skip a few steps.".
struct OnboardingFacebookAsk: View {
    @AccessibilityFocusState.Binding var focused: Bool

    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        GeometryReader { geo in
            // The 402 pt mock's spots, centred on a wider or narrower phone; a phone shorter than the mock's 874 pt
            // draws the faces smaller and higher, so the words stay clear of Next (as Find your friends does).
            let k = min(1, geo.size.height / 874)
            let shift = (geo.size.width - 402 * k) / 2
            ZStack(alignment: .topLeading) {
                // The faces are decoration: at the accessibility text sizes they step aside for the words.
                if !textSize.isAccessibilitySize {
                    ForEach(Array(FacebookMetric.faces.enumerated()), id: \.offset) { index, face in
                        photo(face.photo, size: face.size * k)
                            .offset(x: face.x * k + shift, y: face.y * k)
                            .scaleEffect(shown || reduceMotion ? 1 : 0.9)
                            .opacity(shown ? 1 : 0)
                            .animation(rise(delay: 0.04 * Double(index), duration: 0.5), value: shown)
                    }
                    Image(.facebookF)
                        .resizable()
                        .frame(width: FacebookMetric.badge.size * k - 2 * FacebookMetric.ring,
                               height: FacebookMetric.badge.size * k - 2 * FacebookMetric.ring)
                        .padding(FacebookMetric.ring)
                        .background(Circle().fill(Hue.bigArtCanvas))
                        .offset(x: FacebookMetric.badge.x * k + shift, y: FacebookMetric.badge.y * k)
                        .scaleEffect(shown || reduceMotion ? 1 : 0.6)
                        .opacity(shown ? 1 : 0)
                        .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.62).delay(0.22),
                                   value: shown)
                        .accessibilityHidden(true)
                }
                words
                    .frame(width: geo.size.width - 2 * FollowGridMetric.gutter)
                    .offset(x: FollowGridMetric.gutter, y: textSize.isAccessibilitySize ? 140 : FacebookMetric.wordsTop * k)
            }
        }
        .ignoresSafeArea(.container)
        .onAppear { shown = true }
    }

    private func photo(_ name: String, size: CGFloat) -> some View {
        Group {
            if let image = UIImage(named: name) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Hue.hairline
            }
        }
        .frame(width: size - 2 * FacebookMetric.ring, height: size - 2 * FacebookMetric.ring)
        .clipShape(Circle())
        .padding(FacebookMetric.ring)
        .background(Circle().fill(Hue.bigArtCanvas))
        .shadow(color: .black.opacity(0.12), radius: 10, y: 6)
        .accessibilityHidden(true)
    }

    private var words: some View {
        VStack(spacing: 8) {
            Text(OnboardingStep.facebook.question)
                .appleFont(30, weight: .bold)
                .kerning(-0.4)
                .foregroundStyle(Hue.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($focused)
            Text("And skip a few steps.")
                .font(.apple(15))
                .foregroundStyle(Hue.bigArtWords)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .offset(y: shown || reduceMotion ? 0 : 14)
        .opacity(shown ? 1 : 0)
        .animation(rise(delay: 0.2, duration: 0.46), value: shown)
    }

    private func rise(delay: Double, duration: Double) -> Animation {
        reduceMotion ? .easeOut(duration: 0.2) : Motion.outQuint(duration).delay(delay)
    }
}

/// The Facebook friends already here: a face, the name, and the Friends tab's Add friend, which turns grey Cancel
/// with "Request sent" under the name. A pick waits on the phone with Contacts' (`OnboardingStore.requests`) and goes
/// up once onboarding is done, since the server refuses a request from an account with no name.
struct OnboardingFacebookFriends<Heading: View>: View {
    let friends: [FacebookFriend]
    let requests: [String]
    let toggle: (String) -> Void
    @ViewBuilder let heading: Heading

    @State private var shown = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                heading
                OnboardingSubline("They get a friend request.")
                VStack(spacing: 0) {
                    ForEach(Array(friends.enumerated()), id: \.element.id) { index, friend in
                        row(friend)
                            .rise(shown, delay: 0.12 + 0.03 * Double(min(index, 11)), by: 8, duration: 0.32)
                    }
                }
                .padding(.top, 16)
                .padding(.horizontal, -FollowGridMetric.gutter)
            }
            .padding(.horizontal, FollowGridMetric.gutter)
            .padding(.top, FollowGridMetric.headingTop - FollowGridMetric.scrollTop)
            .padding(.bottom, 200)
        }
        .onAppear { shown = true }
    }

    private func row(_ friend: FacebookFriend) -> some View {
        let sent = requests.contains(friend.id)
        return HStack(spacing: 12) {
            Avatar(avatarUrl: friend.avatarUrl, size: FacebookMetric.face)
            VStack(alignment: .leading, spacing: 1) {
                Text(friend.name)
                    .font(.apple(16, weight: .semibold))
                    .foregroundStyle(Hue.ink)
                Text(sent ? "Request sent" : friend.town ?? "Facebook friend")
                    .font(.apple(13))
                    .foregroundStyle(Hue.inkSecondary)
                    .contentTransition(.opacity)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button {
                Haptics.light()
                withAnimation(.easeOut(duration: 0.15)) { toggle(friend.id) }
            } label: {
                Text(sent ? "Cancel" : "Add friend")
                    .font(.apple(14, weight: .semibold))
                    .lineLimit(1)
                    .foregroundStyle(sent ? Hue.ink : Hue.paper)
                    .padding(.horizontal, 14)
                    .frame(minWidth: FacebookMetric.pill.width, minHeight: FacebookMetric.pill.height)
                    .background(Capsule().fill(sent ? Hue.inviteGet : Hue.ink))
                    // Drawn 34 pt, 44 pt to the finger.
                    .contentShape(Capsule().inset(by: (FacebookMetric.pill.height - PageMetric.tapMin) / 2))
            }
            .buttonStyle(.press(.squish))
            .accessibilityLabel(sent ? "Cancel request to \(friend.name)" : "Add \(friend.name) as a friend")
        }
        .padding(.horizontal, FollowGridMetric.gutter)
        .padding(.vertical, 10)
    }
}
