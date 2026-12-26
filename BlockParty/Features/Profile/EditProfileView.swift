//
//  EditProfileView.swift
//  Block Party — edit your community profile: photo · name · bio · interests (the bio for a
//  real account only, BP app references/profile-remake; no cover since profile-left 01). Mirrors the
//  onboarding steps (same avatar well, the shared interest chips) and saves through
//  ProfileModel.save (upload avatar → town_profiles upsert). A clean opaque form —
//  glass is for the profile display, input reads calmer on paper.
//

import SwiftUI
import PhotosUI

struct EditProfileView: View {
    let model: ProfileModel
    @Environment(\.dismiss) private var dismiss
    @Environment(RealLifeActions.self) private var actions

    @State private var name = ""
    @State private var image: UIImage?
    @State private var interests: [String] = []
    /// Interests' Schools: nil while reading, empty when the read failed.
    @State private var schools: [FollowSuggestion]?
    /// Follows tapped in Interests, sent with Save as the picks are, so Cancel leaves both as they were.
    @State private var heldFollows: [FollowTarget: Bool] = [:]
    @State private var pick: PhotosPickerItem?
    @State private var bio = ""
    /// Your color (BP app backlog 133), saved with the rest; nil for none.
    @State private var color: OnboardingColor?
    @FocusState private var nameFocused: Bool
    @FocusState private var bioFocused: Bool
    /// A photo just picked, in Adjust before it lands (backlog 32), in the profile photo's shape.
    @State private var adjustingPhoto: UIImage?
    @State private var showInterests = EditProfileView.debugOpenInterests()
    @State private var saving = false
    @State private var saveProblem: ProfileModel.SaveProblem?
    /// Connect LinkedIn, opened from its row (BP app friends 10).
    @State private var connectingLinkedIn = false
    @State private var removingLinkedIn = false
    /// A Remove that didn't land: the row shakes, as a failed commit does (taste/buttons-and-pills.md 2026-09-27).
    @State private var removeFailures = 0

    /// DEBUG-only: `-profile-edit-interests` auto-opens the interest picker so its
    /// (non-onboarding) chrome can be screenshotted headlessly. No effect in release.
    private static func debugOpenInterests() -> Bool {
        LaunchFlags.has(.profileEditInterests)
    }

    private var interestLabels: [String] { Interests.names(interests) }
    /// What the summary counts: what the sheet counts, schools followed included.
    private var chosen: Int {
        interestLabels.count + FollowSuggestions.schoolTargets(in: schools ?? []).filter { isFollowing($0) }.count
    }

    private func isFollowing(_ target: FollowTarget) -> Bool {
        heldFollows[target] ?? actions.follow(target).isFollowing
    }

    private func toggleFollow(_ target: FollowTarget) {
        heldFollows[target] = !isFollowing(target)
        let college = FollowSuggestions.collegeTargets(in: schools ?? [])
        // Following under the college picks Campus life; an unfollow leaves it to take off (onboarding 48).
        guard college.contains(target), isFollowing(target) else { return }
        interests = Interests.withCollege(interests)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Over the scroll, so Cancel's 44 pt tap reaches its 2 pt past the header.
            header.zIndex(1)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 26) {
                    PhotosPicker(selection: $pick, matching: .images, photoLibrary: .shared()) { avatarWell }
                        .buttonStyle(.plain)
                        .padding(.top, 8)
                    nameField
                    if model.canDescribe { bioField }
                    colorField
                    interestsSection
                    // Only while it's offered: your Business & networking pick, or two of its Events (friends 10,
                    // onboarding-fixes 08).
                    if model.canDescribe && LinkedIn.offered(picked: interests, networkingGoing: model.networkingGoing) {
                        linkedinField
                    }
                }
                .padding(24)
            }
            footer
        }
        .background(Hue.paper.ignoresSafeArea())
        .presentationDetents([.large])
        // Save waits for the two checks' answer (break-it 33): the sheet stays to show it, as Edit group's does.
        .interactiveDismissDisabled(saving)
        .onAppear {
            if name.isEmpty { name = model.displayName }
            if interests.isEmpty { interests = model.interestIds }
            if bio.isEmpty { bio = model.bio }
            if color == nil { color = model.color }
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
        // Opened before Profile's read landed: its name, Interests and bio come in then, unless you've
        // changed them, so Save never sends the empty ones the sheet opened with (break-it 02).
        .onChange(of: model.displayName) { old, new in if name == old { name = new } }
        .onChange(of: model.interestIds) { old, new in if interests == old { interests = new } }
        .onChange(of: model.bio) { old, new in if bio == old { bio = new } }
        .onChange(of: model.color) { old, new in if color == old { color = new } }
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
        .sheet(isPresented: $showInterests) {
            InterestsSheet(picked: $interests, schools: schools,
                           isFollowing: { isFollowing($0) }, toggleFollow: { toggleFollow($0) },
                           schoolsOpened: { readSchools() }, retrySchools: { schools = nil; await loadSchools() })
                .task { if schools == nil { await loadSchools() } }
        }
        .sheet(isPresented: $connectingLinkedIn) {
            LinkedInCard { model.linkedin = $0.absoluteString }
        }
    }

    /// Which schools you follow, then their tiles, so a tile never says Follow on one you do. Read
    /// when the sheet opens, not to change a name. Without the follows it's a failed read: nothing
    /// could say which you follow.
    private func loadSchools() async {
        guard let follows = try? await CommunityAPI(.app).myFollows() else {
            schools = []
            return
        }
        actions.read(following: follows.map(\.target))
        schools = (try? await FollowSuggestions.loadSchools()) ?? []
    }

    /// Schools opened with nothing read (no signal back then): read again.
    private func readSchools() {
        guard schools?.isEmpty == true else { return }
        schools = nil
        Task { await loadSchools() }
    }

    // MARK: - Chrome

    private var header: some View {
        ZStack {
            Text("Edit profile").font(.displaySemi(17)).foregroundStyle(Hue.ink)
            HStack {
                Button { guard !saving else { return }; Haptics.light(); dismiss() } label: {
                    Text("Cancel").font(.sans(16)).foregroundStyle(Hue.inkSecondary)
                        .contentShape(TapArea())
                }
                .buttonStyle(.press(.dim))
                Spacer()
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 10)
    }

    private var footer: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Hue.hairline).frame(height: 1)
            if let saveProblem {
                Text(saveProblem.line)
                    .font(.sansBold(13))
                    .foregroundStyle(Hue.ink)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                    .transition(.opacity)
            }
            Button {
                guard !saving else { return }
                saveProblem = nil
                saving = true
                Task {
                    let problem = await model.save(name: name, image: image, interests: interests,
                                                   bio: model.canDescribe ? bio : nil, color: .some(color))
                    saving = false
                    // The schools go with the Interests: saved whenever the row's write went through.
                    if problem?.afterTheWrite ?? true {
                        for (target, follow) in heldFollows where actions.follow(target).isFollowing != follow {
                            actions.toggleFollow(target)
                        }
                    }
                    if let problem {
                        Haptics.error()
                        withAnimation(.easeOut(duration: 0.2)) { saveProblem = problem }
                        // The line fades in silently; this reads it to VoiceOver as it appears.
                        AccessibilityNotification.Announcement(problem.line).post()
                    } else {
                        Haptics.success()
                        dismiss()
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    if saving { ProgressView().tint(Hue.surface) }
                    Text(saving ? "Saving changes…" : "Save changes")
                        .font(.displaySemi(17)).foregroundStyle(Hue.surface)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Hue.ink, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 8)
        }
        .background(Hue.paper)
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

    private var nameField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Name").font(.mono(11)).tracking(1.5).foregroundStyle(Hue.inkSecondary)
            TextField("Your name", text: $name)
                .font(.sans(17)).foregroundStyle(Hue.ink)
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .focused($nameFocused)
                .padding(.horizontal, 14).padding(.vertical, 13)
                .background(Hue.surface, in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Radius.button, style: .continuous).stroke(Hue.hairline, lineWidth: 1))
                // The whole box takes the tap, not only the text line.
                .contentShape(RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
                .onTapGesture { nameFocused = true }
                .onChange(of: name) { _, v in name = ProfileModel.typedName(v, saved: model.displayName) }
        }
    }

    /// Nextdoor's bio: their words for the empty box, 150 letters, the count under it.
    private var bioField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Bio").font(.mono(11)).tracking(1.5).foregroundStyle(Hue.inkSecondary)
            TextField("Tell your neighbors a little about yourself", text: $bio, axis: .vertical)
                .font(.sans(17)).foregroundStyle(Hue.ink)
                .lineLimit(3...5)
                .focused($bioFocused)
                .padding(.horizontal, 14).padding(.vertical, 13)
                .background(Hue.surface, in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Radius.button, style: .continuous).stroke(Hue.hairline, lineWidth: 1))
                // The whole box takes the tap, as the name's does.
                .contentShape(RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
                .onTapGesture { bioFocused = true }
                .onChange(of: bio) { _, v in
                    if ProfileModel.bioLength(v) > ProfileModel.bioLimit { bio = ProfileModel.clampBio(v) }
                }
            Text("\(ProfileModel.bioLength(bio))/\(ProfileModel.bioLimit)")
                .font(.sans(12)).foregroundStyle(Hue.inkSecondary).monospacedDigit()
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    /// Your color, onboarding's nine (BP app backlog 133: Jesse, "yes to all 3"): one row across the whole sheet, so each
    /// circle's column is 44 pt or more, the picked
    /// one ringed in ink; a second tap takes it off. Your Profile and Notifications wear it, and neighbours see it on
    /// your Profile.
    private var colorField: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Color").font(.mono(11)).tracking(1.5).foregroundStyle(Hue.inkSecondary)
            HStack(spacing: 0) {
                ForEach(OnboardingColor.allCases, id: \.self) { option in
                    let on = color == option
                    Button {
                        Haptics.selection()
                        color = on ? nil : option
                    } label: {
                        Circle()
                            .fill(option.hue)
                            .frame(width: ColorRowMetric.circle, height: ColorRowMetric.circle)
                            .overlay {
                                Circle()
                                    .strokeBorder(Hue.ink.opacity(on ? 1 : 0), lineWidth: ColorRowMetric.ring)
                                    .padding(-(ColorRowMetric.ring + ColorRowMetric.ringGap))
                            }
                            .animation(.easeOut(duration: 0.2), value: on)
                            .frame(maxWidth: .infinity, minHeight: PageMetric.tapMin)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.press(.squish))
                    .accessibilityLabel(option.label)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            // Out past the sheet's 24 pt sides: nine columns of a 402 pt screen are 44.7 pt each.
            .padding(.horizontal, -ColorRowMetric.sheetSide)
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
            .padding(.horizontal, 14)
            .background(Hue.surface, in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.button, style: .continuous).stroke(Hue.hairline, lineWidth: 1))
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

    private var interestsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Interests").font(.mono(11)).tracking(1.5).foregroundStyle(Hue.inkSecondary)
            if interestLabels.isEmpty {
                Text("Choose a few to see events, groups, and trails that match.")
                    .font(.sans(14)).foregroundStyle(Hue.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                FlowLayout(spacing: 8) {
                    ForEach(interestLabels, id: \.self) { interestChip($0) }
                }
            }
            Button { Haptics.selection(); showInterests = true } label: {
                HStack(spacing: 8) {
                    Image(systemName: "slider.horizontal.3").font(.sansSemibold(14))
                    Text(chosen == 0 ? "Choose interests" : "Edit interests · \(chosen)")
                        .font(.displaySemi(15))
                }
                .foregroundStyle(Hue.ink)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(Hue.fill.opacity(0.9), in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
            }
            .buttonStyle(.press(.squish))
        }
    }
}

/// Edit Profile's interests: onboarding's rows, keeping at least one thing picked or followed.
private struct InterestsSheet: View {
    @Binding var picked: [String]
    let schools: [FollowSuggestion]?
    let isFollowing: (FollowTarget) -> Bool
    let toggleFollow: (FollowTarget) -> Void
    let schoolsOpened: () -> Void
    let retrySchools: () async -> Void
    @Environment(\.dismiss) private var dismiss

    private var count: Int {
        Interests.count(picked) + FollowSuggestions.schoolTargets(in: schools ?? []).filter(isFollowing).count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Interests")
                .font(.apple(17, weight: .semibold))
                .foregroundStyle(Hue.ink)
                .frame(maxWidth: .infinity)
                .padding(.top, 18)
            // Onboarding's white card on its grey canvas, one look for both (Jesse, 2026-11-09).
            InterestRows(picked: $picked, schools: schools, retrySchools: retrySchools,
                         isFollowing: isFollowing, toggleFollow: toggleFollow,
                         schoolsOpened: schoolsOpened, bottomInset: 120) {
                EmptyView()
            }
        }
        // Picks no longer on the rows go when you come to change them.
        .onAppear { picked = Interests.onRows(picked) }
        .overlay(alignment: .bottom) {
            // Onboarding's Next pill: grey and shaking until one thing is picked or followed.
            OnboardingNextBar(title: count == 0 ? "Pick 1" : "Done", allowed: count > 0) {
                Haptics.selection(); dismiss()
            }
            .padding(.horizontal, FollowGridMetric.gutter)
            .padding(.top, 32)
            .padding(.bottom, 8)
            // The rows scroll away under the canvas, as onboarding's do under its Next pill.
            .background(LinearGradient(colors: [Hue.paper.opacity(0), Hue.paper], startPoint: .top, endPoint: .center)
                .ignoresSafeArea())
        }
        // The app's white, as Edit profile and You (BP app backlog 44), not onboarding's grey.
        .background(Hue.paper.ignoresSafeArea())
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(count == 0)
    }
}

/// Edit profile's color row (BP app backlog 133), picked: nine circles across the screen, each column 44 pt or more,
/// its ring 2 pt clear of the circle.
private enum ColorRowMetric {
    /// The sheet's own side padding, which the row runs past.
    static let sheetSide: CGFloat = 24
    static let circle: CGFloat = 30
    static let ring: CGFloat = 2
    static let ringGap: CGFloat = 2
}
