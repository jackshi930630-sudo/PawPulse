import Foundation
import Observation

enum AppTab: Int, CaseIterable, Hashable {
    case summary
    case care
    case health
    case contacts
    case settings
}

@MainActor
@Observable
final class AppState {
    private enum Keys {
        static let selectedDogID = "pawpulse.selectedDogID"
        static let weightUnit = "pawpulse.weightUnit"
        static let caregiverName = "pawpulse.caregiverName"
        static let storageMode = "pawpulse.storageMode"
        static let hasCompletedOnboarding = "pawpulse.hasCompletedOnboarding"
    }

    @ObservationIgnored
    private let defaults: UserDefaults

    var selectedTab: AppTab = .summary

    var selectedDogID: UUID? {
        didSet {
            if let id = selectedDogID {
                defaults.set(id.uuidString, forKey: Keys.selectedDogID)
            } else {
                defaults.removeObject(forKey: Keys.selectedDogID)
            }
        }
    }

    var weightUnit: WeightUnit {
        didSet {
            defaults.set(weightUnit.rawValue, forKey: Keys.weightUnit)
        }
    }

    var caregiverName: String {
        didSet {
            defaults.set(caregiverName, forKey: Keys.caregiverName)
        }
    }

    var storageMode: SyncStorageMode {
        didSet {
            defaults.set(storageMode.rawValue, forKey: Keys.storageMode)
        }
    }

    var hasCompletedOnboarding: Bool {
        didSet {
            defaults.set(hasCompletedOnboarding, forKey: Keys.hasCompletedOnboarding)
        }
    }

    var cloudSyncActive: Bool = false
    var lastSyncStatusMessage: String = "Stored privately on this iPhone"
    var showRestartRequiredBanner: Bool = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let savedDogID = defaults.string(forKey: Keys.selectedDogID) {
            self.selectedDogID = UUID(uuidString: savedDogID)
        } else {
            self.selectedDogID = nil
        }

        if let rawUnit = defaults.string(forKey: Keys.weightUnit),
           let unit = WeightUnit(rawValue: rawUnit) {
            self.weightUnit = unit
        } else {
            self.weightUnit = .lbs
        }

        let storedCaregiver = defaults.string(forKey: Keys.caregiverName)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let storedCaregiver, !storedCaregiver.isEmpty {
            self.caregiverName = storedCaregiver
        } else {
            self.caregiverName = "Me"
        }

        if let rawMode = defaults.string(forKey: Keys.storageMode),
           let mode = SyncStorageMode(rawValue: rawMode) {
            self.storageMode = mode
        } else {
            self.storageMode = .localOnly
        }

        self.hasCompletedOnboarding = defaults.bool(forKey: Keys.hasCompletedOnboarding)
    }

    func selectedDog(from dogs: [Dog]) -> Dog? {
        if let id = selectedDogID, let match = dogs.first(where: { $0.id == id }) {
            return match
        }
        return dogs.first
    }

    func selectDog(_ dog: Dog) {
        selectedDogID = dog.id
    }
}
