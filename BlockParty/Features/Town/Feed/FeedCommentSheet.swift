//
//  FeedCommentSheet.swift
//  Block Party — a post's comments (BP app backlog 38; Jesse's yes at Check-in 1, 2026-11-21, mock
//  https://claude.ai/artifact/PS7c9ZLvGzf2cy44NBgCgH beside Instagram's, references/comments-work/ig-sheet-medium.jpg).
//  Apple's sheet at 70% and full, under Instagram's thin handle and centred title, no X. Each comment is a 32 pt
//  photo, the name and its age, the words, and Reply; pressed and held, Apple's menu: Reply, Report, Delete (Delete asks
//  "Delete comment?" first in Apple's list, Jesse's pick, BP app break-it 42). A tap on the photo or the name opens who
//  wrote it (BP app backlog 179). Your comment shows at once as "Posting…" and stays when the check says yes; a no takes it out
//  and puts the words back with the reason in red.
//

import SwiftUI

struct FeedCommentSheet: View {
    let thread: CommentThread

    @Environment(RealLifeActions.self) private var actions: RealLifeActions?
    @Environment(FriendsBook.self) private var book: FriendsBook?
    @Environment(SearchModel.self) private var search: SearchModel?
    @Environment(ProfileModel.self) private var me: ProfileModel?
    @Environment(\.hostOpener) private var opener
    /// The person whose own profile the post stands on.
    @Environment(\.postsOf) private var postsOf
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var draft = ""
    /// The `@` names picked into `draft`; those still in the words go with it.
    @State private var names: [AtName] = []
    @State private var selection: TextSelection?
    @State private var refusal: CommentRefusal?
    /// Report's question, thanks and failure in the sheet, over the comments (codebase-health-5 09).
    @State private var reporter = Reporter()
    /// The comment "Delete comment?" is asking about, by its id.
    @State private var deleting: String?
    /// A tap opened a page: a second one while the sheet goes down opens nothing more.
    @State private var leaving = false
    @FocusState private var typing: Bool

    /// Instagram's sheet, measured (references/comments-work, 393 pt wide).
    private enum Metric {
        static let header: CGFloat = 71
        static let grabberTop: CGFloat = 16
        static let grabber = CGSize(width: 34, height: 2.5)
        static let titleTop: CGFloat = 28
        static let photo: CGFloat = 32
        static let photoGap: CGFloat = 8
        static let rowLeading: CGFloat = 12
        static let rowTrailing: CGFloat = 16
        /// Half the 16 pt between two comments on each side of a row, so a held one lifts even.
        static let rowSide: CGFloat = 8
        /// The name line's touch area over its words: the row above's Reply reaches 6 pt into this row, and a low tap on it
        /// must never open this row's writer.
        static let nameUp: CGFloat = 2
        static let listTop: CGFloat = 2
        static let listBottom: CGFloat = 20
        /// "No comments yet" and the failed note, under the list's top.
        static let noteTop: CGFloat = 88
        static let me: CGFloat = 44
        static let field: CGFloat = 42
        static let send = CGSize(width: 50, height: 31)
        static let side: CGFloat = 16
        /// The reason lines up with the field's words: past your photo and its gap.
        static let reasonLeading: CGFloat = 52
        static let limit = 500
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            list
            composer
        }
        .background(Hue.surface)
        .presentationDetents([.fraction(0.7), .large])
        .presentationDragIndicator(.hidden)
        .presentationBackground(Hue.surface)
        .task { await thread.load() }
        .reports(reporter)
    }

    // MARK: - Header

    private var header: some View {
        ZStack(alignment: .top) {
            // Instagram's #A8A8A8 on white: the secondary ink at 60%.
            Capsule()
                .fill(Hue.inkSecondary.opacity(0.6))
                .frame(width: Metric.grabber.width, height: Metric.grabber.height)
                .padding(.top, Metric.grabberTop)
                .accessibilityHidden(true)
            Text(CommentCopy.title)
                .font(.displaySemi(16))
                .foregroundStyle(Hue.ink)
                .padding(.top, Metric.titleTop)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, minHeight: Metric.header, alignment: .top)
        .overlay(alignment: .bottom) { Rectangle().fill(Hue.hairline).frame(height: 1) }
    }

    // MARK: - List

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if thread.loading && thread.comments.isEmpty {
                        CommentListSkeleton()
                    } else if thread.failed {
                        PageNote.failed { await thread.load() }
                            .padding(.top, Metric.noteTop)
                    } else if thread.comments.isEmpty {
                        empty
                    } else {
                        ForEach(thread.comments) { comment in
                            row(comment).id(comment.id)
                        }
                    }
                }
                .padding(.top, Metric.listTop)
                .padding(.bottom, Metric.listBottom)
                .animation(reduceMotion ? nil : Motion.smooth, value: thread.comments)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: thread.comments.last?.id) { _, newest in
                guard let newest, thread.comments.last?.posting == true else { return }
                withAnimation(reduceMotion ? nil : Motion.smooth) { proxy.scrollTo(newest, anchor: .bottom) }
            }
        }
    }

    private var empty: some View {
        VStack(spacing: 6) {
            Text(CommentCopy.empty)
                .font(.display(22))
                .foregroundStyle(Hue.ink)
            Text(CommentCopy.emptyLine)
                .font(.sans(14))
                .foregroundStyle(Hue.inkSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Metric.noteTop)
        .accessibilityElement(children: .combine)
    }

    private func row(_ comment: PostComment) -> some View {
        HStack(alignment: .top, spacing: Metric.photoGap) {
            Button { openWriter(comment) } label: {
                Avatar(comment.authorPhoto, size: Metric.photo)
                    .contentShape(Rectangle().inset(by: (Metric.photo - PageMetric.tapMin) / 2))
            }
            .buttonStyle(.press(.squish))
            .allowsHitTesting(!comment.posting)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Button { openWriter(comment) } label: {
                    nameLine(comment)
                        // Never down over the words, where an @name or a #tag may be.
                        .padding(.top, Metric.nameUp)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.press(.dim))
                .padding(.top, -Metric.nameUp)
                .allowsHitTesting(!comment.posting)
                // The row reads as one; who wrote it opens from its actions.
                .accessibilityRepresentation { nameLine(comment) }
                Text(PostWords.attributed(comment.body, names: comment.atNames, tags: !comment.posting))
                    .font(.sans(15))
                    .lineSpacing(2)
                    .foregroundStyle(Hue.ink)
                    .tint(Hue.link)
                    .fixedSize(horizontal: false, vertical: true)
                    .environment(\.openURL, OpenURLAction { url in
                        guard let target = PostWords.target(url, names: comment.atNames) else { return .discarded }
                        open(target)
                        return .handled
                    })
                if !comment.posting && canComment {
                    Button { reply(comment) } label: {
                        Text(CommentCopy.reply)
                            .font(.sansSemibold(13))
                            .foregroundStyle(Hue.inkSecondary)
                            .padding(.vertical, 14)
                            .padding(.trailing, 16)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.press(.dim))
                    .padding(.top, -10)
                    .padding(.bottom, -14)
                    .accessibilityHidden(true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, Metric.rowLeading)
        .padding(.trailing, Metric.rowTrailing)
        .padding(.vertical, Metric.rowSide)
        .opacity(comment.posting ? 0.5 : 1)
        .background(Hue.surface)
        .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contextMenu { if !comment.posting { menu(comment) } }
        .confirmationDialog("Delete comment?",
                            isPresented: Binding { deleting == comment.id } set: { if !$0 { deleting = nil } },
                            titleVisibility: .visible) {
            Button(CommentCopy.delete, role: .destructive) { delete(comment) }
            Button("Cancel", role: .cancel) {}
        }
        .accessibilityElement(children: .combine)
        .accessibilityActions {
            if !comment.posting { menu(comment) }
            if !comment.posting && opener != nil {
                Button(PostWords.label(.name(comment.writer))) { openWriter(comment) }
            }
            // Each link, for VoiceOver: the row reads as one, so a double tap can't reach them (as a post's words).
            ForEach(PostWords.targets(comment.body, names: comment.atNames, tags: !comment.posting), id: \.self) { target in
                Button(PostWords.label(target)) { open(target) }
            }
        }
    }

    private func nameLine(_ comment: PostComment) -> some View {
        Text("\(Text(comment.author.name).font(.sansSemibold(13)).foregroundStyle(Hue.ink)) \(Text(age(comment)).foregroundStyle(Hue.inkSecondary))")
            .font(.sans(13))
            .multilineTextAlignment(.leading)
    }

    @ViewBuilder private func menu(_ comment: PostComment) -> some View {
        if canComment {
            Button(CommentCopy.reply, systemImage: "arrowshape.turn.up.left") { reply(comment) }
        }
        if canComment && !comment.mine {
            Button(CommentCopy.report, systemImage: "exclamationmark.circle") {
                reporter.asking = ReportAsk(writer: comment.author.neighbor) { [thread] in
                    try await thread.report(comment, $0)
                }
            }
        }
        if comment.canDelete {
            Button(CommentCopy.delete, systemImage: "trash", role: .destructive) { deleting = comment.id }
        }
    }

    private func age(_ comment: PostComment) -> String {
        comment.posting ? CommentCopy.posting : DateHelpers.ago(comment.createdAt)
    }

    // MARK: - Composer

    /// Anonymous accounts read but don't write (Jesse's decision 2).
    private var canComment: Bool {
        // `-town-posts-place`: the box shows on the samples, to shoot its words (break-it 26).
        if LaunchFlags.has(.townPostsPlace) { return true }
        return actions?.hasAccount == true && AuthStore.shared.userId != nil
    }

    @ViewBuilder private var composer: some View {
        if canComment {
            VStack(spacing: 0) {
                if let at, case let found = candidates(at.query), !found.isEmpty {
                    AtRow(candidates: found) { pick($0, replacing: at.range) }
                        .transition(.opacity)
                }
                Rectangle().fill(Hue.hairline).frame(height: 1)
                VStack(alignment: .leading, spacing: 8) {
                    if let refusal {
                        Text(refusal.words)
                            .font(.sans(13))
                            .foregroundStyle(refusal.red ? Hue.declined : Hue.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.leading, Metric.reasonLeading)
                            .transition(.opacity)
                    }
                    HStack(spacing: 8) {
                        Avatar(me?.avatarUrl.flatMap(URL.init(string:)), size: Metric.me)
                        field
                    }
                }
                .padding(.horizontal, Metric.side)
                .padding(.vertical, 10)
            }
            .background(Hue.surface)
            .animation(reduceMotion ? nil : Motion.snappy, value: refusal)
        }
    }

    private var field: some View {
        HStack(alignment: .bottom, spacing: 4) {
            TextField(thread.placeholder(me: AuthStore.shared.userId), text: $draft, selection: $selection, axis: .vertical)
                .font(.sans(15))
                .foregroundStyle(Hue.ink)
                .lineLimit(1...5)
                .focused($typing)
                .padding(.vertical, 11)
                .accessibilityLabel("Add a comment")
                .onChange(of: draft) { was, now in
                    if now.count > Metric.limit { draft = String(now.prefix(Metric.limit)) }
                    if !was.isEmpty { refusal = nil }
                }
            if canSend {
                Button(action: send) {
                    Image(systemName: "arrow.up")
                        .font(.sansSemibold(15))
                        .foregroundStyle(Hue.surface)
                        .frame(width: Metric.send.width, height: Metric.send.height)
                        .background(Hue.ink, in: Capsule())
                        .padding(.vertical, (Metric.field - Metric.send.height) / 2)
                        // 44 pt to the finger: a point past the field's edge above and below.
                        .contentShape(Rectangle().inset(by: -1))
                }
                .buttonStyle(.press(.squish))
                .accessibilityLabel("Post")
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 5)
        .frame(minHeight: Metric.field)
        .overlay { RoundedRectangle(cornerRadius: Metric.field / 2, style: .continuous).strokeBorder(Hue.hairline) }
        .animation(reduceMotion ? nil : Motion.snappy, value: canSend)
    }

    private var canSend: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    // MARK: - @ names

    /// The `@` typed before the cursor.
    private var at: (range: Range<String.Index>, query: String)? {
        guard typing, case .selection(let range)? = selection?.indices, range.isEmpty else { return nil }
        return AtTyping.typed(draft, cursor: range.upperBound, picked: names)
    }

    /// The thread's people first, then your friends, then the places with a page.
    private func candidates(_ query: String) -> [AtCandidate] {
        let people = thread.people(me: AuthStore.shared.userId)
        let ids = Set(people.map(\.name.id))
        let friends = AtCandidate.friends(book?.friends ?? []).filter { !ids.contains($0.name.id) }
        return AtTyping.matches(query, friends: people + friends,
                                places: AtCandidate.places(NewEventPlaces.ordered(search?.items ?? [])))
    }

    private func pick(_ candidate: AtCandidate, replacing range: Range<String.Index>) {
        Haptics.light()
        let typed = candidate.name.typed + " "
        draft.replaceSubrange(range, with: typed)
        if !names.contains(candidate.name) { names.append(candidate.name) }
        let end = draft.index(range.lowerBound, offsetBy: typed.count)
        selection = TextSelection(insertionPoint: end)
    }

    // MARK: - Acts

    /// "@Ana " at the start of the box, the cursor after it.
    private func reply(_ comment: PostComment) {
        let name = comment.writer
        if !draft.contains(name.typed) { draft = name.typed + " " + draft }
        if !names.contains(name) { names.append(name) }
        selection = TextSelection(insertionPoint: draft.endIndex)
        typing = true
    }

    private func send() {
        let body = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty, let id = AuthStore.shared.userId else { return }
        let kept = names.filter { body.contains($0.typed) }
        draft = ""
        names = []
        refusal = nil
        Haptics.light()
        let person = TownPost.Person(id: id, name: me?.displayName.isEmpty == false ? me?.displayName ?? "" : "You")
        let photo = me?.avatarUrl.flatMap(URL.init(string:))
        Task {
            guard let said = await thread.send(body, names: kept, me: person, photo: photo) else { return }
            // Words typed since stay; the box was empty, so these go back.
            if draft.isEmpty {
                draft = body
                names = kept
            }
            refusal = said
            Haptics.error()
        }
    }

    private func delete(_ comment: PostComment) {
        Haptics.light()
        Task {
            if !(await thread.delete(comment)) {
                refusal = CommentRefusal(words: CommentCopy.deleteFailed)
                Haptics.error()
            }
        }
    }

    /// A name or a #tag in a comment opens its page, as in a post's words, and the sheet goes down over it.
    private func open(_ target: PostWords.Target) {
        guard !leaving, let opener, opener.openWords(target) else { return }
        leaving = true
        dismiss()
    }

    /// Who wrote it: their profile, on the photo the comment has, and the sheet goes down over it. On their own
    /// profile's posts you are there already, so only the sheet goes.
    private func openWriter(_ comment: PostComment) {
        let row = FollowRow(targetType: .profile, targetId: comment.author.id, name: comment.author.name, kind: nil,
                            picture: comment.authorPhoto?.absoluteString, pictureKind: nil)
        guard !leaving, let opener, opener.opens(row) else { return }
        leaving = true
        if row.targetId != postsOf { opener.open(row) }
        dismiss()
    }
}

private extension PostComment {
    /// Who wrote it, as an `@` name.
    var writer: AtName { AtName(kind: .user, id: author.id, name: author.name) }
}

/// Three comment-shaped placeholders in the row's own layout: a 32 pt photo, the name line and two lines of words.
struct CommentListSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<3, id: \.self) { _ in
                HStack(alignment: .top, spacing: 8) {
                    FaceShape().fill(Hue.fill).frame(width: 32, height: 32)
                    VStack(alignment: .leading, spacing: 5) {
                        SkeletonLine(widthFraction: 0.3, height: 12)
                        SkeletonLine(widthFraction: 0.9, height: 14)
                        SkeletonLine(widthFraction: 0.5, height: 14)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 12)
                .padding(.trailing, 16)
                .padding(.vertical, 8)
            }
        }
        .shimmering()
        .accessibilityLabel("Loading comments")
    }
}
