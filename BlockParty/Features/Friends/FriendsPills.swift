//
//  FriendsPills.swift
//  Block Party — the Friends tab's three pills (BP app friends 11): Chats, the
//  Friends page and Going chats, in Clubhouse's cream cards with a heap of faces (Reference
//  `references/group-inside/clubhouse-home.png`; mock frames 1 to 3 and 6 to 10, `mock.html`, `mock2.html`, Jesse's
//  yes 2026-12-11). Chats is every chat, unread first; Going chats one card for each Event you're Going to; the Friends
//  page's own cards (Friends are going, with Message) are here too. An empty pill shows one line and one button.
//

import SwiftUI

/// Sizes from the mock Jesse said yes to, drawn at 1 CSS px = 1 pt (`references/group-inside/mock.css`, `mock2.css`).
nonisolated enum FriendsCardMetric {
    // The pills (`.chips`, `.chip`).
    static let pill: CGFloat = 38
    static let pillSide: CGFloat = 16
    static let pillGap: CGFloat = 8
    static let pillRing: CGFloat = 1.5
    static let pillsTop: CGFloat = 10
    /// Under the tab's top row: its picture tabs stay where Joetown's 60 pt logo had them (you-tab 20).
    static let topFoot: CGFloat = 2
    static let pillsLead: CGFloat = 14
    static let pillsTrail: CGFloat = 12
    static let pillsBottom: CGFloat = 12
    // The picture tabs (friends 16), off Meetup's at 1179 px = 393 pt: 13 pt words, a 2 pt line, a 1 pt rule.
    static let tabGap: CGFloat = 19
    /// The row shares the width among at most this many tabs; more scroll sideways (the mock's 402 / 5, friends 18).
    static let tabsShared = 5
    /// A starred program's school logo in its tab (the mock's 29 pt, round 5).
    static let tabLogo: CGFloat = 29
    /// Find Groups! under the tabs (the mock's `.find`: 10 pt over and under, 16 pt in).
    static let findSide: CGFloat = 16
    static let findY: CGFloat = 10
    static let tabsTop: CGFloat = 12
    /// Starred's star; the other tabs' pictures are mock E's 26 x 22 pt (friends 20).
    static let tabPicture: CGFloat = 20
    static let tabPictureSize = CGSize(width: 26, height: 22)
    static let tabPictureBox: CGFloat = 24
    static let tabPictureGap: CGFloat = 9
    static let tabBottom: CGFloat = 12
    static let tabLine: CGFloat = 2
    static let tabRule: CGFloat = 1
    // The cards (`.list`, `.card`, `.lab`, `.t`, `.s`).
    static let listSide: CGFloat = 10
    static let corner: CGFloat = 28
    static let cardY: CGFloat = 16
    static let cardLead: CGFloat = 18
    static let cardTrail: CGFloat = 12
    static let cardGap: CGFloat = 10
    static let cardMin: CGFloat = 132
    static let readRing: CGFloat = 1
    static let textTrail: CGFloat = 6
    static let label: CGFloat = 22
    static let labelGap: CGFloat = 8
    static let labelBottom: CGFloat = 6
    static let labelPicture: CGFloat = 22
    static let dot: CGFloat = 9
    /// Chats' pill dot, a size under the card's so it sits with 16 pt words (picked, friends 11 Check-in 2).
    static let pillDot: CGFloat = 7
    static let pillDotGap: CGFloat = 6
    static let whenTop: CGFloat = 4
    static let skeletons = 3
    // The heap of faces (`.cl`, `.more`): each face's side and where it sits in the 132 by 112 box.
    static let crowd = CGSize(width: 132, height: 112)
    static let crowdRing: CGFloat = 3
    static let crowdSpots: [(side: CGFloat, x: CGFloat, y: CGFloat)] =
        [(64, 30, 26), (46, 0, 4), (46, 78, 0), (44, 4, 64), (44, 84, 54)]
    static let more: CGFloat = 52
    static let moreX: CGFloat = 80
    static let moreY: CGFloat = 58
    /// A chat with one friend: one big face (`.cl.one`).
    static let oneFace: CGFloat = 72
    static let oneX: CGFloat = 30
    static let oneY: CGFloat = 18
    /// An Event's photo in that place, whole in its own shape (BP app event-photos 39, `references/whole-photos/`): as
    /// big as fits this room, 16 pt from the card's right edge as from its top.
    static let picture = CGSize(width: 124, height: 112)
    static let pictureTrail: CGFloat = 4
    static func picture(aspect: CGFloat) -> CGSize {
        aspect > picture.width / picture.height
            ? CGSize(width: picture.width, height: picture.width / aspect)
            : CGSize(width: picture.height * aspect, height: picture.height)
    }
    /// The friends Going, small beside the last word of a card whose picture leads (event-photos 43), and from the title
    /// when nobody has written yet.
    static let facesGap: CGFloat = 8
    /// Under the tabs, before the first card of Chats and Going chats, as on Groups.
    static let listTop: CGFloat = 16
    // Message on a Friends are going card (`.msg`), and how many of those cards show (picked).
    static let message: CGFloat = 32
    static let messageSide: CGFloat = 14
    static let messageTop: CGFloat = 10
    static let goingShown = 5
    // + New chat (`.fab`): its bottom 100 pt over the screen's.
    static let fab: CGFloat = 54
    static let fabSide: CGFloat = 26
    static let fabGap: CGFloat = 10
    static let fabBottom: CGFloat = 100
    static let fabPlus: CGFloat = 26
    // Create group (friends 16), off Fable's Create club at 1179 px = 393 pt: 40 pt tall, 24 pt in from the right,
    // its foot 18 pt over the tab bar's top: 99 pt over the screen's bottom, the tab bar's top 81 pt on iOS 27 (friends 19).
    static let createPill: CGFloat = 40
    static let createSide: CGFloat = 24
    static let createBottom: CGFloat = 99
    static let createGap: CGFloat = 7
    static let createInner: CGFloat = 16
    // A friend's row (`.fr-row`, `.mbtn`) and the friend requests row (`.req`).
    static let friendFace: CGFloat = 52
    static let friendGap: CGFloat = 12
    static let friendPad: CGFloat = 8
    static let friendButton: CGFloat = 34
    static let friendButtonSide: CGFloat = 16
    static let friendButtonCorner: CGFloat = 10
    static let requestFace: CGFloat = 36
    static let requestOverlap: CGFloat = 14
    static let requestRing: CGFloat = 2
    static let requestGap: CGFloat = 10
    static let requestTop: CGFloat = 8
    static let requestBottom: CGFloat = 12
}

/// The tab's picture tabs, in the GLOSSARY's words (BP app friends 16): the four, Going chats while you're Going
/// (friends 30), then the programs you starred (friends 18): one tab each up to three, else one Starred.
enum FriendsPill: Hashable, Identifiable {
    /// `community`: the Town's Community stories (friends 23), first in the row since friends 30.
    case chats, friends, groups, community, going
    /// A starred program's own tab, by its activity id.
    case program(String)
    case starred
    var id: Self { self }

    /// Up to this many starred programs get a tab each; more share one Starred tab (Jesse, 2026-12-15).
    static let ownTabs = 3

    /// The row: Community, where the tab opens (BP app friends 30), Chats, Friends, Groups, then Going chats while
    /// you're Going to an Event that isn't over (`going`), then the starred programs, in the order starred.
    static func tabs(starred: [String], going: Bool) -> [FriendsPill] {
        [.community, .chats, .friends, .groups] + (going ? [.going] : [])
            + (starred.count > ownTabs ? [.starred] : starred.map(FriendsPill.program))
    }

    /// The tab on screen before a visit's turn to Friends: the one tapped while the row still has it, else Community
    /// (friends 30). A program unstarred since its tab was tapped: Groups, where the rest of what you belong to is.
    static func resting(tapped: FriendsPill?, tabs: [FriendsPill]) -> FriendsPill {
        guard let tapped, tapped != .going || tabs.contains(.going) else { return .community }
        return tabs.contains(tapped) ? tapped : .groups
    }

    /// The word under the picture; a program's is its name, which the row is given.
    var word: String {
        switch self {
        case .chats: "Chats"
        case .friends: "Friends"
        case .groups: "Groups"
        case .community: "Community"
        case .going: "Going chats"
        case .starred: "Starred"
        case .program: ""
        }
    }

    /// Mock E's coloured picture over the word, the same on every tab (Jesse picked A, friends 20). In dark mode only
    /// what is drawn on the page goes light (Friends' outlined person, Community's outline and glow marks); lines
    /// inside a colour stay ink. Starred keeps Apple's
    /// star, mock E drew none; a program tab shows its school's logo.
    var picture: ImageResource? {
        switch self {
        case .chats: .tabChats
        case .friends: .tabFriends
        case .groups: .tabGroups
        // C2, the clay heart with a hand-drawn house (Jesse, 2026-12-20, BP app references/community-tab/heart-home.html).
        case .community: .tabCommunity
        case .going: .tabGoing
        case .starred, .program: nil
        }
    }
}

/// Meetup's picture tabs under the Friends top (`references/friends-tab-redesign/refs/jesse-meetup-groups.png`,
/// measured at 1179 px = 393 pt): a picture over each word, the one you're on bold with a 2 pt ink line under it that
/// slides to the next, a hairline across the screen under them all. The tabs share the screen's width evenly; when
/// they don't fit the row scrolls sideways, each at least a fifth of it, and the one you tap scrolls into view (friends
/// 18, `references/groups-tab-search/mock.html`).
struct FriendsPills: View {
    @Binding var shown: FriendsPill
    /// A chat waits unread: Chats carries the blue dot while another tab is shown (Jesse, friends 11 Check-in 2).
    var chatsUnread = false
    var tabs: [FriendsPill] = FriendsPill.tabs(starred: [], going: false)
    /// A starred program's tab: its name and its school's logo, bare.
    var program: (String) -> StarredProgram? = { _ in nil }
    @State private var width: CGFloat = 0
    @Namespace private var line
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// A program's tab shows once its name is read.
    private var shownTabs: [FriendsPill] {
        tabs.filter { if case .program(let id) = $0 { program(id) != nil } else { true } }
    }

    var body: some View {
        let tabs = shownTabs
        // The mock's share: the width over the tabs, a fifth at least, so a sixth tab sends the row sideways.
        // Whole points down, so four equal shares never add up past the width and tip the row into scrolling.
        let share = (width / CGFloat(min(max(tabs.count, 1), FriendsCardMetric.tabsShared))).rounded(.down)
        // Sharing the width, each word sits in the middle of its share with nothing more around it, as the mock draws
        // five (friends 23: "Going chats" keeps about 6 pt of its 80); scrolling, Meetup's gap keeps the words apart.
        ViewThatFits(in: .horizontal) {
            row(tabs, share: share, gap: 0)
            ScrollViewReader { reader in
                ScrollView(.horizontal, showsIndicators: false) {
                    row(tabs, share: share, gap: FriendsCardMetric.tabGap)
                }
                .onChange(of: shown, initial: true) { _, tab in
                    withAnimation(reduceMotion ? nil : Motion.snappy) { reader.scrollTo(tab) }
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .padding(.top, FriendsCardMetric.tabsTop)
        .overlay(alignment: .bottom) { Hue.hairline.frame(height: FriendsCardMetric.tabRule) }
        .animation(reduceMotion ? nil : Motion.smooth, value: tabs)
    }

    private func row(_ tabs: [FriendsPill], share: CGFloat, gap: CGFloat) -> some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(tabs) { tab in
                button(tab, gap: gap)
                    .frame(minWidth: share, maxWidth: .infinity)
                    .id(tab)
            }
        }
    }

    private func button(_ pill: FriendsPill, gap: CGFloat) -> some View {
        let m = FriendsCardMetric.self
        let on = pill == shown
        let dot = pill == .chats && chatsUnread && !on
        let starred: StarredProgram? = if case .program(let id) = pill { program(id) } else { nil }
        return Button {
            guard !on else { return }
            Haptics.selection()
            withAnimation(reduceMotion ? nil : Motion.snappy) { shown = pill }
        } label: {
            VStack(spacing: m.tabPictureGap) {
                if let starred {
                    // Its school's logo bare, a little bigger than the pictures (Jesse: "Make the logos like 20% larger").
                    LogoDisc(logo: starred.logo, initial: starred.initial, logoSide: m.tabLogo, letter: .sansBold(15),
                             disc: false)
                        .frame(width: m.tabLogo, height: m.tabLogo)
                } else {
                    picture(pill, on: on)
                        .frame(height: m.tabPictureBox)
                        .overlay(alignment: .topTrailing) {
                            if dot {
                                Circle().fill(Hue.chatDot).frame(width: m.pillDot, height: m.pillDot)
                                    .offset(x: m.pillDot / 2)
                            }
                        }
                }
                // Always as wide as its bold self, so picking a tab never changes the row's width: five words that
                // just fit at 402 pt would otherwise tip into the scrolling row on a tap (friends 23 review).
                Text(starred?.name ?? pill.word)
                    .appleFont(13, weight: .bold)
                    .lineLimit(1)
                    .fixedSize()
                    .hidden()
                    .overlay {
                        Text(starred?.name ?? pill.word)
                            .appleFont(13, weight: on ? .bold : .medium)
                            .lineLimit(1)
                            .fixedSize()
                    }
            }
            .foregroundStyle(on ? Hue.ink : Hue.inkSecondary)
            .padding(.bottom, m.tabBottom)
            .overlay(alignment: .bottom) {
                if on {
                    Capsule().fill(Hue.ink).frame(height: m.tabLine)
                        .matchedGeometryEffect(id: "line", in: line)
                }
            }
            .padding(.horizontal, gap / 2)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.dim))
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityValue(dot ? Text("Unread") : Text(""))
    }

    /// Mock E's coloured picture in its own colours, whichever tab you're on; Starred's star fills on its tab.
    @ViewBuilder private func picture(_ pill: FriendsPill, on: Bool) -> some View {
        let m = FriendsCardMetric.self
        if let picture = pill.picture {
            Image(picture)
                .renderingMode(.original)
                .resizable()
                .frame(width: m.tabPictureSize.width, height: m.tabPictureSize.height)
                .accessibilityHidden(true)
        } else {
            Image(systemName: on ? "star.fill" : "star")
                .font(.glyph(m.tabPicture))
                .accessibilityHidden(true)
        }
    }
}

// MARK: - The card

/// One cream card: the label line (a small picture, words, the blue dot when unread), what goes under it, and a heap
/// of faces at the right. Read, it is white with a thin line.
struct FriendsCard<Label: View, Content: View, Crowd: View>: View {
    var unread = true
    /// The blue dot; a Friends are going card is cream with no dot.
    var dot: Bool?
    @ViewBuilder var label: Label
    @ViewBuilder var content: Content
    @ViewBuilder var crowd: Crowd

    var body: some View {
        let m = FriendsCardMetric.self
        let shape = RoundedRectangle(cornerRadius: m.corner, style: .continuous)
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: m.labelGap) {
                    label
                    if dot ?? unread {
                        Circle().fill(Hue.chatDot).frame(width: m.dot, height: m.dot)
                            .accessibilityHidden(true)
                    }
                }
                .appleFont(14)
                .foregroundStyle(Hue.cardLabel)
                .lineLimit(1)
                .frame(height: m.label)
                .padding(.bottom, m.labelBottom)
                content
            }
            .padding(.trailing, m.textTrail)
            .frame(maxWidth: .infinity, alignment: .leading)
            crowd
        }
        .padding(.vertical, m.cardY)
        .padding(.leading, m.cardLead)
        .padding(.trailing, m.cardTrail)
        .frame(minHeight: m.cardMin, alignment: .top)
        .background(unread ? Hue.onboardingCream : Hue.paper, in: shape)
        .overlay { if !unread { shape.strokeBorder(Hue.onboardingCreamRing, lineWidth: m.readRing) } }
        .contentShape(shape)
    }
}

/// A card's words under its label line.
enum FriendsCardText {
    /// The card's title: heavy while unread (`.t`).
    static func title(_ text: String, unread: Bool) -> some View {
        Text(text)
            .appleFont(19, weight: unread ? .heavy : .semibold)
            .foregroundStyle(Hue.ink)
            .lineLimit(2)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The grey line under a title: a time or a day (`.s`).
    static func when(_ text: String) -> some View {
        Text(text)
            .appleFont(14)
            .foregroundStyle(Hue.cardWhen)
            .lineLimit(1)
            .padding(.top, FriendsCardMetric.whenTop)
    }
}

/// Clubhouse's heap of faces: up to five, the first big in the middle, each in a ring of the card's colour, and a +N
/// blob for the rest.
struct FaceCrowd: View {
    let faces: [URL?]
    var more = 0
    let ring: Color

    var body: some View {
        let m = FriendsCardMetric.self
        ZStack(alignment: .topLeading) {
            ForEach(Array(faces.prefix(m.crowdSpots.count).enumerated()), id: \.offset) { index, url in
                let spot = m.crowdSpots[index]
                Avatar(url, size: spot.side)
                    .overlay(FaceShape().strokeBorder(ring, lineWidth: m.crowdRing))
                    .offset(x: spot.x, y: spot.y)
            }
            if more > 0 {
                Text("+\(more)")
                    .appleFont(15, weight: .bold)
                    .foregroundStyle(Hue.crowdMoreWords)
                    .frame(width: m.more, height: m.more)
                    .background(Circle().fill(Hue.crowdMore))
                    .overlay(Circle().strokeBorder(ring, lineWidth: m.crowdRing))
                    .offset(x: m.moreX, y: m.moreY)
            }
        }
        .frame(width: m.crowd.width, height: m.crowd.height, alignment: .topLeading)
        .accessibilityHidden(true)
    }
}

/// One big picture in the heap's place: a friend's face, or a Group's or an Event's square.
struct OneFace<Face: View>: View {
    @ViewBuilder var face: Face

    var body: some View {
        let m = FriendsCardMetric.self
        face
            .offset(x: m.oneX, y: m.oneY)
            .frame(width: m.crowd.width, height: m.crowd.height, alignment: .topLeading)
            .accessibilityHidden(true)
    }
}

/// An Event's photo in the heap's place, whole in its own shape (Jesse, 2026-12-31, BP app event-photos 39).
struct OnePicture: View {
    let card: FeedCardItem
    /// A neighbour's own photo comes with no shape: a square until it lands, then the one it decoded to.
    @State private var decoded: CGFloat?

    var body: some View {
        let m = FriendsCardMetric.self
        let size = m.picture(aspect: decoded ?? CGFloat(card.image.ownAspect))
        PhotoOr(card.coverOnly ? nil : card.image.url) { url, failed in
            FeedCardURLPhoto(url: url, onReady: { decoded = decoded ?? FeedCardImageLoader.shared.shape(of: url) },
                             onFailure: failed, loadingFill: Hue.chatFill, whole: 0)
                .frame(width: size.width, height: size.height)
                .clipShape(RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
                .frame(height: m.picture.height)
                .padding(.trailing, m.pictureTrail)
        } fallback: {
            OneFace { ChatEventFace(card: card, size: m.oneFace) }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Chats

/// What a card says of a chat: its words and its faces, worked out once so both pills and VoiceOver read the same.
enum FriendsChatWords {
    /// An Event's day and time as the cards say it, the list form (`EventWhen.listLine`): "Tonight · 7 PM",
    /// "Tomorrow · 7 PM", "Sat · 7 PM", a week or more away "Dec 20", "Now" while it's on.
    static func when(_ event: DailyEvent, now: Date) -> String {
        let row = event.row(now)
        if case .on = row { return FeedWhenLine.now.text }
        // Within the hour, "In 20 min" says it whole; past midnight its day says it, "Tomorrow · 12:15 AM".
        if case .soon(let soon) = row, Town.days(from: now, to: event.starts) <= 0 { return soon.text }
        return event.ownWhen.listLine(now, far: .dateAlone)
    }

    /// An Event's going faces, friends first, each once, and how many more are going than the heap shows.
    static func goingFaces(_ card: FeedCardItem) -> (faces: [URL?], more: Int) {
        var seen = Set<URL>()
        let faces = (card.friendsGoing.compactMap(\.photo) + card.goingAvatars).filter { seen.insert($0).inserted }
        let shown = Array(faces.prefix(FriendsCardMetric.crowdSpots.count))
        return (shown, max(max(card.goingCount, faces.count) - shown.count, 0))
    }

    /// The Event's picture is the card's big one, not the heap of faces: on Going chats whoever is Going (Jesse,
    /// 2027-01-01, BP app event-photos 43), in Chats while there is no face to show. Its place's cover is no picture of
    /// the Event (`FeedCardItem.coverOnly`), so faces still come before it.
    static func pictureLeads(_ card: FeedCardItem, going: Bool) -> Bool {
        (going && card.image.url != nil && !card.coverOnly) || goingFaces(card).faces.isEmpty
    }

    /// The friends Going who sit small beside a Going chats card's words: those with a photo, as in the heap, while the
    /// picture leads.
    static func smallFaces(_ card: FeedCardItem) -> [FeedFriend] {
        pictureLeads(card, going: true) ? card.friendsGoing.filter { $0.photo != nil } : []
    }
}

/// A chat as a card. In Chats: its name over the last word, and when. In Going chats: the Event's day and place over
/// its title, the last word under it. A Going chat nobody has written in yet (`chat` nil) opens it all the same.
struct ChatCard: View {
    let card: FeedCardItem?
    let chat: Chat?
    /// Going chats' look: the Event leads.
    var going = false
    var isHost = false
    var now = Date()
    @Environment(GroupsModel.self) private var townGroups: GroupsModel?
    @Environment(\.dynamicTypeSize) private var typeSize

    private var unread: Bool { chat?.unread ?? false }

    var body: some View {
        NavigationLink(value: route) {
            FriendsCard(unread: unread) {
                labelPicture
                Text(labelWords)
            } content: {
                if going, let card {
                    FriendsCardText.title(card.title, unread: unread)
                    let friends = FriendsChatWords.smallFaces(card)
                    if chat != nil || !friends.isEmpty {
                        facesRow {
                            if !friends.isEmpty { FriendFaces(friends: friends, ring: ring) }
                            if let chat {
                                Text(ChatWords.preview(chat))
                                    .appleFont(15)
                                    .foregroundStyle(Hue.cardLabel)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                        }
                        .padding(.top, chat == nil ? FriendsCardMetric.facesGap : FriendsCardMetric.whenTop)
                    }
                } else if let chat {
                    FriendsCardText.title(ChatWords.preview(chat), unread: unread)
                    FriendsCardText.when(DateHelpers.ago(chat.lastDate, now: now))
                }
            } crowd: {
                crowd
            }
        }
        .buttonStyle(.press(.squish))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(.isButton)
    }

    /// The small faces beside the last word, so the card keeps its height; over it at the largest text sizes, where the
    /// words need the whole width.
    private var facesRow: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: FriendsCardMetric.facesGap))
                                     : AnyLayout(HStackLayout(spacing: FriendsCardMetric.facesGap))
    }

    private var route: ChatRoute {
        if let chat { return .chat(chat) }
        if let card { return .going(card, isHost: isHost) }
        return .messages
    }

    private var ring: Color { unread ? Hue.onboardingCream : Hue.paper }

    @ViewBuilder private var labelPicture: some View {
        let side = FriendsCardMetric.labelPicture
        if let card {
            // On Going chats not a second time beside its big one: the place gets the room (event-photos 39).
            if !going || !FriendsChatWords.pictureLeads(card, going: going) { ChatEventFace(card: card, size: side) }
        } else if let club = chat?.clubId {
            ChatGroupFace(group: townGroups?.group(club), name: chat?.name, size: side)
        }
    }

    private var labelWords: String {
        guard going, let card else { return chat?.title ?? card?.title ?? "" }
        let place = card.location ?? card.hostName
        let when = YouCalendar.event(from: card).map { FriendsChatWords.when($0, now: now) }
        return [when, place.isEmpty ? nil : place].compactMap { $0 }.joined(separator: " · ")
    }

    @ViewBuilder private var crowd: some View {
        let m = FriendsCardMetric.self
        if let card {
            if FriendsChatWords.pictureLeads(card, going: going) {
                OnePicture(card: card).id(card.image.url)
            } else {
                let heap = FriendsChatWords.goingFaces(card)
                FaceCrowd(faces: heap.faces, more: heap.more, ring: ring)
            }
        } else if let chat, let club = chat.clubId {
            OneFace { ChatGroupFace(group: townGroups?.group(club), name: chat.name, size: m.oneFace) }
        } else if let chat, chat.kind == .direct || chat.others.count < 2 {
            OneFace {
                Avatar(avatarUrl: chat.others.first?.avatarUrl, size: m.oneFace)
                    .overlay(FaceShape().strokeBorder(ring, lineWidth: m.crowdRing))
            }
        } else if let chat {
            let faces = chat.others.map { $0.avatarUrl.flatMap(URL.init(string:)) }
            FaceCrowd(faces: faces, more: max(faces.count - m.crowdSpots.count, 0), ring: ring)
        }
    }

    private var spoken: String {
        let tag: String? = switch chat?.kind {
        case .going?: "Going chat"
        case .club?: "Group"
        default: card == nil ? nil : "Going chat"
        }
        let said = chat.map { ChatWords.preview($0) }
        let when = chat.map { ChatWords.agoSpoken($0.lastDate) }
        // The faces say who is Going to the eye alone.
        let friends = going ? RSVPWords.friendsLine(card?.friendsGoing.map(\.name) ?? [], bar: false) : nil
        return [going ? card?.title : nil, labelWords, tag, unread ? "Unread" : nil, friends, said, when]
            .compactMap { $0 }.joined(separator: ", ")
    }
}

/// Chats: every chat you're in, unread on top, then newest; message requests behind one line; + New chat floats over
/// the list (`FriendsNewChatPill`).
struct ChatsList: View {
    @Environment(ChatBook.self) private var chats

    var body: some View {
        let m = FriendsCardMetric.self
        VStack(spacing: m.cardGap) {
            if !chats.requests.isEmpty {
                RequestsLine(people: chats.requests.flatMap(\.others),
                             words: chats.requests.count == 1 ? "1 message request" : "\(chats.requests.count) message requests",
                             route: ChatRoute.requests)
            }
            if chats.chats == nil {
                if chats.failed {
                    PageNote.failed { await chats.refresh() }
                        .fillsPage()
                } else {
                    VStack(spacing: m.cardGap) {
                        ForEach(0..<m.skeletons, id: \.self) { _ in
                            SkeletonBlock(cornerRadius: m.corner).frame(height: m.cardMin)
                        }
                    }
                    .padding(.top, chats.requests.isEmpty ? m.listTop : 0)
                    .shimmering()
                    .accessibilityHidden(true)
                }
            } else if chats.messages.isEmpty {
                PageNote(title: "Your chats show here").fillsPage()
            } else {
                TimelineView(.everyMinute) { context in
                    VStack(spacing: m.cardGap) {
                        ForEach(Self.ordered(chats.messages)) { chat in
                            ChatCard(card: chat.card, chat: chat, now: context.date)
                        }
                    }
                    .padding(.top, chats.requests.isEmpty ? m.listTop : 0)
                }
            }
        }
        .padding(.horizontal, m.listSide)
    }

    /// Unread first, then newest.
    static func ordered(_ chats: [Chat]) -> [Chat] {
        chats.enumerated().sorted { a, b in
            a.element.unread != b.element.unread ? a.element.unread : a.element.lastDate != b.element.lastDate
                ? a.element.lastDate > b.element.lastDate : a.offset < b.offset
        }.map(\.element)
    }
}

/// + New chat, Clubhouse's floating pill in Meetup's charcoal: today's New message sheet, retitled (mock frame 6).
struct FriendsNewChatPill: View {
    /// Groups' Create group takes the same pill at Fable's size (friends 16).
    var words = "New chat"
    var height = FriendsCardMetric.fab
    let action: () -> Void

    var body: some View {
        let m = FriendsCardMetric.self
        let small = height < m.fab
        Button(action: action) {
            HStack(spacing: small ? m.createGap : m.fabGap) {
                Image(systemName: "plus").font(.glyph(small ? 17 : 20, weight: .semibold))
                Text(words).font(.displaySemi(small ? 16 : 18))
            }
        }
        .buttonStyle(MeetupPillStyle(height: height, minWidth: 0, sidePadding: small ? m.createInner : m.fabSide))
        .dimsOverPicture(in: Capsule())
        .accessibilityLabel(words)
    }
}

// MARK: - Going chats

/// One Going chats card: an Event you're Going to, with its chat once anyone has written.
struct GoingChatEntry: Identifiable, Equatable {
    let card: FeedCardItem
    let chat: Chat?
    let starts: Date?
    var isHost = false
    var id: String { card.id }
    var unread: Bool { chat?.unread ?? false }

    /// Your listed Going chats, then each Event you're Going to with none yet that the server says you may open
    /// (`open`, its id to whether you host it): unread first, then soonest, then by title.
    static func entries(listed: [Chat], going: [DailyEvent], open: [String: Bool]) -> [GoingChatEntry] {
        var entries = listed.compactMap { chat -> GoingChatEntry? in
            guard chat.kind == .going, let card = chat.card else { return nil }
            return GoingChatEntry(card: card, chat: chat, starts: YouCalendar.event(from: card)?.starts,
                                  isHost: chat.isHost == true)
        }
        let have = Set(entries.map(\.id))
        entries += going.compactMap { event in
            guard !have.contains(event.id), let host = open[event.id] else { return nil }
            return GoingChatEntry(card: event.item, chat: nil, starts: event.starts, isHost: host)
        }
        return entries.sorted { a, b in
            if a.unread != b.unread { return a.unread }
            switch (a.starts, b.starts) {
            case let (x?, y?) where x != y: return x < y
            case (_?, nil): return true
            case (nil, _?): return false
            default: return a.card.title < b.card.title
            }
        }
    }
}

/// Going chats: one card for each Event you're Going to, unread first. An Event whose chat nobody has written in yet
/// shows once the server says it's yours to open (under 18 it never is).
struct GoingChatsList: View {
    /// Your Going still to come (`GoingSection.events`); nil while it's read.
    let going: [DailyEvent]?
    /// Your Going's read failed with nothing kept (break-it 20), and how to read it again.
    var failed = false
    var retry: () async -> Void = {}
    /// Find Events opens the Event calendar on today.
    let findEvents: () -> Void
    @Environment(ChatBook.self) private var chats
    /// The Events with no chat on your list that the server opened to you, by id, to whether you host them.
    @State private var open: [String: Bool] = [:]

    private var unlisted: [String] {
        (going ?? []).map(\.id).filter { chats.chat(forEvent: $0) == nil }
    }

    var body: some View {
        let m = FriendsCardMetric.self
        let entries = GoingChatEntry.entries(listed: chats.messages, going: going ?? [], open: open)
        VStack(spacing: m.cardGap) {
            if entries.isEmpty, going == nil, failed {
                PageNote.failed(retry: retry)
                    .fillsPage()
            } else if entries.isEmpty, going == nil || (chats.chats == nil && !chats.failed) {
                VStack(spacing: m.cardGap) {
                    ForEach(0..<m.skeletons, id: \.self) { _ in
                        SkeletonBlock(cornerRadius: m.corner).frame(height: m.cardMin)
                    }
                }
                .padding(.top, m.listTop)
                .shimmering()
            } else if entries.isEmpty {
                PageNote(title: "Going to an Event opens its chat here", button: "Find Events") { findEvents() }
                    .fillsPage()
            } else {
                TimelineView(.everyMinute) { context in
                    VStack(spacing: m.cardGap) {
                        ForEach(entries) { entry in
                            ChatCard(card: entry.card, chat: entry.chat, going: true, isHost: entry.isHost, now: context.date)
                        }
                    }
                    .padding(.top, m.listTop)
                }
            }
        }
        .padding(.horizontal, m.listSide)
        .animation(Motion.smooth, value: entries.map(\.id))
        // Ask once for each Event with no chat yet: the same read its page's Going chat row makes.
        .task(id: unlisted) {
            for id in unlisted where open[id] == nil {
                #if DEBUG
                if LaunchFlags.has(.goingChat) { open[id] = false; continue }
                #endif
                guard let access = try? await chats.api.goingAccess(id), !Task.isCancelled else { continue }
                if access.state == .open { open[id] = access.isHost }
            }
        }
    }
}

// MARK: - The Friends page's cards

/// Which of your friends a card's friends Going are: by their photo, else by a first name only one friend has. The
/// card names at most three, by first name, so a friend with neither stays off Message.
enum FriendsGoingMatch {
    static func friends(_ going: [FeedFriend], in friends: [Neighbor]) -> [Neighbor] {
        var seen = Set<String>()
        return going.compactMap { friend -> Neighbor? in
            if let photo = friend.photo?.absoluteString, let hit = friends.first(where: { $0.avatarUrl == photo }) {
                return hit
            }
            let named = friends.filter { $0.firstName == friend.name }
            return named.count == 1 ? named[0] : nil
        }
        .filter { seen.insert($0.id).inserted }
    }
}

/// Friends are going, as a card: the place, the Event, its day, Message to the friends going, and their faces. The
/// card opens the Event; Message opens one chat with them, the one you already have if it exists.
struct FriendsGoingCard: View {
    let event: DailyEvent
    let now: Date
    @Environment(FriendsBook.self) private var book
    @Environment(ChatBook.self) private var chats
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var starting = false
    @State private var failures = 0
    /// The card's own button is down: the card sinks with Message on it.
    @State private var pressed = false

    var body: some View {
        let m = FriendsCardMetric.self
        let people = FriendsGoingMatch.friends(event.item.friendsGoing, in: book.friends)
        let place = event.item.location ?? event.item.hostName
        NavigationLink(value: event.item) {
            FriendsCard(dot: false) {
                ChatEventFace(card: event.item, size: m.labelPicture)
                Text(place)
            } content: {
                FriendsCardText.title(event.item.title, unread: true)
                FriendsCardText.when(FriendsChatWords.when(event, now: now))
                // Where Message sits, laid over the link below so its tap is its own.
                if !people.isEmpty { Color.clear.frame(height: m.message).padding(.top, m.messageTop) }
            } crowd: {
                FaceCrowd(faces: event.item.friendsGoing.map(\.photo), ring: Hue.onboardingCream)
            }
        }
        .buttonStyle(PressReport(down: $pressed))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([place, event.item.title, FriendsChatWords.when(event, now: now),
                             RSVPWords.friendsLine(event.item.friendsGoing.map(\.name), bar: false)]
            .compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(.isButton)
        .overlay(alignment: .bottomLeading) {
            if !people.isEmpty {
                Button { message(people) } label: {
                    Text(people.count == 1 ? "Message \(people[0].firstName)" : "Message \(people.count)")
                        .font(.displaySemi(14))
                        .lineLimit(1)
                }
                .buttonStyle(MeetupPillStyle(height: m.message, minWidth: 0, sidePadding: m.messageSide))
                // 32 pt as drawn, touched to 44, so a near miss doesn't open the Event.
                .contentShape(Capsule().inset(by: -(PageMetric.tapMin - m.message) / 2))
                .disabled(starting)
                .turnBackShake(failures: failures, shakes: !reduceMotion)
                .padding(.leading, m.cardLead)
                .padding(.bottom, m.cardY)
            }
        }
        .press(.squish, down: pressed)
    }

    /// One friend: your chat with them. Several: the group of just them you already have, else a new one, which
    /// reaches them with its first message.
    private func message(_ people: [Neighbor]) {
        if people.count == 1 {
            chats.push?(.person(people[0]))
            return
        }
        let ids = Set(people.map(\.id))
        if let had = chats.messages.first(where: { $0.kind == .group && Set($0.others.map(\.id)) == ids }) {
            chats.push?(.chat(had))
            return
        }
        // Started here but not written in yet, so not on your list: the same group, not one more empty one.
        if let id = chats.startedGroups[ids] {
            chats.push?(.group(id: id, others: people, name: nil))
            return
        }
        starting = true
        Task {
            do {
                let id = try await chats.api.startGroup(people.map(\.id), name: nil)
                chats.startedGroups[ids] = id
                chats.push?(.group(id: id, others: people, name: nil))
            } catch {
                Log.network("FriendsGoingCard: \(error)")
                failures += 1
                Haptics.error()
            }
            starting = false
        }
    }
}

/// A friend on the Friends page: their face and name open their page, the line under says where they're going, and
/// Message opens your chat with them.
struct FriendMessageRow: View {
    let person: Neighbor
    /// "Going to Trivia Night", the first Event on the page they're going to.
    var line: String?

    var body: some View {
        let m = FriendsCardMetric.self
        HStack(spacing: m.friendGap) {
            NavigationLink(value: person) {
                HStack(spacing: m.friendGap) {
                    Avatar(avatarUrl: person.avatarUrl, size: m.friendFace)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(person.displayName)
                            .appleFont(16, weight: .semibold)
                            .foregroundStyle(Hue.ink)
                            .lineLimit(1)
                        if let line {
                            Text(line)
                                .appleFont(14)
                                .foregroundStyle(Hue.cardWhen)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.press(.dim))
            NavigationLink(value: ChatRoute.person(person)) {
                Text("Message")
                    .appleFont(15, weight: .semibold)
                    .foregroundStyle(Hue.ink)
                    .padding(.horizontal, m.friendButtonSide)
                    .frame(height: m.friendButton)
                    .background(Hue.actionPill, in: RoundedRectangle(cornerRadius: m.friendButtonCorner, style: .continuous))
                    .contentShape(Rectangle().inset(by: (m.friendButton - PageMetric.tapMin) / 2))
            }
            .buttonStyle(.press(.squish))
            .accessibilityLabel("Message \(person.displayName)")
        }
        .padding(m.friendPad)
        .padding(.horizontal, m.listSide)
    }
}

/// "2 friend requests" with their faces, and the chevron: the list behind it has Confirm and Delete.
struct RequestsLine<Route: Hashable>: View {
    let people: [Neighbor]
    let words: String
    let route: Route

    var body: some View {
        let m = FriendsCardMetric.self
        NavigationLink(value: route) {
            HStack(spacing: m.requestGap) {
                HStack(spacing: -m.requestOverlap) {
                    ForEach(Array(people.prefix(2))) { person in
                        Avatar(avatarUrl: person.avatarUrl, size: m.requestFace)
                            .overlay(FaceShape().strokeBorder(Hue.paper, lineWidth: m.requestRing))
                    }
                }
                .accessibilityHidden(true)
                Text(words)
                    .appleFont(16, weight: .semibold)
                    .foregroundStyle(Hue.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.glyph(15, weight: .semibold))
                    .foregroundStyle(Hue.rowGlyph)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, m.friendPad)
            .padding(.top, m.requestTop)
            .padding(.bottom, m.requestBottom)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.softRow(reach: .zero)))
    }
}

