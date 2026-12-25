import Foundation
import SwiftData

enum PersistenceController {
    static let cloudKitContainerIdentifier = "iCloud.com.pawpulse.doghealth"

    static let schema = Schema([
        Dog.self,
        Medication.self,
        MedicationDoseLog.self,
        VetVisit.self,
        Vaccination.self,
        DailyCareLog.self,
        WeightEntry.self,
        Allergy.self,
        SymptomEntry.self,
        CareContact.self,
        WellnessFeedback.self,
        DogWellnessModelState.self
    ])

    static func makeModelContainer(
        mode: SyncStorageMode
    ) -> (container: ModelContainer, isUsingCloudKit: Bool, statusMessage: String) {
        if mode == .iCloudShared {
            let cloudConfiguration = ModelConfiguration(
                "PawPulseCloud",
                schema: schema,
                isStoredInMemoryOnly: false,
                cloudKitDatabase: .private(cloudKitContainerIdentifier)
            )
            do {
                let container = try ModelContainer(for: schema, configurations: [cloudConfiguration])
                return (
                    container: container,
                    isUsingCloudKit: true,
                    statusMessage: "Syncing privately with iCloud (\(cloudKitContainerIdentifier))"
                )
            } catch {
                let fallback = makeLocalContainer()
                return (
                    container: fallback.container,
                    isUsingCloudKit: false,
                    statusMessage: "iCloud Sync unavailable right now. Using on-device storage instead."
                )
            }
        }

        let local = makeLocalContainer()
        return (
            container: local.container,
            isUsingCloudKit: false,
            statusMessage: local.statusMessage
        )
    }

    static func makeInMemoryContainer() throws -> ModelContainer {
        let memoryConfiguration = ModelConfiguration(
            "PawPulsePreview",
            schema: schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        return try ModelContainer(for: schema, configurations: [memoryConfiguration])
    }

    private static func makeLocalContainer() -> (container: ModelContainer, statusMessage: String) {
        let localConfiguration = ModelConfiguration(
            "PawPulseLocal",
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .none
        )
        do {
            let container = try ModelContainer(for: schema, configurations: [localConfiguration])
            return (
                container: container,
                statusMessage: "Stored privately on this iPhone"
            )
        } catch {
            let memoryConfiguration = ModelConfiguration(
                "PawPulseFallbackMemory",
                schema: schema,
                isStoredInMemoryOnly: true,
                cloudKitDatabase: .none
            )
            if let memoryContainer = try? ModelContainer(for: schema, configurations: [memoryConfiguration]) {
                return (
                    container: memoryContainer,
                    statusMessage: "Temporary in-memory mode active because local storage could not be opened."
                )
            }
            preconditionFailure("Unable to initialize any SwiftData ModelContainer: \(error.localizedDescription)")
        }
    }
}
