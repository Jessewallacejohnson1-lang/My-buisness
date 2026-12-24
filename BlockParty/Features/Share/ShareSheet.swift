//
//  ShareSheet.swift
//  Block Party — the share sheet (BP app share-sheet 01): Hypelist's, on Apple's own sheet.
//
//  Measured off Hypelist's (BP app `references/share-sheet/SPEC.md`): the sheet's top 88 pt down the screen, "Share",
//  the story card in two looks you swipe between, the second at 85% off to the side; then the people an Event goes to,
//  a line, and the apps. Jesse picked each at Check-in 1 (mock https://claude.ai/artifact/C367X4f1gs9PMKJ5SniSLW).
//

import SwiftUI
import UIKit

/// The share window's root: nothing of its own, only Apple's sheet over the app.
struct ShareHost: View {
    @ObservedObject private var center = ShareCenter.shared

    var body: some View {
        Color.clear
            .ignoresSafeArea()
            .sheet(isPresented: $center.showing, onDismiss: center.sheetGone) {
                if let payload = center.payload {
                    ShareSheet(payload: payload, height: center.sheetHeight)
                        .environment(center.groups)
                }
            }
    }
}

struct ShareSheet: View {
    let payload: SharePayload
    /// Whether the people row shows: an Event or a post (backlog 73), shared by someone signed in.
    private let withPeople: Bool
    /// The sheet's height: Hypelist's, top 88 pt down the screen, when the people row shows; else it ends just under
    /// the apps (Jesse at Check-in 2).
    private let height: CGFloat

    @ObservedObject private var center = ShareCenter.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var photo: CGImage?
    /// With no photo, its mark's logo or profile picture; `markFailed` once it couldn't load (its first letter).
    @State private var markPicture: CGImage?
    @State private var markFailed = false
    @State private var colour: UInt32?
    @State private var look: Int? = 0
    @State private var list: ChatSendList?
    @State private var detent: PresentationDetent
    @State private var copied = false
    @State private var saved = false
    @State private var sending = false
    @State private var failures = 0
    @State private var homeBar: CGFloat = 0

    @State private var searchOpen = false
    @State private var pickerDetent: PresentationDetent

    init(payload: SharePayload, height room: CGFloat) {
        let center = ShareCenter.shared
        var account = AuthStore.shared.isSignedIn && !AuthStore.shared.isAnonymous
        #if DEBUG
        // The sample screens' people, so Send to can be photographed with no account (`-town-samples -chat-samples`).
        account = account || (Supabase.app.mode.samples && LaunchFlags.has(.chatSamples))
        #endif
        let people = payload.sends != nil && center.chats != nil && center.friends != nil && account
        let height = people ? room : min(room, ShareMetric.peopleTop + ShareMetric.rowFoot)
        self.payload = payload
        self.withPeople = people
        self.height = height
        _detent = State(initialValue: .height(height))
        // No photo: a logo's own colour from the start, as the held card lifted it.
        _colour = State(initialValue: payload.story.photo == nil ? payload.story.mark.colour : nil)
        _markPicture = State(initialValue: payload.story.photo == nil ? ShareCard.cachedMark(payload.story.mark) : nil)
        _pickerDetent = State(initialValue: .height(Self.pickerHeight(height)))
    }

    /// The colour look and the pale one; a flyer that says its own name has no look, so one card (Jesse, framed-card 05),
    /// counted from the start so the row never loses the card it shows when the flyer lands.
    private var looks: [ShareLook] { payload.story.bare ? [.colour(colour)] : [.colour(colour), .pale(colour)] }

    var body: some View {
        sheet
            .presentationDetents(withPeople ? [.height(height), .large] : [.height(height)], selection: $detent)
            .presentationDragIndicator(.visible)
            .presentationBackground(Hue.surface)
            .task { await loadPhoto() }
            .task { await loadPeople() }
            // Search opens Send to on its own sheet over this one, as Instagram's share sheet stands (backlog 48):
            // swipe it down and the Share sheet is back.
            .sheet(isPresented: $searchOpen) {
                if let list {
                    ChatPicker(list: list) {
                        center.sent()
                    } grow: {
                        withAnimation(reduceMotion ? nil : Motion.sheet) { pickerDetent = .large }
                    }
                    .presentationDetents([.height(pickerHeight), .large], selection: $pickerDetent)
                    .presentationDragIndicator(.visible)
                    .presentationBackground(Hue.surface)
                }
            }
    }

    /// Send to's height: its top `ShareMetric.pickerTop` down the screen, Instagram's, on this phone.
    private var pickerHeight: CGFloat { Self.pickerHeight(height) }

    private static func pickerHeight(_ height: CGFloat) -> CGFloat {
        max(0, height + ShareMetric.sheetTop - ShareMetric.pickerTop)
    }

    /// On a phone too short for Hypelist's layout (an iPhone SE, a mini), how far the rows move up: first out of
    /// the space under the card, then out of the card's own size, so the apps still fit.
    private var short: CGFloat {
        max(0, (list != nil ? ShareMetric.appsTop : ShareMetric.peopleTop) + ShareMetric.rowFoot - height)
    }

    private var cardScale: CGFloat {
        (ShareMetric.cardHeight - max(0, short - ShareMetric.gapGive)) / ShareMetric.cardHeight
    }

    private var sheet: some View {
        ZStack(alignment: .top) {
            Text("Share")
                .font(.displaySemi(17))
                .foregroundStyle(Hue.ink)
                .padding(.top, ShareMetric.titleTop)
                .accessibilityAddTraits(.isHeader)
            cards
                .scaleEffect(cardScale, anchor: .top)
                .padding(.top, ShareMetric.cardsTop)
            if list != nil {
                people
                    .padding(.top, ShareMetric.peopleTop - short)
                Hue.hairline
                    .frame(height: 1 / 3)
                    .padding(.top, ShareMetric.ruleTop - short)
            }
            apps
                .padding(.top, (list != nil ? ShareMetric.appsTop : ShareMetric.peopleTop) - short)
                .opacity(picking ? 0 : 1)
                .allowsHitTesting(!picking)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // Faces picked: Send to's charcoal Send rises where the apps were, Instagram's share sheet.
        .overlay(alignment: .bottom) {
            if picking {
                sendButton.transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : Motion.sheet, value: picking)
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { homeBar = $0 }
        // Not away mid-send: a Send that went closes the sheet, and one that failed shows here.
        .interactiveDismissDisabled(sending)
    }

    private var picking: Bool { list?.picked.isEmpty == false }

    private var sendButton: some View {
        Button(action: send) {
            Text("Send")
                .font(.displaySemi(ChatPicker.Metric.sendWords))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(MeetupPillStyle(height: ChatPicker.Metric.sendHeight, minWidth: 0))
        .disabled(sending)
        .turnBackShake(failures: failures, shakes: !reduceMotion)
        .padding(.horizontal, ChatPicker.Metric.sendSide)
        .padding(.bottom, ChatPicker.Metric.sendFoot - homeBar)
    }

    /// The row's picks, each in its own chat; the sheet closes with the Sent pill, or stays with what didn't go picked.
    private func send() {
        guard let list, !sending else { return }
        sending = true
        Task {
            let went = await list.sendPicked(words: "")
            sending = false
            if went {
                center.sent()
            } else {
                failures += 1
                AccessibilityNotification.Announcement("Couldn't send").post()
            }
        }
    }

    // MARK: The card, in two looks

    private var cards: some View {
        GeometryReader { proxy in
            ScrollView(.horizontal) {
                // Every card fits today's 385 pt: a shorter one sits in its middle, so the rows under it stay put
                // (framed-card 05).
                HStack(spacing: ShareMetric.cardGap) {
                    ForEach(looks.indices, id: \.self) { index in
                        ShareCard(story: markFailed ? payload.story.lettered : payload.story, look: looks[index],
                                  photo: photo, markPicture: markPicture)
                            .scrollTransition(.interactive, axis: .horizontal) { card, phase in
                                card.scaleEffect(1 - (1 - ShareMetric.sideScale) * min(1, abs(phase.value)))
                            }
                            .id(index)
                            .accessibilityLabel(looks.count == 1 ? payload.story.title
                                                : "\(payload.story.title), \(index == 0 ? "colour" : "light") card")
                    }
                }
                .frame(height: ShareMetric.cardHeight)
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, (proxy.size.width - ShareCard.size(payload.story, photo: photo).width) / 2,
                            for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $look)
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
        .frame(height: ShareMetric.cardHeight)
        .animation(reduceMotion ? nil : Motion.smooth, value: colour)
    }

    private func loadPhoto() async {
        guard payload.story.photo != nil else { return await loadMark() }
        let found = await ShareCard.firstPicture(payload.story)
        // The sheet went down mid-read: that is no failed photo.
        guard !Task.isCancelled else { return }
        if found.story != payload.story { center.show(found.story) }
        guard let image = found.photo else {
            // No photo of its loaded: its mark's face on its own colour, as a share that never had one.
            colour = found.story.mark.colour
            return await loadMark()
        }
        photo = image
        center.shownPhoto = image
        colour = ShareCard.colour(of: image, cancelled: payload.card?.cancelled == true)
    }

    /// No photo: its mark's picture, for the card and for what's sent.
    private func loadMark() async {
        if payload.story.mark.url != nil, markPicture == nil {
            markPicture = await ShareCard.markPicture(payload.story.mark)
            markFailed = markPicture == nil
        }
        center.shownMark = markPicture
    }

    // MARK: The people an Event goes to

    private func loadPeople() async {
        guard withPeople, let sends = payload.sends, let chats = center.chats, let book = center.friends else { return }
        let list = ChatSendList(sends: sends, friendsOnly: payload.post?.friendsOnly == true || payload.card?.friendsOnly == true, chats: chats, book: book)
        self.list = list
        await list.load(groups: center.groups, actions: center.actions)
    }

    private var people: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: ShareMetric.circleGap) {
                ShareRound(word: "Search", fill: Hue.fill) {
                    Image(systemName: "magnifyingglass").font(.glyph(ShareMetric.glyph, weight: .medium)).foregroundStyle(Hue.ink)
                } action: {
                    pickerDetent = .height(pickerHeight)
                    searchOpen = true
                }
                if let list, let targets = list.targets {
                    // A tap picks, as Send to's does (backlog 53): nothing goes until Send.
                    ForEach(targets) { target in
                        let on = list.picked.contains(target.id)
                        ShareRound(word: target.name, done: on) {
                            ChatTargetFace(target: target, size: ShareMetric.circle)
                        } action: {
                            withAnimation(reduceMotion ? nil : Motion.select) { list.toggle(target) }
                        }
                        .accessibilityLabel(target.name)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                } else {
                    HStack(spacing: ShareMetric.circleGap) {
                        ForEach(0..<4, id: \.self) { _ in
                            SkeletonBlock(cornerRadius: ShareMetric.circle * Radius.faceShare)
                                .frame(width: ShareMetric.circle, height: ShareMetric.circle)
                        }
                    }
                    .shimmering()
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Loading")
                }
            }
        }
        .contentMargins(.horizontal, ShareMetric.rowSide, for: .scrollContent)
        .scrollIndicators(.hidden)
        // The picks as Send was tapped are what go: none change mid-send.
        .allowsHitTesting(!sending)
    }

    // MARK: The apps

    private var apps: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: ShareMetric.circleGap) {
                ShareRound(word: copied ? "Copied" : "Copy link", dim: copied, fill: Hue.fill) {
                    Image(systemName: copied ? "checkmark" : "link")
                        .font(.glyph(ShareMetric.glyph - 2, weight: .semibold))
                        .foregroundStyle(Hue.ink)
                        .contentTransition(.symbolEffect(.replace))
                } action: {
                    center.copyLink()
                    copied = true
                }
                if center.canSendMessages {
                    ShareRound(word: "Messages") {
                        ZStack {
                            LinearGradient(colors: [Hue.messagesTop, Hue.messagesFoot], startPoint: .top, endPoint: .bottom)
                            Image(systemName: "message.fill").font(.glyph(ShareMetric.glyph, weight: .regular)).foregroundStyle(.white)
                        }
                    } action: { center.sendMessages() }
                }
                if center.onPhone(.whatsApp) {
                    ShareRound(word: "WhatsApp", fill: Hue.whatsApp) {
                        Image("WhatsApp").resizable().scaledToFit().frame(width: ShareMetric.glyph + 4).foregroundStyle(.white)
                    } action: { center.open(.whatsApp) }
                }
                if center.onPhone(.messenger) {
                    ShareRound(word: "Messenger") {
                        ZStack {
                            LinearGradient(colors: [Hue.messengerBlue, Hue.messengerPurple, Hue.messengerPink],
                                           startPoint: .bottomLeading, endPoint: .topTrailing)
                            Image("Messenger").resizable().scaledToFit().frame(width: ShareMetric.glyph + 4).foregroundStyle(.white)
                        }
                    } action: { center.open(.messenger) }
                }
                ShareRound(word: saved ? "Saved" : "Save image", dim: saved, fill: Hue.fill) {
                    Image(systemName: saved ? "checkmark" : "arrow.down.to.line")
                        .font(.glyph(ShareMetric.glyph - 2, weight: .semibold))
                        .foregroundStyle(Hue.ink)
                        .contentTransition(.symbolEffect(.replace))
                } action: {
                    Task { if await center.saveImage() { saved = true } }
                }
                ShareRound(word: "More", fill: Hue.fill) {
                    Image(systemName: "ellipsis").font(.glyph(ShareMetric.glyph, weight: .semibold)).foregroundStyle(Hue.ink)
                } action: { center.shareMore() }
            }
        }
        .contentMargins(.horizontal, ShareMetric.rowSide, for: .scrollContent)
        .scrollIndicators(.hidden)
        .animation(.easeInOut(duration: 0.18), value: copied)
        .animation(.easeInOut(duration: 0.18), value: saved)
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: ShareMetric.copiedHold)
            copied = false
        }
        .task(id: saved) {
            guard saved else { return }
            try? await Task.sleep(for: ShareMetric.copiedHold)
            saved = false
        }
    }
}

/// One round button: its picture in a 58.5 pt circle, its word 9 pt under it; a pick's check on its corner.
private struct ShareRound<Face: View>: View {
    let word: String
    var dim = false
    var done = false
    var fill: Color? = nil
    @ViewBuilder let face: () -> Face
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: ShareMetric.wordTop) {
                face()
                    .frame(width: ShareMetric.circle, height: ShareMetric.circle)
                    .background { if let fill { Circle().fill(fill) } }
                    .clipShape(Circle())
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "checkmark")
                            .font(.glyph(ShareMetric.badgeGlyph, weight: .bold))
                            .foregroundStyle(Hue.surface)
                            .frame(width: ShareMetric.badge, height: ShareMetric.badge)
                            .background(Circle().fill(Hue.ink))
                            .overlay(Circle().stroke(Hue.surface, lineWidth: ShareMetric.badgeRing))
                            .scaleEffect(done ? 1 : 0.01)
                            .opacity(done ? 1 : 0)
                    }
                Text(word)
                    .font(.sans(12))
                    .foregroundStyle(dim ? Hue.inkSecondary : Hue.ink)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(width: ShareMetric.wordWidth)
            }
            .frame(width: ShareMetric.circle)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press(.squish))
    }
}
