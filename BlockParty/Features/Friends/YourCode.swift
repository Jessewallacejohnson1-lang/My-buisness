//
//  YourCode.swift
//  Block Party — Your code (BP app docs/plans/friends, ticket 07): the last button on the Friends
//  card opens Apple's sheet with your photo, name, Neighbor since and a QR code of your link. A
//  neighbour points their iPhone camera at it and lands on your page with Add friend; Scan a code
//  opens Apple's own scanner (VisionKit), asking for the camera only then; Share sends a picture
//  of the code with the invite words.
//
//  References: Strava's and LinkedIn's QR code pages and BeReal's scanner (BP app
//  references/friends-tab-ideas/refs). The sheet's sizes are the draft Jesse approved on
//  2026-10-21; mock Jesse said yes to on 2026-10-29: https://claude.ai/artifact/FQ4mw4QbZvGYq8SzTshGvE
//
//  The code holds the website's `/n/<id>`, which opens the app for people who have it (Associated
//  Domains, BP app backlog 10) and the website for people who don't. `userID(from:)` still reads
//  the app link (`blockparty://neighbor/<id>`) of codes made before 2026-11-30.
//

import AVFoundation
import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit
import Vision
import VisionKit

extension FriendsMetric {
    // The approved draft (BP app references/friends-tab-ideas/mock.html, "your code").
    static let codeTop: CGFloat = 41
    static let codeFace: CGFloat = 88
    static let codeFaceRing: CGFloat = 3
    static let codeNameTop: CGFloat = 12
    static let codeSinceTop: CGFloat = 2
    static let codeCardTop: CGFloat = 26
    static let codeCard: CGFloat = 260
    static let codeCardRadius: CGFloat = 28
    static let code: CGFloat = 212
    /// Pixels a module, and white modules round the code for Share.
    static let codeScale: CGFloat = 12
    static let codeMargin: CGFloat = 4
    static let codeHintTop: CGFloat = 18
    static let codeActsTop: CGFloat = 26
    static let codeActsGap: CGFloat = 10
    static let codeBottom: CGFloat = 16
    /// The scanner's pill, over the camera.
    static let scanPill: CGFloat = 44
    static let scanPillSide: CGFloat = 18
    static let scanPillBottom: CGFloat = 40
    /// How long the pill stays up.
    static let scanPillHold: Duration = .seconds(2)
}

/// What a code holds, and the picture of it.
nonisolated enum YourCode {
    static let scheme = "blockparty"
    static let host = "neighbor"
    /// The website's form, which the code holds.
    static let webHost = "blockpartymn.com"
    static let webHosts: Set<String> = [webHost, "www.\(webHost)"]
    static let webPath = "n"

    /// Your link, the code's words.
    static func link(for userID: String) -> URL {
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = webHost
        parts.path = "/\(webPath)/\(userID.lowercased())"
        return parts.url!
    }

    /// The neighbour a link names, as a lowercase id: the app link or the website's `/n/<id>`.
    /// Anything else, and any id that isn't one, is nil: a scanned code is anyone's words.
    static func userID(from url: URL) -> String? { id(in: url, appHost: host, webPath: webPath) }

    /// The lowercase id a Block Party link names, `blockparty://<appHost>/<id>` or the website's `/<webPath>/<id>`:
    /// a neighbour's, or a Group's (`GroupLink`, start-a-group 07).
    static func id(in url: URL, appHost: String, webPath: String) -> String? {
        let path = url.pathComponents.filter { $0 != "/" }
        let id: String? = switch url.scheme?.lowercased() {
        case scheme: url.host()?.lowercased() == appHost && path.count == 1 ? path[0] : nil
        case "https": webHosts.contains(url.host()?.lowercased() ?? "") && path.count == 2 && path[0] == webPath ? path[1] : nil
        default: nil
        }
        return id.flatMap(UUID.init(uuidString:)).map { $0.uuidString.lowercased() }
    }

    static func userID(from scanned: String) -> String? {
        URL(string: scanned.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap(userID(from:))
    }

    /// The QR code of `url`, black on white with `margin` modules of white round it, `scale`
    /// pixels a module. Drawn with no smoothing, it stays sharp at any size.
    static func image(for url: URL, scale: CGFloat = 1, margin: CGFloat = 0) -> UIImage? {
        let qr = CIFilter.qrCodeGenerator()
        qr.message = Data(url.absoluteString.utf8)
        qr.correctionLevel = "M"
        guard let code = qr.outputImage else { return nil }
        let size = code.extent.insetBy(dx: -margin, dy: -margin)
        let framed = code.composited(over: CIImage(color: .white).cropped(to: size))
            .transformed(by: CGAffineTransform(translationX: margin, y: margin).scaledBy(x: scale, y: scale))
        guard let cg = CIContext().createCGImage(framed, from: framed.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

/// What Scan a code read: a neighbour's code, or a Group's (its link, start-a-group 07). Anything else is nil.
nonisolated enum ScannedCode: Equatable {
    case neighbor(String)
    case group(String)

    init?(_ words: String) {
        guard let url = URL(string: words.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
        if let id = GroupLink.groupID(from: url) {
            self = .group(id)
        } else if let id = YourCode.userID(from: url) {
            self = .neighbor(id)
        } else {
            return nil
        }
    }
}

/// A neighbour's code from the iPhone camera, kept from the moment it opens until the tabs can open
/// its page (BP app codebase-health-2 15). In memory only: if iOS closes the app first it's
/// forgotten, and they scan again (Jesse, 2026-11-06).
nonisolated struct WaitingCode {
    private(set) var id: String?
    /// Opened with no account, so the friend request goes by itself once they have one. Someone
    /// who already had an account taps Add friend (Jesse, 2026-11-06).
    private(set) var hadNoAccount = false
    /// A Group's link (start-a-group 07): its page once the tabs are up.
    private(set) var group: String?
    /// An Event's link (share-sheet 03): its page once the tabs are up.
    private(set) var event: String?
    /// A chat an alert named (notifications 02): it opens once the tabs are up.
    private(set) var chat: String?
    /// The bell (a comment's alert) or Town (a post's review), from an alert (notifications 03).
    private(set) var page: Push.Tap?

    /// `signedOut`: the launch has looked and found no account. While it's still looking that's
    /// false, and `foundNoAccount` puts it right.
    /// Whether the URL was a neighbour's code, a Group's link or an Event's; anything else is let go.
    @discardableResult
    mutating func opened(_ url: URL, signedOut: Bool) -> Bool {
        if let read = GroupLink.groupID(from: url) {
            group = read
            return true
        }
        if let read = EventLink.eventID(from: url) {
            event = read
            return true
        }
        guard let read = YourCode.userID(from: url) else { return false }
        id = read
        // Nothing shows that it was caught, so they may scan again once they have an account.
        hadNoAccount = hadNoAccount || signedOut
        return true
    }

    /// The launch finished looking and found no account.
    mutating func foundNoAccount() {
        if id != nil { hadNoAccount = true }
    }

    /// The neighbour to open now, once. Nothing until `ready`, and it stays till then.
    mutating func take(ready: Bool) -> (id: String, addFriend: Bool)? {
        guard ready, let id else { return nil }
        let taken = (id: id, addFriend: hadNoAccount)
        self.id = nil
        hadNoAccount = false
        return taken
    }

    /// The Group to open now, once. Nothing until `ready`, and it stays till then.
    mutating func takeGroup(ready: Bool) -> String? {
        guard ready, let group else { return nil }
        self.group = nil
        return group
    }

    /// The Event to open now, once. Nothing until `ready`, and it stays till then.
    mutating func takeEvent(ready: Bool) -> String? {
        guard ready, let event else { return nil }
        self.event = nil
        return event
    }

    mutating func openChat(_ id: String) { chat = id }

    /// The bell or Town, from an alert; any other tap has its own place above.
    mutating func openPage(_ tap: Push.Tap) { if tap == .bell || tap == .town || tap == .you { page = tap } }

    /// The page to open now, once. Nothing until `ready`, and it stays till then.
    mutating func takePage(ready: Bool) -> Push.Tap? {
        guard ready, let page else { return nil }
        self.page = nil
        return page
    }

    /// The chat to open now, once. Nothing until `ready`, and it stays till then.
    mutating func takeChat(ready: Bool) -> String? {
        guard ready, let chat else { return nil }
        self.chat = nil
        return chat
    }

    /// An account ended: what it was waiting for isn't the next person's.
    mutating func forget() { self = WaitingCode() }
}

/// You, as your code shows you.
struct CodeOwner: Equatable {
    var id: String
    var name: String
    var avatarUrl: String?
    /// "October 2026".
    var since: String?

    #if DEBUG
    /// INVENTED, for `-town-samples`: a neighbour on a bundled town photo.
    static let sample = CodeOwner(id: "6f1c2a9e-3b4d-4e8f-9a1b-2c3d4e5f6a7b", name: "Jordan Ahn",
                                  avatarUrl: Bundle.main.url(forResource: "sju-arboretum-trail", withExtension: "jpg")?.absoluteString,
                                  since: "March 2026")
    #endif
}

/// Your code in Apple's sheet (`CodeSheet`). Scan a code opens the scanner over it; a neighbour or a Group found
/// there closes both and `open` pushes their page.
struct YourCodeSheet: View {
    let open: (any Hashable) -> Void
    @Environment(ProfileModel.self) private var model
    @ObservedObject private var auth = AuthStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var scanning = false

    private var owner: CodeOwner? {
        #if DEBUG
        if Supabase.app.mode != .live { return .sample }
        #endif
        return auth.userId.map { CodeOwner(id: $0, name: model.displayName, avatarUrl: model.avatarUrl, since: model.sinceLabel) }
    }

    var body: some View {
        CodeSheet(name: owner?.name, line: owner?.since.map { "Neighbor since \($0)" },
                  link: owner.map { YourCode.link(for: $0.id) }, label: "Your code", hint: "Let a neighbor scan this.") {
            Avatar(avatarUrl: owner?.avatarUrl, size: FriendsMetric.codeFace, outlined: true)
                .overlay(FaceShape().strokeBorder(Hue.surface, lineWidth: FriendsMetric.codeFaceRing))
        } buttons: { share in
            Button { scanning = true } label: {
                CodeAction(word: "Scan a code", glyph: "viewfinder", ink: true)
            }
            .buttonStyle(.press(.squish))
            if let share {
                let image = Image(uiImage: share)
                ShareLink(item: image, message: Text(FriendsInvite.message),
                          preview: SharePreview("Your code", image: image)) {
                    CodeAction(word: "Share", glyph: "square.and.arrow.up", ink: false)
                }
                .buttonStyle(.press(.squish))
            }
        }
        .task { if !model.loaded { await model.read() } }
        .fullScreenCover(isPresented: $scanning) {
            CodeScanner(me: owner?.id) { found in
                scanning = false
                dismiss()
                open(found)
            }
        }
    }
}

/// A code in Apple's sheet, as tall as what it holds: a face in its own white ring, a name, a line under it, the QR
/// code of `link` on its white card, a hint, and the buttons, given the code framed in white for Share. Your code's,
/// and a Group's (start-a-group 07).
struct CodeSheet<Face: View, Buttons: View>: View {
    /// nil (or empty) until they arrive: a space keeps the sheet as tall from the start.
    let name: String?
    let line: String?
    let link: URL?
    /// What VoiceOver calls the code.
    let label: String
    let hint: String
    @ViewBuilder let face: () -> Face
    @ViewBuilder let buttons: (_ share: UIImage?) -> Buttons

    @State private var height: CGFloat = 640
    /// The code, drawn once for the card and once framed in white for Share.
    @State private var codes: (card: UIImage, share: UIImage)?

    var body: some View {
        VStack(spacing: 0) {
            face()
                .mapFloatShadow()
            Text(name.flatMap { $0.isEmpty ? nil : $0 } ?? " ")
                .font(.display(26))
                .foregroundStyle(Hue.ink)
                .lineLimit(1)
                .padding(.top, FriendsMetric.codeNameTop)
                .padding(.horizontal, FriendsMetric.inviteSide)
                .accessibilityAddTraits(.isHeader)
            Text(line ?? " ")
                .font(.sans(13))
                .foregroundStyle(Hue.inkSecondary)
                .padding(.top, FriendsMetric.codeSinceTop)
            code
                .padding(.top, FriendsMetric.codeCardTop)
            Text(hint)
                .font(.sans(15))
                .foregroundStyle(Hue.inkSecondary)
                .padding(.top, FriendsMetric.codeHintTop)
            HStack(spacing: FriendsMetric.codeActsGap) { buttons(codes?.share) }
                .padding(.top, FriendsMetric.codeActsTop)
                .padding(.horizontal, FriendsMetric.inviteSide)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, FriendsMetric.codeTop)
        .padding(.bottom, FriendsMetric.codeBottom)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Hue.paper)
        .task(id: link) {
            guard let link else { codes = nil; return }
            if let card = YourCode.image(for: link),
               let share = YourCode.image(for: link, scale: FriendsMetric.codeScale, margin: FriendsMetric.codeMargin) {
                codes = (card, share)
            }
        }
    }

    /// The code on its white card. It says nothing to VoiceOver but what it is.
    private var code: some View {
        RoundedRectangle(cornerRadius: FriendsMetric.codeCardRadius, style: .continuous)
            .fill(Hue.surface)
            .overlay {
                RoundedRectangle(cornerRadius: FriendsMetric.codeCardRadius, style: .continuous)
                    .strokeBorder(Hue.hairline, lineWidth: FriendsMetric.hairline)
            }
            .shadow(color: Hue.ink.opacity(0.08), radius: 15, y: 8)
            .overlay {
                if let picture = codes?.card {
                    Image(uiImage: picture)
                        .interpolation(.none)
                        .resizable()
                        .frame(width: FriendsMetric.code, height: FriendsMetric.code)
                }
            }
            .frame(width: FriendsMetric.codeCard, height: FriendsMetric.codeCard)
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isImage)
    }

}

/// A pill under a code: ink, or the light fill.
struct CodeAction: View {
    let word: String
    let glyph: String
    let ink: Bool

    var body: some View {
        Label(word, systemImage: glyph)
            .font(.displaySemi(17))
            .foregroundStyle(ink ? Hue.surface : Hue.ink)
            .frame(maxWidth: .infinity)
            .frame(height: FriendsMetric.invite)
            .background(Capsule().fill(ink ? Hue.ink : Hue.fill))
    }
}

/// Scan a code: Apple's scanner over the whole screen, our white round X over it. A Block Party
/// code is read (`get_neighbor`) and hands back that neighbour; a Group's code hands back the Group from the Groups
/// you can see (`get_groups`); any other code, or one naming nobody you can find, shows the pill for a moment and
/// the scanner keeps looking.
struct CodeScanner: View {
    /// Your own id: your own code finds nothing.
    let me: String?
    /// A `Neighbor` or a `TownGroup`, for the shell's stack.
    let found: (any Hashable) -> Void

    enum Camera { case asking, ready, off, missing }
    private typealias Round = EventPage.Metric

    @State private var camera = Camera.asking
    @State private var pill: String?
    @State private var reading = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(GroupsModel.self) private var groups

    var body: some View {
        ZStack(alignment: .topLeading) {
            switch camera {
            case .asking: Hue.ink.ignoresSafeArea()
            case .ready: Scanner(seen: seen).ignoresSafeArea()
            case .off:
                Hue.paper.ignoresSafeArea()
                ContactsNote(glyph: "camera", title: "Camera is off",
                             line: "Allow BlockParty to use the camera to scan a neighbor's code.",
                             button: "Allow in Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .frame(maxHeight: .infinity)
            case .missing:
                Hue.paper.ignoresSafeArea()
                ContactsNote(glyph: "camera", title: nil, line: "This iPhone can't scan codes.")
                    .frame(maxHeight: .infinity)
            }
            // The Event page's white round button, where its back sits.
            EventPage.circleButton(glyph: Image(systemName: "xmark"), label: "Close") { dismiss() }
                .padding(.leading, Round.inset - (Round.tapBox - Round.button) / 2)
                .padding(.top, Round.buttonTop - (Round.tapBox - Round.button) / 2)
        }
        .overlay(alignment: .bottom) {
            if let pill {
                Text(pill)
                    .font(.sansSemibold(15))
                    .foregroundStyle(Hue.ink)
                    .padding(.horizontal, FriendsMetric.scanPillSide)
                    .frame(height: FriendsMetric.scanPill)
                    .background(Capsule().fill(Hue.surface).mapFloatShadow())
                    .padding(.bottom, FriendsMetric.scanPillBottom)
                    .transition(.opacity.combined(with: .offset(y: reduceMotion ? 0 : 12)))
            }
        }
        .animation(Motion.snappy, value: pill)
        .task(id: pill) {
            guard pill != nil else { return }
            try? await Task.sleep(for: FriendsMetric.scanPillHold)
            pill = nil
        }
        .task { camera = await Self.askCamera() }
    }

    /// The camera, asked for here and nowhere else. A simulator has no scanner.
    private static func askCamera() async -> Camera {
        guard DataScannerViewController.isSupported else { return .missing }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return .ready
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .video) ? .ready : .off
        default: return .off
        }
    }

    private func seen(_ words: String) {
        guard !reading else { return }
        guard let code = ScannedCode(words) else {
            say("Not a BlockParty code")
            return
        }
        let id: String
        switch code {
        case .group(let group):
            return seenGroup(group)
        case .neighbor(let neighbor):
            id = neighbor
        }
        guard id != me?.lowercased() else {
            say("That's your code")
            return
        }
        reading = true
        Task {
            defer { reading = false }
            do {
                if let neighbor = try await Neighbor.read(id) {
                    Haptics.success()
                    found(neighbor)
                } else {
                    say("Not a BlockParty code")
                }
            } catch {
                say(FeedStateCopy.retryMessage)
            }
        }
    }

    /// A Group's code: its page, read fresh; one you can't see yet (pending, and you weren't invited) says so.
    private func seenGroup(_ id: String) {
        reading = true
        Task {
            defer { reading = false }
            guard let all = await groups.read(fresh: true) else { return say(FeedStateCopy.retryMessage) }
            if let group = all.first(where: { $0.id.lowercased() == id }) {
                Haptics.success()
                found(group)
            } else {
                say("This group isn't ready yet")
            }
        }
    }

    private func say(_ words: String) {
        Haptics.error()
        pill = words
        AccessibilityNotification.Announcement(words).post()
    }
}

/// VisionKit's scanner for QR codes, with Apple's own box round what it sees and its guidance.
private struct Scanner: UIViewControllerRepresentable {
    let seen: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])],
                                                qualityLevel: .balanced, recognizesMultipleItems: false,
                                                isHighFrameRateTrackingEnabled: false, isPinchToZoomEnabled: true,
                                                isGuidanceEnabled: true, isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        // A turn late, once it's in the window (swift-traps.md, UIKit inside SwiftUI).
        Task { try? scanner.startScanning() }
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.seen = seen
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(seen: seen) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var seen: (String) -> Void
        init(seen: @escaping (String) -> Void) { self.seen = seen }

        func dataScanner(_ scanner: DataScannerViewController, didAdd added: [RecognizedItem], allItems: [RecognizedItem]) {
            for case .barcode(let code) in added {
                if let words = code.payloadStringValue { seen(words) }
            }
        }
    }
}

extension Neighbor {
    /// One neighbour by id (`get_neighbor`); nil for nobody you can find.
    static func read(_ id: String) async throws -> Neighbor? {
        try await CommunityAPI(.app).getNeighbor(id)
    }
}
