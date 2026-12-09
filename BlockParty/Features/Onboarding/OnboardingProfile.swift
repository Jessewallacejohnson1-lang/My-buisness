//
//  OnboardingProfile.swift
//  Block Party — onboarding's Profile as Clubhouse's two steps (BP app onboarding 55, Jesse 2026-11-22: "keep my
//  words remove the people use real names on bp and and slice the where you type pill by 20 percent i agree").
//  "What's your name?" over a First name and a Last name box side by side, then "What Mom calls you" over one box,
//  at Clubhouse's sizes and spots (BP app `references/profile-clubhouse/SPEC.md`), white boxes with a thin grey edge on
//  white (BP app launch-ready 25 and 30, `references/code-step-fixes/mock.html`). Then "Add a profile pic" (onboarding 57):
//  the light blue face squircle on the same white, its line under the title as Instagram's (launch-ready 26), at the
//  spots measured in BP app `references/profile-pic-tip/SPEC.md`. The answers live in `OnboardingStore`;
//  `OnboardingFlow` owns the backdrop, the back arrow, Skip and the Next pill.
//  Bio left onboarding (it stays in Edit profile); one typed before then still saves.
//

import SwiftUI
import PhotosUI

/// Clubhouse's spots, in points from the screen's top (its question's ink starts 140 pt down).
enum ClubhouseStep {
    static let questionTop: CGFloat = 134
    /// The name box: 20% narrower than the screen-wide box Clubhouse's two make (Jesse), Clubhouse's 40 pt tall.
    static let nameBoxTop: CGFloat = 214
    /// The question's one line at 22 pt, as drawn (measured 26.3, so the box lands on Clubhouse's 214).
    static let questionLine: CGFloat = 26
    static let nameBoxWidth: CGFloat = 290
    static let nameBoxHeight: CGFloat = 40
    /// First name and Last name share the one box's width, 10 pt apart (launch-ready 25's mock: 140 each).
    static let namesGap: CGFloat = 10
}

/// Which name box has the keyboard.
enum NameBox: Hashable { case first, last, shown }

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
    /// The line sits 8 pt under the title, as Instagram's (launch-ready 26's mock: its top 180 pt down).
    static let tipUnderTitle: CGFloat = 8
    /// What the step keeps clear over the safe area's bottom: Next in its spot, and 92 more, so the face's middle
    /// lands where the mock's does, 448 pt down.
    static let bottomClear: CGFloat = OnboardingNextBar.height + nextLift + 92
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

/// "What's your name?" over First name and Last name side by side (launch-ready 25), the keyboard up on First name as
/// the step arrives (not under VoiceOver, so the question is heard first). Return moves to Last name, then goes on
/// once both are in.
struct OnboardingNameStep: View {
    @Bindable var store: OnboardingStore
    @AccessibilityFocusState.Binding var headingFocused: Bool
    /// The flow's, so a move to the next step drops the keyboard first.
    var typing: FocusState<NameBox?>.Binding
    let submit: () -> Void

    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    var body: some View {
        OnboardingNameQuestion(step: .profile, headingFocused: $headingFocused) {
            HStack(spacing: ClubhouseStep.namesGap) {
                OnboardingNameBox(text: $store.firstName, prompt: "First name", content: .givenName, box: .first,
                                  width: Self.half, typing: typing) { typing.wrappedValue = .last }
                OnboardingNameBox(text: $store.lastName, prompt: "Last name", content: .familyName, box: .last,
                                  width: Self.half, typing: typing, submit: submit)
            }
        }
        .onAppear { if !voiceOver { typing.wrappedValue = .first } }
    }

    private static let half = (ClubhouseStep.nameBoxWidth - ClubhouseStep.namesGap) / 2
}

/// "What Mom calls you" and one name box, the name shown (launch-ready 25), filled with the first name.
struct OnboardingCalledStep: View {
    @Bindable var store: OnboardingStore
    @AccessibilityFocusState.Binding var headingFocused: Bool
    var typing: FocusState<NameBox?>.Binding
    let submit: () -> Void

    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    var body: some View {
        OnboardingNameQuestion(step: .called, headingFocused: $headingFocused) {
            OnboardingNameBox(text: $store.name, prompt: "Your name", content: .nickname, box: .shown,
                              width: ClubhouseStep.nameBoxWidth, typing: typing, submit: submit)
        }
        .onAppear { if !voiceOver { typing.wrappedValue = .shown } }
    }
}

/// A Name step's question with its boxes under it, in Clubhouse's spots.
private struct OnboardingNameQuestion<Boxes: View>: View {
    let step: OnboardingStep
    @AccessibilityFocusState.Binding var headingFocused: Bool
    @ViewBuilder let boxes: Boxes

    var body: some View {
        VStack(spacing: 0) {
            OnboardingClubhouseQuestion(words: step.question, focused: $headingFocused)
            boxes
                .padding(.top, ClubhouseStep.nameBoxTop - ClubhouseStep.questionTop - ClubhouseStep.questionLine)
            Spacer(minLength: 0)
        }
        .padding(.top, ClubhouseStep.questionTop)
        .ignoresSafeArea(.container, edges: .top)
    }
}

/// One white name box, 40 pt tall, its words centred at 22 pt (launch-ready 25's mock), with a thin grey edge on the
/// white step, ink while typed in (launch-ready 30).
private struct OnboardingNameBox: View {
    @Binding var text: String
    let prompt: String
    let content: UITextContentType
    let box: NameBox
    let width: CGFloat
    var typing: FocusState<NameBox?>.Binding
    let submit: () -> Void

    var body: some View {
        TextField(prompt, text: $text, prompt: Text(prompt).foregroundStyle(Hue.bigArtHint))
            .textContentType(content)
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .submitLabel(.next)
            .onSubmit(submit)
            .focused(typing, equals: box)
            .appleFont(22)
            .foregroundStyle(Hue.hingeInk)
            .tint(Hue.hingeInk)
            .multilineTextAlignment(.center)
            // 4 pt in from each side, so a long first name fits a half box.
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
            // 40 pt, growing with large text so its words aren't cut.
            .frame(width: width)
            .frame(minHeight: ClubhouseStep.nameBoxHeight)
            .background(Hue.hingeWhite, in: RoundedRectangle(cornerRadius: Radius.nameBox, style: .continuous))
            .whiteBoxEdge(RoundedRectangle(cornerRadius: Radius.nameBox, style: .continuous),
                          focused: typing.wrappedValue == box)
            // The whole box takes the tap.
            .contentShape(Rectangle())
            .onTapGesture { typing.wrappedValue = box }
            .accessibilityLabel(prompt)
    }
}

/// "Add a profile pic" with its line under it, as Instagram's (launch-ready 26), over the light blue squircle.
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
            Text("Neighbors spot you faster at events with a profile picture")
                .font(.apple(15))
                .foregroundStyle(Hue.hingeSub)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 40)
                .padding(.top, ProfilePicStep.tipUnderTitle)
            // On a short phone the spacers give way first.
            Spacer(minLength: 16)
            OnboardingProfilePhoto(store: store)
            Spacer(minLength: 16)
        }
        .padding(.top, ProfilePicStep.titleTop)
        .padding(.bottom, ProfilePicStep.bottomClear)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea(.container, edges: .top)
        // Laid out as if the Name step's keyboard were already gone, so the squircle arrives in its spot
        // and only the pill rides down with the keyboard (it crossed the squircle on the way).
        .ignoresSafeArea(.keyboard)
        // Large text grows the title and the line, never under Skip or Next (an iPhone SE at the largest sizes).
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// The face squircle at the Reference's 184 pt (onboarding 57, `references/profile-pic-tip/SPEC.md`): light blue with the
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
