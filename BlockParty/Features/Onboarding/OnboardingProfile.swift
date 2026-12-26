//
//  OnboardingProfile.swift
//  Block Party — onboarding's Photo step: a typed page on black since BP app onboarding 76 (Jesse, 2026-12-25: "same
//  for pfp one. write a note before like add a profile pic so friends can find you"; mock
//  `references/onboarding-flow/mock.html`). Its question types, then October's grey face comes in under it, centred,
//  and Add photo in Next's spot, which turns into Next once a photo is in; Skip stays at the top right.
//  `OnboardingFlow` owns the black, the question (`OnboardingTypedPage`), the chevron, Skip and the pill; the answers
//  live in `OnboardingStore`. Bio left onboarding (it stays in Edit profile); one typed before then still saves.
//

import SwiftUI
import PhotosUI

/// Which typed page's line has the keyboard: the name shown, or the event.
enum NameBox: Hashable { case shown, event }

/// The Photo step's Skip and Adjust's Done (onboarding 57).
enum ProfilePicStep {
    static let skipHeight: CGFloat = 35
    /// Skip sits 16 pt in from the right. Adjust's Done, as a typed page's Next, 58 pt over the screen's bottom (the
    /// home indicator's 34 under it).
    static let nextSide: CGFloat = 16
    static let nextLift: CGFloat = 58 - 34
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

/// Add photo, in the Photo step's Next spot till a photo is in (onboarding 76; Instagram's Add picture): Next's own glass
/// in the picked color, its words white or ink as Next's (BP yellow with none), the circle's light haptic (Apple's glass
/// gives none of its own).
struct OnboardingAddPhotoPill: View {
    var color: OnboardingColor?
    let action: () -> Void

    var body: some View {
        Button { Haptics.light(); action() } label: {
            Text("Add photo")
                .font(.apple(17, weight: .semibold))
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: OnboardingNextBar.height - OnboardingNextBar.glassMargins)
                .foregroundStyle(OnboardingColor.words(color))
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.capsule)
        .tint(color?.hue ?? Hue.brandDisc)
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
