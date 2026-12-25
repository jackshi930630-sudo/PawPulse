import CloudKit
import Foundation
import Observation

@MainActor
@Observable
final class CloudKitSharingManager {
    enum AccountStatusSummary: String {
        case available = "Signed into iCloud"
        case noAccount = "No iCloud Account"
        case restricted = "iCloud Restricted"
        case couldNotDetermine = "Status Unknown"
        case temporarilyUnavailable = "Temporarily Unavailable"
        case notConfigured = "Enable iCloud in Xcode"
    }

    private static let householdNameKey = "pawpulse.householdName"
    private static let householdZoneID = CKRecordZone.ID(
        zoneName: "PawPulseHouseholdZone",
        ownerName: CKCurrentUserDefaultName
    )
    private static let householdRecordType = "Household"
    private static let householdRecordName = "primary-household"

    @ObservationIgnored
    private let defaults: UserDefaults

    var accountStatus: AccountStatusSummary = .notConfigured

    var householdName: String {
        didSet {
            defaults.set(householdName, forKey: Self.householdNameKey)
        }
    }

    var sharedParticipants: [String] = []
    var isLoading: Bool = false
    var lastError: String?
    var activeShare: CKShare?
    var shareContainer: CKContainer?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let storedName = defaults.string(forKey: Self.householdNameKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let storedName, !storedName.isEmpty {
            self.householdName = storedName
        } else {
            self.householdName = "My Pack"
        }
    }

    func checkAccountStatus() async {
        lastError = nil

        // Guard before touching CKContainer so builds without iCloud entitlements
        // or signed-in accounts do not trigger an uncatchable Objective-C exception.
        guard let container = resolveConfiguredContainer() else {
            accountStatus = .notConfigured
            lastError = "Sign in to iCloud and enable the iCloud (CloudKit) capability for \(PersistenceController.cloudKitContainerIdentifier) in Xcode."
            return
        }

        do {
            let status = try await container.accountStatus()
            switch status {
            case .available:
                accountStatus = .available
            case .noAccount:
                accountStatus = .noAccount
                lastError = "No iCloud account is signed in on this device. Open Settings to sign in."
            case .restricted:
                accountStatus = .restricted
                lastError = "iCloud access is restricted on this device by parental controls or device management."
            case .couldNotDetermine:
                accountStatus = .couldNotDetermine
                lastError = "Unable to verify iCloud status. Check your connection and Xcode iCloud capability."
            case .temporarilyUnavailable:
                accountStatus = .temporarilyUnavailable
                lastError = "iCloud is temporarily unavailable. Please try again in a moment."
            @unknown default:
                accountStatus = .couldNotDetermine
            }
        } catch {
            if let ckError = error as? CKError, ckError.code == .missingEntitlement {
                accountStatus = .notConfigured
            } else {
                accountStatus = .couldNotDetermine
            }
            lastError = friendlyErrorMessage(for: error)
        }
    }

    func prepareHouseholdShare(dogsCount: Int) async -> (CKShare, CKContainer)? {
        isLoading = true
        lastError = nil
        defer { isLoading = false }

        await checkAccountStatus()
        guard accountStatus == .available, let container = resolveConfiguredContainer() else {
            if lastError == nil {
                lastError = "Sign in to iCloud and enable CloudKit in Xcode to invite family members."
            }
            return nil
        }

        let privateDatabase = container.privateCloudDatabase
        let resolvedName = householdName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "My Pack"
            : householdName.trimmingCharacters(in: .whitespacesAndNewlines)

        do {
            let zone = CKRecordZone(zoneID: Self.householdZoneID)
            let savedZone = try await privateDatabase.save(zone)

            let recordID = CKRecord.ID(
                recordName: Self.householdRecordName,
                zoneID: savedZone.zoneID
            )

            let householdRecord: CKRecord
            do {
                householdRecord = try await privateDatabase.record(for: recordID)
            } catch let ckError as CKError where ckError.code == .unknownItem || ckError.code == .zoneNotFound {
                householdRecord = CKRecord(recordType: Self.householdRecordType, recordID: recordID)
            }

            householdRecord["name"] = resolvedName as CKRecordValue
            householdRecord["dogsCount"] = max(0, dogsCount) as CKRecordValue
            householdRecord["updatedAt"] = Date() as CKRecordValue

            let shareTitle = "\(resolvedName) — PawPulse"
            let share: CKShare
            if let existingShareRef = householdRecord.share,
               let fetchedShare = try? await privateDatabase.record(for: existingShareRef.recordID) as? CKShare {
                share = fetchedShare
                share[CKShare.SystemFieldKey.title] = shareTitle as CKRecordValue
            } else {
                let newShare = CKShare(rootRecord: householdRecord)
                newShare.publicPermission = .none
                newShare[CKShare.SystemFieldKey.title] = shareTitle as CKRecordValue
                newShare[CKShare.SystemFieldKey.shareType] = "com.pawpulse.doghealth.household" as CKRecordValue
                share = newShare
            }

            let (saveResults, _) = try await privateDatabase.modifyRecords(
                saving: [householdRecord, share],
                deleting: [],
                savePolicy: .changedKeys,
                atomically: true
            )

            _ = try saveResults[householdRecord.recordID]?.get()
            let savedShareRecord = try saveResults[share.recordID]?.get()
            let finalShare = (savedShareRecord as? CKShare) ?? share

            activeShare = finalShare
            shareContainer = container
            sharedParticipants = formatParticipants(finalShare.participants)

            return (finalShare, container)
        } catch {
            lastError = friendlyErrorMessage(for: error)
            return nil
        }
    }

    private func resolveConfiguredContainer() -> CKContainer? {
        guard FileManager.default.ubiquityIdentityToken != nil else {
            return nil
        }
        return CKContainer(identifier: PersistenceController.cloudKitContainerIdentifier)
    }

    private func formatParticipants(_ participants: [CKShare.Participant]) -> [String] {
        let formatter = PersonNameComponentsFormatter()
        return participants.map { participant in
            let name: String
            if let components = participant.userIdentity.nameComponents {
                let formatted = formatter.string(from: components).trimmingCharacters(in: .whitespacesAndNewlines)
                name = formatted.isEmpty ? "Family Member" : formatted
            } else if let email = participant.userIdentity.lookupInfo?.emailAddress, !email.isEmpty {
                name = email
            } else if let phone = participant.userIdentity.lookupInfo?.phoneNumber, !phone.isEmpty {
                name = phone
            } else {
                name = participant.role == .owner ? "You" : "Invited Caregiver"
            }

            if participant.role == .owner {
                return "\(name) (Owner)"
            }
            switch participant.acceptanceStatus {
            case .accepted:
                return "\(name) (Joined)"
            case .pending:
                return "\(name) (Pending)"
            case .removed:
                return "\(name) (Removed)"
            case .unknown:
                return name
            @unknown default:
                return name
            }
        }
    }

    private func friendlyErrorMessage(for error: Error) -> String {
        guard let ckError = error as? CKError else {
            return "Could not connect to iCloud: \(error.localizedDescription)"
        }

        switch ckError.code {
        case .missingEntitlement:
            return "Enable the iCloud capability with CloudKit and container \(PersistenceController.cloudKitContainerIdentifier) under Signing & Capabilities in Xcode."
        case .notAuthenticated:
            return "Please sign into iCloud in the iOS Settings app to share dogs with family."
        case .networkUnavailable, .networkFailure:
            return "iCloud couldn't be reached. Check your internet connection and try again."
        case .quotaExceeded:
            return "Your iCloud storage is full. Free up space in iCloud Settings before creating a household share."
        case .permissionFailure:
            return "Permission denied by iCloud. Verify your Apple Developer team and container settings in Xcode."
        case .serverRejectedRequest, .badContainer:
            return "CloudKit container \(PersistenceController.cloudKitContainerIdentifier) isn't provisioned yet. Open Signing & Capabilities in Xcode to initialize it."
        default:
            return "iCloud error: \(ckError.localizedDescription)"
        }
    }
}
