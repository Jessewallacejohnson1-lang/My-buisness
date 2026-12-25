//
//  OnboardingProfile.swift
//  Block Party — onboarding's Name, What do friends call you? and Photo steps in October's look with today's parts (BP app
//  onboarding 66, Jesse 2026-12-13: "yes, this one, but update it for today"; mock `references/name-photo-today/`).
//  The BlockParty. name top left, a big question under it, the names typed on stacked underlined lines, and October's
//  grey face for the photo, at the mock's spots. The answers live in `OnboardingStore`; `OnboardingFlow` owns the
//  white backdrop, the back chevron, Skip and the yellow glass Next.
//  Bio left onboarding (it stays in Edit profile); one typed before then still saves.
//

import SwiftUI
import PhotosUI

/// The mock's spots, in points from the screen's top (`references/name-photo-today/index.html`, its CSS).
enum NamePhotoStep {
    static let side: CGFloat = 28
    static let wordmarkTop: CGFloat = 138
    static let wordmarkWidth: CGFloat = 158
    static let questionTop: CGFloat = 196
    static let questionLine: CGFloat = 36
    /// The two name lines: 58 pt tall, their tops at 262 and 330.
    static let fieldTop: CGFloat = 262
    static let fieldHeight: CGFloat = 58
    static let fieldGap: CGFloat = 10
    static let underline: CGFloat = 1.5
    /// The grey line under the names, its top at 400.
    static let hintTop: CGFloat = 400
    /// The Photo step's line, its top at 240, and the 170 pt face, its top at 330.
    static let lineTop: CGFloat = 240
    static let lineHeight: CGFloat = 20
    static let faceTop: CGFloat = 330
}

/// Which name box has the keyboard.
enum NameBox: Hashable { case first, last, shown }

/// The Photo step's top row and Next (onboarding 57; kept by onboarding 66).
enum ProfilePicStep {
    /// The top row (back and Skip) comes down so its middle is Skip's, 94.5 pt down.
    static let rowTop: CGFloat = 72.5
    static let skipHeight: CGFloat = 35
    /// Next is the Reference's: 16 pt in from each side, 58 pt over the screen's bottom (the home indicator's 34
    /// under it), 48 tall and round (Jesse: "same size next button just round").
    static let nextSide: CGFloat = 16
    static let nextLift: CGFloat = 58 - 34
}

/// The BlockParty. name over the step's question, both at the left (onboarding 66).
private struct NamePhotoHeader: View {
    let step: OnboardingStep
    @AccessibilityFocusState.Binding var focused: Bool

    var body: some View {
        let mark = NamePhotoStep.wordmarkWidth / BlockPartyWordmark.aspect
        VStack(alignment: .leading, spacing: 0) {
            BlockPartyWordmark(height: mark)
                .foregroundStyle(Hue.ink)
                .accessibilityHidden(true)
            Text(step.question)
                .appleFont(30, weight: .bold)
                .tracking(-0.5)
                .foregroundStyle(Hue.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: NamePhotoStep.questionLine, alignment: .leading)
                .padding(.top, NamePhotoStep.questionTop - NamePhotoStep.wordmarkTop - mark)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($focused)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, NamePhotoStep.wordmarkTop)
    }
}

/// "What's your name?" over First name and Last name on two lines, the keyboard up on First name as the step
/// arrives (not under VoiceOver, so the question is heard first). Return moves to Last name, then goes on once
/// both are in.
struct OnboardingNameStep: View {
    @Bindable var store: OnboardingStore
    @AccessibilityFocusState.Binding var headingFocused: Bool
    /// The flow's, so a move to the next step drops the keyboard first.
    var typing: FocusState<NameBox?>.Binding
    let submit: () -> Void

    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    var body: some View {
        OnboardingNameQuestion(step: .profile, headingFocused: $headingFocused) {
            VStack(alignment: .leading, spacing: NamePhotoStep.fieldGap) {
                OnboardingNameLine(text: $store.firstName, prompt: "First name", content: .givenName, box: .first,
                                   typing: typing) { typing.wrappedValue = .last }
                OnboardingNameLine(text: $store.lastName, prompt: "Last name", content: .familyName, box: .last,
                                   typing: typing, submit: submit)
            }
            Text("So friends and neighbors know it's you.")
                .appleFont(14)
                .foregroundStyle(Hue.inkSecondary)
                .padding(.top, NamePhotoStep.hintTop - NamePhotoStep.fieldTop - 2 * NamePhotoStep.fieldHeight
                         - NamePhotoStep.fieldGap)
        }
        .onAppear { if !voiceOver { typing.wrappedValue = .first } }
    }
}

/// "What do friends call you?" and one name line, the name shown, filled with the first name.
struct OnboardingCalledStep: View {
    @Bindable var store: OnboardingStore
    @AccessibilityFocusState.Binding var headingFocused: Bool
    var typing: FocusState<NameBox?>.Binding
    let submit: () -> Void

    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    var body: some View {
        OnboardingNameQuestion(step: .called, headingFocused: $headingFocused) {
            OnboardingNameLine(text: $store.name, prompt: "Your name", content: .nickname, box: .shown,
                               typing: typing, submit: submit)
        }
        .onAppear { if !voiceOver { typing.wrappedValue = .shown } }
        // The line stops at the limit as it is typed, as Edit profile's does.
        .onChange(of: store.name) { _, v in
            if v.count > ProfileModel.nameLimit { store.name = ProfileModel.typedName(v) }
        }
    }
}

/// A Name step's header with its lines under it, in the mock's spots.
private struct OnboardingNameQuestion<Lines: View>: View {
    let step: OnboardingStep
    @AccessibilityFocusState.Binding var headingFocused: Bool
    @ViewBuilder let lines: Lines

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            NamePhotoHeader(step: step, focused: $headingFocused)
            VStack(alignment: .leading, spacing: 0) { lines }
                .padding(.top, NamePhotoStep.fieldTop - NamePhotoStep.questionTop - NamePhotoStep.questionLine)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, NamePhotoStep.side)
        .ignoresSafeArea(.container, edges: .top)
    }
}

/// One name typed on a line, October's (onboarding 66): 26 pt words over a 1.5 pt line, grey while empty, ink once
/// typed in or while it has the keyboard.
private struct OnboardingNameLine: View {
    @Binding var text: String
    let prompt: String
    let content: UITextContentType
    let box: NameBox
    var typing: FocusState<NameBox?>.Binding
    let submit: () -> Void

    var body: some View {
        let lit = typing.wrappedValue == box || !text.isEmpty
        TextField(prompt, text: $text, prompt: Text(prompt).foregroundStyle(Hue.nameLineHint))
            .textContentType(content)
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .submitLabel(.next)
            .onSubmit(submit)
            .focused(typing, equals: box)
            .appleFont(26)
            .foregroundStyle(Hue.ink)
            .tint(Hue.ink)
            .padding(.bottom, 6)
            // 58 pt, growing with large text so its words aren't cut.
            .frame(maxWidth: .infinity, minHeight: NamePhotoStep.fieldHeight, alignment: .bottomLeading)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(lit ? Hue.ink : Hue.nameLine)
                    .frame(height: NamePhotoStep.underline)
            }
            .animation(.easeOut(duration: 0.15), value: lit)
            // The whole line takes the tap.
            .contentShape(Rectangle())
            .onTapGesture { typing.wrappedValue = box }
            .accessibilityLabel(prompt)
    }
}

/// "Add a profile picture" and its line over October's grey face (onboarding 66).
struct OnboardingPhotoStep: View {
    @Bindable var store: OnboardingStore
    @AccessibilityFocusState.Binding var headingFocused: Bool
    /// Bumped by Add photo over Next: the circle's tap (onboarding 71).
    var ask = 0

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                NamePhotoHeader(step: .photo, focused: $headingFocused)
                Text("So friends know it's you.")
                    .appleFont(15)
                    .foregroundStyle(Hue.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: NamePhotoStep.lineHeight, alignment: .top)
                    .padding(.top, NamePhotoStep.lineTop - NamePhotoStep.questionTop - NamePhotoStep.questionLine)
            }
            .padding(.horizontal, NamePhotoStep.side)
            OnboardingProfilePhoto(store: store, ask: ask)
                .padding(.top, NamePhotoStep.faceTop - NamePhotoStep.lineTop - NamePhotoStep.lineHeight)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea(.container, edges: .top)
        // Laid out as if the Name step's keyboard were already gone, so the circle arrives in its spot
        // and only the pill rides down with the keyboard (it crossed the circle on the way).
        .ignoresSafeArea(.keyboard)
        // Large text grows the title and the line, never under Skip or Next (an iPhone SE at the largest sizes).
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// October's grey face, 170 pt (onboarding 66): the app's blank picture while empty, shimmering while a picked photo
/// loads (an iCloud one can take a while), then the photo filling it. A tap opens Apple's photo picker, or asks
/// library or camera when the phone has one, and the photo goes through Adjust's circle before it lands.
struct OnboardingProfilePhoto: View {
    @Bindable var store: OnboardingStore
    /// Bumped from outside (Add photo, onboarding 71): asks as a tap on the circle does.
    var ask = 0

    @State private var asking = false
    @State private var library = false
    @State private var camera = false
    @State private var pick: PhotosPickerItem?
    /// A picked photo is on its way in, from the library's pick to Adjust.
    @State private var loading = false
    /// A photo just picked or taken, in Adjust's circle before it lands (backlog 32).
    @State private var adjusting: UIImage?
    /// The camera's photo, held until the camera has gone so Adjust can come up.
    @State private var taken: UIImage?

    static let side: CGFloat = 170
    private static let shape = FaceShape()
    private static var hasCamera: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var body: some View {
        Button {
            Haptics.light()
            open()
        } label: { circle }
        .buttonStyle(.press(.squish))
        // One pick at a time: a second one would race the first.
        .disabled(loading)
        .onChange(of: ask) { if !loading { open() } }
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
                    Haptics.error()   // an iCloud photo offline: the circle stops shimmering, empty again
                }
                pick = nil
                loading = false
            }
        }
    }

    /// Library or camera when the phone has one, else straight to the library.
    private func open() {
        if Self.hasCamera { asking = true } else { library = true }
    }

    private func use(_ image: UIImage) {
        guard let jpeg = ProfileModel.avatarJPEG(image) else { return }
        Haptics.success()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { store.photo = jpeg }
    }

    private var circle: some View {
        ZStack {
            // Loading is a skeleton (LoadingGuardTests): the empty circle shimmers while the photo comes in.
            Group {
                if loading { Self.shape.fill(Hue.blankAvatar).shimmering() } else { Self.shape.fill(Hue.blankAvatar) }
            }
            if let picked = store.photo.flatMap(UIImage.init(data:)) {
                Image(uiImage: picked)
                    .resizable()
                    .scaledToFill()
                    .frame(width: Self.side, height: Self.side)
                    .clipShape(Self.shape)
                    .transition(.opacity)
            } else if !loading {
                BlankFigure().fill(Hue.blankAvatarFigure).clipShape(Self.shape)
            }
        }
        .frame(width: Self.side, height: Self.side)
        .contentShape(Self.shape)
    }
}

/// Add photo, right over the Photo step's Next (onboarding 71; Instagram's Add picture over Skip): Next's own glass in
/// Continue with Facebook's blue, white words, the circle's light haptic (Apple's glass gives none of its own).
struct OnboardingAddPhotoPill: View {
    let action: () -> Void

    var body: some View {
        Button { Haptics.light(); action() } label: {
            Text("Add photo")
                .font(.apple(17, weight: .semibold))
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: OnboardingNextBar.height - OnboardingNextBar.glassMargins)
                .foregroundStyle(Hue.welcomeGlassInk)
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.capsule)
        .tint(Hue.facebookGlass)
        .accessibilityIdentifier("onboarding-add-photo")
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
