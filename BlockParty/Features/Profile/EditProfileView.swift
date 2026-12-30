//
//  EditProfileView.swift
//  Block Party — edit your community profile: photo · name · bio · links (the last two for a
//  real account only, BP app references/profile-remake, you-tab 19; no cover since profile-left 01; your color and Interests are
//  Settings' since settings-appearance 01). Mirrors the onboarding steps (same avatar well) and saves through
//  ProfileModel.save (upload avatar → town_profiles upsert). A clean opaque form —
//  glass is for the profile display, input reads calmer on paper.
//

import SwiftUI
import PhotosUI

struct EditProfileView: View {
    let model: ProfileModel
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var image: UIImage?
    @State private var pick: PhotosPickerItem?
    @State private var bio = ""
    @FocusState private var nameFocused: Bool
    @FocusState private var bioFocused: Bool
    /// A photo just picked, in Adjust before it lands (backlog 32), in the profile photo's shape.
    @State private var adjustingPhoto: UIImage?
    /// Why the last save didn't land, or which box isn't a profile link.
    @State private var problem: String?
    /// The three link boxes as typed.
    @State private var links: [ProfileSite: String] = [:]
    @FocusState private var linkFocused: ProfileSite?
    /// Each refusal shakes its box, as a failed commit does (taste/buttons-and-pills.md 2026-09-27).
    @State private var refused: [ProfileSite: Int] = [:]

    /// Anything that Save would send: the check waits for it, and the X asks before it's lost.
    private var changed: Bool {
        name != model.displayName || image != nil || bio != model.bio || ProfileSite.allCases.contains(where: linkChanged)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 26) {
                    PhotosPicker(selection: $pick, matching: .images, photoLibrary: .shared()) { avatarWell }
                        .buttonStyle(.press(.squish))
                        .padding(.top, 8)
                    nameField
                    if model.canDescribe { bioField }
                    if model.canDescribe { linksSection }
                }
                .padding(24)
            }
            // Save waits for the two checks' answer (break-it 33): the sheet stays to show it, under the bar.
            .safeAreaInset(edge: .top, spacing: 0) { SaveProblemLine(line: problem) }
            // The keyboard stops short of the whole box you type in, where iOS clears only its words.
            .safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: LinkMetric.between * 2) }
            .background(Hue.paper.ignoresSafeArea())
            .editSheet("Edit profile", changed: changed, canSave: changed) { try await save() }
        }
        .presentationDetents([.large])
        .onAppear {
            if name.isEmpty { name = model.displayName }
            if bio.isEmpty { bio = model.bio }
            if links.isEmpty { links = model.links.mapValues { Self.shown($0) } }
            // The two checks' no to onboarding's name or photo (BP app break-it 33), on the failed-save line, once.
            if let why = model.takeHeldReason() {
                problem = why
                AccessibilityNotification.Announcement(why).post()
            }
            #if DEBUG
            // `-profile-adjust photo`: Adjust on a bundled photo as if just picked; AXe can't reach Apple's picker.
            if LaunchFlags.value(.profileAdjust) != nil, adjustingPhoto == nil {
                adjustingPhoto = UIImage(named: "millstream-arts-festival.jpg")
            }
            #endif
        }
        // Opened before Profile's read landed: its name, bio and links come in then, unless you've
        // changed them, so Save never sends the empty ones the sheet opened with (break-it 02).
        .onChange(of: model.displayName) { old, new in if name == old { name = new } }
        .onChange(of: model.bio) { old, new in if bio == old { bio = new } }
        .onChange(of: model.links) { old, new in
            for site in ProfileSite.allCases where (links[site] ?? "") == Self.shown(old[site]) { links[site] = Self.shown(new[site]) }
        }
        .onChange(of: pick) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let ui = UIImage(data: data) {
                    adjustingPhoto = await PhotoCrop.shrunk(ui)
                }
                pick = nil
            }
        }
        .photoAdjust($adjustingPhoto, shape: .face) { cut in
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { image = cut }
        }
    }

    // MARK: - Saving

    /// Everything at once through `ProfileModel.save`; a no keeps the sheet open with its line.
    private func save() async throws {
        problem = nil
        do {
            let links = try typedLinks()
            if let no = await model.save(name: name, image: image, bio: model.canDescribe ? bio : nil, links: links) {
                throw EditSheetRefused(reason: no.line)
            }
        } catch {
            withAnimation(.easeOut(duration: 0.2)) { problem = (error as? EditSheetRefused)?.reason }
            throw error
        }
        Haptics.success()
        dismiss()
    }

    // MARK: - Fields

    private var avatarWell: some View {
        ZStack {
            if image != nil || model.avatarUrl != nil {
                Avatar(avatarUrl: model.avatarUrl, size: 132, picked: image)
            } else {
                ZStack {
                    Hue.surface
                    VStack(spacing: 8) {
                        Image(systemName: "camera.fill").font(.sans(24)).foregroundStyle(Hue.ink)
                        Text("Add photo").font(.sansMedium(13)).foregroundStyle(Hue.inkSecondary)
                    }
                }
            }
        }
        .frame(width: 132, height: 132)
        .clipShape(FaceShape())
        .overlay(FaceShape().stroke(.white, lineWidth: 4))
        .overlay(FaceShape().stroke(Hue.hairline, lineWidth: 1))
        .shadow(color: .black.opacity(0.14), radius: 14, y: 6)
        .overlay(alignment: .bottomTrailing) {
            Image(systemName: "camera.fill")
                .font(.sansBold(12)).foregroundStyle(Hue.surface)
                .frame(width: 34, height: 34)
                .background(Hue.ink, in: Circle())
                .overlay(Circle().stroke(Hue.surface, lineWidth: 2))
        }
        .accessibilityLabel(image == nil ? "Add a profile picture" : "Change profile picture")
    }

    /// Start a group's grey capsule (break-it 48, pick A).
    private var nameField: some View {
        TextField("Your name", text: $name)
            .font(.sans(17)).foregroundStyle(Hue.ink)
            .textInputAutocapitalization(.words)
            .submitLabel(.done)
            .focused($nameFocused)
            .modifier(GreyCapsule())
            // The whole box takes the tap, not only the text line.
            .onTapGesture { nameFocused = true }
            .onChange(of: name) { _, v in name = ProfileModel.typedName(v, saved: model.displayName) }
    }

    /// Nextdoor's bio: their words for the empty box, 150 letters, the count under it.
    private var bioField: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Tell your neighbors a little about yourself", text: $bio, axis: .vertical)
                .font(.sans(17)).foregroundStyle(Hue.ink)
                .lineLimit(3...5)
                .focused($bioFocused)
                .modifier(GreyCapsule())
                // The whole box takes the tap, as the name's does.
                .onTapGesture { bioFocused = true }
                .onChange(of: bio) { _, v in
                    if ProfileModel.bioLength(v) > ProfileModel.bioLimit { bio = ProfileModel.clampBio(v) }
                }
            Text("\(ProfileModel.bioLength(bio))/\(ProfileModel.bioLimit)")
                .font(.sans(12)).foregroundStyle(Hue.inkSecondary).monospacedDigit()
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    /// Your links, one box a site (BP app you-tab 19): typed or pasted, and an emptied box takes that link off. The logo
    /// stands alone (Meta's and LinkedIn's rules); VoiceOver says the name.
    private var linksSection: some View {
        VStack(spacing: 0) {
            SettingsTitle("Links").padding(.top, -LinkMetric.titleLift)
            VStack(spacing: LinkMetric.between) {
                ForEach(ProfileSite.allCases, id: \.self) { linkField($0) }
            }
        }
    }

    private func linkField(_ site: ProfileSite) -> some View {
        HStack(spacing: LinkMetric.gap) {
            Image(site.logo).resizable().scaledToFit().frame(width: LinkMetric.logo, height: LinkMetric.logo)
                .accessibilityHidden(true)
            TextField("Add link", text: Binding { links[site] ?? "" } set: { links[site] = $0 })
                .font(.sans(17)).foregroundStyle(Hue.ink)
                .keyboardType(.URL)
                .textContentType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($linkFocused, equals: site)
                .accessibilityLabel(site.word)
        }
        .frame(minHeight: StartGroupSheet.Metric.row)
        .padding(.horizontal, StartGroupSheet.Metric.side)
        .background(Hue.groupedFill, in: RoundedRectangle(cornerRadius: StartGroupSheet.Metric.corner, style: .continuous))
        .contentShape(Rectangle())
        // The whole box takes the tap, as the name's does.
        .onTapGesture { linkFocused = site }
        .modifier(HingeShake(trigger: refused[site] ?? 0, way: (-7, 6, -4, 2), seconds: 0.32))
    }

    /// Only the boxes that changed, each in its site's shape; one that isn't a profile link shakes and says so.
    private func typedLinks() throws -> [ProfileSite: URL?] {
        var out: [ProfileSite: URL?] = [:]
        for site in ProfileSite.allCases where linkChanged(site) {
            let typed = (links[site] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if typed.isEmpty {
                out[site] = .some(nil)
            } else if let link = site.link(typed) {
                out[site] = link
            } else {
                // Once the keyboard is down and the line is in, so the shake isn't lost in the slide.
                Task {
                    try? await Task.sleep(for: .seconds(0.4))
                    refused[site, default: 0] += 1
                }
                throw EditSheetRefused(reason: site.refusal)
            }
        }
        return out
    }

    private func linkChanged(_ site: ProfileSite) -> Bool { (links[site] ?? "") != Self.shown(model.links[site]) }

    /// A link as its box shows it, as Edit page's do: "instagram.com/averylund".
    private static func shown(_ link: URL?) -> String { link.map { EditPlaceDraft.shown($0.absoluteString) } ?? "" }
}

/// The mock's link boxes: a 22 pt logo 12 pt from the words, the boxes 12 pt apart.
private enum LinkMetric {
    static let logo: CGFloat = 22
    static let gap: CGFloat = 12
    static let between: CGFloat = 12
    /// The title sits nearer the bio's count than the boxes sit apart (mock `.links`).
    static let titleLift: CGFloat = 17
}

/// Start a group's About box: grey on white, 26 pt corners (break-it 48, pick A: Edit profile's text boxes).
private struct GreyCapsule: ViewModifier {
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: StartGroupSheet.Metric.corner, style: .continuous)
        content
            .padding(StartGroupSheet.Metric.aboutPad)
            .background(Hue.groupedFill, in: shape)
            .contentShape(shape)
    }
}

/// Why the last save didn't land, at the top of its sheet, where it's seen from anywhere on it.
struct SaveProblemLine: View {
    let line: String?

    var body: some View {
        if let line {
            Text(line)
                .font(.sansBold(13))
                .foregroundStyle(Hue.ink)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
                .background(Hue.paper)
                .transition(.opacity)
        }
    }
}
