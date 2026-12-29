//
//  FeedCommentState.swift
//  Block Party — a post's comments as its card and sheet hold them (BP app backlog 38), and a News's (BP app news 03):
//  the list, oldest first; the pill's count, which agrees with it until a newer read counts otherwise (BP app break-it
//  29); a comment of yours on its way ("Posting…") until the check answers.
//

import Foundation
import Observation

/// What the box says after a comment didn't go up: a turned-down one's reason in red, anything else in grey. The
/// words go back in the box with it.
struct CommentRefusal: Equatable {
    let words: String
    var red = false
}

@MainActor @Observable
final class CommentThread {
    /// The post's or the News's id.
    let id: String
    /// Who posted it, for the box's "Add a comment for …" and a reply's `@`; a News has nobody (news 03).
    let poster: TownPost.Person?
    let posterPhoto: URL?
    /// Posted as a Place or an Organizer's page (`TownPost.host`): `poster` is the page, and the box says its whole name.
    let place: Bool
    /// You run that Place (`TownPost.runs`): the post is your own.
    let runs: Bool
    /// On a News: its comments go up by its `news_id`.
    let news: Bool
    /// The count the newest read sent, until the sheet reads.
    private var given: Int
    /// Once the sheet has read: how many more shown comments a read since then counted than the list holds (fewer:
    /// below zero), until the sheet reads again.
    private var unread = 0
    private(set) var comments: [PostComment] = []
    private(set) var loading = false
    /// The last read failed with nothing read before it.
    private(set) var failed = false
    /// Read once: from then on the pill counts the list.
    private(set) var loaded = false
    @ObservationIgnored private let api: CommunityAPI

    init(post: TownPost, api: CommunityAPI) {
        id = post.id
        poster = post.poster
        posterPhoto = post.posterPhoto
        place = post.host != nil
        runs = post.runs
        news = false
        given = post.comments
        self.api = api
    }

    init(news item: TownNews, api: CommunityAPI) {
        id = item.id
        poster = nil
        posterPhoto = nil
        place = false
        runs = false
        news = true
        given = item.comments
        self.api = api
    }

    /// One per post while the app runs, so a card the feed lays out again, or a second card of the same post, keeps
    /// the count the sheet left.
    private static var kept: [String: CommentThread] = [:]

    static func existing(_ post: String) -> CommentThread? { kept[post] }

    static func of(_ post: TownPost, api: @autoclosure () -> CommunityAPI) -> CommentThread {
        kept(post.id) { CommentThread(post: post, api: api()) }
    }

    static func of(_ news: TownNews, api: @autoclosure () -> CommunityAPI) -> CommentThread {
        kept(news.id) { CommentThread(news: news, api: api()) }
    }

    private static func kept(_ id: String, _ make: () -> CommentThread) -> CommentThread {
        if let thread = kept[id] { return thread }
        let thread = make()
        kept[id] = thread
        return thread
    }

    /// The pill's number: the shown ones, the feed's count until the sheet has read them, and after it whatever a
    /// newer read counted.
    var count: Int { loaded ? max(0, shown + unread) : given }

    private var shown: Int { comments.filter { !$0.posting }.count }

    /// A fresh read's posts (a Town refresh, a Profile's or a #tag's posts, a post by its link, the bell, Liked, the
    /// Community tab): each one whose comments were opened says the read's count from then on, with no sheet opening
    /// (BP app break-it 29, 52). Yours still on its way counts on top as it lands. Only from a read that worked and
    /// whose function sends the count: a missing count reads as 0 and would wipe a right number.
    static func read(posts: [TownPost]) {
        for post in posts { kept[post.id]?.read(post.comments) }
    }

    static func read(news: [TownNews]) {
        for story in news { kept[story.id]?.read(story.comments) }
    }

    private func read(_ count: Int) {
        if loaded { unread = count - shown } else { given = count }
    }

    func load() async {
        loading = true
        do {
            let read = try await api.postComments(id)
            // Yours still on their way stay at the bottom.
            comments = read + comments.filter { $0.posting && !read.map(\.id).contains($0.id) }
            #if DEBUG
            if LaunchFlags.has(.commentPosting), !comments.contains(where: \.posting) {
                comments.append(PostComment(id: "sample-posting", body: "Count us in next time #JoeTownNights",
                                            createdAt: Date(), author: .init(id: "sample:you", name: "You"), mine: true,
                                            posting: true))
            }
            #endif
            loaded = true
            unread = 0
            failed = false
        } catch {
            failed = comments.isEmpty
            Log.network("CommentThread.load: \(error)")
        }
        loading = false
    }

    /// Your comment goes in at the bottom at once as "Posting…", then the check: shown, it stays (nil); anything
    /// else takes it out and says why.
    func send(_ body: String, names: [AtName], me: TownPost.Person, photo: URL?) async -> CommentRefusal? {
        let id = UUID().uuidString.lowercased()
        comments.append(PostComment(id: id, body: body, createdAt: Date(), author: me, authorPhoto: photo, atNames: names,
                                    mine: true, canDelete: true, posting: true))
        let check = await api.sendComment(id: id, post: self.id, body: body, atNames: names, news: news)
        switch check {
        case .shown:
            if let i = comments.firstIndex(where: { $0.id == id }) {
                comments[i].posting = false
                comments[i].createdAt = Date()
            }
            return nil
        case .declined(let why):
            comments.removeAll { $0.id == id }
            return CommentRefusal(words: CommentCopy.declined(why), red: true)
        case .busy:
            comments.removeAll { $0.id == id }
            return CommentRefusal(words: CommentCopy.busy)
        case .noAnswer:
            comments.removeAll { $0.id == id }
            return CommentRefusal(words: CommentCopy.noAnswer)
        }
    }

    /// Out at once; back where it was if the delete fails.
    func delete(_ comment: PostComment) async -> Bool {
        guard let i = comments.firstIndex(where: { $0.id == comment.id }) else { return true }
        comments.remove(at: i)
        do {
            try await api.deleteComment(comment.id)
            return true
        } catch {
            comments.insert(comment, at: min(i, comments.count))
            Log.network("CommentThread.delete: \(error)")
            return false
        }
    }

    func report(_ comment: PostComment, _ reason: ReportReason) async throws {
        try await api.reportComment(comment.id, reason: reason)
    }

    /// The box's words for `me`: "Add a comment…" on a News, your own post and a post of a Place you run.
    func placeholder(me: String?) -> String {
        CommentCopy.placeholder(poster: runs || poster?.id == me ? nil : poster?.name, place: place)
    }

    /// Who a reply's `@` offers before your friends: the poster (a post's) and everyone who wrote here, newest writer
    /// first, never you. Never a Place that posted it: `AtName.Kind.user` would open no page, and the `@` row offers
    /// places itself (BP app break-it 26).
    func people(me: String?) -> [AtCandidate] {
        var seen: Set<String> = [me ?? ""]
        var out: [AtCandidate] = []
        let writers = comments.reversed().filter { !$0.posting }.map { ($0.author, $0.authorPhoto) }
        let posted: [(TownPost.Person, URL?)] = place ? [] : poster.map { [($0, posterPhoto)] } ?? []
        for (person, photo) in writers + posted where seen.insert(person.id).inserted {
            out.append(AtCandidate(name: AtName(kind: .user, id: person.id, name: person.name),
                                   picture: .person(photo?.absoluteString)))
        }
        return out
    }
}

/// The sheet's words (Mobbin: Instagram's, backlog 38).
enum CommentCopy {
    static let title = "Comments"
    static let empty = "No comments yet"
    static let emptyLine = "Start the conversation."
    static let posting = "Posting…"
    static let reply = "Reply"
    static let report = "Report"
    static let delete = "Delete"
    static let noAnswer = "Couldn't post that. Try again."
    static let busy = "You've hit today's limit."
    static let deleteFailed = "Couldn't delete that. Try again."

    /// "Add a comment for Marlene", or "Add a comment…" on your own post (the mock's two). A Place's whole name:
    /// "Add a comment for Bad Habit Brewing", never its first word (BP app break-it 26).
    static func placeholder(poster: String?, place: Bool = false) -> String {
        guard let poster, let name = place ? poster : poster.split(separator: " ").first.map(String.init),
              !name.isEmpty else { return "Add a comment…" }
        return "Add a comment for \(name)"
    }

    /// The check's one reason, after "Not posted." (the mock's "Not posted. Keep it kind: …").
    static func declined(_ why: String) -> String { "Not posted. \(why)" }
}
