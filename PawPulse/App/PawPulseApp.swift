import SwiftData
import SwiftUI

@main
@MainActor
struct PawPulseApp: App {
    @State private var appState: AppState
    @State private var cloudSharingManager = CloudKitSharingManager()
    @State private var backgroundSettings = BackgroundSettings()
    let modelContainer: ModelContainer

    init() {
        AskPawPulseFirebaseConfigurator.configureIfAvailable()
        let initialAppState = AppState()
        let result = PersistenceController.makeModelContainer(mode: initialAppState.storageMode)
        initialAppState.cloudSyncActive = result.isUsingCloudKit
        initialAppState.lastSyncStatusMessage = result.statusMessage
        _appState = State(initialValue: initialAppState)
        modelContainer = result.container
    }

    var body: some Scene {
        WindowGroup {
            ContentView(cloudSharingManager: cloudSharingManager)
                .environment(appState)
                .environment(backgroundSettings)
                .modelContainer(modelContainer)
                .task {
                    await cloudSharingManager.checkAccountStatus()
                    await NotificationManager.shared.refreshAuthorizationStatus()
                }
        }
    }
}
