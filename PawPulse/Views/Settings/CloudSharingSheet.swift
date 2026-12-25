import CloudKit
import SwiftUI
import UIKit

/// SwiftUI wrapper around `UICloudSharingController` for inviting family
/// caregivers to a shared PawPulse household via Messages, Mail, or AirDrop.
struct CloudSharingSheet: UIViewControllerRepresentable {
    let share: CKShare
    let container: CKContainer

    func makeCoordinator() -> Coordinator {
        Coordinator(share: share)
    }

    func makeUIViewController(context: Context) -> UICloudSharingController {
        let controller = UICloudSharingController(share: share, container: container)
        controller.delegate = context.coordinator
        controller.availablePermissions = [.allowPrivate, .allowReadWrite]
        return controller
    }

    func updateUIViewController(_ uiViewController: UICloudSharingController, context: Context) {
        // UICloudSharingController manages its own presentation state once created.
    }

    final class Coordinator: NSObject, UICloudSharingControllerDelegate {
        let share: CKShare

        init(share: CKShare) {
            self.share = share
        }

        func itemTitle(for csc: UICloudSharingController) -> String? {
            if let title = share[CKShare.SystemFieldKey.title] as? String, !title.isEmpty {
                return title
            }
            return "PawPulse Household"
        }

        func cloudSharingController(
            _ csc: UICloudSharingController,
            failedToSaveShareWithError error: Error
        ) {
            // CloudKit displays its own system alert for share save failures; log for diagnostics.
            #if DEBUG
            print("CloudSharingSheet failed to save share: \(error.localizedDescription)")
            #endif
        }

        func cloudSharingControllerDidSaveShare(_ csc: UICloudSharingController) {
            #if DEBUG
            print("CloudSharingSheet saved household share successfully.")
            #endif
        }

        func cloudSharingControllerDidStopSharing(_ csc: UICloudSharingController) {
            #if DEBUG
            print("CloudSharingSheet stopped sharing household.")
            #endif
        }
    }
}
