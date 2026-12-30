//
//  MapEventCard.swift
//  Block Party — the card a bubble's tap raises on the map: Airbnb's map card, copied.
//
//  Jesse at the map-reset Check-in 1 (BP app references/map-reset, 2026-10-30): "only copy
//  their card", all four of its lines, nothing on top of the photo. Measured off Mobbin
//  (`references/map-reset/mobbin/airbnb-map-wit-0-airbnb.jpg`): 20 pt in from each side,
//  55 pt up from the bottom edge, a 352.7 × 198.6 photo (its shape kept at any width), the
//  card's 20 pt corners, two 32 pt white circles 12 pt in from the photo's top right and
//  12 pt apart, page dots 13 pt up, then four 16 pt lines 12 pt in: the title with "HAPPENING NOW"
//  where Airbnb puts its rating, the place, the time, and the going count bold where Airbnb
//  puts its price. Airbnb's heart is our heart, a like (taste.md: the heart means like).
//  A spot with several events today pages through them on the photo, as Airbnb pages a
//  listing's photos. Tap opens the Event page; drag it down, or tap the map, to close.
//
//  Directions (BP app inside-cards 19, Jesse's yes at ticket 06): a black pill on the last line, as
//  the mock Jesse pressed has it, opening Apple Maps to the Event's spot. Another day's time line
//  says its day.
//

import SwiftUI

struct MapEventCard: View {
    /// The bubble's events, in its order; never empty.
    let events: [FeedCardItem]
    @Binding var page: Int
    /// Apple Maps' directions to an Event's spot; nil, no pill.
    var directions: (FeedCardItem) -> URL? = { _ in nil }
    let onOpen: (FeedCardItem) -> Void
    let onClose: () -> Void

    @Environment(RealLifeActions.self) private var actions
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    /// Directions' tap goes up with the Town feed's views (feed-learns 02).
    @Environment(\.feedViews) private var taps

    /// The finger is down on the card itself. The system takes it back with the touch, so the card never stays sunk.
    @GestureState private var pressed: Bool?
    /// The heart and the X, and Directions, on the screen: a finger that lands there presses them, not the card.
    @State private var buttonsFrame = CGRect.null
    @State private var pillFrame = CGRect.null
    @State private var drag: CGFloat = 0
    @State private var scrolled: Int?
    @State private var heartTappedAt = 0
    /// VoiceOver lands on the card's words when it opens.
    @AccessibilityFocusState private var heard: Bool

    static let sideInset: CGFloat = 20
    static let bottomInset: CGFloat = 55
    private static let photoAspect: CGFloat = 352.7 / 198.6
    private static let circle: CGFloat = 32
    private static let circleInset: CGFloat = 12
    private static let circleGap: CGFloat = 12
    /// Directions, off the mock's CSS: 38 pt tall, 14 pt in at each end, Inter Tight SemiBold 14, white on ink.
    private static let pillHeight: CGFloat = 38
    private static let pillPad: CGFloat = 14
    private static let pillWord: CGFloat = 14
    private static let pillGap: CGFloat = 10

    private var item: FeedCardItem { events[min(max(page, 0), events.count - 1)] }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear
                .aspectRatio(Self.photoAspect, contentMode: .fit)
                .overlay { photos }
                .overlay(alignment: .bottom) { dots }
                .clipped()
            lines
        }
        .background(Hue.surface)
        .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .shadow(color: .black.opacity(0.16), radius: 16, x: 0, y: 6)
        // Outside the clips and the card's shadow, on the photo's top right still (it tops the card), so a like's
        // floating hearts rise over the map (BP app backlog 150).
        .overlay(alignment: .topTrailing) { buttons }
        .contentShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        // Squishes the moment a finger lands, and follows a drag down to close.
        .press(.squish, down: pressed == true)
        .offset(y: drag)
        .onTapGesture { onOpen(item) }
        .simultaneousGesture(touch)
        .onChange(of: scrolled) { _, new in if let new, new != page { page = new; Haptics.selection() } }
        .onChange(of: page) { _, new in if scrolled != new { scrolled = new } }
        .onAppear {
            scrolled = page
            heard = true
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: Photo

    private var photos: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(Array(events.enumerated()), id: \.element.id) { i, event in
                    photo(event)
                        .containerRelativeFrame(.horizontal)
                        .clipped()
                        .id(i)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollIndicators(.hidden)
        .scrollPosition(id: $scrolled)
        .scrollDisabled(events.count < 2)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func photo(_ event: FeedCardItem) -> some View {
        let source = event.photos().first
        // A flyer whole over its blur (BP app event-photos 18); heart and close sit on it as on any photo.
        PhotoOr(source?.url, loadingFill: Hue.fill, whole: event.whole ? 0 : nil) {
            if let logo = source?.logo {
                FeedCardPlaceLogo(logo: logo)
            } else {
                ZStack {
                    Hue.fill
                    Image(systemName: (event.category ?? .other).glyph)
                        .font(.glyph(30, weight: .medium))
                        .foregroundStyle(Hue.inkSecondary)
                }
            }
        }
    }

    private var buttons: some View {
        let hearted = actions.heart(item).isHearted
        let failures = actions.heartFailureCount(item.id)
        // The 44 pt targets touch, so the 32 pt circles sit 12 pt apart, as Airbnb's do.
        return HStack(spacing: Self.circleGap - (44 - Self.circle)) {
            Button {
                heartTappedAt = failures
                withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .spring(response: 0.3, dampingFraction: 0.5)) {
                    actions.toggleHeart(item)
                }
            } label: {
                circle {
                    // The Town card's pump. A heart per Event: paging to one you've liked shows it still,
                    // with no pump.
                    HeartPumpGlyph(hearted: hearted, size: 18, tint: Hue.ink.onLightCanvas)
                        .id(item.id)
                }
            }
            .buttonStyle(MenuPressStyle())
            .turnBackShake(failures: failures, shakes: !reduceMotion && heartTappedAt != failures)
            .accessibilityLabel("Like")
            .accessibilityValue(hearted ? "Liked" : "Not liked")
            .accessibilityAddTraits(hearted ? .isSelected : [])

            Button(action: onClose) {
                circle {
                    Image(systemName: "xmark")
                        .font(.glyph(13, weight: .bold))
                        .foregroundStyle(Hue.ink.onLightCanvas)
                }
            }
            .buttonStyle(MenuPressStyle())
            .accessibilityLabel("Close")
        }
        // The 32 pt circles sit 12 pt in; their 44 pt targets reach past them.
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { buttonsFrame = $0 }
        .padding(Self.circleInset - (44 - Self.circle) / 2)
    }

    /// A white 32 pt circle, touchable across 44 pt.
    private func circle<Glyph: View>(@ViewBuilder _ glyph: () -> Glyph) -> some View {
        glyph()
            .frame(width: Self.circle, height: Self.circle)
            // The shadow on the circle alone, so a liked heart's lines cross the photo clean.
            .background {
                Circle().fill(Color.white).shadow(color: .black.opacity(0.12), radius: 3, x: 0, y: 1)
            }
            .frame(width: 44, height: 44)
            .contentShape(Circle())
    }

    @ViewBuilder
    private var dots: some View {
        if events.count > 1 {
            HStack(spacing: 6) {
                ForEach(events.indices, id: \.self) { i in
                    Circle()
                        .fill(.white.opacity(i == page ? 1 : 0.6))
                        .frame(width: 6, height: 6)
                        .scaleEffect(i == page ? 1.15 : 1)
                }
            }
            .shadow(color: .black.opacity(0.25), radius: 2)
            .padding(.bottom, 10)
            .animation(.easeOut(duration: 0.2), value: page)
            .accessibilityHidden(true)
        }
    }

    // MARK: Words

    /// The four lines: the title across the card with Now at its right edge, where Airbnb puts its
    /// rating, then the rest, with Directions at the end of the last.
    private var lines: some View {
        VStack(alignment: .leading, spacing: 0) {
            titleRow
            HStack(alignment: .bottom, spacing: Self.pillGap) {
                words
                if let url = directions(item) {
                    Button {
                        Haptics.light()
                        taps?.tapped(item.id, .map)
                        openURL(url)
                    } label: {
                        Text("Directions")
                            .font(.displaySemi(Self.pillWord))
                            .foregroundStyle(.white)
                            .padding(.horizontal, Self.pillPad)
                            .frame(height: Self.pillHeight)
                            .background(Hue.ink.onLightCanvas, in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.press(.squish))
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { pillFrame = $0 }
                    .onDisappear { pillFrame = .null }
                    .accessibilityHint("Opens in Maps")
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 15)
    }

    private var live: Bool { item.isNow(at: TodayBubbleClock.now()) }
    private var place: String? { item.whereLine ?? (item.hostName.isEmpty ? nil : item.hostName) }

    /// VoiceOver hears it inside the words' element below.
    private var titleRow: some View {
        HStack(spacing: 8) {
            Text(item.title)
                .font(.sansSemibold(16))
                .foregroundStyle(Hue.ink)
                .lineLimit(1)
            Spacer(minLength: 0)
            if live {
                HappeningNow(item: item, onPicture: false)
                    .layoutPriority(1)
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : Motion.smooth, value: live)
        .accessibilityHidden(true)
    }

    private var words: some View {
        let going = actions.going(item).count
        let friends = RSVPWords.friendsLine(item.friendsGoing.map(\.name), bar: false)
        let spoken = [item.title, live ? FeedWhenLine.now.spoken : nil, place, Self.timeLine(item, now: TodayBubbleClock.now()),
                     friends ?? (going > 0 ? GoingMetric.count(going) : nil)].compactMap { $0 }
        return VStack(alignment: .leading, spacing: 0) {
            if let place {
                Text(place).lineLimit(1)
            }
            Text(Self.timeLine(item, now: TodayBubbleClock.now()))
            if let said = Self.friendWords(item.friendsGoing.map(\.name)) {
                HStack(spacing: 7) {
                    FriendFaces(friends: item.friendsGoing, ring: Hue.surface)
                        // Taller than the line by this much: a card keeps its height paging to "6 going".
                        .padding(.vertical, -2.5)
                    Text("\(Text(said.names).font(.sansBold(16)).foregroundStyle(Hue.ink))\(said.rest)")
                        .lineLimit(1)
                }
            } else if going > 0 {
                Text("\(Text("\(going)").font(.sansBold(16)).foregroundStyle(Hue.ink)) going")
            }
        }
        .font(.sans(16))
        .foregroundStyle(Hue.inkSecondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken.joined(separator: ", "))
        .accessibilityAddTraits(.isButton)
        // The event before its heart and close.
        .accessibilitySortPriority(1)
        .accessibilityFocused($heard)
        .accessibilityHint(events.count > 1 ? "Swipe up or down for the other events here" : "")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: page = min(page + 1, events.count - 1)
            case .decrement: page = max(page - 1, 0)
            @unknown default: break
            }
        }
    }

    /// The last line with friends Going, in the Event page's words (`RSVPWords.friendsLine`), split
    /// where the bold ends: "Sam and Sarah" + " are going", "Sarah" + " and 4 friends are going".
    static func friendWords(_ names: [String]) -> (names: String, rest: String)? {
        guard let line = RSVPWords.friendsLine(names, bar: false), let first = names.first else { return nil }
        let bold = names.count == 2 ? "\(first) and \(names[1])" : first
        return (bold, String(line.dropFirst(bold.count)))
    }

    /// "Tonight, 7 – 10 PM", "Today, 10 AM – 9 PM", "Tonight, 7 PM" with no end given,
    /// "Today, all day"; another day's by its day, "Sun, Nov 15, 7 PM", and one that began before
    /// today and is still on, "Until Dec 15", as its bubble's tag (inside-cards 19).
    static func timeLine(_ item: FeedCardItem, now: Date) -> String {
        guard let when = item.when else { return item.shareTime ?? "Today" }
        if let until = item.row(at: now, when: when).until { return until }
        let day = when.dayWord(now) ?? Town.format(when.start, "EEEMMMd")
        guard when.timed else { return "\(day), all day" }
        let start = Town.clock(when.start)
        guard let endAt = item.endAt, endAt > when.start else { return "\(day), \(start)" }
        let end = Town.clock(endAt)
        for meridiem in [" AM", " PM"] where start.hasSuffix(meridiem) && end.hasSuffix(meridiem) {
            return "\(day), \(start.dropLast(meridiem.count)) – \(end)"
        }
        return "\(day), \(start) – \(end)"
    }

    // MARK: Touch

    /// Down: squish. A drag that goes down follows the finger (resisting upward) and, far
    /// or fast enough, closes the card; anything less springs back.
    private var touch: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($pressed) { v, down, _ in
                let start = v.startLocation
                down = down ?? !(buttonsFrame.contains(start) || pillFrame.contains(start))
                // Paging its photos: the card lets go.
                if abs(v.translation.width) > max(10, abs(v.translation.height)) { down = false }
            }
            .onChanged { v in
                let dy = v.translation.height
                guard abs(dy) > abs(v.translation.width) else { return }
                drag = dy > 0 ? dy : -TodayBubbleRules.rubber(-dy)
            }
            .onEnded { v in
                let flung = v.predictedEndTranslation.height > 180
                // Closing leaves it where the finger let go, to slide on down from there.
                if drag > 90 || (drag > 20 && flung) { return onClose() }
                withAnimation(.interpolatingSpring(stiffness: 300, damping: 26)) { drag = 0 }
            }
    }
}
