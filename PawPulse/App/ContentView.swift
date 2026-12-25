import SwiftData
import SwiftUI

struct ContentView: View {
    let cloudSharingManager: CloudKitSharingManager

    @Environment(AppState.self) private var appState
    @Environment(BackgroundSettings.self) private var backgroundSettings
    @Query(sort: \Dog.name) private var dogs: [Dog]

    @State private var showOnboarding = false

    var body: some View {
        @Bindable var bindableAppState = appState

        TabView(selection: $bindableAppState.selectedTab) {
            DashboardView()
                .tabItem {
                    Label("Summary", systemImage: "heart.text.square.fill")
                }
                .tag(AppTab.summary)

            CareHubView()
                .tabItem {
                    Label("Care", systemImage: "checklist")
                }
                .tag(AppTab.care)

            HealthHubView()
                .tabItem {
                    Label("Health", systemImage: "stethoscope")
                }
                .tag(AppTab.health)

            ContactsView()
                .tabItem {
                    Label("Contacts", systemImage: "phone.circle.fill")
                }
                .tag(AppTab.contacts)

            SettingsView(cloudSharingManager: cloudSharingManager)
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
                .tag(AppTab.settings)
        }
        .tint(PawPulseTheme.brandTeal)
        .onAppear {
            evaluateOnboarding()
            ensureValidDogSelection()
        }
        .onChange(of: dogs.count) { _, _ in
            ensureValidDogSelection()
        }
        .onChange(of: appState.hasCompletedOnboarding) { _, completed in
            if completed {
                showOnboarding = false
            }
        }
        .sheet(isPresented: $showOnboarding) {
            OnboardingView()
                .environment(appState)
                .environment(backgroundSettings)
        }
    }

    private func evaluateOnboarding() {
        if !appState.hasCompletedOnboarding && dogs.isEmpty {
            showOnboarding = true
        }
    }

    private func ensureValidDogSelection() {
        if let first = dogs.first {
            if appState.selectedDogID == nil ||
               !dogs.contains(where: { $0.id == appState.selectedDogID }) {
                appState.selectDog(first)
            }
        } else if appState.selectedDogID != nil {
            appState.selectedDogID = nil
        }
    }
}
