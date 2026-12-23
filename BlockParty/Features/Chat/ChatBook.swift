//
//  ChatBook.swift
//  Block Party — chat's state (BP app five-tabs 05). `ChatBook`, the shell's, holds your chats, the unread
//  dot and the live updates; `ChatThread` holds one open chat: its messages, what's on its way and who's
//  typing. Any change the socket hears reads again, and what comes back is merged by
//  the phone's id for each message, so nothing unsent is lost and no bubble jumps.
//

import SwiftUI

@MainActor @Observable
final class ChatBook {
    /// Your chats, newest first; nil until the first read.
    private(set) var chats: [Chat]?
    /// The last read failed.
    private(set) var failed = false
    /// Groups started from a Friends are going card, by who's in them, until a first message puts them on your list.
    var startedGroups: [Set<String>: String] = [:]

    let api: ChatAPI
    private let live: Bool
    /// Whether it opens a socket: the app's does, a test's never.
    private let sockets: Bool
    @ObservationIgnored private var socket: RealtimeClient?
    /// Pushes on the shell's stack, from a sheet that's closing or a page outside it; the shell sets it.
    @ObservationIgnored var push: ((ChatRoute) -> Void)?
    /// What a chat's + lists (`ChatLook.eventsToSend`); the shell sets it, since it holds your Going, your hearts
    /// and the Town feed.
    @ObservationIgnored var eventsToSend: (() async -> [FeedCardItem])?
    /// The chat on screen, which hears what the socket hears.
    @ObservationIgnored weak var open: ChatThread?
    @ObservationIgnored private var latestRead = 0
    /// The server said you may be in a Group chat. Kept, so only the first Send to waits for the ask: a birthday
    /// isn't taken back and nobody gets younger. A no isn't kept, since adding a birthday changes it.
    @ObservationIgnored private var mayGroupChat = false
    /// The read that's waiting for what the socket heard to settle.
    @ObservationIgnored private var hearing: Task<Void, Never>?

    /// A burst the socket hears becomes one read, this long after its first.
    static let hearingSettles: Duration = .milliseconds(500)

    init(supabase: Supabase, sockets: Bool = false) {
        api = ChatAPI(supabase)
        live = supabase.mode == .live
        self.sockets = sockets
        if !live { chats = [] }
        #if DEBUG
        if !live, LaunchFlags.has(.chatSamples) { chats = Chat.samples(now: Date()) }
        // `-group-admin chat|chat-empty`: the sample Group's chat, and nothing read over it.
        if let sample = Chat.sampleGroup(LaunchFlags.value(.groupAdmin)) {
            chats = [sample]
            samplesOnly = true
        }
        #endif
    }

    #if DEBUG
    @ObservationIgnored private var samplesOnly = false
    #endif

    /// The chats themselves, less your Requests.
    var messages: [Chat] { (chats ?? []).filter { !$0.request && ($0.kind != .going || $0.card != nil) } }
    var requests: [Chat] { (chats ?? []).filter(\.request) }
    /// A request lights no dot: nobody earns one by writing to a stranger.
    var unread: Bool { messages.contains { $0.lights ?? $0.unread } }

    /// The chat with one person, if there's one yet.
    func chat(with person: Neighbor) -> Chat? {
        chats?.first { $0.kind == .direct && $0.others.first?.id == person.id }
    }

    /// An Event's Going chat, once it's on your list.
    func chat(forEvent id: String) -> Chat? {
        chats?.first { $0.kind == .going && $0.card?.id == id }
    }

    /// A Group's chat, once it's on your list.
    func chat(forGroup id: String) -> Chat? {
        chats?.first { $0.kind == .club && $0.clubId == id }
    }

    /// Your Groups whose chat isn't on your list yet, for an Event's Send (BP app five-tabs 09): Send makes the chat. None
    /// when you can't be in a Group chat at all (under 18, or no birthday yet), which one ask of the server says, so the
    /// list never offers a Send it refuses.
    func groupsToSend(_ yours: [TownGroup]) async -> [TownGroup] {
        let new = yours.filter { chat(forGroup: $0.id) == nil }
        guard let first = new.first else { return [] }
        if !mayGroupChat { mayGroupChat = (try? await api.groupAccess(first.id))?.state == .open }
        return mayGroupChat ? new : []
    }

    func refresh() async {
        guard live, db.auth.userId != nil else { return }
        #if DEBUG
        if samplesOnly { return }
        #endif
        latestRead &+= 1
        let thisRead = latestRead
        do {
            let new = try await api.chats()
            guard thisRead == latestRead else { return }
            withAnimation(Motion.smooth) { chats = new }
            failed = false
        } catch {
            guard !Task.isCancelled, thisRead == latestRead else { return }
            Log.network("ChatBook: \(error)")
            failed = true
        }
    }

    private var db: Supabase { api.db }

    /// Live while the app's open, for a real account: a closed app learns nothing until it opens.
    func start() {
        guard live, sockets, db.auth.hasAccount else { return }
        if socket == nil {
            let auth = db.auth
            let socket = RealtimeClient(name: "chat", tables: ["chat_messages", "chat_reads", "chat_reactions"],
                                        tokenProvider: { try? await auth.validAccessToken() })
            socket.onChange = { [weak self] _ in self?.heard() }
            // Subscribed again after a drop: read what was missed.
            socket.onStatus = { [weak self] status in if status == .subscribed { self?.heard() } }
            self.socket = socket
        }
        socket?.start()
    }

    func stop() { socket?.stop() }

    private func heard() {
        guard hearing == nil else { return }
        hearing = Task { [weak self] in
            try? await Task.sleep(for: Self.hearingSettles)
            self?.hearing = nil
            await self?.refresh()
            await self?.open?.read()
        }
    }

    /// Another account: nothing of the last one's stays.
    func accountChanged() {
        stop()
        socket = nil
        hearing?.cancel()
        hearing = nil
        latestRead &+= 1
        chats = live ? nil : []
        failed = false
        mayGroupChat = false
    }

    /// A chat comes on screen (its page, or a Group page's Group chat tab): its banners stop, its typing dots start, and
    /// the read marks it read, which takes its dot.
    func show(_ thread: ChatThread) async {
        open = thread
        thread.startTyping()
        await thread.read()
    }

    /// It leaves the screen, its page still up behind another or a Group page on Details: banners come again.
    func hide(_ thread: ChatThread) {
        thread.stopTyping()
        if open === thread { open = nil }
    }

    /// Read on screen, so its dot goes at once.
    func markedRead(_ id: String) {
        guard let i = chats?.firstIndex(where: { $0.id == id }), chats?[i].unread == true || chats?[i].lights == true else { return }
        chats?[i].unread = false
        chats?[i].lights = false
    }

    /// Accepted, deleted or left: the list says so at once, and the read behind it agrees. An Accept that
    /// fails puts the request back.
    func accept(_ chat: Chat) async throws {
        let i = chats?.firstIndex { $0.id == chat.id }
        if let i { withAnimation(Motion.smooth) { chats?[i].request = false } }
        do {
            try await api.accept(chat.id)
        } catch {
            if let now = chats?.firstIndex(where: { $0.id == chat.id }) {
                withAnimation(Motion.smooth) { chats?[now].request = true }
            }
            throw error
        }
        await refresh()
    }

    func decline(_ chat: Chat) async throws {
        try await api.decline(chat.id)
        withAnimation(Motion.smooth) { chats?.removeAll { $0.id == chat.id } }
    }

    func leave(_ chat: String) async throws {
        try await api.leave(chat)
        withAnimation(Motion.smooth) { chats?.removeAll { $0.id == chat } }
    }
}

/// One chat on screen.
@MainActor @Observable
final class ChatThread {
    /// Oldest first.
    private(set) var messages: [ChatMessage] = []
    /// A read has come back; until then the chat shows its loading bubbles.
    private(set) var loaded = false
    private(set) var failed = false
    private(set) var hasOlder = false
    /// One more each time a send fails, for its bubble's shake.
    private(set) var failures = 0
    /// Who's typing now, by id.
    private(set) var typing: Set<String> = []
    /// Links to the chat's photos, by path, for as long as the page is up.
    private(set) var links: [String: URL] = [:]
    /// A photo on its way, as picked, by the message's id.
    private(set) var picked: [String: UIImage] = [:]
    /// The chat, once it exists: nil for a first message to someone, or a Going or Group chat not joined yet.
    private(set) var chatID: String?
    /// Out of a Going or Group chat: left on another phone, or its Event or Group closed. The page goes.
    private(set) var gone = false

    private let api: ChatAPI
    private let book: ChatBook?
    private let actions: RealLifeActions?
    private let person: String?
    private let me: String
    /// A Going chat's Event (five-tabs 06): its chat is joined, never started.
    private let goingEvent: String?
    /// A Group chat's Group (five-tabs 07): joined the same way.
    let club: String?
    /// You're the host: whatever you write is an update.
    let isHost: Bool
    @ObservationIgnored private var joined = false
    #if DEBUG
    /// The sample Group's (`ChatThread.sample`): nothing is read or sent.
    @ObservationIgnored private var sample = false
    #endif
    @ObservationIgnored private var channel: RealtimeClient?
    @ObservationIgnored private var lastTyping = Date.distantPast
    @ObservationIgnored private var typingEnds: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var latestRead = 0

    static let page = 40
    static let longest = 2000
    /// A "typing" goes out at most this often, and shows this long after the last one heard.
    static let typingEvery: TimeInterval = 2
    static let typingShows: Duration = .seconds(4)
    /// The row comes with Attend's or Join's tap, so its write may still be on its way: a no is only believed after these.
    static let joinRetries: [Duration] = [.milliseconds(700), .milliseconds(1400), .milliseconds(2800), .seconds(5)]
    /// Those waits, short in a test.
    @ObservationIgnored var joinWaits = ChatThread.joinRetries

    init(api: ChatAPI, me: String, chat: String?, to person: String? = nil, book: ChatBook? = nil,
         actions: RealLifeActions? = nil, going: String? = nil, club: String? = nil, isHost: Bool = false) {
        self.api = api
        self.me = me.lowercased()
        chatID = chat
        self.person = person
        self.book = book
        self.actions = actions
        goingEvent = going
        self.club = club
        self.isHost = isHost
        // A first message to someone has nothing to wait for.
        loaded = chat == nil && going == nil && club == nil
    }

    // MARK: Reading

    /// A room of people who didn't pick each other, a Going or a Group chat: joined before it reads, with no
    /// typing dots and no photos.
    var isRoom: Bool { goingEvent != nil || club != nil }

    func read() async {
        #if DEBUG
        if sample { if let chatID { book?.markedRead(chatID) }; return }
        #endif
        if isRoom, !joined {
            do {
                let id = try await join()
                chatID = id
                joined = true
                // A Leave just undone: the list hears now, so its row and the page's aren't a step behind.
                if book?.chats?.contains(where: { $0.id == id }) == false { Task { await book?.refresh() } }
            } catch {
                guard !Task.isCancelled else { return }
                Log.network("ChatThread join: \(error)")
                gone = (error as? SupabaseError)?.message == "chat_not_going"
                failed = true
                return
            }
        }
        guard let chatID else { return }
        latestRead &+= 1
        let thisRead = latestRead
        do {
            let rows = try await api.messages(chatID, limit: Self.page)
            guard thisRead == latestRead else { return }
            actions?.read(rows.compactMap(\.card))
            // More said while away than a page holds: only the page stays, and the way up reads the rest in order.
            let short = Self.stopsShort(rows, of: messages)
            hasOlder = loaded && !short ? hasOlder : rows.count == Self.page
            let before = messages.count
            // A whole new page comes as the first read does, with no motion.
            withAnimation(before == 0 || short ? nil : Motion.smooth) { messages = Self.merged(messages, rows, short: short) }
            loaded = true
            failed = false
            // Others' messages landing while the app is open: VoiceOver says so.
            if before > 0, short || messages.count > before, let last = messages.last, last.senderID != me {
                AccessibilityNotification.Announcement("New message").post()
            }
            await sign()
            await markRead()
        } catch {
            guard !Task.isCancelled, thisRead == latestRead else { return }
            Log.network("ChatThread: \(error)")
            failed = true
        }
    }

    private func join() async throws -> String {
        for wait in joinWaits {
            do {
                return try await joinOnce()
            } catch let error as SupabaseError where error.message == "chat_not_going" {
                try await Task.sleep(for: wait)
            }
        }
        return try await joinOnce()
    }

    private func joinOnce() async throws -> String {
        if let club { return try await api.joinGroup(club) }
        return try await api.joinGoing(goingEvent ?? "")
    }

    func readOlder() async {
        guard let chatID, hasOlder, let oldest = messages.first(where: { $0.state == .sent }) else { return }
        // The server takes whole seconds and reads before them: a second on, so nothing said earlier in the oldest's own
        // second is skipped. What's here already comes again and merges by its id.
        guard let rows = try? await api.messages(chatID, before: oldest.at.addingTimeInterval(1), limit: Self.page) else { return }
        // A read that came back meanwhile left only its page (`stopsShort`): these would sit under a hole.
        guard messages.first(where: { $0.state == .sent })?.id == oldest.id else { return }
        actions?.read(rows.compactMap(\.card))
        hasOlder = rows.count == Self.page
        messages = Self.merged(messages, rows)
        await sign()
    }

    /// What's on screen and what the server sent, oldest first: the server's copy of each message wins,
    /// anything on its way or failed stays until it has one, and a page's messages join what's already
    /// here. A sent message the server no longer gives inside the page's range (hidden, or from someone
    /// just blocked) goes; one newer than the page was sent while the read was out, so it stays. `short`: the
    /// page stops short of what's here (`stopsShort`), so the sent messages older than it go too.
    static func merged(_ local: [ChatMessage], _ rows: [ChatMessage], short: Bool = false) -> [ChatMessage] {
        let byID = Dictionary(rows.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let from = rows.map(\.at).min() ?? .distantFuture, to = rows.map(\.at).max() ?? .distantPast
        var kept = local.filter { message in
            guard byID[message.id] == nil else { return false }
            return message.state != .sent || (message.at < from && !short) || message.at > to
        }
        kept.append(contentsOf: rows)
        return kept.sorted { ($0.at, $0.id) < ($1.at, $1.id) }
    }

    /// A full page of the newest whose oldest message isn't on screen while something older is, or nothing is yet:
    /// more was said while away than it holds, so the messages between them aren't here and nothing would say so
    /// (break-it 07). By id, not by time: your own message, sent as you came back, is on screen and in the page and
    /// reaches nothing. With nothing older on screen the page only reaches a message further back, one in it gone.
    static func stopsShort(_ rows: [ChatMessage], of local: [ChatMessage]) -> Bool {
        guard rows.count >= page, let oldest = rows.min(by: { ($0.at, $0.id) < ($1.at, $1.id) }),
              !local.contains(where: { $0.id == oldest.id }) else { return false }
        let seen = local.filter { $0.state == .sent }
        return seen.isEmpty || seen.contains { $0.at < oldest.at }
    }

    private func sign() async {
        let missing = messages.compactMap { message -> String? in
            guard case .photo(let path?, _, _) = message.content, links[path] == nil else { return nil }
            return path
        }
        guard !missing.isEmpty, let new = try? await api.signedLinks(missing) else { return }
        links.merge(new) { _, fresh in fresh }
    }

    private func markRead() async {
        guard let chatID else { return }
        book?.markedRead(chatID)
        // Read, the app icon's number takes the server's again (notifications 03).
        if (try? await api.markRead(chatID)) != nil { await Push.badge() }
    }

    // MARK: Sending

    /// `id`: the phone's id for it, given by the page when the bubble comes up out of the composer. `replying`: the
    /// message it answers, quoted over it at once. Back comes what the server refused this send for, in words, when
    /// there are any: each send answers for itself, so one that went never raises another's refusal (break-it 06).
    @discardableResult
    func send(_ words: String, id: String = UUID().uuidString.lowercased(), replying: ChatMessage? = nil) async -> String? {
        // The database's own limit, kept here so a long message isn't refused whole.
        let words = String(words.trimmingCharacters(in: .whitespacesAndNewlines).prefix(ChatThread.longest))
        guard !words.isEmpty else { return nil }
        // A host's update shows their face at once, from their last one when there is one.
        return await deliver(ChatMessage(id: id, senderID: me, content: .text(words), at: .now,
                                  state: .sending, sender: isHost ? messages.last { $0.senderID == me }?.sender : nil,
                                  host: isHost, reply: replying?.quote))
    }

    @discardableResult
    func send(card: FeedCardItem) async -> String? {
        await deliver(ChatMessage(id: UUID().uuidString.lowercased(), senderID: me, content: .event(card), at: .now,
                                  state: .sending))
    }

    /// A photo as picked: it shows at once, goes up, then sends.
    func send(photo: UIImage) async {
        let id = UUID().uuidString.lowercased()
        picked[id] = photo
        let pixels = CGSize(width: photo.size.width * photo.scale, height: photo.size.height * photo.scale)
        await deliver(ChatMessage(id: id, senderID: me,
                                  content: .photo(path: nil, width: max(Int(pixels.width), 1), height: max(Int(pixels.height), 1)),
                                  at: .now, state: .sending))
    }

    func retry(_ message: ChatMessage) async {
        guard let i = messages.firstIndex(where: { $0.id == message.id }) else { return }
        messages[i].state = .sending
        await deliver(messages[i], placed: true)
    }

    @discardableResult
    private func deliver(_ message: ChatMessage, placed: Bool = false) async -> String? {
        if !placed {
            withAnimation(ChatMotion.rise) { messages.append(message) }
            Haptics.light()
        }
        #if DEBUG
        if sample, let i = messages.firstIndex(where: { $0.id == message.id }) { messages[i].state = .sent; return nil }
        #endif
        do {
            let draft = try await draft(for: message)
            let sent = try await api.send(chat: chatID, to: chatID == nil ? person : nil, client: message.id,
                                          reply: message.reply?.answers, draft)
            let first = chatID == nil
            chatID = sent.chatId
            if let i = messages.firstIndex(where: { $0.id == message.id }) {
                messages[i].state = .sent
                messages[i].serverID = sent.id
                messages[i].at = DateHelpers.timestamp(sent.createdAt) ?? messages[i].at
            }
            if first { startTyping() }
            await book?.refresh()
            await sign()
            // Waiting for the first read: this chat's own socket-less start. A host's first update reads who they are.
            if first || (message.host && message.sender == nil) { await read() }
            return nil
        } catch {
            Log.network("ChatThread send: \(error)")
            let why = ChatWords.refused(error)
            gone = (error as? SupabaseError)?.message == "chat_not_going"
            let refused = why != nil
            if let i = messages.firstIndex(where: { $0.id == message.id }) {
                messages[i].state = refused ? .refused : .failed
            }
            failures += 1
            Haptics.error()
            // Refused: where the chat stands has changed, and its foot should say so.
            if refused { await book?.refresh() }
            return why
        }
    }

    private func draft(for message: ChatMessage) async throws -> ChatDraft {
        switch message.content {
        case .text(let words): return .text(words)
        case .event(let card):
            guard let card else { throw SupabaseError(message: "That Event is gone.", status: nil) }
            return .event(card.id)
        case .post(let post):
            guard let post else { throw SupabaseError(message: "That post is gone.", status: nil) }
            return .post(post.id)
        case .photo(let path, let width, let height):
            if let path { return .photo(path: path, width: width, height: height) }
            guard let jpeg = picked[message.id]?.jpegData(compressionQuality: ChatMetric.photoQuality) else {
                throw SupabaseError(message: "That photo can't be sent.", status: nil)
            }
            let uploaded = try await api.uploadPhoto(jpeg, id: message.id)
            if let i = messages.firstIndex(where: { $0.id == message.id }) {
                messages[i].content = .photo(path: uploaded, width: width, height: height)
            }
            return .photo(path: uploaded, width: width, height: height)
        }
    }

    // MARK: Hearts (BP app messages 03)

    /// Your emoji on a message, or yours taken back when it's the same one: it shows at once, and goes back with a
    /// buzz if the server says no. A double tap is the heart.
    func react(_ message: ChatMessage, _ emoji: String) async {
        guard let serverID = message.serverID, let i = messages.firstIndex(where: { $0.id == message.id }) else { return }
        let before = messages[i].reactions
        let after = ChatLook.reacted(before, me: me, emoji)
        // A read already on its way has the old ones: the socket's next read, after this write, is the one to keep.
        latestRead &+= 1
        withAnimation(ChatMotion.reaction) { messages[i].reactions = after }
        Haptics.light()
        do {
            try await api.react(serverID, after.first { $0.userId == me }?.emoji)
        } catch {
            Log.network("ChatThread react: \(error)")
            if let now = messages.firstIndex(where: { $0.id == message.id }) {
                withAnimation(Motion.smooth) { messages[now].reactions = before }
            }
            Haptics.error()
        }
    }

    /// You, by id: who wrote what a reply quotes, and whose emoji is whose.
    func isMe(_ id: String?) -> Bool { id == me }

    // MARK: Typing

    /// The chat's private channel, while it's on screen.
    func startTyping() {
        // Not in a room: a typing signal would show who is reading quietly.
        guard channel == nil, !isRoom, let chatID else { return }
        let auth = api.db.auth
        let channel = RealtimeClient(privateChannel: "chat:\(chatID)",
                                     tokenProvider: { try? await auth.validAccessToken() })
        channel.onBroadcast = { [weak self] event, payload in
            guard event == "typing", let who = payload["who"] as? String else { return }
            self?.heardTyping(who.lowercased())
        }
        self.channel = channel
        channel.start()
    }

    func stopTyping() {
        channel?.stop()
        channel = nil
        for end in typingEnds.values { end.cancel() }
        typingEnds = [:]
        typing = []
    }

    /// You're typing: others hear it at most every `typingEvery` seconds. No words go with it.
    func typed(at now: Date = .now) {
        guard now.timeIntervalSince(lastTyping) >= Self.typingEvery else { return }
        lastTyping = now
        channel?.broadcast("typing", ["who": me])
    }

    func heardTyping(_ who: String) {
        guard who != me else { return }
        withAnimation(Motion.smooth) { _ = typing.insert(who) }
        typingEnds[who]?.cancel()
        typingEnds[who] = Task { [weak self] in
            try? await Task.sleep(for: Self.typingShows)
            guard !Task.isCancelled else { return }
            withAnimation(Motion.smooth) { _ = self?.typing.remove(who) }
        }
    }

    // MARK: What the screen asks

    /// The Event a reply can answer: the last message, from someone else (the mock's I'm in, Maybe, Can't).
    var answerable: FeedCardItem? {
        guard let last = messages.last, last.senderID != me, case .event(let card?) = last.content,
              !card.isOver(at: .now) else { return nil }
        return card
    }

    func isMine(_ message: ChatMessage) -> Bool { message.senderID == me }

    /// Blocked from a press: their words go at once, and the next read agrees.
    func dropMessages(from person: String) {
        let person = person.lowercased()
        withAnimation(Motion.smooth) { messages.removeAll { $0.senderID == person } }
    }
}

extension ChatMessage {
    var card: FeedCardItem? {
        if case .event(let card) = content { card } else { nil }
    }

    /// An Event or a post: a card of its own, never joined to the bubbles around it.
    var isCard: Bool {
        switch content {
        case .event, .post: true
        case .text, .photo: false
        }
    }

    /// What a reply to it quotes: its words, "Photo", its Event's title or its post's words.
    var quote: ChatQuote {
        switch content {
        case .text(let words): ChatQuote(senderId: senderID, kind: "text", name: sender?.displayName, body: words, answers: serverID)
        case .photo: ChatQuote(senderId: senderID, kind: "photo", name: sender?.displayName, answers: serverID)
        case .event(let card): ChatQuote(senderId: senderID, kind: "event", name: sender?.displayName, body: card?.title, answers: serverID)
        case .post(let post): ChatQuote(senderId: senderID, kind: "post", name: sender?.displayName, body: post?.words, answers: serverID)
        }
    }
}

/// Chat's words, in one place (BP app five-tabs 05). Working words.
enum ChatWords {
    /// A row's line in Messages: what it says, who said it in a group, "You:" for yours.
    static func preview(_ chat: Chat) -> String {
        let said: String = switch chat.lastKind {
        case "photo": "Sent a photo"
        case "event": "Sent an Event"
        case "post": "Sent a post"
        default: chat.lastBody ?? ""
        }
        if chat.lastMine { return "You: \(said)" }
        if chat.lastHost == true { return "Host: \(said)" }
        if chat.kind != .direct, let name = chat.lastSender?.split(separator: " ").first { return "\(name): \(said)" }
        return said
    }

    /// When, for VoiceOver, said whole: "3 days ago" (the short one is `DateHelpers.ago`).
    static func agoSpoken(_ date: Date) -> String {
        date.timeIntervalSinceNow > -60 ? "now" : date.formatted(.relative(presentation: .numeric, unitsStyle: .wide))
    }

    /// A chat's stamp between messages, in capitals as Instagram's: TODAY 9:12 AM, YESTERDAY 6:46 PM, SUNDAY 1:30 PM,
    /// then the date.
    static func stamp(_ date: Date, now: Date = .now) -> String {
        let days = Town.days(from: date, to: now)
        let day = days == 0 ? "Today" : days == 1 ? "Yesterday" : Town.format(date, days < 7 ? "EEEE" : "MMMd")
        return "\(day) \(Town.clock(date))".uppercased()
    }

    /// A stamp goes before a message 15 minutes or more after the last, and before the first.
    static func needsStamp(_ message: ChatMessage, after last: ChatMessage?) -> Bool {
        guard let last else { return true }
        return message.at.timeIntervalSince(last.at) >= 15 * 60
    }

    /// Over a reply: who answered whom. `quoted` is nil for yourself; a name is a whole name, of which the first is said.
    static func replied(mine: Bool, by name: String?, to quoted: String?, quotedMine: Bool, sameSender: Bool) -> String {
        let first = { (whole: String?) in whole?.split(separator: " ").first.map(String.init) ?? "someone" }
        if mine { return quotedMine ? "You replied to yourself" : "You replied to \(first(quoted))" }
        if quotedMine { return "\(first(name)) replied to you" }
        if sameSender { return "\(first(name)) replied" }
        return "\(first(name)) replied to \(first(quoted))"
    }

    /// The quoted words: a text's, "Photo", an Event's title, or that it's gone.
    static func quoted(_ quote: ChatQuote) -> String {
        if quote.gone { return "Message unavailable" }
        switch quote.kind {
        case "photo": return "Photo"
        case "event": return quote.body ?? "Event"
        case "post": return quote.body.flatMap { $0.isEmpty ? nil : $0 } ?? "Post"
        default: return quote.body ?? ""
        }
    }

    /// What the server's refusals mean to whoever tapped.
    static func refused(_ error: Error) -> String? {
        guard let message = (error as? SupabaseError)?.message else { return nil }
        switch message {
        case "chat_limit": return "You've sent a lot of new messages today. Try again tomorrow."
        case "chat_not_available", "chat_not_member": return "This person can't get messages right now."
        case "chat_waiting": return "You can write more once they accept."
        case "chat_text_only": return "You can send photos and Events once they accept."
        case "chat_event_gone": return "That Event is no longer available."
        case "chat_not_going": return "You're not in this chat anymore."
        case "chat_slow_down": return "You're sending a lot. Try again in a few minutes."
        default: return nil
        }
    }
}

#if DEBUG
extension ChatThread {
    /// INVENTED, for `-group-admin chat|chat-empty` (BP app start-a-group 14): the sample Group's chat, read and sent
    /// on this phone only. Six messages among the sample neighbours, two of them yours and one an Event; none for
    /// `empty`.
    static func sample(api: ChatAPI, book: ChatBook, club: String, empty: Bool, long: Bool = false,
                       now: Date = .now) -> ChatThread {
        let thread = ChatThread(api: api, me: "sample:me", chat: Chat.sampleGroupID, book: book, club: club)
        thread.sample = true
        thread.joined = true
        thread.loaded = true
        guard !empty else { return thread }
        let marlene = Neighbor.samples.first { $0.displayName == "Marlene Ostendorf" }
        let dale = Neighbor.samples.first { $0.displayName == "Dale Brunner" }
        let card = DailyEvent.suggestionSamples(on: now).first?.item
        func said(_ id: String, _ who: Neighbor?, _ content: ChatMessage.Content, minutes: Double) -> ChatMessage {
            ChatMessage(id: "sample-\(id)", serverID: "sample-\(id)", senderID: who?.id.lowercased() ?? "sample:me",
                        content: content, at: now.addingTimeInterval(-minutes * 60), sender: who)
        }
        thread.messages = [
            said("1", dale, .text("Quilt squares are all cut. Forty of them!"), minutes: 95),
            said("2", dale, .text("Bringing them Tuesday"), minutes: 94),
            said("3", nil, .text("Amazing. I'll bring the iron"), minutes: 60),
            said("4", nil, .event(card), minutes: 59),
            said("5", marlene, .text("Count me in for that"), minutes: 3),
            said("6", marlene, .text(long ? Self.sampleLong : "Who's bringing the good scissors Tuesday?"), minutes: 2),
        ]
        return thread
    }

    /// INVENTED, for `-group-admin chat-long`: someone else's 1,000-letter message, whose hold is cut to fit (break-it 04).
    static let sampleLong = String(repeating: "Quilting this Tuesday at the library, bring scissors, pins, an iron if you have one, and any fabric you can spare. ", count: 9)
}

extension Chat {
    static let sampleGroupID = "sample-chat"

    /// The sample Group's chat on your list, for `-group-admin chat` (unread, so the tab's dot shows on Details) and
    /// `chat-empty` (nothing said yet); nil for anything else.
    static func sampleGroup(_ state: String?) -> Chat? {
        guard state == "chat" || state == "chat-empty" || state == "chat-long" else { return nil }
        let said = state != "chat-empty"
        return Chat(chatId: sampleGroupID, kind: .club, name: nil, others: [], lastKind: "text",
                    lastBody: said ? "Who's bringing the good scissors Tuesday?" : nil, lastMine: false,
                    lastSender: said ? "Marlene Ostendorf" : nil,
                    lastAt: ISO8601DateFormatter().string(from: Date.now.addingTimeInterval(said ? -120 : 0)), unread: said,
                    request: false, waiting: false, event: nil, lastHost: nil, isHost: nil, lights: nil, clubId: "sample-group")
    }

    /// INVENTED, for `-chat-samples`: six chats with the sample neighbours and the Daily samples' Events, newest first,
    /// three unread, as the Friends tab's Chats and Going chats show them (BP app friends 11).
    static func samples(now: Date) -> [Chat] {
        let friends = Neighbor.samples.filter { $0.relation == .friends }
        let events = DailyEvent.suggestionSamples(on: now).map(\.item)
        func card(_ id: String) -> FeedCardItem? {
            guard var item = events.first(where: { $0.id == id }) else { return nil }
            item.friendsGoing = friends.map { FeedFriend(name: $0.firstName, photo: $0.avatarUrl.flatMap(URL.init(string:))) }
            return item
        }
        func ago(_ minutes: Double) -> String { DateHelpers.timestampString(now.addingTimeInterval(-minutes * 60)) }
        func chat(_ id: String, _ kind: Kind, name: String? = nil, others: [Neighbor] = [], body: String,
                  sender: String? = nil, mine: Bool = false, minutes: Double, unread: Bool,
                  event: String? = nil, club: String? = nil) -> Chat {
            Chat(chatId: "sample-chat-\(id)", kind: kind, name: name, others: others, lastKind: "text", lastBody: body,
                 lastMine: mine, lastSender: sender, lastAt: ago(minutes), unread: unread, request: false, waiting: false,
                 event: event.map { ChatEvent(card: card($0)) }, lastHost: false, isHost: false, lights: unread,
                 clubId: club)
        }
        return [
            chat("run", .club, name: "St. Joe Run Club", body: "Who's in for Thursday?", sender: "Maya Lind", minutes: 2,
                 unread: true, club: "sample-club-run"),
            chat("trivia", .going, body: "Saving a table by the window", sender: "Sam Rivera", minutes: 14, unread: true,
                 event: "daily-s6"),
            chat("marlene", .direct, others: [friends[1]], body: "are you going saturday?", sender: "Marlene Ostendorf",
                 minutes: 60, unread: true),
            chat("three", .group, others: friends, body: "ok see you there", sender: "Dale Brunner", minutes: 60 * 26,
                 unread: false),
            chat("art", .going, body: "they have donuts again", sender: "Dale Brunner", minutes: 60 * 50, unread: false,
                 event: "daily-s5"),
            chat("sam", .direct, others: [friends[0]], body: "thanks!", mine: true, minutes: 60 * 74, unread: false),
        ]
    }
}
#endif
