//
//  EditProfileView.swift
//  Block Party — edit your community profile: photo · name · bio · LinkedIn (the bio for a
//  real account only, BP app references/profile-remake; no cover since profile-left 01; your color and Interests are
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
    @State private var saveProblem: ProfileModel.SaveProblem?
    /// Connect LinkedIn, opened from its row (BP app friends 10).
    @State private var connectingLinkedIn = false
    @State private var removingLinkedIn = false
    /// A Remove that didn't land: the row shakes, as a failed commit does (taste/buttons-and-pills.md 2026-09-27).
    @State private var removeFailures = 0

    /// Anything that Save would send: the check waits for it, and the X asks before it's lost.
    private var changed: Bool {
        name != model.displayName || image != nil || bio != model.bio
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 26) {
                    PhotosPicker(selection: $pick, matching: .images, photoLibrary: .shared()) { avatarWell }
                        .buttonStyle(.plain)
                        .padding(.top, 8)
                    nameField
                    if model.canDescribe { bioField }
                    // Only while it's offered: your Business & networking pick, or two of its Events (friends 10,
                    // onboarding-fixes 08).
                    if model.canDescribe && model.linkedInOffered {
                        linkedinField
                    }
                }
                .padding(24)
            }
            // Save waits for the two checks' answer (break-it 33): the sheet stays to show it, under the bar.
            .safeAreaInset(edge: .top, spacing: 0) { SaveProblemLine(problem: saveProblem) }
            .background(Hue.paper.ignoresSafeArea())
            .editSheet("Edit profile", changed: changed, canSave: changed) { try await save() }
        }
        .presentationDetents([.large])
        .onAppear {
            if name.isEmpty { name = model.displayName }
            if bio.isEmpty { bio = model.bio }
            // The two checks' no to onboarding's name or photo (BP app break-it 33), on the failed-save line, once.
            if let why = model.takeHeldReason() {
                saveProblem = .refused(why)
                AccessibilityNotification.Announcement(why).post()
            }
            #if DEBUG
            // `-profile-adjust photo`: Adjust on a bundled photo as if just picked; AXe can't reach Apple's picker.
            if LaunchFlags.value(.profileAdjust) != nil, adjustingPhoto == nil {
                adjustingPhoto = UIImage(named: "millstream-arts-festival.jpg")
            }
            #endif
        }
        // Opened before Profile's read landed: its name and bio come in then, unless you've
        // changed them, so Save never sends the empty ones the sheet opened with (break-it 02).
        .onChange(of: model.displayName) { old, new in if name == old { name = new } }
        .onChange(of: model.bio) { old, new in if bio == old { bio = new } }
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
        .sheet(isPresented: $connectingLinkedIn) {
            LinkedInCard { model.linkedin = $0.absoluteString }
        }
    }

    // MARK: - Saving

    /// Everything at once through `ProfileModel.save`; a no keeps the sheet open with its line.
    private func save() async throws {
        saveProblem = nil
        if let problem = await model.save(name: name, image: image, bio: model.canDescribe ? bio : nil) {
            withAnimation(.easeOut(duration: 0.2)) { saveProblem = problem }
            throw EditSheetRefused(reason: problem.line)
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

    /// Your LinkedIn link, to add or change through Connect LinkedIn's paste, or remove (friends 10).
    private var linkedinField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("LinkedIn").font(.mono(11)).tracking(1.5).foregroundStyle(Hue.inkSecondary)
            HStack(spacing: 10) {
                Button { Haptics.selection(); connectingLinkedIn = true } label: {
                    HStack(spacing: 10) {
                        Image("LinkedInBug").resizable().scaledToFit().frame(width: 20, height: 20)
                            .accessibilityHidden(true)
                        Text(model.linkedin.map { $0.replacingOccurrences(of: "https://www.", with: "") } ?? "Add your LinkedIn")
                            .font(.sans(17))
                            .foregroundStyle(model.linkedin == nil ? Hue.inkSecondary : Hue.ink)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(minHeight: PageMetric.tapMin)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.press(.dim))
                .accessibilityLabel(model.linkedin == nil ? "Add your LinkedIn" : "Change your LinkedIn")
                if model.linkedin != nil {
                    Button(action: removeLinkedIn) {
                        Text("Remove").font(.sans(15)).foregroundStyle(Hue.inkSecondary)
                            .frame(minWidth: PageMetric.tapMin, minHeight: PageMetric.tapMin)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.press(.dim))
                        .disabled(removingLinkedIn)
                }
            }
            .padding(.horizontal, StartGroupSheet.Metric.aboutPad.leading)
            .background(Hue.groupedFill, in: RoundedRectangle(cornerRadius: StartGroupSheet.Metric.corner, style: .continuous))
            .modifier(HingeShake(trigger: removeFailures, way: (-7, 6, -4, 2), seconds: 0.32))
        }
    }

    private func removeLinkedIn() {
        Haptics.light()
        removingLinkedIn = true
        Task {
            defer { removingLinkedIn = false }
            guard (try? await ProfileAPI(.app).setLinkedIn(nil)) != nil else {
                Haptics.error()
                removeFailures += 1
                return
            }
            withAnimation(.smooth(duration: 0.25)) { model.linkedin = nil }
        }
    }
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
    let problem: ProfileModel.SaveProblem?

    var body: some View {
        if let problem {
            Text(problem.line)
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
