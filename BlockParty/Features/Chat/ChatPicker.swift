//
//  ChatPicker.swift
//  Block Party — who an Event goes to (BP app five-tabs 05, share-sheet 01, backlog 48). The share sheet's people row
//  shows them as faces and sends the Event's card at once; its Search opens Send to, Instagram's share sheet: tap faces
//  to pick them, write a message if you like, and one Send. A new message's people are `NewMessagePage`.
//

import SwiftUI

/// Who an Event can go to, and who it has gone to: your chats first, then your Groups with no chat yet, then friends
/// you haven't one with. Kept as the sheet opened: a send moves a chat up the list behind it, and the face under your
/// thumb mustn't move.
@MainActor @Observable
final class ChatSendList {
    struct Target: Identifiable {
        let id: String
        let name: String
        var chat: Chat? = nil
        var group: TownGroup? = nil
        var person: Neighbor? = nil
    }

    /// The Event being sent.
    let card: FeedCardItem
    let chats: ChatBook
    let book: FriendsBook
    /// Nil until read.
    private(set) var targets: [Target]?
    private(set) var sent: Set<String> = []
    /// Send to's picks, in the order tapped.
    private(set) var picked: [String] = []
    /// Each target's card and message, named once: a retry with the same names is the same message, so a send that
    /// half went never sends its card twice.
    @ObservationIgnored private var clients: [String: (card: String, words: String)] = [:]

    init(card: FeedCardItem, chats: ChatBook, book: FriendsBook) {
        self.card = card
        self.chats = chats
        self.book = book
    }

    func load(groups townGroups: GroupsModel?, actions: RealLifeActions?) async {
        guard targets == nil else { return }
        await book.refresh()
        let groups = await chats.groupsToSend(Self.yourGroups(townGroups, actions: actions))
        guard targets == nil else { return }
        targets = chats.messages.filter { !$0.waiting && $0.kind != .going }.map { Target(id: $0.id, name: $0.title, chat: $0) }
            + groups.map { Target(id: $0.id, name: $0.name, group: $0) }
            + book.friends.filter { chats.chat(with: $0) == nil }.map { Target(id: $0.id, name: $0.displayName, person: $0) }
    }

    /// The Groups you're in, read now if nothing has read them yet.
    private static func yourGroups(_ groups: GroupsModel?, actions: RealLifeActions?) async -> [TownGroup] {
        guard let groups, let actions else { return [] }
        let all: [TownGroup]
        if let read = groups.all { all = read } else { all = await groups.read() ?? [] }
        return all.filter { actions.member($0).isMember }
    }

    /// The share sheet's people row: sent at once, the face says so, and turns back with a shake if it didn't go.
    func deliver(_ target: Target) async {
        guard !sent.contains(target.id) else { return }
        withAnimation(Motion.snappy) { _ = sent.insert(target.id) }
        Haptics.light()
        do {
            _ = try await sendCard(to: target)
            await chats.refresh()
        } catch {
            Log.network("ChatSendList send: \(error)")
            withAnimation(Motion.snappy) { _ = sent.remove(target.id) }
            Haptics.error()
        }
    }

    /// Picks a face, or unpicks it.
    func toggle(_ target: Target) {
        if let at = picked.firstIndex(of: target.id) { picked.remove(at: at) } else { picked.append(target.id) }
        Haptics.selection()
    }

    /// Send to's Send: the Event's card to each pick in its own chat, then `words` after it when there are any. What
    /// went comes off the picks; what didn't stays picked for another Send. True when every one went.
    func sendPicked(words: String) async -> Bool {
        let words = words.trimmingCharacters(in: .whitespacesAndNewlines)
        let byID = Dictionary((targets ?? []).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        // The picks as Send was tapped: a face tapped while they go is the next Send's.
        let picks = picked
        var went: [String] = []
        for id in picks {
            guard let target = byID[id] else { continue }
            do {
                let chat = try await sendCard(to: target)
                if !words.isEmpty {
                    _ = try await chats.api.send(chat: chat, to: nil, client: client(id).words, .text(words))
                }
                sent.insert(id)
                went.append(id)
            } catch {
                Log.network("ChatSendList send: \(error)")
            }
        }
        await chats.refresh()
        guard went.count < picks.count else { return true }
        // The sheet stays up: only those that didn't go stay picked.
        picked.removeAll { went.contains($0) }
        Haptics.error()
        return false
    }

    /// The Event's card to one target; the chat it went into. A Group with no chat yet gets one first, as opening it
    /// from its page does.
    private func sendCard(to target: Target) async throws -> String {
        var chat = target.chat?.id
        if let group = target.group?.id { chat = try await chats.api.joinGroup(group) }
        return try await chats.api.send(chat: chat, to: target.person?.id, client: client(target.id).card,
                                        .event(card.id)).chatId
    }

    private func client(_ id: String) -> (card: String, words: String) {
        if let named = clients[id] { return named }
        let named = (card: UUID().uuidString.lowercased(), words: UUID().uuidString.lowercased())
        clients[id] = named
        return named
    }
}

/// A target's picture: the chat's, the Group's, or the friend's face.
struct ChatTargetFace: View {
    let target: ChatSendList.Target
    var size = ChatMetric.face

    var body: some View {
        if let chat = target.chat {
            ChatFace(chat: chat, size: size)
        } else if let group = target.group {
            ChatGroupFace(group: group, size: size)
        } else {
            Avatar(avatarUrl: target.person?.avatarUrl, size: size)
        }
    }
}

/// Send to, measured off Instagram's share sheet (BP app `references/send-sheet/`, mock
/// https://claude.ai/artifact/Gyt6KMNVy3t5cSJwoNKzF1): its search capsule, faces three across, a tap picks one, and
/// once one is picked a bar rises with "Write a message..." and the charcoal Send. No title and no Close: swipe down.
struct ChatPicker: View {
    let list: ChatSendList
    /// Everything went: the share sheet closes and the Sent pill drops.
    let sent: () -> Void
    /// A field is in use: the sheet grows to full height, so the keyboard leaves the faces room.
    let grow: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var words = ""
    @State private var message = ""
    @State private var sending = false
    @State private var failures = 0
    @State private var homeBar: CGFloat = 0
    @FocusState private var typing: Field?

    private enum Field { case search, message }

    enum Metric {
        /// Under the sheet's grabber: the mock's 8 + 5 + 10 + 2.
        static let top: CGFloat = 25
        static let searchHeight: CGFloat = 44
        static let searchSide: CGFloat = 14
        static let searchPad: CGFloat = 14
        static let searchGap: CGFloat = 9
        static let searchGlyph: CGFloat = 17
        static let searchWords: CGFloat = 17
        /// The search's 6 under it and the grid's 12 over its first row.
        static let gridTop: CGFloat = 18
        static let gridSide: CGFloat = 8
        static let gridBottom: CGFloat = 20
        static let rowGap: CGFloat = 14
        static let face: CGFloat = 76
        static let nameGap: CGFloat = 6
        static let name: CGFloat = 13
        static let nameWidth: CGFloat = 104
        static let pressed: CGFloat = 0.92
        static let check: CGFloat = 24
        static let checkGlyph: CGFloat = 11
        static let checkRing: CGFloat = 2.5
        static let checkOut: CGFloat = 1
        static let messageWords: CGFloat = 16
        static let messageTop: CGFloat = 16
        static let messageSide: CGFloat = 20
        static let messageBottom: CGFloat = 12
        static let sendSide: CGFloat = 16
        static let sendHeight: CGFloat = 50
        static let sendWords: CGFloat = 17
        /// Send's foot above the screen's bottom edge: the mock's 30. With the keyboard up, this much above it
        /// (picked).
        static let sendFoot: CGFloat = 30
        static let sendOverKeyboard: CGFloat = 12
    }

    private func matches(_ text: String) -> Bool {
        let typed = words.trimmingCharacters(in: .whitespaces)
        return typed.isEmpty || TownSearch.score(typed, name: text, extra: [], aliases: []) != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            search
                .padding(.top, Metric.top)
                .padding(.horizontal, Metric.searchSide)
            ScrollView {
                grid
                    .padding(.top, Metric.gridTop)
                    .padding(.horizontal, Metric.gridSide)
                    .padding(.bottom, Metric.gridBottom)
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !list.picked.isEmpty {
                bar.transition(reduceMotion ? .opacity : .move(edge: .bottom))
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : Motion.sheet, value: list.picked.isEmpty)
        .background(Hue.surface)
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { homeBar = $0 }
        .onChange(of: typing) { _, now in if now != nil { grow() } }
        // Not away mid-send: a Send that went closes the Share sheet too, and one that failed shows here.
        .interactiveDismissDisabled(sending)
    }

    /// A Group's picture, or its chat's: a rounded square elsewhere, a circle here.
    private func isGroup(_ target: ChatSendList.Target) -> Bool {
        target.group != nil || target.chat?.kind == .club
    }

    // MARK: Search

    private var search: some View {
        HStack(spacing: Metric.searchGap) {
            Image(systemName: "magnifyingglass")
                .font(.glyph(Metric.searchGlyph, weight: .medium))
                .foregroundStyle(Hue.chatGrey)
                .accessibilityHidden(true)
            TextField("Search", text: $words, prompt: Text("Search").foregroundStyle(Hue.chatGrey))
                .font(.sans(Metric.searchWords))
                .foregroundStyle(Hue.ink)
                .focused($typing, equals: .search)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
        }
        .padding(.horizontal, Metric.searchPad)
        .frame(height: Metric.searchHeight)
        .background(Hue.chatButton, in: Capsule())
        // The whole capsule takes the tap, not only the words.
        .contentShape(Capsule())
        .onTapGesture { typing = .search }
    }

    // MARK: The faces

    @ViewBuilder private var grid: some View {
        if let targets = list.targets {
            if targets.isEmpty {
                Text("Add a friend to start a chat.")
                    .font(.sans(14))
                    .foregroundStyle(Hue.inkSecondary)
                    .frame(maxWidth: .infinity, minHeight: ChatMetric.older)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 3), spacing: Metric.rowGap) {
                    ForEach(targets.filter { matches($0.name) }) { face($0) }
                }
            }
        } else {
            SkeletonBlock(cornerRadius: ChatMetric.loadingLine / 2)
                .frame(width: ChatMetric.loadingName, height: ChatMetric.loadingLine)
                .frame(maxWidth: .infinity, minHeight: ChatMetric.older)
                .shimmering()
                .accessibilityLabel("Loading")
        }
    }

    private func face(_ target: ChatSendList.Target) -> some View {
        let on = list.picked.contains(target.id)
        return Button {
            withAnimation(reduceMotion ? nil : Motion.select) { list.toggle(target) }
        } label: {
            VStack(spacing: Metric.nameGap) {
                SinkingFace {
                    ChatTargetFace(target: target, size: Metric.face)
                        .frame(width: Metric.face, height: Metric.face)
                        // Every picture is a circle (taste.md 2026-12-09), a Group's with no logo too, as the Share
                        // sheet's row draws it.
                        .clipShape(isGroup(target) ? AnyShape(Circle()) : AnyShape(Rectangle()))
                }
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "checkmark")
                            .font(.glyph(Metric.checkGlyph, weight: .bold))
                            .foregroundStyle(Hue.surface)
                            .frame(width: Metric.check, height: Metric.check)
                            .background(Circle().fill(Hue.ink))
                            .overlay(Circle().stroke(Hue.surface, lineWidth: Metric.checkRing))
                            .offset(x: Metric.checkOut, y: Metric.checkOut)
                            .scaleEffect(on ? 1 : 0.01)
                            .opacity(on ? 1 : 0)
                    }
                Text(target.name)
                    .font(.sans(Metric.name))
                    .foregroundStyle(Hue.ink)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: Metric.nameWidth)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(FacePress())
        .accessibilityLabel(target.name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// The face alone sinks to 92% under the finger (the mock's), its name stays put.
    private struct FacePress: ButtonStyle {
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        func makeBody(configuration: Configuration) -> some View {
            let down = configuration.isPressed && !reduceMotion
            configuration.label.environment(\.faceSink, down ? Metric.pressed : 1)
                .animation(Press.animation(down: configuration.isPressed, reduceMotion: reduceMotion), value: down)
        }
    }

    // MARK: Message and Send

    private var bar: some View {
        VStack(spacing: 0) {
            TextField("Write a message...", text: $message, prompt: Text("Write a message...").foregroundStyle(Hue.searchFaint),
                      axis: .vertical)
                .font(.sans(Metric.messageWords))
                .foregroundStyle(Hue.ink)
                .lineLimit(1...4)
                .focused($typing, equals: .message)
                .padding(.top, Metric.messageTop)
                .padding(.horizontal, Metric.messageSide)
                .padding(.bottom, Metric.messageBottom)
            Button(action: send) {
                Text("Send")
                    .font(.displaySemi(Metric.sendWords))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(MeetupPillStyle(height: Metric.sendHeight, minWidth: 0))
            .disabled(sending)
            .turnBackShake(failures: failures, shakes: !reduceMotion)
            .padding(.horizontal, Metric.sendSide)
            // On the screen's edge, Send sits the mock's 30 above it; on the keyboard, a little above that.
            .padding(.bottom, typing == nil ? Metric.sendFoot - homeBar : Metric.sendOverKeyboard)
        }
        .background(alignment: .top) {
            Hue.surface
                .overlay(alignment: .top) { Hue.hairline.frame(height: 1) }
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private func send() {
        guard !sending else { return }
        sending = true
        typing = nil
        Task {
            let went = await list.sendPicked(words: message)
            sending = false
            if went {
                sent()
            } else {
                failures += 1
                AccessibilityNotification.Announcement("Couldn't send").post()
            }
        }
    }
}

private struct FaceSinkKey: EnvironmentKey { static let defaultValue: CGFloat = 1 }

/// The face under the finger, sunk as far as its button says.
private struct SinkingFace<Face: View>: View {
    @Environment(\.faceSink) private var sink
    @ViewBuilder let face: () -> Face

    var body: some View { face().scaleEffect(sink) }
}

extension EnvironmentValues {
    /// How far Send to's face under the finger has sunk.
    fileprivate var faceSink: CGFloat {
        get { self[FaceSinkKey.self] }
        set { self[FaceSinkKey.self] = newValue }
    }
}

/// The small "Sent" pill that drops from the top for a moment once Send to's Send went (backlog 48's mock): white, ink
/// words, a soft shadow, over whatever is on screen as the share sheet goes down.
struct SentPill: View {
    @ObservedObject private var center = ShareCenter.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum Metric {
        static let words: CGFloat = 15
        static let padX: CGFloat = 16
        static let padY: CGFloat = 9
        static let shadow: Double = 0.2
        static let shadowRadius: CGFloat = 12
        static let shadowY: CGFloat = 8
        /// How long it stays: the mock's 1.4 s.
        static let stays: Duration = .milliseconds(1400)
    }

    var body: some View {
        ZStack {
            if center.sentShowing {
                Text("Sent")
                    .font(.apple(Metric.words, weight: .semibold))
                    .foregroundStyle(Hue.ink)
                    .padding(.horizontal, Metric.padX)
                    .padding(.vertical, Metric.padY)
                    .background(Hue.surface, in: Capsule())
                    .shadow(color: .black.opacity(Metric.shadow), radius: Metric.shadowRadius, y: Metric.shadowY)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : Motion.select, value: center.sentShowing)
        .allowsHitTesting(false)
    }
}
