//
//  ShareTargets.swift
//  Block Party — the platform bridges behind the share sheet's apps: Messages' composer and the Photos save.
//

import SwiftUI
import UIKit
import MessageUI
import Photos

/// MFMessageComposeViewController bridge — presented imperatively from the
/// overlay window's root VC, with a retained delegate.
enum MessagesComposer {
    static var canSend: Bool { MFMessageComposeViewController.canSendText() }

    private final class Delegate: NSObject, MFMessageComposeViewControllerDelegate {
        static var retained: Delegate?
        var sent: () -> Void = {}
        func messageComposeViewController(_ controller: MFMessageComposeViewController,
                                          didFinishWith result: MessageComposeResult) {
            controller.dismiss(animated: true)
            MessagesComposer.finished(result, sent: sent)
            MessagesComposer.Delegate.retained = nil
        }
    }

    /// The composer closed: `sent` only once the text went, never after Cancel or a text that failed (an invite's
    /// tick, BP app onboarding 52).
    nonisolated static func finished(_ result: MessageComposeResult, sent: () -> Void) {
        if result == .sent { sent() }
    }

    @MainActor
    static func present(from presenter: UIViewController, text: String, image: UIImage?, recipients: [String] = [],
                        sent: @escaping () -> Void = {}) {
        guard canSend else { return }
        let vc = MFMessageComposeViewController()
        vc.body = text
        vc.recipients = recipients
        if let image, let data = image.pngData() {
            vc.addAttachmentData(data, typeIdentifier: "public.png", filename: "blockparty.png")
        }
        let delegate = Delegate()
        delegate.sent = sent
        Delegate.retained = delegate
        vc.messageComposeDelegate = delegate
        presenter.present(vc, animated: true)
    }
}

/// Photos add-only save. iOS prompts for add permission on first write; the
/// usage string is NSPhotoLibraryAddUsageDescription (Task 4, Step 4).
enum PhotoSaver {
    /// "Save image": true only once Photos has the picture, so the sheet says "Saved" for one that is there (BP app
    /// break-it 09). No picture yet (the card's photo is still loading) or a write Photos turned down (its access set
    /// to None) is false, with the error buzz.
    static func save(_ image: UIImage?, write: (UIImage) async -> Bool = PhotoSaver.write) async -> Bool {
        guard let image else {
            Haptics.error()
            return false
        }
        Haptics.light()
        let saved = await write(image)
        saved ? Haptics.success() : Haptics.error()
        return saved
    }

    /// The write itself; false when Photos turns it down.
    static func write(_ image: UIImage) async -> Bool {
        (try? await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.creationRequestForAsset(from: image)
        }) != nil
    }
}
