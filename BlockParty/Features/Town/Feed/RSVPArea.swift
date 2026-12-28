//
//  RSVPArea.swift
//  Block Party — the going words on the Town card, and RSVP in the Event page's floating bar (BP app
//  docs/plans/rsvp-and-groups, tickets 01 and 02): the going words at the left, Meetup's pill
//  at the right, as the Figma page "Meetup depth" draws it. One tap on Attend and you're Going:
//  "You're going!", "Can't go?" under it to leave, a check on the pill's calendar, and then the
//  pill becomes Invite; on the Event of the day poster it shrinks into a round X that leaves instead
//  (attend-x). The Town card has no Attend (BP app event-card 07). Going itself is `RealLifeActions`'.
//  Since inside-cards 18 the RSVP area is a game's Event page's bar; any other Event page draws `EventBar`.
//

import SwiftUI

/// What the RSVP area says and which pill it shows: one rule for the Town card and the Event
/// page's bar, from an Event's Going, its count, the friends going and whether it's called
/// off (`RSVPWordsTests`).
nonisolated struct RSVPWords: Equatable {
    /// `leave`: Town's round X, which takes you off the going list.
    enum Pill: Equatable { case rsvp, invite, leave, canceled }

    /// "41 going" or "You're going!", or once a game's final is in "212 went"; nil while nobody is going.
    var top: String?
    /// The friends going, or "Can't go?".
    var second: String?
    /// The second line is "Can't go?", a button that leaves.
    var canLeave: Bool
    /// The pill. Called off, it says "Canceled", Going or not (Jesse, 2026-10-17); none once a
    /// game is over (game-card 02).
    var pill: Pill?

    /// `bar`: the Event page's floating bar: beside the friends' faces only their names, which fit by
    /// its bigger words where "… are going" didn't (Jesse at rsvp-and-groups 02's Check-in 2). Its
    /// "Can't go?" is where you leave an Event (Jesse at event-card 07's Check-in 1).
    /// `town`: the poster on top of Town. Going, the pill turns into a round X that leaves, so there's
    /// no "Can't go?", and a yellow share comes up beside it (event-card 06). No friends' names: the
    /// count alone.
    /// `card`: a Town card, the same words with no Attend and no X: those are the poster's and the Event
    /// page's (Jesse, event-card 07). Canceled stays, with its photo the only sign it's called off.
    /// Called off, the pill says Canceled and "Can't go?" still leaves.
    /// `over`: a game whose final is in, "212 went" and no pill, whoever went (game-card 02).
    /// `look`: an Event page's bar (inside-cards 18; a game's page keeps `bar`'s): the friends' faces say who, so the
    /// count alone, and with nobody going the `day` over its `time`, so its left side is never empty.
    static func make(isGoing: Bool, count: Int, friends: [String], cancelled: Bool, bar: Bool = false,
                     town: Bool = false, card: Bool = false, over: Bool = false,
                     look: Bool = false, day: String? = nil, time: String? = nil) -> RSVPWords {
        let onTown = town || card
        var words = unshortened(isGoing: isGoing, count: count, friends: friends, cancelled: cancelled, bar: bar,
                                town: onTown, over: over)
        if look && words.pill == .rsvp {
            words.second = nil
            if words.top == nil { words.top = day; words.second = day == nil ? nil : time }
        }
        // On Town the words share one line, so the friends' names go and the count stays (Jesse at
        // event-card 06's Check-in 1, 2026-10-21). "Can't go?" stays.
        if onTown && !words.canLeave { words.second = nil }
        if card && words.pill != .canceled { words.pill = nil }
        return words
    }

    private static func unshortened(isGoing: Bool, count: Int, friends: [String], cancelled: Bool, bar: Bool,
                                    town: Bool, over: Bool) -> RSVPWords {
        if over {
            let total = max(count, friends.count)
            return RSVPWords(top: total > 0 ? "\(total) went" : nil, second: friendsLine(friends, bar: bar, went: true),
                             canLeave: false, pill: nil)
        }
        if isGoing && town && !cancelled {
            return RSVPWords(top: "You're going!", second: nil, canLeave: false, pill: .leave)
        }
        if isGoing {
            return RSVPWords(top: "You're going!", second: "Can't go?", canLeave: true,
                             pill: cancelled ? .canceled : .invite)
        }
        if cancelled { return RSVPWords(top: nil, second: nil, canLeave: false, pill: .canceled) }
        // Never fewer than the friends it names.
        let total = max(count, friends.count)
        return RSVPWords(top: total > 0 ? GoingMetric.count(total) : nil, second: friendsLine(friends, bar: bar),
                         canLeave: false, pill: .rsvp)
    }

    /// Facebook's words (Jesse, 2026-10-17): "Avery is going", "Sam and Marlene are going",
    /// "Sam and 2 friends are going", short enough to sit beside the pill on a 402 pt phone;
    /// in the Event page's bar the names alone. Newest Going first. After a game, "Sam and
    /// Marlene went".
    /// The You Agenda's VoiceOver reads it too (you-tab 07).
    static func friendsLine(_ friends: [String], bar: Bool, went: Bool = false) -> String? {
        let names: String
        switch friends.count {
        case 0: return nil
        case 1: names = friends[0]
        case 2: names = "\(friends[0]) and \(friends[1])"
        default: names = "\(friends[0]) and \(friends.count - 1) friends"
        }
        if bar { return names }
        return names + (went ? " went" : friends.count == 1 ? " is going" : " are going")
    }

    /// The pill on screen: Attend, its calendar checked, while a tap's check shows, then Invite
    /// or Town's X (Jesse at attend-pill's Check-in 1, 2026-10-19). A called-off pill stays Canceled.
    func shownPill(checking: Bool) -> Pill? {
        checking && (pill == .invite || pill == .leave) ? .rsvp : pill
    }

    /// "You're going!" is its own line, which cross-fades in over the count instead of rolling.
    var goingLine: Bool { top == "You're going!" }
}

/// The RSVP area: friends' faces (the card's only), the words, and the pill. A called-off
/// Event's pill is red and says "Canceled" (Jesse, 2026-10-17); it squishes like every pill
/// and does nothing.
struct RSVPArea: View {
    /// The Town card's, under the photo, or the Event page's, inside its floating capsule.
    enum Size {
        case card, page

        /// Words 15 and 13 pt on the card, 17 and 15 in the Event page's bar (Figma "Meetup depth").
        var top: CGFloat { self == .card ? 15 : 17 }
        var second: CGFloat { self == .card ? 13 : 15 }
        /// The pill: 38 pt tall and at least 100 wide on the card, 46 and 131 on the page.
        var pillHeight: CGFloat { self == .card ? 38 : 46 }
        var pillMinWidth: CGFloat { self == .card ? 100 : 131 }
        /// The glyph's box is the word's size plus one (16 and 18 pt on the Figma page); Apple's
        /// calendar at 13 pt draws about 13 x 12, the size of the card's, so 14.6 for the page's.
        var send: CGFloat { top + 1 }
        var calendar: CGFloat { self == .card ? 13 : 14.6 }
        /// "Can't go?"'s line (16 and 18 pt), grown to a 44 pt target.
        var leaveReach: CGFloat { self == .card ? -14 : -13 }
    }

    let item: FeedCardItem
    let words: RSVPWords
    var size: Size = .card
    /// On a dark ground (a game's Event page), Attend is BP yellow (`AttendPill.yellow`).
    var yellow = false
    /// A game's Attend in our team's color instead of the yellow (`GameMatchup.attend`, game-card 12).
    var tint: UInt32?
    /// A game's page's bar up beside Back (inside-cards 47): the pill alone, the Town card's size; the faces and the
    /// words go, "Can't go?" with them.
    var up = false
    /// Invite opens the invite card.
    let onInvite: (() -> Void)?

    /// The glyph sits 7 pt from the word (Figma "Meetup depth").
    static let glyphGap: CGFloat = 7

    @Environment(RealLifeActions.self) private var actions
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let going = actions.going(item)
        HStack(spacing: 8) {
            if !up { wordsSide(count: going.count) }

            Spacer(minLength: up ? 0 : 12)

            if words.pill != nil {
                AttendPill(item: item, words: words, size: up ? .card : size, onInvite: onInvite, yellow: yellow, tint: tint)
            }
        }
        // The pill's height with no pill too, so a game's "212 went" on its page sits where its Attend did.
        .frame(minHeight: up ? Size.card.pillHeight : size.pillHeight)
        // The words cross-fade over `RealLifeActions.flip`, both ways, a failed Attend's turn back
        // included, as the pill turns; a count that moves rolls.
        .animation(.easeInOut(duration: reduceMotion ? 0.15 : RealLifeActions.flip), value: going.isGoing)
        // A final that comes in while it's on screen fades Attend out and "went" in (game-card 02).
        .animation(.easeInOut(duration: reduceMotion ? 0.15 : RealLifeActions.flip), value: words.pill)
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : Motion.smooth, value: going.count)
    }

    /// The faces and the words at the pill's left; they fade as an Event's bar's do when it goes up (`EventBar`).
    private func wordsSide(count: Int) -> some View {
        HStack(spacing: 8) {
            // Faces only beside words: a called-off card with no "You're going!" has none.
            if words.top != nil {
                faces(count: count)
            }

            VStack(alignment: .leading, spacing: 1) {
                if let top = words.top {
                    // A count rolls; "You're going!" cross-fades in, as its own line.
                    Text(top)
                        .font(.displaySemi(size.top))
                        .foregroundStyle(Hue.ink)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .id(words.goingLine)
                }
                if let second = words.second {
                    if words.canLeave {
                        Self.leave(second, size: size, hint: "Takes you off the going list") { actions.toggleGoing(item) }
                    } else {
                        // Shrinks a little before it cuts: a 402 pt phone leaves the Event page's bar
                        // 125 pt beside the faces and the pill, and "Sam and 2 friends" needs 125.
                        Text(second)
                            .font(.sans(size.second))
                            .foregroundStyle(Hue.inkSecondary)
                            .minimumScaleFactor(0.9)
                    }
                }
            }
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
            .layoutPriority(1)
        }
        .layoutPriority(1)
        .transition(.opacity.animation(.easeOut(duration: EventLook.barTopSwap)))
    }

    /// Friends' faces lead, as on Facebook's event card (town-feed 28), else neighbours' photos.
    @ViewBuilder
    private func faces(count: Int) -> some View {
        if !item.friendsGoing.isEmpty {
            FriendFaces(friends: item.friendsGoing)
        } else if !item.goingAvatars.isEmpty {
            FeedCardFacepile(neighborAvatars: item.goingAvatars, goingCount: count, reduceMotion: reduceMotion)
        }
    }

    /// "Can't go?", and the Group page's "Leave group?": quiet words that undo, grown to a 44 pt target.
    /// `tint`: white at 60% on the Event of the day poster's dark (event-card 03).
    static func leave(_ words: String, size: Size, hint: String,
                      tint: Color = Hue.inkSecondary, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(words)
                .font(.sansSemibold(size.second))
                .foregroundStyle(tint)
                .contentShape(Rectangle().inset(by: size.leaveReach))
        }
        .buttonStyle(.press(.squish))
        .accessibilityHint(hint)
    }

    /// Invite's face, the send glyph before the word; the Group page's pill shows it too.
    @ViewBuilder
    static func invite(_ size: Size) -> some View {
        FeedActionGlyphView(glyph: .send, size: size.send)
        Text("Invite")
    }
}

/// Meetup's pill alone: Attend, its calendar's check for a moment after the tap, then Invite, or
/// on the Event of the day poster a light grey round X that leaves (attend-x); a called-off Event's
/// red Canceled. The RSVP area draws it at its right, the poster in its own row (event-card 03), an
/// Event page's bar white with its send (`EventBar`, inside-cards 18).
struct AttendPill: View {
    let item: FeedCardItem
    /// The pill they name (`RSVPWords.pill`).
    let words: RSVPWords
    var size: RSVPArea.Size = .card
    let onInvite: (() -> Void)?
    /// The poster: the yellow share pops up after the X once you're going (event-card 06). Its tap is
    /// `onInvite`'s.
    var showsShare = false
    /// BP yellow, lit (attend-yellow): a game's page, under `tint`.
    var yellow = false
    /// The Event of the day poster: Attend in the poster's own dark (`MeetupPillStyle.dark`, BP app backlog 90).
    var dark = false
    /// The yellow in our team's color (`MeetupPillStyle.tint`, game-card 12).
    var tint: UInt32?
    /// An Event page's bar (inside-cards 18): Attend and Invite white, lit as Town's round X is, ink words.
    var white = false
    /// An Event page's bar: the send beside Attend, folding into Invite as the pill turns, back as you leave.
    var send: EventSendButton?

    @Environment(RealLifeActions.self) private var actions
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// `actions.failureCount` at the last tap: a tap mid-shake stills it.
    @State private var tappedAt = 0
    /// Attend was just tapped: its calendar shows the check for `RealLifeActions.checkHold`.
    @State private var checking = false

    var body: some View {
        let going = actions.going(item)
        let shown = words.shownPill(checking: checking)
        HStack(spacing: send == nil ? Self.shareGap : EventLook.sendGap) {
            if let send, shown == .rsvp {
                send.transition(reduceMotion ? .opacity : .scale(scale: 0.4).combined(with: .opacity)
                    .combined(with: .offset(x: EventLook.sendFold)))
            }
            if shown == .canceled {
                Button {} label: { face(.canceled) }
                    .buttonStyle(MeetupPillStyle(height: size.pillHeight, minWidth: size.pillMinWidth, fill: Hue.canceled))
                    .accessibilityRemoveTraits(.isButton)
            } else if let shown {
                // (None once a game is over: nothing to tap, game-card 02.)
                let failures = actions.failureCount(item.id)
                let x = shown == .leave
                Button {
                    // A tap while the check shows cuts it short: Invite or the X comes up now
                    // (taste.md, everything can be interrupted), without acting yet.
                    if checking { checking = false; return }
                    switch shown {
                    case .invite: onInvite?()
                    case .leave: toggleGoing()
                    default: attend()
                    }
                } label: { face(shown) }
                    // The X is the pill shrunk to a circle its own height, light grey with an ink X
                    // (Jesse at attend-x's Check-in 1, 2026-10-21).
                    .buttonStyle(MeetupPillStyle(height: size.pillHeight, minWidth: x ? size.pillHeight : size.pillMinWidth,
                                                 grey: x || white, yellow: yellow && !x, dark: dark && !x, tint: tint,
                                                 sidePadding: x ? 0 : 20))
                    // The white is the light fill and ink on any page, as the poster's X (`Hue` is adaptive).
                    .environment(\.colorScheme, white ? .light : colorScheme)
                    .turnBackShake(failures: failures, shakes: !reduceMotion && tappedAt != failures)
                    // The X reads "Going" with how to leave, not "Can't go, Going" (the review).
                    .accessibilityLabel(shown == .invite ? "Invite" : x ? "Going" : "Attend")
                    .accessibilityHint(x ? "Takes you off the going list" : "")
                    .accessibilityValue(going.isGoing && !x ? "Going" : "")
            }
            if shown == .leave && onInvite != nil && showsShare { yellowShare }
        }
        // The pill turns into Invite or the X over `RealLifeActions.flip`, both ways, a failed
        // Attend's turn back included.
        .animation(.easeInOut(duration: reduceMotion ? 0.15 : RealLifeActions.flip), value: going.isGoing)
        .animation(.easeInOut(duration: reduceMotion ? 0.15 : RealLifeActions.flip), value: checking)
        // The check holds, then Invite or the X comes up. Changed only after the sleep, so it never
        // cancels itself.
        .task(id: checking) {
            guard checking else { return }
            try? await Task.sleep(for: RealLifeActions.checkHold)
            checking = false
        }
        // Left, or a refused write turned back: plain Attend again.
        .onChange(of: going.isGoing) { _, isGoing in
            if !isGoing { checking = false }
        }
    }

    /// The yellow share and the X sit 8 pt apart.
    static let shareGap: CGFloat = 8

    /// It pops up as the X lands, on a spring that overshoots a little, and shrinks away as you leave.
    private var shareAnimation: Animation {
        reduceMotion ? .easeInOut(duration: 0.15) : .spring(response: 0.35, dampingFraction: 0.62)
    }

    private var yellowShare: some View {
        YellowShareButton { onInvite?() }
            .transition(.asymmetric(insertion: reduceMotion ? .opacity : .scale(scale: 0.4).combined(with: .opacity),
                                    removal: reduceMotion ? .opacity : .scale(scale: 0.6).combined(with: .opacity))
                .animation(shareAnimation))
    }

    private func face(_ pill: RSVPWords.Pill) -> some View {
        HStack(spacing: RSVPArea.glyphGap) {
            if pill == .canceled {
                Text("Canceled")
            } else if pill == .invite {
                RSVPArea.invite(size)
            } else if pill == .leave {
                // Apple's xmark at the calendar's size and weight.
                Image(systemName: "xmark")
                    .font(.glyph(size.calendar, weight: .semibold))
                    .accessibilityHidden(true)
            } else {
                // Apple's calendar, white, where Meetup's page draws one (Jesse, 2026-10-17). A tap
                // swaps in Apple's checked twin, its badge drawn in by Magic Replace (2026-10-19).
                Image(systemName: checking ? "calendar.badge.checkmark" : "calendar")
                    .font(.glyph(size.calendar, weight: .semibold))
                    .contentTransition(reduceMotion ? .opacity : .symbolEffect(.replace.magic(fallback: .downUp.byLayer)))
                    // A new size alone (the Event page's bar going up beside Back) snaps: animated, the replace
                    // drew two calendars for a few frames (inside-cards 46).
                    .transaction(value: size) { $0.animation = nil }
                    .accessibilityHidden(true)
                // A question on an Event page's bar (Jesse, BP app inside-cards 39: "make the \"attend?\" with a
                // question mark"); the poster and a game's page keep Attend.
                Text(white ? "Attend?" : "Attend")
            }
        }
        // Inter Tight, as every button word (Jesse, 2026-11-02; Apple's font from 2026-10-31 before).
        .font(.displaySemi(size.top))
    }

    /// Attend: Going, and the calendar's check shows before Invite comes up. A write the server
    /// refuses turns back and shakes the pill.
    private func attend() {
        checking = true
        toggleGoing()
        // The first Attend: the ask before Apple's (notifications 03).
        var day = Date.FormatStyle().weekday(.abbreviated).month(.abbreviated).day()
        day.timeZone = Town.gregorian.timeZone
        PushAsk.shared.reached(.going(event: item.title, day: DateHelpers.townDay(item.eventDate)?.formatted(day)))
    }

    /// Attend's tap, or the X's: off the going list in one tap, back to Attend.
    private func toggleGoing() {
        tappedAt = actions.failureCount(item.id)
        actions.toggleGoing(item)
    }
}
