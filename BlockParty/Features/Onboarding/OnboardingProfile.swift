//
//  OnboardingProfile.swift
//  Block Party — onboarding's Profile as Clubhouse's two steps (BP app onboarding 55, Jesse 2026-11-22: "keep my
//  words remove the people use real names on bp and and slice the where you type pill by 20 percent i agree").
//  On white: "What Mom calls you" over one name box, at Clubhouse's sizes and spots (BP app
//  `references/profile-clubhouse/SPEC.md`). Then "Add a profile pic" (onboarding 57, mock v2, Jesse 2026-12-04:
//  "yes remove the top text just keep the bottem tip"): the blue face squircle on the Code step's grey fade, a
//  plain Tip over the Next pill, at the spots measured in BP app `references/profile-pic-tip/SPEC.md`. The answers
//  live in `OnboardingStore`; `OnboardingFlow` owns the backdrop, the back arrow, Skip and the Next pill.
//  Bio left onboarding (it stays in Edit profile); one typed before then still saves.
//

import SwiftUI
import PhotosUI

/// Clubhouse's spots, in points from the screen's top (its question's ink starts 140 pt down).
enum ClubhouseStep {
    static let questionTop: CGFloat = 134
    /// The name box: 20% narrower than the screen-wide box Clubhouse's two make (Jesse), Clubhouse's 40 pt tall.
    static let nameBoxTop: CGFloat = 214
    static let nameBoxWidth: CGFloat = 290
    static let nameBoxHeight: CGFloat = 40
}

/// "Add a profile pic"'s spots on the Reference's 874 pt screen (onboarding 57, `references/profile-pic-tip/SPEC.md`).
enum ProfilePicStep {
    /// The title's ink starts 146 pt down.
    static let titleTop: CGFloat = 139
    /// The top row (back and Skip) comes down so its middle is Skip's, 94.5 pt down.
    static let rowTop: CGFloat = 72.5
    static let skipHeight: CGFloat = 35
    /// Next is the Reference's: 16 pt in from each side, 58 pt over the screen's bottom (the home indicator's 34
    /// under it), 48 tall and round (Jesse: "same size next button just round").
    static let nextSide: CGFloat = 16
    static let nextLift: CGFloat = 58 - 34
    /// The tip's last line ends 31 pt over Next.
    static let tipOverNext: CGFloat = 31
    /// What the step keeps clear over the safe area's bottom: Next in its spot, and the gap to the tip.
    static let bottomClear: CGFloat = OnboardingNextBar.height + nextLift + tipOverNext
    /// The face sits this much lower than midway between the title and the tip (182 pt over it, 136 under).
    static let faceLower: CGFloat = 46
}

/// The question on Clubhouse's steps: Apple's font, 22 pt regular, centred.
struct OnboardingClubhouseQuestion: View {
    let words: String
    @AccessibilityFocusState.Binding var focused: Bool

    var body: some View {
        Text(words)
            .font(.apple(22))
            .foregroundStyle(Hue.ink)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, FollowGridMetric.gutter)
            .accessibilityAddTraits(.isHeader)
            .accessibilityFocused($focused)
    }
}

/// "What Mom calls you" and one name box, the keyboard up as the step arrives (not under VoiceOver, so the
/// question is heard first). Return goes on once there is a name.
struct OnboardingNameStep: View {
    @Bindable var store: OnboardingStore
    @AccessibilityFocusState.Binding var headingFocused: Bool
    /// The flow's, so a move to the next step drops the keyboard first.
    var typing: FocusState<Bool>.Binding
    let submit: () -> Void

    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    var body: some View {
        VStack(spacing: 0) {
            OnboardingClubhouseQuestion(words: OnboardingStep.profile.question, focused: $headingFocused)
            nameBox
                .padding(.top, ClubhouseStep.nameBoxTop - ClubhouseStep.questionTop - Self.questionLine)
            Spacer(minLength: 0)
        }
        .padding(.top, ClubhouseStep.questionTop)
        .ignoresSafeArea(.container, edges: .top)
        .onAppear { if !voiceOver { typing.wrappedValue = true } }
    }

    /// The question's one line at 22 pt, as drawn (measured 26.3, so the box lands on Clubhouse's 214).
    private static let questionLine: CGFloat = 26

    private var nameBox: some View {
        TextField("Name", text: $store.name, prompt: Text("Your name").foregroundStyle(Hue.bigArtHint))
            .textContentType(.name)
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .submitLabel(.next)
            .onSubmit(submit)
            .focused(typing)
            .appleFont(24)
            .foregroundStyle(Hue.ink)
            .tint(Hue.ink)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            // 40 pt, growing with large text so its words aren't cut.
            .frame(width: ClubhouseStep.nameBoxWidth)
            .frame(minHeight: ClubhouseStep.nameBoxHeight)
            .background(Hue.onboardingCream, in: RoundedRectangle(cornerRadius: Radius.nameBox, style: .continuous))
            // The whole box takes the tap.
            .contentShape(Rectangle())
            .onTapGesture { typing.wrappedValue = true }
            .accessibilityLabel("Name")
    }
}

/// "Add a profile pic" over the blue squircle, and a plain Tip over the Next pill (onboarding 57).
struct OnboardingPhotoStep: View {
    @Bindable var store: OnboardingStore
    @AccessibilityFocusState.Binding var headingFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            Text(OnboardingStep.photo.question)
                .font(.apple(28, weight: .bold))
                .foregroundStyle(Hue.hingeInk)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, FollowGridMetric.gutter)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($headingFocused)
            // Lower than midway, as the Reference's; on a short phone the spacers give way first.
            Color.clear.frame(height: ProfilePicStep.faceLower)
            Spacer(minLength: 16)
            OnboardingProfilePhoto(store: store)
            Spacer(minLength: 16)
            VStack(spacing: 5) {
                Text("Tip")
                    .font(.apple(15, weight: .semibold))
                    .foregroundStyle(Hue.hingeInk)
                Text("Neighbors spot you faster at events with a profile picture")
                    .font(.apple(15))
                    .foregroundStyle(Hue.hingeSub)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 40)
            .accessibilityElement(children: .combine)
        }
        .padding(.top, ProfilePicStep.titleTop)
        .padding(.bottom, ProfilePicStep.bottomClear)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea(.container, edges: .top)
        // Laid out as if the Name step's keyboard were already gone, so the squircle arrives in its spot
        // and only the pill rides down with the keyboard (it crossed the squircle on the way).
        .ignoresSafeArea(.keyboard)
        // Large text grows the title and the tip, never under Skip or Next (an iPhone SE at the largest sizes).
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// The face squircle at the Reference's 184 pt (onboarding 57, `references/profile-pic-tip/SPEC.md`): blue with the
/// app's blank figure while empty and a soft white glow, shimmering while a picked photo loads (an iCloud one can
/// take a while), then the photo filling it; a black camera badge on its lower right. A tap opens Apple's photo
/// picker, or asks library or camera when the phone has one, and the photo goes through Adjust's squircle before it lands.
struct OnboardingProfilePhoto: View {
    @Bindable var store: OnboardingStore

    @State private var asking = false
    @State private var library = false
    @State private var camera = false
    @State private var pick: PhotosPickerItem?
    /// A picked photo is on its way in, from the library's pick to Adjust.
    @State private var loading = false
    /// A photo just picked or taken, in Adjust's squircle before it lands (backlog 32).
    @State private var adjusting: UIImage?
    /// The camera's photo, held until the camera has gone so Adjust can come up.
    @State private var taken: UIImage?

    static let side: CGFloat = 184
    /// The camera badge: 47 pt, its middle 67.5 right of the squircle's and 64.5 under it.
    private static let badge: CGFloat = 47
    private static let badgeSpot = CGSize(width: 67.5, height: 64.5)
    private static let shape = FaceShape()
    private static var hasCamera: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var body: some View {
        Button {
            Haptics.light()
            if Self.hasCamera { asking = true } else { library = true }
        } label: { squircle }
        .buttonStyle(.press(.squish))
        // One pick at a time: a second one would race the first.
        .disabled(loading)
        .accessibilityLabel(store.photo == nil ? "Add a photo" : "Change photo")
        .confirmationDialog("Add a profile picture", isPresented: $asking, titleVisibility: .hidden) {
            Button("Choose from library") { library = true }
            Button("Take photo") { camera = true }
        }
        .photosPicker(isPresented: $library, selection: $pick, matching: .images, photoLibrary: .shared())
        .fullScreenCover(isPresented: $camera, onDismiss: {
            guard let shot = taken else { return }
            taken = nil
            Task { adjusting = await PhotoCrop.shrunk(shot) }
        }) {
            CameraPicker { taken = $0 }.ignoresSafeArea()
        }
        .photoAdjust($adjusting, shape: .face) { use($0) }
        .onChange(of: pick) { _, item in
            guard let item else { return }
            loading = true
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    adjusting = await PhotoCrop.shrunk(image)
                } else {
                    Haptics.error()   // an iCloud photo offline: the squircle stops shimmering, empty again
                }
                pick = nil
                loading = false
            }
        }
    }

    private func use(_ image: UIImage) {
        guard let jpeg = ProfileModel.avatarJPEG(image) else { return }
        Haptics.success()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { store.photo = jpeg }
    }

    private var squircle: some View {
        ZStack {
            // Loading is a skeleton (LoadingGuardTests): the empty squircle shimmers while the photo comes in.
            Group {
                if loading { Self.shape.fill(Hue.profilePicBlue).shimmering() } else { Self.shape.fill(Hue.profilePicBlue) }
            }
            .shadow(color: Hue.hingeWhite.opacity(0.55), radius: 12)
            if let picked = store.photo.flatMap(UIImage.init(data:)) {
                Image(uiImage: picked)
                    .resizable()
                    .scaledToFill()
                    .frame(width: Self.side, height: Self.side)
                    .clipShape(Self.shape)
                    .transition(.opacity)
            } else if !loading {
                BlankFigure().fill(Hue.profilePicFigure).clipShape(Self.shape)
            }
        }
        .frame(width: Self.side, height: Self.side)
        // Before the badge, so all of the badge takes a tap, its part outside the squircle too.
        .contentShape(Self.shape)
        .overlay {
            Image(systemName: "camera.fill")
                .font(.glyph(18, weight: .semibold))
                .foregroundStyle(Hue.hingeWhite)
                .frame(width: Self.badge, height: Self.badge)
                .background(Hue.hingePill, in: Circle())
                .overlay { Circle().strokeBorder(Hue.hingeWhite, lineWidth: 2) }
                .offset(Self.badgeSpot)
        }
    }
}

/// Apple's camera, front-facing for a profile picture, handing back the photo taken.
private struct CameraPicker: UIViewControllerRepresentable {
    let taken: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        if UIImagePickerController.isCameraDeviceAvailable(.front) { picker.cameraDevice = .front }
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.taken(image) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}
