//
//  ChatAPI.swift
//  Block Party — chat's reads and writes (BP app five-tabs 05): the database's `get_chats`,
//  `get_chat_messages` and `send_chat_message` and friends, and photos in the private `chat-photos`
//  bucket, read through links signed for the people who can see them.
//

import Foundation

/// One line of Messages: a chat with a friend, a group of friends, everyone Going to an Event, or a Group's members.
struct Chat: Identifiable, Hashable, Decodable {
    /// `group`: friends you picked. `club`: a Group's own chat (five-tabs 07), the database's name for a Group.
    enum Kind: String, Decodable { case direct, group, going, club }

    let chatId: String
    let kind: Kind
    /// A group's name, when it was given one.
    let name: String?
    /// Everyone else in it, less anyone blocked or gone.
    let others: [Neighbor]
    var lastKind: String?
    var lastBody: String?
    var lastMine: Bool
    var lastSender: String?
    var lastAt: String
    var unread: Bool
    /// Waiting in your Requests.
    var request: Bool
    /// Yours is waiting in theirs: one message until they accept. It reads the same whether they've seen
    /// it, deleted it or it was kept from them.
    var waiting: Bool
    /// A Going chat's Event (five-tabs 06), the same card as everywhere.
    var event: ChatEvent?
    /// Its last word is the host's: the row says "Host:".
    var lastHost: Bool?
    /// You're its host: whatever you write is an update.
    var isHost: Bool?
    /// What may light the red dot: in a Going chat only an update, so a busy Event doesn't light the tab all day.
    var lights: Bool?
    /// A Group chat's Group.
    var clubId: String?

    var id: String { chatId }
    var card: FeedCardItem? { event?.card }

    /// Its Event's title, else its name, else who's in it: a friend's whole name, a group's first names.
    var title: String {
        if let card { return card.title }
        if let name { return name }
        if kind == .direct, let other = others.first { return other.displayName }
        return others.map(\.firstName).joined(separator: ", ")
    }

    var lastDate: Date { DateHelpers.timestamp(lastAt) ?? .distantPast }
}

/// A Going chat's Event. A card that won't decode leaves that row with no Event, never fails all of Messages.
struct ChatEvent: Hashable, Decodable {
    let card: FeedCardItem?

    init(from decoder: Decoder) { card = (try? UpcomingEvent(from: decoder)).map { FeedCardItem($0) } }

    init(card: FeedCardItem?) { self.card = card }
}

/// What a Going chat's or a Group chat's row asks. Whether you're in is the app's own to know, so this read can't
/// race Attend's or Join's write. `ask`: no birthday yet, so the row asks once. `hidden`: the row stays away.
nonisolated struct ChatAccess: Equatable, Decodable {
    enum State: String, Decodable {
        case open, hidden = "none", ask = "birthday"
    }

    let state: State
    let isHost: Bool
}

/// One message in a chat, sent or on its way.
struct ChatMessage: Identifiable, Hashable {
    enum Content: Hashable {
        case text(String)
        case photo(path: String?, width: Int, height: Int)
        /// nil: the Event is gone, or kept to adults from someone under 18.
        case event(FeedCardItem?)
        /// A neighbour's post (BP app backlog 73). nil: taken down, or one its reader can't see.
        case post(TownPost?)
    }

    /// `refused`: the server said no for a reason a retry can't change, so it offers none.
    enum State: Hashable { case sent, sending, failed, refused }

    /// The phone's id for it, the same before and after the server has it, so its bubble never jumps.
    let id: String
    /// The server's id, once it has it: what a report names.
    var serverID: String? = nil
    let senderID: String
    var content: Content
    var at: Date
    var state = State.sent
    /// Who wrote it, in a Going chat, where no list of people names them.
    var sender: Neighbor? = nil
    /// The host's: an update, drawn as a card.
    var host = false
    /// Everyone's emoji on it, one each, oldest first (BP app messages 03).
    var reactions: [ChatReaction] = []
    /// The message it answers, quoted over it.
    var reply: ChatQuote? = nil
}

/// One person's emoji on a message: one of `ChatLook.emoji`, one each.
nonisolated struct ChatReaction: Hashable, Decodable {
    let userId: String
    let emoji: String
}

/// The message a reply answers, as the reply quotes it: who wrote it and its words, a photo, or an Event's title.
/// `gone`: hidden since, or out of your sight.
nonisolated struct ChatQuote: Hashable, Decodable {
    var gone = false
    var senderId: String?
    var kind: String?
    /// Its writer's name, as the server has it; the page prefers the name it already shows.
    var name: String?
    var body: String?
    /// The server's id of the message it answers, on a reply sent from this phone: what a retry sends again.
    var answers: String?
}

/// What a message sends.
enum ChatDraft {
    case text(String)
    case photo(path: String, width: Int, height: Int)
    case event(String)
    /// A neighbour's post, by its id: the server tells it from an Event by its row.
    case post(String)
}

/// What a sent message came back as.
nonisolated struct ChatSent: Decodable {
    let chatId: String
    let id: String
    let createdAt: String
}

/// A reported message as the admin's review queue shows it.
nonisolated struct ReportedMessage: Identifiable, Equatable, Decodable {
    let id: String
    let senderName: String?
    let kind: String
    let body: String?
    let photoPath: String?
    let eventTitle: String?
    let reason: String
}

struct ChatAPI {
    let db: Supabase

    init(_ db: Supabase) { self.db = db }

    func chats() async throws -> [Chat] {
        try Self.chats(from: await db.rpc("get_chats"))
    }

    /// A row that won't read, such as a kind of chat a newer build made, leaves out only itself, never all of Messages.
    static func chats(from data: Data) throws -> [Chat] {
        struct Row: Decodable {
            let chat: Chat?
            init(from decoder: Decoder) { chat = try? Chat(from: decoder) }
        }
        return try Supabase.decode(data, as: [Row].self).compactMap(\.chat)
    }

    /// Newest first, as the server sends them; each Event's card is the same card as everywhere.
    func messages(_ chat: String, before: Date? = nil, limit: Int = 40) async throws -> [ChatMessage] {
        var args: [String: Any] = ["p_chat": chat, "p_limit": limit]
        if let before { args["p_before"] = DateHelpers.timestampString(before) }
        return try Self.messages(from: await db.rpc("get_chat_messages", args))
    }

    static func messages(from data: Data) throws -> [ChatMessage] {
        /// The card column: an Event's card, or a post's row as the Town feed sends it. Neither reads: nil, never the chat.
        struct Card: Decodable {
            let event: UpcomingEvent.Lenient?
            let post: TownPost?
            init(from decoder: Decoder) {
                event = UpcomingEvent.Lenient(from: decoder)
                if case .post(let post)? = (try? CommunityAPI.FeedRow(from: decoder))?.line { self.post = post } else { post = nil }
            }
        }
        struct Row: Decodable {
            let id: String
            let clientId: String
            let senderId: String
            let kind: String
            let body: String?
            let photoPath: String?
            let photoW: Int?
            let photoH: Int?
            let card: Card?
            let createdAt: String
            let sender: Neighbor?
            let host: Bool?
            let reply: ChatQuote?
            let reactions: [ChatReaction]?
        }
        return try Supabase.decode(data, as: [Row].self).compactMap { row in
            guard let at = DateHelpers.timestamp(row.createdAt) else { return nil }
            let content: ChatMessage.Content
            switch row.kind {
            case "text": content = .text(row.body ?? "")
            case "photo": content = .photo(path: row.photoPath, width: row.photoW ?? 1, height: row.photoH ?? 1)
            case "event": content = .event(row.card?.event?.value.map { FeedCardItem($0) })
            case "post": content = .post(row.card?.post)
            default: return nil
            }
            var reply = row.reply
            let quoted = reply?.senderId?.lowercased()
            reply?.senderId = quoted
            return ChatMessage(id: row.clientId.lowercased(), serverID: row.id, senderID: row.senderId.lowercased(),
                               content: content, at: at, sender: row.sender, host: row.host ?? false,
                               reactions: (row.reactions ?? []).map { ChatReaction(userId: $0.userId.lowercased(), emoji: $0.emoji) },
                               reply: reply)
        }
    }

    /// Sends into a chat, or to one person with none yet, which makes it. A retry with the same `client`
    /// is the same message. `reply`: the server's id of the message it answers.
    func send(chat: String?, to person: String?, client: String, reply: String? = nil, _ draft: ChatDraft) async throws -> ChatSent {
        var args: [String: Any] = ["p_chat": chat ?? NSNull(), "p_to": person ?? NSNull(), "p_client": client]
        if let reply { args["p_reply"] = reply }
        switch draft {
        case .text(let words): args["p_body"] = words
        case .photo(let path, let width, let height):
            args["p_photo"] = path
            args["p_w"] = width
            args["p_h"] = height
        case .event(let id), .post(let id): args["p_event"] = id
        }
        let rows: [ChatSent] = try Supabase.decode(await db.rpc("send_chat_message", args))
        guard let sent = rows.first else { throw SupabaseError(message: "The message didn't send.", status: nil) }
        return sent
    }

    /// A group of your friends, its id; it reaches them with its first message.
    func startGroup(_ members: [String], name: String?) async throws -> String {
        try Supabase.decode(await db.rpc("start_group_chat", ["p_members": members, "p_name": name ?? NSNull()]))
    }

    func goingAccess(_ event: String) async throws -> ChatAccess {
        let rows: [ChatAccess] = try Supabase.decode(await db.rpc("get_going_chat", ["p_event": event]))
        return rows.first ?? ChatAccess(state: .hidden, isHost: false)
    }

    func groupAccess(_ club: String) async throws -> ChatAccess {
        let rows: [ChatAccess] = try Supabase.decode(await db.rpc("get_group_chat", ["p_club": club]))
        return rows.first ?? ChatAccess(state: .hidden, isHost: false)
    }

    /// An Event's Going chat, opened: made with its first person in, and your Leave undone.
    func joinGoing(_ event: String) async throws -> String {
        try Supabase.decode(await db.rpc("join_going_chat", ["p_event": event]))
    }

    /// A Group's chat, opened: made with its first person in, and your Leave undone.
    func joinGroup(_ club: String) async throws -> String {
        try Supabase.decode(await db.rpc("join_group_chat", ["p_club": club]))
    }

    /// Your emoji on a message (its server id), or nil to take yours back.
    func react(_ message: String, _ emoji: String?) async throws {
        try await db.rpc("react_chat_message", ["p_message": message, "p_emoji": emoji ?? NSNull()])
    }

    func markRead(_ chat: String) async throws { try await db.rpc("mark_chat_read", ["p_chat": chat]) }
    func accept(_ chat: String) async throws { try await db.rpc("accept_chat", ["p_chat": chat]) }
    func decline(_ chat: String) async throws { try await db.rpc("decline_chat", ["p_chat": chat]) }
    func leave(_ chat: String) async throws { try await db.rpc("leave_chat", ["p_chat": chat]) }

    func report(message: String, reason: ReportReason) async throws {
        try await db.rpc("report_chat_message", ["p_message": message, "p_reason": reason.rawValue])
    }

    // MARK: Photos

    /// A photo in your own folder of the private bucket, where a message can name it; a retry told it's
    /// already there has what it came for.
    func uploadPhoto(_ jpeg: Data, id: String) async throws -> String {
        let path = "\(try db.userID.lowercased())/\(id).jpg"
        do {
            _ = try await db.upload(bucket: "chat-photos", path: path, jpeg, type: "image/jpeg")
        } catch let error as SupabaseError where error.alreadyThere {}
        return path
    }

    /// Links to read those photos for an hour, so a Block or a Hide reaches them soon; a path you can't
    /// see has none.
    func signedLinks(_ paths: [String]) async throws -> [String: URL] {
        try await db.signedLinks(bucket: "chat-photos", paths: paths, expires: 3600)
    }

    // MARK: The admin's review queue

    func reportedMessages() async throws -> [ReportedMessage] {
        try Supabase.decode(await db.rpc("get_chat_reports"))
    }

    /// Through the edge function, which also removes the photo of a deleted account once no open report names it.
    func resolve(report: String, hide: Bool) async throws {
        try await db.invoke("settle-chat-report", ["report": report, "hide": hide])
    }
}
