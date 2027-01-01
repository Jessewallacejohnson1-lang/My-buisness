//
//  OnboardingContactBubbles.swift
//  Block Party — "See who's on BlockParty", onboarding's Contacts step (BP app onboarding 52): Partiful's contacts
//  screen copied by measure (BP app `references/contact-bubbles/SPEC.md`, mock 3), with the person's own contacts as
//  its bubbles. A neighbour already on BlockParty wears the app's icon and a tap ticks them for a friend request; any
//  other contact's tap opens Messages with the invite written, and ticks once it is sent. The list the step was
//  before (`OnboardingContactsList`) opens from "See all contacts" under Next.
//

import SwiftUI

/// Who has a bubble, and where, at 402 x 874 pt from the screen's top left.
enum ContactBubbles {
    struct Spot: Equatable {
        let x: CGFloat
        let y: CGFloat
        let size: CGFloat
    }

    struct Bubble: Identifiable, Equatable {
        let id: String
        /// The whole name, for VoiceOver and the Initials circle; `first` is the word under the bubble.
        let name: String
        let first: String
        /// Who they are on BlockParty; nil: a contact to invite.
        var neighbor: Neighbor?
        var contact: PhoneContact?
    }

    static let design = CGSize(width: 402, height: 874)
    /// The bubbles' room: from under the top row down to 190 pt over the bottom edge. A taller or shorter phone
    /// stretches the places up and down with it; a shorter one draws the bubbles and the telephone smaller too.
    static let top: CGFloat = 98
    static let foot: CGFloat = 190
    /// The line under the title ends 202 pt down; a name is 19 pt under its bubble.
    static let wordsEnd: CGFloat = 202
    static let name: CGFloat = 19
    /// The telephone, 120 x 200 pt, its middle 462 pt down.
    static let art = CGSize(width: 120, height: 200)
    static let artMiddle: CGFloat = 462

    /// Partiful's nine bubbles, measured on its 393 pt screen: the frame's middle and size, largest first. A frame holds
    /// the 3.5 pt rim down and left, so the disc is that much smaller and up and right of it. Then each moves out from
    /// the middle, 30% up and down and 8% across (Jesse, 2026-12-30: "give the telephone more space").
    static let spots: [Spot] = partiful.map {
        Spot(x: 201 + ($0.x * 402 / 393 + 1.25 - 201) * 1.08, y: 458 + ($0.y - 461.5) * 1.3, size: $0.size - 3.5)
    }
    private static let partiful: [(x: CGFloat, y: CGFloat, size: CGFloat)] = [
        (120, 327.5, 64), (86.3, 502.2, 64), (247.3, 597, 64), (244, 315.5, 51), (315.3, 512.7, 51),
        (147.8, 567.2, 38), (292.5, 357, 36), (193.5, 362.3, 30), (88.2, 607.2, 30),
    ]

    /// Where the bubbles' room starts and how far it is stretched. A taller phone stretches it from the top. A shorter
    /// one (the iPhone SE) shrinks it from under the words, which keep their size, and leaves the lowest name its line:
    /// no bubble under the words, no name in the grey line.
    private static func room(_ screen: CGSize) -> (top: CGFloat, stretch: CGFloat) {
        let from = screen.height < design.height ? wordsEnd : top
        let kept = screen.height < design.height ? foot + name : foot
        return (from, (screen.height - from - kept) / (design.height - from - kept))
    }

    /// A bubble's disc on a screen of `screen`.
    static func frame(_ spot: Spot, in screen: CGSize) -> CGRect {
        let room = room(screen)
        let side = spot.size * min(1, room.stretch)
        let x = screen.width / 2 + (spot.x - design.width / 2) * screen.width / design.width
        let y = room.top + (spot.y - room.top) * room.stretch
        return CGRect(x: x - side / 2, y: y - side / 2, width: side, height: side)
    }

    static func telephone(in screen: CGSize) -> CGRect {
        let room = room(screen)
        let scale = min(1, room.stretch)
        let size = CGSize(width: art.width * scale, height: art.height * scale)
        return CGRect(x: (screen.width - size.width) / 2,
                      y: room.top + (artMiddle - room.top) * room.stretch - size.height / 2,
                      width: size.width, height: size.height)
    }

    /// Neighbours you could still add first, so they have the large spots; then the contacts to invite, a photo first,
    /// then A to Z; one for each spot at most. `invite` comes A to Z (`ContactCodes.invite`), and this runs on every
    /// frame of a drag, so it sorts nothing.
    static func pick(onApp: [Neighbor], invite: [PhoneContact]) -> [Bubble] {
        let here = onApp.filter { $0.relation == .stranger }
            .map { Bubble(id: $0.id, name: $0.displayName, first: $0.firstName, neighbor: $0) }
        let rest = (invite.filter { $0.thumbnail != nil } + invite.filter { $0.thumbnail == nil }).prefix(spots.count)
            .map { Bubble(id: $0.id, name: $0.name, first: $0.first, contact: $0) }
        return Array((here + rest).prefix(spots.count))
    }

    /// The phone holds somebody the check could find or Messages could text; with nobody, the step is skipped.
    nonisolated static func anyToShow(_ contacts: [PhoneContact]) -> Bool {
        contacts.contains { $0.phone != nil || !$0.codes.isEmpty }
    }
}

/// Sizes and motion from the mock (`references/contact-bubbles/mock/page.html`, 1 CSS px = 1 pt).
private enum BubbleMetric {
    /// The words' line box starts 138 pt down, 20 pt in; the line under them 8 pt lower.
    static let wordsTop: CGFloat = 138
    static let side: CGFloat = 20
    static let lineGap: CGFloat = 8
    /// The grey line ends 147 pt over the bottom edge, 19 over Next, 24 pt in.
    static let noteFoot: CGFloat = 147
    static let noteSide: CGFloat = 24
    /// Its lines break as the mock's two even ones: after "Only".
    static let noteWide: CGFloat = 228
    /// The crescent: a disc 2 pt larger under the bubble, 2.5 pt left and 3 down; the light round a bubble.
    static let rimOut: CGFloat = 2
    static let rimShift = CGSize(width: -2.5, height: 3)
    static let glow: CGFloat = 11
    /// The app's icon, 22 pt in a 2 pt ring, 3 pt past the bubble's lower right; the tick, 20 pt in its ring, 4 pt
    /// past the upper right.
    static let badge: CGFloat = 22
    static let badgeOut: CGFloat = 3
    static let tick: CGFloat = 20
    static let tickOut: CGFloat = 4
    static let ring: CGFloat = 2
    /// The name: 5 pt under the bubble, up to 30 pt past it each side.
    static let nameTop: CGFloat = 5
    static let nameReach: CGFloat = 30
    /// A drag moves a 64 pt bubble a third of the finger's way, a smaller one less, held to 18 pt; Find your
    /// friends' springs. A tap this soon after a drag is the drag's own lift.
    static let follow: CGFloat = 0.33 / 64
    static let reach: CGFloat = 18
    static let dragStart: CGFloat = 8
    static let afterDrag = 0.15
    /// Guessed (Partiful is a still): each bubble comes in from 40%, 70 ms after the one before from 200 ms, and then
    /// drifts 3 to 5 pt each way over 5 to 7.7 s.
    static let arriveFrom: CGFloat = 0.4
    static let arrive = Animation.spring(duration: 0.62, bounce: 0.3)
    static func arriveDelay(_ index: Int) -> Double { 0.2 + 0.07 * Double(index) }
    static func drift(_ index: Int) -> (by: CGSize, over: Double) {
        (CGSize(width: index % 2 == 0 ? -4 : 3, height: index % 3 == 0 ? 4 : -5), 5 + 0.9 * Double(index % 4))
    }
}

/// Step 7 on Follow 3's night: the question types, centred, with the logo for the name; then the telephone and the
/// bubbles come in round it. The flow lays Next and "See all contacts" under it.
struct OnboardingContactBubbles: View {
    let model: ContactsMatch
    let requests: [String]
    /// Contacts whose invite went, here or in the list.
    @Binding var invited: Set<String>
    @Binding var typed: Bool
    @AccessibilityFocusState.Binding var focused: Bool
    let toggle: (String) -> Void

    @State private var pull: CGSize = .zero
    @State private var dragging = false
    @State private var dropped = Date.distantPast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let script = TypedScript.timed([TypedScript.Paragraph(lines: [
        TypedScript.Line(words: "See who’s on", logo: true),
    ])], lead: TypedScript.lead)

    private var bubbles: [ContactBubbles.Bubble] {
        switch model.state {
        case .ready(let onApp, let invite): ContactBubbles.pick(onApp: onApp, invite: invite)
        // The check failed: an invite never needed the server, so the phone's own contacts still show.
        case .failed: ContactBubbles.pick(onApp: [], invite: model.invitable)
        case .asking, .off: []
        }
    }

    var body: some View {
        GeometryReader { geo in
            let phone = ContactBubbles.telephone(in: geo.size)
            ZStack(alignment: .top) {
                Image(decorative: "ContactsTelephone")
                    .resizable()
                    .scaledToFit()
                    .frame(width: phone.width, height: phone.height)
                    .position(x: phone.midX, y: phone.midY)
                    .typedRest(typed)
                    .accessibilityHidden(true)
                // The check is out: faint discs hold the spots, and the bubbles come in over them.
                if model.state == .asking {
                    ForEach(Array(ContactBubbles.spots.enumerated()), id: \.offset) { _, spot in
                        let frame = ContactBubbles.frame(spot, in: geo.size)
                        Circle().fill(Hue.deepTrack)
                            .frame(width: frame.width, height: frame.height)
                            .position(x: frame.midX, y: frame.midY)
                    }
                    .typedRest(typed)
                    .transition(.opacity)
                    .accessibilityHidden(true)
                }
                ForEach(Array(bubbles.enumerated()), id: \.element.id) { index, bubble in
                    let frame = ContactBubbles.frame(ContactBubbles.spots[index], in: geo.size)
                    ContactBubble(bubble: bubble, index: index, side: frame.width, on: on(bubble), show: typed,
                                  lean: lean(ContactBubbles.spots[index])) { tap(bubble) }
                        .position(x: frame.midX, y: frame.midY)
                }
                words
                note
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: model.state == .asking)
            .contentShape(Rectangle())
            .simultaneousGesture(DragGesture(minimumDistance: BubbleMetric.dragStart)
                .onChanged { drag in
                    dragging = true
                    // A short spring, not a jump: a grab mid spring-back carries on from where the bubbles are.
                    withAnimation(reduceMotion ? nil : .interactiveSpring(response: 0.15)) { pull = drag.translation }
                }
                .onEnded { _ in
                    dragging = false
                    dropped = .now
                    withAnimation(reduceMotion ? nil : .spring(response: 0.52, dampingFraction: 0.6)) { pull = .zero }
                })
        }
        .ignoresSafeArea(.container)
        // Once a visit of onboarding: back to Find your friends and on again shows the same bubbles, no check spent.
        .task { await model.load() }
    }

    private var words: some View {
        VStack(spacing: BubbleMetric.lineGap) {
            TypedWords(script: Self.script, spoken: OnboardingStep.contacts.question, alignment: .center,
                       typed: $typed, focused: $focused)
            Text("Tap a friend to add or invite them")
                .font(.apple(16))
                .foregroundStyle(Hue.deepOffWords)
                .typedRest(typed)
                // Nobody to tap (contacts off, or none with a number): the line would ask for nothing.
                .opacity(model.state != .asking && bubbles.isEmpty ? 0 : 1)
                .accessibilityHidden(model.state != .asking && bubbles.isEmpty)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        // Large text grows the words, never into the bubbles.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, BubbleMetric.side)
        .padding(.top, BubbleMetric.wordsTop)
        .allowsHitTesting(false)
        // Read first, though the bubbles are drawn under them.
        .accessibilitySortPriority(1)
    }

    private var note: some View {
        Text("Your contacts stay yours. Only scrambled codes leave your phone.")
            .font(.apple(13))
            .foregroundStyle(Hue.contactNote)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .typedRest(typed)
            // Two even lines, as the mock's balanced wrap.
            .frame(maxWidth: BubbleMetric.noteWide)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .padding(.horizontal, BubbleMetric.noteSide)
            .padding(.bottom, BubbleMetric.noteFoot)
            .allowsHitTesting(false)
    }

    private func on(_ bubble: ContactBubbles.Bubble) -> Bool {
        bubble.neighbor.map { requests.contains($0.id) } ?? invited.contains(bubble.id)
    }

    private func lean(_ spot: ContactBubbles.Spot) -> CGSize {
        let by = spot.size * BubbleMetric.follow
        return CGSize(width: min(max(pull.width * by, -BubbleMetric.reach), BubbleMetric.reach),
                      height: min(max(pull.height * by, -BubbleMetric.reach), BubbleMetric.reach))
    }

    private func tap(_ bubble: ContactBubbles.Bubble) {
        guard !dragging, Date.now.timeIntervalSince(dropped) > BubbleMetric.afterDrag else { return }
        if let neighbor = bubble.neighbor {
            Haptics.light()
            toggle(neighbor.id)
        } else if let contact = bubble.contact {
            FriendsInvitePresenter.messages(to: contact.phone) { invited.insert(contact.id) }
        }
    }
}

/// One bubble: the face on its crescent, the app's icon for a neighbour, the tick, the first name under it.
private struct ContactBubble: View {
    let bubble: ContactBubbles.Bubble
    let index: Int
    let side: CGFloat
    let on: Bool
    /// The question has typed: the bubble comes in.
    let show: Bool
    let lean: CGSize
    let tap: () -> Void

    @State private var arrived = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: tap) {
            ContactBubbleFace(bubble: bubble, side: side, rim: Hue.contactRims[index % Hue.contactRims.count])
                .equatable()
                .overlay(alignment: .bottomTrailing) {
                    if bubble.neighbor != nil {
                        Image("LaunchMark")
                            .resizable()
                            .interpolation(.high)
                            .frame(width: BubbleMetric.badge, height: BubbleMetric.badge)
                            .clipShape(Circle())
                            .padding(BubbleMetric.ring)
                            .background(Circle().fill(Hue.contactRing))
                            .offset(x: BubbleMetric.badgeOut + BubbleMetric.ring, y: BubbleMetric.badgeOut + BubbleMetric.ring)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    PickCheck(on: on, side: BubbleMetric.tick + 2 * BubbleMetric.ring, glyph: 10, ring: Hue.contactRing)
                        .offset(x: BubbleMetric.tickOut + BubbleMetric.ring, y: -BubbleMetric.tickOut - BubbleMetric.ring)
                }
                .overlay(alignment: .top) {
                    Text(bubble.first)
                        .font(.apple(11, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .lineLimit(1)
                        .frame(width: side + 2 * BubbleMetric.nameReach)
                        .offset(y: side + BubbleMetric.nameTop)
                        // A small caption: past this size the names meet.
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                }
                // A 30 pt bubble is 44 pt to the finger.
                .contentShape(Circle().inset(by: min(0, (side - PageMetric.tapMin) / 2)))
        }
        .buttonStyle(.press(.squish))
        .scaleEffect(arrived ? 1 : BubbleMetric.arriveFrom)
        .opacity(arrived ? 1 : 0)
        .animation(reduceMotion ? nil : BubbleMetric.arrive.delay(BubbleMetric.arriveDelay(index)), value: arrived)
        .modifier(BubbleDrift(index: index))
        .offset(lean)
        .onAppear { arrived = show }
        .onChange(of: show) { _, now in arrived = now }
        .accessibilityLabel(bubble.neighbor == nil ? "Invite \(bubble.name)" : "\(bubble.name), on BlockParty")
        .accessibilityValue(bubble.neighbor == nil ? (on ? "Invited" : "") : (on ? "Picked" : "Not picked"))
        .accessibilityHint(bubble.neighbor == nil ? "Opens Messages with the invite written"
                           : "Sends a friend request when you tap the button below")
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("contact-bubble")
    }
}

/// A bubble's slow drift, there and back for as long as the page shows. Apple's keyframes run it by the clock: as a
/// repeating animation it stopped for good at the first drag, whose spring carried it to its end.
private struct BubbleDrift: ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let drift = BubbleMetric.drift(index)
        let from = CGSize(width: -drift.by.width, height: -drift.by.height)
        if reduceMotion {
            content
        } else {
            content.keyframeAnimator(initialValue: from, repeating: true) { bubble, by in
                bubble.offset(by)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(drift.by, duration: drift.over, startVelocity: .zero, endVelocity: .zero)
                    CubicKeyframe(from, duration: drift.over, startVelocity: .zero, endVelocity: .zero)
                }
            }
        }
    }
}

/// The face alone, apart so a drag (which moves every bubble each frame) never draws a contact's photo again.
private struct ContactBubbleFace: View, Equatable {
    let bubble: ContactBubbles.Bubble
    let side: CGFloat
    let rim: Color

    var body: some View {
        ZStack {
            Circle().fill(rim)
                .frame(width: side + BubbleMetric.rimOut, height: side + BubbleMetric.rimOut)
                .offset(BubbleMetric.rimShift)
            // The neighbour's own picture, the contact's photo on the phone, else the name's Initials circle.
            Avatar(avatarUrl: bubble.neighbor?.avatarUrl, size: side, blank: .initials(bubble.name),
                   picked: bubble.contact?.thumbnail.flatMap(UIImage.init(data:)))
                .shadow(color: Hue.contactGlow, radius: BubbleMetric.glow)
        }
        .frame(width: side, height: side)
    }
}
