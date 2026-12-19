//
//  EditPlace.swift
//  Block Party — Edit page (BP app docs/plans/business-accounts, ticket 17; mock references/owner-edits-page, Jesse's yes
//  2026-12-12). A linked Owner opens it from Edit beside Post on their Place's page: Apple's sheet with Cancel, Edit page
//  and Save over a grouped form, as our own Edit group (`EditGroupSheet`): Photos (cover first, ✕ takes one off, ＋ adds
//  from Photos, drag to reorder), Logo, Kind, About, Hours, Phone and Links. Hours opens the week (OpenPhone's day list);
//  a day opens Days and times (Swarm's). Save puts every change live at once (`edit_place`), and the page shows it.
//

import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

/// What the sheet holds, and what Save sends.
nonisolated struct EditPlaceDraft: Equatable {
    /// One photo tile: one the Place has (`url`), or one just picked (its image waits in the sheet, by `id`).
    struct Photo: Equatable, Identifiable {
        let id: String
        var url: URL?
    }

    var photos: [Photo]
    /// A new logo was picked.
    var newLogo = false
    var kind: String
    var about: String
    var days: [[Range<Int>]]
    /// A seasonal place's first and last day open: kept as it was, never edited here.
    var season: PlaceHours.Season?
    var phone: String
    var website: String
    var instagram: String
    var facebook: String

    init(photos: [URL], kind: String?, about: String?, hours: PlaceHours?, phone: String?, links: [PlaceLink]) {
        self.photos = photos.map { Photo(id: $0.absoluteString, url: $0) }
        self.kind = kind ?? ""
        self.about = about ?? ""
        days = hours?.days ?? Array(repeating: [], count: 7)
        season = hours?.season
        self.phone = phone ?? ""
        func link(_ kind: String) -> String { Self.shown(links.first { $0.kind == kind }?.url ?? "") }
        website = link("website")
        instagram = link("instagram")
        facebook = link("facebook")
    }

    /// A link as the row shows it: "badhabitbeer.com", "facebook.com/badhabitbeer", no "https://www.".
    static func shown(_ url: String) -> String {
        var text = url.trimmingCharacters(in: .whitespacesAndNewlines)
        for head in ["https://", "http://"] where text.lowercased().hasPrefix(head) { text = String(text.dropFirst(head.count)) }
        if text.lowercased().hasPrefix("www.") { text = String(text.dropFirst(4)) }
        return text.hasSuffix("/") ? String(text.dropLast()) : text
    }

    /// A typed link as it is saved: "https://" in front when it has none.
    static func saved(_ typed: String) -> String {
        let text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return "" }
        return text.lowercased().hasPrefix("http://") || text.lowercased().hasPrefix("https://") ? text : "https://" + text
    }

    func clean(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var links: [PlaceLink] {
        [("website", website), ("facebook", facebook), ("instagram", instagram)].compactMap { kind, typed in
            let url = Self.saved(typed)
            return url.isEmpty ? nil : PlaceLink(kind: kind, url: url)
        }
    }

    /// Only what changed, as `edit_place` takes it; `uploaded` holds each new photo's address by tile, `logo` the new
    /// logo's. A new photo not yet sent is left out.
    func changes(from start: EditPlaceDraft, uploaded: [String: URL] = [:], logo: URL? = nil) -> [String: Any] {
        var out: [String: Any] = [:]
        if photos != start.photos {
            out["photos"] = photos.compactMap { ($0.url ?? uploaded[$0.id])?.absoluteString }
        }
        if newLogo, let logo { out["logo"] = logo.absoluteString }
        if clean(kind) != clean(start.kind) { out["category"] = clean(kind) }
        if clean(about) != clean(start.about) { out["about"] = clean(about) }
        if days != start.days { out["hours"] = PlaceHours(days: days, season: season).json() }
        if clean(phone) != clean(start.phone) { out["phone"] = clean(phone) }
        if links != start.links { out["links"] = links.map { ["kind": $0.kind, "url": $0.url] } }
        return out
    }

    func canSave(from start: EditPlaceDraft) -> Bool { self != start }

    /// The Hours row's value: the days it's closed ("Closed Mon"), or "Add" with no hours at all.
    static func summary(_ days: [[Range<Int>]]) -> String {
        let closed = days.indices.filter { days[$0].isEmpty }
        if closed.count == 7 { return "Add" }
        if closed.isEmpty { return "Open every day" }
        return "Closed " + closed.map { PlaceHours.shortDays[$0] }.joined(separator: ", ")
    }
}

extension PlaceHours {
    /// As `places.hours` keeps it: `{"sun": [["13:00", "19:00"]], …}`, a range past midnight ending the next day's time,
    /// the season kept.
    nonisolated func json() -> [String: Any] {
        func hhmm(_ m: Int) -> String { String(format: "%02d:%02d", m / 60, m % 60) }
        var out: [String: Any] = [:]
        for (i, key) in Self.keys.enumerated() {
            out[key] = days[i].map { [hhmm($0.lowerBound), hhmm($0.upperBound > Self.day ? $0.upperBound - Self.day : $0.upperBound)] }
        }
        if let season {
            out["season"] = [season.from, season.to].map { String(format: "%02d-%02d", $0 / 100, $0 % 100) }
        }
        return out
    }
}

struct EditPlaceSheet: View {
    let item: SearchItem
    /// The page as saved: it shows it at once.
    let saved: (SearchItem) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var start: EditPlaceDraft
    @State private var draft: EditPlaceDraft
    /// The photos just picked, by tile id.
    @State private var images: [String: UIImage] = [:]
    @State private var logo: UIImage?
    @State private var picks: [PhotosPickerItem] = []
    @State private var logoPick: PhotosPickerItem?
    @State private var saving = false
    @State private var failures = 0
    /// New photos already sent, by tile: a Save tried again doesn't send them twice.
    @State private var uploaded: [String: URL] = [:]
    /// The tile held up to move, how far it is from its spot, and how far the tiles already swapped took it.
    @State private var lifted: String?
    @State private var shift: CGFloat = 0
    @State private var moved: CGFloat = 0

    init(item: SearchItem, saved: @escaping (SearchItem) -> Void) {
        self.item = item
        self.saved = saved
        let draft = EditPlaceDraft(photos: item.photos.map(\.url), kind: item.sub, about: item.about, hours: item.hours,
                                   phone: nil, links: item.links)
        _start = State(initialValue: draft)
        _draft = State(initialValue: draft)
    }

    enum Metric {
        /// The mock's tiles: 112 x 150, 16 pt corners, 10 pt apart; ✕ 24 pt, 7 pt in; Cover 8 pt in.
        static let tile = CGSize(width: 112, height: 150)
        static let tileCorner: CGFloat = 16
        static let tileGap: CGFloat = 10
        static let remove: CGFloat = 24
        static let removeInset: CGFloat = 7
        static let coverInset: CGFloat = 8
        /// The Logo row's disc.
        static let logo: CGFloat = 56
        /// The links' marks.
        static let mark: CGFloat = 22
    }

    private enum Route: Hashable { case kind, about, hours }

    var body: some View {
        NavigationStack {
            form
                .navigationTitle("Edit page")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }.disabled(saving)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        if saving {
                            ProgressView()
                        } else {
                            Button("Save") { Task { await save() } }
                                .fontWeight(.semibold)
                                // Ink with white words once there's a change, as the mock's Save.
                                .buttonStyle(.borderedProminent)
                                .tint(Hue.ink)
                                .disabled(!draft.canSave(from: start))
                        }
                    }
                }
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .kind: TextPage(title: "Kind", prompt: "Brewery, bakery, hair salon", text: $draft.kind, most: 40)
                    case .about: TextPage(title: "About", prompt: "What people should know", text: $draft.about, most: 1000)
                    case .hours: HoursPage(days: $draft.days)
                    }
                }
        }
        .interactiveDismissDisabled(saving || draft != start)
        // The phone lands in its row once read; one typed first is kept.
        .task {
            guard let entry = item.entryId, let phone = await CommunityAPI(.app).placePhone(entry) else { return }
            if draft.phone == start.phone { draft.phone = phone }
            start.phone = phone
        }
        .onChange(of: picks) { _, items in
            guard !items.isEmpty else { return }
            Task {
                for item in items {
                    if let data = try? await item.loadTransferable(type: Data.self), let ui = UIImage(data: data) {
                        let id = UUID().uuidString
                        images[id] = await PhotoCrop.shrunk(ui)
                        withAnimation(reduceMotion ? nil : Motion.snappy) { draft.photos.append(.init(id: id)) }
                    }
                }
                picks = []
            }
        }
        .onChange(of: logoPick) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let ui = UIImage(data: data) {
                    logo = await PhotoCrop.shrunk(ui, side: 600)
                    draft.newLogo = true
                }
                logoPick = nil
            }
        }
    }

    private var form: some View {
        Form {
            Section("Photos") {
                photoRow
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section {
                PhotosPicker(selection: $logoPick, matching: .images, photoLibrary: .shared()) {
                    HStack(spacing: 14) {
                        logoDisc
                        Text("Logo").foregroundStyle(Hue.ink)
                        Spacer(minLength: 0)
                        Text("Change").foregroundStyle(Hue.inkSecondary)
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Change logo")
            }

            Section {
                NavigationLink(value: Route.kind) {
                    LabeledContent("Kind") { Text(draft.clean(draft.kind).isEmpty ? "Add" : draft.kind).lineLimit(1) }
                }
                NavigationLink(value: Route.about) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("About").foregroundStyle(Hue.ink)
                        Text(draft.clean(draft.about).isEmpty ? "Add" : draft.clean(draft.about))
                            .font(.sans(15))
                            .foregroundStyle(Hue.inkSecondary)
                            .lineLimit(1)
                    }
                }
                NavigationLink(value: Route.hours) {
                    LabeledContent("Hours", value: EditPlaceDraft.summary(draft.days))
                }
                LabeledContent("Phone") {
                    TextField("Add", text: $draft.phone)
                        .foregroundStyle(Hue.inkSecondary)
                        .keyboardType(.phonePad)
                        .textContentType(.telephoneNumber)
                        .multilineTextAlignment(.trailing)
                }
            }

            Section("Links") {
                linkField("WebsiteGlobe", "Add website", text: $draft.website)
                linkField("InstagramGlyph", "Add Instagram", text: $draft.instagram)
                linkField("FacebookLogo", "Add Facebook", text: $draft.facebook)
            }
        }
        .tint(Hue.ink)
        .disabled(saving)
        .turnBackShake(failures: failures, shakes: !reduceMotion)
    }

    /// The photos side by side, the first marked Cover, each with its ✕; the dashed ＋ last. A long press drags one to a
    /// new spot.
    private var photoRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Metric.tileGap) {
                ForEach(Array(draft.photos.enumerated()), id: \.element.id) { index, photo in
                    tile(photo, cover: index == 0)
                }
                PhotosPicker(selection: $picks, maxSelectionCount: 10, matching: .images, photoLibrary: .shared()) {
                    RoundedRectangle(cornerRadius: Metric.tileCorner, style: .continuous)
                        .fill(Hue.surface)
                        .overlay {
                            RoundedRectangle(cornerRadius: Metric.tileCorner, style: .continuous)
                                .strokeBorder(Hue.hairline, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        }
                        .overlay { Image(systemName: "plus").font(.glyph(26, weight: .light)).foregroundStyle(Hue.inkSecondary) }
                        .frame(width: Metric.tile.width, height: Metric.tile.height)
                }
                .buttonStyle(.press(.squish))
                .accessibilityLabel("Add photos")
            }
            .padding(.vertical, 4)
        }
        .scrollClipDisabled()
    }

    private func tile(_ photo: EditPlaceDraft.Photo, cover: Bool) -> some View {
        Group {
            if let image = images[photo.id] {
                Image(uiImage: image).resizable().scaledToFill()
            } else if let url = photo.url {
                FeedCardURLPhoto(url: url, loadingFill: Hue.fill)
            }
        }
        // A filled photo spills past its tile: it would take the next tile's ✕ tap.
        .allowsHitTesting(false)
        .frame(width: Metric.tile.width, height: Metric.tile.height)
        .background(Hue.fill)
        .clipShape(RoundedRectangle(cornerRadius: Metric.tileCorner, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: Metric.tileCorner, style: .continuous))
        // A long press lifts it and a drag moves it along, one tile at a time. Not Apple's drag and drop: inside a Form
        // row it took the ✕'s tap.
        .scaleEffect(lifted == photo.id ? 1.05 : 1)
        .offset(x: lifted == photo.id ? shift : 0)
        .zIndex(lifted == photo.id ? 1 : 0)
        .gesture(LongPressGesture(minimumDuration: 0.3).sequenced(before: DragGesture(minimumDistance: 0))
            .onChanged { value in
                guard case .second(true, let drag) = value else { return }
                if lifted != photo.id {
                    Haptics.light()
                    withAnimation(reduceMotion ? nil : Motion.snappy) { lifted = photo.id }
                }
                guard let drag else { return }
                moveLifted(photo.id, by: drag.translation.width)
            }
            .onEnded { _ in
                withAnimation(reduceMotion ? nil : Motion.snappy) { lifted = nil; shift = 0 }
                moved = 0
            })
        .overlay(alignment: .bottomLeading) {
            if cover {
                Text("Cover")
                    .font(.sansSemibold(12))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.black.opacity(0.55), in: Capsule())
                    .padding(Metric.coverInset)
            }
        }
        .overlay(alignment: .topTrailing) {
            Button {
                Haptics.light()
                withAnimation(reduceMotion ? nil : Motion.snappy) { draft.photos.removeAll { $0.id == photo.id } }
            } label: {
                Image(systemName: "xmark")
                    .font(.glyph(11, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: Metric.remove, height: Metric.remove)
                    .background(.black.opacity(0.55), in: Circle())
                    .padding(Metric.removeInset)
                    // 44 pt to the finger, the drawn circle where the mock has it.
                    .frame(width: 44, height: 44, alignment: .topTrailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.press(.squish))
            .accessibilityLabel("Remove photo")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(cover ? "Cover photo" : "Photo")
        .accessibilityAction(named: "Make cover") { move(photo.id, to: 0) }
        .accessibilityAction(named: "Move left") { move(photo.id, by: -1) }
        .accessibilityAction(named: "Move right") { move(photo.id, by: 1) }
    }

    /// VoiceOver's moves: a step either way, or to the front.
    private func move(_ id: String, by step: Int = 0, to spot: Int? = nil) {
        guard let at = draft.photos.firstIndex(where: { $0.id == id }) else { return }
        let to = min(max(spot ?? at + step, 0), draft.photos.count - 1)
        guard to != at else { return }
        draft.photos.insert(draft.photos.remove(at: at), at: to)
    }

    /// Past half a tile either way, the held photo swaps with the one beside it.
    private func moveLifted(_ id: String, by x: CGFloat) {
        let step = Metric.tile.width + Metric.tileGap
        guard let at = draft.photos.firstIndex(where: { $0.id == id }) else { return }
        let off = x - moved
        if off > step / 2, at < draft.photos.count - 1 {
            Haptics.selection()
            withAnimation(reduceMotion ? nil : Motion.snappy) { draft.photos.swapAt(at, at + 1) }
            moved += step
        } else if off < -step / 2, at > 0 {
            Haptics.selection()
            withAnimation(reduceMotion ? nil : Motion.snappy) { draft.photos.swapAt(at, at - 1) }
            moved -= step
        }
        shift = x - moved
    }

    @ViewBuilder private var logoDisc: some View {
        Group {
            if let logo {
                Image(uiImage: logo).resizable().scaledToFit().padding(6)
            } else if let mark = item.logo {
                CastLogo(logo: mark, side: Metric.logo - 8, strength: 0)
            } else {
                LetterDisc(initial: item.initial, side: Metric.logo)
            }
        }
        .frame(width: Metric.logo, height: Metric.logo)
        .background(Hue.surface, in: Circle())
        .clipShape(Circle())
        .overlay { Circle().strokeBorder(Hue.hairline, lineWidth: 1) }
    }

    private func linkField(_ mark: String, _ prompt: String, text: Binding<String>) -> some View {
        HStack(spacing: 12) {
            Group {
                if mark == "WebsiteGlobe" {
                    Image(systemName: "globe").font(.glyph(18)).foregroundStyle(Hue.weekday)
                } else {
                    Image(mark).resizable().scaledToFit()
                }
            }
            .frame(width: Metric.mark, height: Metric.mark)
            TextField(prompt, text: text)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
    }

    /// Sends the new photos and logo, then every change at once; the page shows them as the sheet closes.
    private func save() async {
        guard draft.canSave(from: start), !saving, let entry = item.entryId else { return }
        saving = true
        defer { saving = false }
        let api = CommunityAPI(.app)
        do {
            for photo in draft.photos where photo.url == nil && uploaded[photo.id] == nil {
                if let image = images[photo.id], let jpeg = ProfileModel.coverJPEG(image) {
                    uploaded[photo.id] = try await api.uploadPlaceFile(jpeg, entry: entry, type: "jpg")
                }
            }
            var logoURL: URL?
            if draft.newLogo, let logo, let png = logo.pngData() {
                logoURL = try await api.uploadPlaceFile(png, entry: entry, type: "png")
            }
            let changes = draft.changes(from: start, uploaded: uploaded, logo: logoURL)
            try await api.editPlace(entry, changes)
            saved(shown(uploaded: uploaded, logo: logoURL))
            Haptics.success()
            dismiss()
        } catch {
            Log.network("EditPlaceSheet: couldn't save \(entry): \(error)")
            Haptics.error()
            failures += 1
        }
    }

    /// The page as the server now has it.
    private func shown(uploaded: [String: URL], logo: URL?) -> SearchItem {
        var shown = item
        let old = Dictionary(item.photos.map { ($0.url, $0) }, uniquingKeysWith: { first, _ in first })
        shown.photos = draft.photos.compactMap { photo in
            guard let url = photo.url ?? uploaded[photo.id] else { return nil }
            return old[url] ?? PlacePicture(url: url, kind: .photo)
        }
        if let logo, let key = item.logo?.placeId ?? item.placeID {
            shown.logo = SearchLogo(placeId: key, row: .init(url: logo, hue: item.logo?.hue ?? 0,
                                                             chroma: item.logo?.chroma ?? false))
        }
        let kind = draft.clean(draft.kind), about = draft.clean(draft.about)
        if kind != draft.clean(start.kind) { shown.sub = kind.isEmpty ? nil : kind }
        shown.about = about.isEmpty ? nil : about
        let hours = PlaceHours(days: draft.days, season: draft.season)
        shown.hours = hours.days.allSatisfy(\.isEmpty) ? nil : hours
        shown.links = draft.links
        return shown
    }
}

/// Kind or About, a page of its own.
private struct TextPage: View {
    let title: String
    let prompt: String
    @Binding var text: String
    let most: Int

    var body: some View {
        Form {
            TextField(prompt, text: $text, axis: .vertical)
                .lineLimit(most > 100 ? 6... : 1...)
                .onChange(of: text) { _, typed in if typed.count > most { text = String(typed.prefix(most)) } }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The week, Sunday first, each day's hours in the page's own words (mock frame 3, OpenPhone's list). A tap opens Days and
/// times on that day.
private struct HoursPage: View {
    @Binding var days: [[Range<Int>]]
    @State private var editing: Int?

    var body: some View {
        List {
            Section {
                ForEach(0..<7, id: \.self) { day in
                    Button { editing = day } label: {
                        HStack {
                            Text(PlaceHours.longDays[day]).font(.sansSemibold(17)).foregroundStyle(Hue.ink)
                            Spacer(minLength: 8)
                            Text(PlaceHours.line(days[day])).foregroundStyle(Hue.inkSecondary).monospacedDigit()
                            Image(systemName: "chevron.right").font(.sansSemibold(13)).foregroundStyle(Hue.hairline)
                        }
                        .contentShape(Rectangle())
                    }
                    .accessibilityLabel("\(PlaceHours.longDays[day]), \(PlaceHours.line(days[day]))")
                }
            } header: {
                Text("Tap a day to change it. Pick more than one day to set them all at once.")
                    .font(.sans(15))
                    .foregroundStyle(Hue.inkSecondary)
                    .textCase(nil)
                    .padding(.bottom, 6)
            }
        }
        .navigationTitle("Hours")
        .navigationBarTitleDisplayMode(.large)
        .sheet(item: Binding { editing.map(DayPick.init) } set: { editing = $0?.day }) { pick in
            DayHoursSheet(day: pick.day, ranges: days[pick.day]) { picked, ranges in
                for day in picked { days[day] = ranges }
            }
        }
    }

    private struct DayPick: Identifiable {
        let day: Int
        var id: Int { day }
    }
}

/// Days and times (mock frame 4, Swarm's): seven day pills, the tapped one picked; Opens and Closes on Apple's time wheel,
/// ✕ and Add hours for a second time; Closed; Cancel and Save.
private struct DayHoursSheet: View {
    let day: Int
    let save: (Set<Int>, [Range<Int>]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var picked: Set<Int>
    @State private var ranges: [Range<Int>]
    @State private var closed: Bool
    /// The field whose wheel is open: a range's index twice, plus one for Closes.
    @State private var wheel: Int?

    init(day: Int, ranges: [Range<Int>], save: @escaping (Set<Int>, [Range<Int>]) -> Void) {
        self.day = day
        self.save = save
        _picked = State(initialValue: [day])
        _ranges = State(initialValue: ranges.isEmpty ? [Self.usual] : ranges)
        _closed = State(initialValue: ranges.isEmpty)
    }

    /// A closed day opened starts on 9 AM to 5 PM.
    static let usual = 9 * 60 ..< 17 * 60

    enum Metric {
        /// The mock: 44 pt day pills, 52 pt Cancel and Save, 12 apart.
        static let pill: CGFloat = 44
        static let button: CGFloat = 52
        static let gap: CGFloat = 12
        /// The time fields: 48 pt tall, 14 pt corners, words 14 pt in.
        static let field: CGFloat = 48
        static let fieldCorner: CGFloat = 14
        static let fieldPad: CGFloat = 14
        /// Apple's time wheel, open under a row.
        static let wheel: CGFloat = 180
    }

    var body: some View {
        VStack(spacing: 0) {
            Text("Days and times").font(.sansSemibold(17)).foregroundStyle(Hue.ink)
                .padding(.top, 24)
                .padding(.bottom, 18)
            HStack {
                ForEach(0..<7, id: \.self) { d in
                    let on = picked.contains(d)
                    Button {
                        Haptics.selection()
                        if on { if picked.count > 1 { picked.remove(d) } } else { picked.insert(d) }
                    } label: {
                        Text(PlaceHours.longDays[d].prefix(1))
                            .font(.sansSemibold(16))
                            .foregroundStyle(on ? Hue.surface : Hue.ink)
                            .frame(width: Metric.pill, height: Metric.pill)
                            .background(on ? Hue.ink : Hue.fill, in: Circle())
                    }
                    .buttonStyle(.press(.squish))
                    .accessibilityLabel(PlaceHours.longDays[d])
                    .accessibilityAddTraits(on ? .isSelected : [])
                    if d < 6 { Spacer(minLength: 0) }
                }
            }
            .padding(.bottom, 22)

            ForEach(ranges.indices, id: \.self) { i in
                HStack(alignment: .bottom, spacing: 10) {
                    time("Opens", i, open: true)
                    time("Closes", i, open: false)
                    Button {
                        Haptics.light()
                        wheel = nil
                        if ranges.count > 1 { ranges.remove(at: i) } else { closed = true }
                    } label: {
                        Image(systemName: "xmark").font(.glyph(15, weight: .semibold)).foregroundStyle(Hue.inkSecondary)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.press(.squish))
                    .accessibilityLabel("Remove these hours")
                }
                .padding(.bottom, 12)
                if let w = wheel, w / 2 == i {
                    DatePicker("Time", selection: clock(i, open: w % 2 == 0), displayedComponents: .hourAndMinute)
                        .datePickerStyle(.wheel)
                        .labelsHidden()
                        .environment(\.timeZone, Town.calendar.timeZone)
                        .frame(height: Metric.wheel)
                        .clipped()
                        .transition(.opacity)
                }
            }
            .disabled(closed)
            .opacity(closed ? 0.4 : 1)

            if ranges.count < 3 {
                Button {
                    Haptics.light()
                    let last = ranges.last?.upperBound ?? Self.usual.lowerBound
                    ranges.append(min(last + 60, PlaceHours.day - 60) ..< min(last + 4 * 60, PlaceHours.day))
                    closed = false
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "plus").font(.glyph(16, weight: .semibold))
                            .frame(width: 30, height: 30).background(Hue.fill, in: Circle())
                        Text("Add hours").font(.sans(16))
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(Hue.ink)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.press(.dim))
                .padding(.top, 6)
                .padding(.bottom, 18)
            }

            Toggle("Closed", isOn: $closed).font(.sans(17)).tint(Hue.ink).padding(.bottom, 20)

            HStack(spacing: Metric.gap) {
                Button { dismiss() } label: {
                    Text("Cancel").frame(maxWidth: .infinity, minHeight: Metric.button)
                        .foregroundStyle(Hue.ink).background(Hue.fill, in: Capsule())
                }
                Button {
                    Haptics.success()
                    save(picked, closed ? [] : ranges.sorted { $0.lowerBound < $1.lowerBound })
                    dismiss()
                } label: {
                    Text("Save").frame(maxWidth: .infinity, minHeight: Metric.button)
                        .foregroundStyle(Hue.surface).background(Hue.ink, in: Capsule())
                }
            }
            .font(.sansSemibold(17))
            .buttonStyle(.press(.squish))
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .presentationDetents([.height((ranges.count > 1 ? 470 : 410) + (wheel == nil ? 0 : Metric.wheel))])
        .presentationDragIndicator(.visible)
        // White as the mock's sheet, so the day pills' light fill shows.
        .presentationBackground(Hue.surface)
        .tint(Hue.ink)
    }

    /// One end of a range as a minute of the day, for Apple's time wheel. A Closes before its Opens runs past midnight.
    private func clock(_ i: Int, open: Bool) -> Binding<Date> {
        Binding {
            let m = open ? ranges[i].lowerBound : ranges[i].upperBound % PlaceHours.day
            return Town.calendar.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: .now) ?? .now
        } set: { date in
            let c = Town.calendar.dateComponents([.hour, .minute], from: date)
            let picked = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            let start = open ? picked : ranges[i].lowerBound
            var end = open ? ranges[i].upperBound % PlaceHours.day : picked
            if end == 0 { end = PlaceHours.day }
            ranges[i] = start ..< (end <= start ? end + PlaceHours.day : end)
        }
    }

    /// One end of a range: a wide field with its time, as the mock's. A tap opens Apple's time wheel under the row, and
    /// closes it again.
    private func time(_ label: String, _ i: Int, open: Bool) -> some View {
        let m = open ? ranges[i].lowerBound : ranges[i].upperBound % PlaceHours.day
        let hour = m / 60 % 12 == 0 ? 12 : m / 60 % 12
        let words = String(format: "%d:%02d %@", hour, m % 60, m < 12 * 60 ? "AM" : "PM")
        let key = i * 2 + (open ? 0 : 1), on = wheel == key
        return VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.sans(13)).foregroundStyle(Hue.inkSecondary).padding(.leading, 4)
            Button {
                Haptics.selection()
                withAnimation(Motion.snappy) { wheel = on ? nil : key }
            } label: {
                Text(words)
                    .font(.sans(17))
                    .foregroundStyle(Hue.ink)
                    .monospacedDigit()
                    .padding(.horizontal, Metric.fieldPad)
                    .frame(maxWidth: .infinity, minHeight: Metric.field, alignment: .leading)
                    .background(Hue.fill, in: RoundedRectangle(cornerRadius: Metric.fieldCorner, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: Metric.fieldCorner, style: .continuous)
                            .strokeBorder(Hue.ink, lineWidth: on ? 1.5 : 0)
                    }
            }
            .buttonStyle(.press(.squish))
            .accessibilityLabel("\(label), \(words)")
            .accessibilityHint(on ? "Closes the time wheel" : "Opens the time wheel")
        }
        .frame(maxWidth: .infinity)
    }
}
