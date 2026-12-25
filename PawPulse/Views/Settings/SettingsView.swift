import CloudKit
import PhotosUI
import SwiftData
import SwiftUI
import UIKit
import UserNotifications

struct SettingsView: View {
    let cloudSharingManager: CloudKitSharingManager

    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Environment(AppState.self) private var appState
    @Environment(BackgroundSettings.self) private var backgroundSettings

    @Query(sort: \Dog.name) private var dogs: [Dog]
    @Query(sort: \CareContact.name) private var contacts: [CareContact]

    @State private var backupURL: URL?
    @State private var backupError: String?
    @State private var activeSharePayload: ShareSheetPayload?
    @State private var shareFeedback: String?
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    @State private var notificationFeedback: String?
    @State private var showDemoLoadedAlert = false
    @State private var selectedBackgroundItem: PhotosPickerItem?

    private struct ShareSheetPayload: Identifiable {
        let id = UUID()
        let share: CKShare
        let container: CKContainer
    }

    var body: some View {
        @Bindable var bindableAppState = appState
        @Bindable var bindableBackground = backgroundSettings

        NavigationStack {
            Form {
                packAndCaregiverSection(appState: $bindableAppState)
                    .pawPulseFrostedListRow()

                appearanceSection(settings: $bindableBackground)
                    .pawPulseFrostedListRow()

                storageAndSyncSection(appState: $bindableAppState)
                    .pawPulseFrostedListRow()

                sharedHouseholdSection
                    .pawPulseFrostedListRow()

                unitsAndNotificationsSection(appState: $bindableAppState)
                    .pawPulseFrostedListRow()

                dataAndPortabilitySection
                    .pawPulseFrostedListRow()

                aboutSection
                    .pawPulseFrostedListRow()
            }
            .pawPulseScreenBackground()
            .navigationTitle("Settings")
            .task {
                await cloudSharingManager.checkAccountStatus()
                await refreshNotificationStatus()
                prepareBackupFile()
            }
            .onChange(of: selectedBackgroundItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    do {
                        if let data = try await newItem.loadTransferable(type: Data.self) {
                            await backgroundSettings.setCustomImage(data)
                        } else {
                            backgroundSettings.lastError = "Couldn't load the selected photo. Please try another."
                        }
                    } catch {
                        backgroundSettings.lastError = "Couldn't load photo: \(error.localizedDescription)"
                    }
                    selectedBackgroundItem = nil
                }
            }
            .onChange(of: dogs.count) { _, _ in
                prepareBackupFile()
            }
            .onChange(of: contacts.count) { _, _ in
                prepareBackupFile()
            }
            .sheet(item: $activeSharePayload) { payload in
                CloudSharingSheet(share: payload.share, container: payload.container)
            }
            .alert("Sample Pack Loaded", isPresented: $showDemoLoadedAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Milo & Luna and their sample medications, vaccinations, daily logs, and contacts are ready to explore.")
            }
        }
    }

    // MARK: - Pack & Caregiver

    private func packAndCaregiverSection(appState: Bindable<AppState>) -> some View {
        Section {
            NavigationLink {
                DogsListView()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "pawprint.fill")
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(PawPulseTheme.brandTeal, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    Text("Manage Dogs")
                    Spacer()
                    Text("\(dogs.count)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Your Caregiver Name")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                TextField("e.g. Alex", text: appState.caregiverName)
                    .textContentType(.givenName)
            }
            .padding(.vertical, 2)
        } header: {
            Text("Pack & Caregiver")
        } footer: {
            Text("Used as the \"Logged by\" name on daily logs, doses, weights, and symptoms for shared households.")
        }
    }

    // MARK: - Appearance

    private func appearanceSection(settings: Bindable<BackgroundSettings>) -> some View {
        let isPhotoActive = backgroundSettings.isEnabled && backgroundSettings.source != .none

        return Section {
            Toggle(
                "Photo Background",
                isOn: Binding(
                    get: { isPhotoActive },
                    set: { enabled in
                        if enabled {
                            if backgroundSettings.source == .none {
                                backgroundSettings.source = .bundledDefault
                            }
                            backgroundSettings.isEnabled = true
                        } else {
                            backgroundSettings.isEnabled = false
                        }
                    }
                )
            )
            .tint(PawPulseTheme.brandTeal)

            backgroundPreviewThumbnail(isPhotoActive: isPhotoActive)
                .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))

            PhotosPicker(
                selection: $selectedBackgroundItem,
                matching: .images
            ) {
                HStack {
                    Label("Choose Photo…", systemImage: "photo.on.rectangle.angled")
                        .foregroundStyle(PawPulseTheme.brandTeal)
                    Spacer()
                    if backgroundSettings.isSavingCustomImage {
                        ProgressView()
                    }
                }
            }
            .disabled(backgroundSettings.isSavingCustomImage)

            if isPhotoActive {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Blur")
                            .font(.subheadline)
                        Spacer()
                        Text("\(Int(backgroundSettings.blurRadius.rounded())) pt")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: settings.blurRadius, in: BackgroundSettings.blurRange, step: 1)
                        .tint(PawPulseTheme.brandTeal)
                }
                .padding(.vertical, 2)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Dim Overlay")
                            .font(.subheadline)
                        Spacer()
                        Text("\(Int((backgroundSettings.dimAmount * 100).rounded()))%")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: settings.dimAmount, in: BackgroundSettings.dimRange, step: 0.05)
                        .tint(PawPulseTheme.brandTeal)
                }
                .padding(.vertical, 2)
            }

            Button {
                selectedBackgroundItem = nil
                backgroundSettings.resetToDefault()
            } label: {
                Label("Reset to Default Photo", systemImage: "arrow.counterclockwise")
            }
            .tint(PawPulseTheme.brandTeal)
            .disabled(
                backgroundSettings.source == .bundledDefault &&
                backgroundSettings.isEnabled
            )

            Button {
                selectedBackgroundItem = nil
                backgroundSettings.usePlainBackground()
            } label: {
                Label("Use Plain Background", systemImage: "rectangle.fill")
            }
            .foregroundStyle(.secondary)
            .disabled(!isPhotoActive)

            if let error = backgroundSettings.lastError, !error.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Appearance")
        } footer: {
            Text("Custom background photos are resized and stored locally on this device so they never bloat iCloud sync.")
        }
    }

    private func backgroundPreviewThumbnail(isPhotoActive: Bool) -> some View {
        ZStack {
            if isPhotoActive, let image = backgroundSettings.currentImage {
                GeometryReader { proxy in
                    let previewBlur = CGFloat(backgroundSettings.blurRadius * 0.45)
                    let bleed = max(12, previewBlur * 2.0)
                    ZStack {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: proxy.size.width + bleed * 2, height: proxy.size.height + bleed * 2)
                            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
                            .blur(radius: previewBlur, opaque: true)

                        if colorScheme == .dark {
                            Color.black.opacity(backgroundSettings.dimAmount)
                        } else {
                            Color.white.opacity(backgroundSettings.dimAmount * 0.9)
                        }
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
                }
            } else {
                Color(uiColor: .systemGroupedBackground)
            }

            HStack(spacing: 10) {
                Image(systemName: isPhotoActive ? "photo.fill" : "rectangle.dashed")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(PawPulseTheme.brandTeal)
                VStack(alignment: .leading, spacing: 1) {
                    Text(isPhotoActive ? backgroundSettings.source.title : "Plain Background")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(isPhotoActive ? "Frosted cards preview" : "Standard system background")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(PawPulseTheme.cardMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .frame(height: 132)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
        )
    }

    // MARK: - Storage & Cloud Sync

    private func storageAndSyncSection(appState: Bindable<AppState>) -> some View {
        Section {
            ForEach(SyncStorageMode.allCases) { mode in
                let isSelected = appState.wrappedValue.storageMode == mode
                Button {
                    guard appState.wrappedValue.storageMode != mode else { return }
                    appState.wrappedValue.storageMode = mode
                    appState.wrappedValue.showRestartRequiredBanner = true
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: mode == .localOnly ? "iphone" : "icloud.and.arrow.up.fill")
                            .font(.headline)
                            .foregroundStyle(isSelected ? .white : PawPulseTheme.brandTeal)
                            .frame(width: 32, height: 32)
                            .background(
                                isSelected ? PawPulseTheme.brandTeal : PawPulseTheme.brandTeal.opacity(0.12),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )

                        VStack(alignment: .leading, spacing: 2) {
                            Text(mode.title)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text(mode.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer()

                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title3)
                                .foregroundStyle(PawPulseTheme.brandTeal)
                        } else {
                            Image(systemName: "circle")
                                .font(.title3)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            }

            if appState.wrappedValue.showRestartRequiredBanner {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                        .foregroundStyle(.orange)
                    Text("Storage mode updated. Close and relaunch PawPulse for the change to take effect.")
                        .font(.caption)
                        .foregroundStyle(.primary)
                }
                .padding(.vertical, 4)
                .listRowBackground(Color.orange.opacity(0.10))
            }

            LabeledContent("Sync Engine") {
                Text(appState.wrappedValue.cloudSyncActive ? "iCloud Active" : "Local Store")
                    .foregroundStyle(appState.wrappedValue.cloudSyncActive ? PawPulseTheme.brandTeal : Color.secondary)
                    .fontWeight(.medium)
            }

            LabeledContent("Status") {
                Text(appState.wrappedValue.lastSyncStatusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.trailing)
            }

            HStack {
                Text("iCloud Account")
                Spacer()
                Text(cloudSharingManager.accountStatus.rawValue)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button {
                    Task {
                        await cloudSharingManager.checkAccountStatus()
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.subheadline)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Refresh iCloud account status")
            }
        } header: {
            Text("Storage & Cloud Sync")
        } footer: {
            Text("Changing storage mode switches the SwiftData container on the next app relaunch.")
        }
    }

    // MARK: - Shared Household

    private var sharedHouseholdSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text("Household Name")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                TextField(
                    "e.g. Our Pack",
                    text: Binding(
                        get: { cloudSharingManager.householdName },
                        set: { cloudSharingManager.householdName = $0 }
                    )
                )
            }
            .padding(.vertical, 2)

            if cloudSharingManager.sharedParticipants.isEmpty {
                LabeledContent("Caregivers in Household") {
                    Text("Just you")
                        .foregroundStyle(.secondary)
                }
            } else {
                ForEach(cloudSharingManager.sharedParticipants, id: \.self) { participant in
                    Label(participant, systemImage: "person.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                }
            }

            Button {
                inviteFamilyCaregiver()
            } label: {
                HStack {
                    if cloudSharingManager.isLoading {
                        ProgressView()
                            .padding(.trailing, 4)
                    } else {
                        Image(systemName: "person.badge.plus")
                    }
                    Text("Invite Family Caregiver via iCloud")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
            }
            .disabled(cloudSharingManager.isLoading)
            .tint(PawPulseTheme.brandTeal)

            if let message = shareFeedback ?? cloudSharingManager.lastError, !message.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "info.circle.fill")
                        .foregroundStyle(.orange)
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Shared Household (Family Caregivers)")
        } footer: {
            Text("Requires signing in to iCloud with the PawPulse CloudKit container enabled in Signing & Capabilities.")
        }
    }

    // MARK: - Units & Notifications

    private func unitsAndNotificationsSection(appState: Bindable<AppState>) -> some View {
        Section("Units & Notifications") {
            Picker("Weight Unit", selection: appState.weightUnit) {
                ForEach(WeightUnit.allCases) { unit in
                    Text(unit.label).tag(unit)
                }
            }
            .pickerStyle(.segmented)

            LabeledContent("Notifications") {
                Text(notificationStatusLabel)
                    .font(.subheadline)
                    .foregroundStyle(notificationStatusColor)
            }

            if notificationStatus == .notDetermined {
                Button {
                    Task {
                        let granted = await NotificationManager.shared.requestAuthorization()
                        await refreshNotificationStatus()
                        if granted {
                            NotificationManager.shared.rescheduleAll(dogs: dogs)
                            notificationFeedback = "Reminders enabled and scheduled for \(dogs.count) dog(s)."
                        } else {
                            notificationFeedback = "Permission not granted. You can enable notifications in iOS Settings."
                        }
                    }
                } label: {
                    Label("Enable Reminders", systemImage: "bell.badge.fill")
                }
                .tint(PawPulseTheme.brandTeal)
            } else if notificationStatus == .denied {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    Label("Open iOS Notification Settings", systemImage: "gear")
                }
            }

            Button {
                NotificationManager.shared.rescheduleAll(dogs: dogs)
                notificationFeedback = "Rescheduled medication and vaccination reminders."
            } label: {
                Label("Reschedule All Reminders", systemImage: "arrow.clockwise.circle")
            }
            .tint(PawPulseTheme.brandTeal)

            if let notificationFeedback {
                Text(notificationFeedback)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Data & Portability

    private var dataAndPortabilitySection: some View {
        Section {
            if let backupURL {
                ShareLink(
                    item: backupURL,
                    preview: SharePreview(
                        "PawPulse Backup.json",
                        icon: Image(systemName: "doc.text.fill")
                    )
                ) {
                    Label("Export Full JSON Backup", systemImage: "square.and.arrow.up")
                }
                .tint(PawPulseTheme.brandTeal)
            } else {
                Button {
                    prepareBackupFile()
                } label: {
                    Label("Prepare Full JSON Backup", systemImage: "doc.badge.gearshape")
                }
                .tint(PawPulseTheme.brandTeal)
            }

            if let backupError {
                Text(backupError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            Button {
                SampleDataSeeder.loadDemoPack(context: modelContext)
                if appState.selectedDogID == nil,
                   let firstDog = try? modelContext.fetch(FetchDescriptor<Dog>()).first {
                    appState.selectDog(firstDog)
                }
                NotificationManager.shared.rescheduleAll(dogs: dogs)
                prepareBackupFile()
                showDemoLoadedAlert = true
            } label: {
                Label("Load Sample Pack (Milo & Luna)", systemImage: "sparkles")
            }
            .tint(PawPulseTheme.brandTeal)
        } header: {
            Text("Data & Portability")
        } footer: {
            Text("Export all dog profiles, medications, visits, vaccinations, weight trends, and care contacts as portable JSON.")
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        Section("About") {
            LabeledContent("App Version") {
                Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                    .foregroundStyle(.secondary)
            }
            LabeledContent("CloudKit Container") {
                Text(PersistenceController.cloudKitContainerIdentifier)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    // MARK: - Helpers

    private var notificationStatusLabel: String {
        switch notificationStatus {
        case .authorized: return "Enabled"
        case .provisional: return "Provisional"
        case .ephemeral: return "Ephemeral"
        case .denied: return "Denied"
        case .notDetermined: return "Not Set"
        @unknown default: return "Unknown"
        }
    }

    private var notificationStatusColor: Color {
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral: return .green
        case .denied: return .red
        case .notDetermined: return .secondary
        @unknown default: return .secondary
        }
    }

    private func refreshNotificationStatus() async {
        await NotificationManager.shared.refreshAuthorizationStatus()
        notificationStatus = NotificationManager.shared.authorizationStatus
    }

    private func inviteFamilyCaregiver() {
        shareFeedback = nil
        Task { @MainActor in
            if let (share, container) = await cloudSharingManager.prepareHouseholdShare(dogsCount: dogs.count) {
                activeSharePayload = ShareSheetPayload(share: share, container: container)
            } else if let error = cloudSharingManager.lastError, !error.isEmpty {
                shareFeedback = error
            } else {
                shareFeedback = "iCloud sharing isn't available in this environment. Sign in to iCloud with the CloudKit entitlement enabled to invite family caregivers."
            }
        }
    }

    private func prepareBackupFile() {
        backupError = nil
        do {
            backupURL = try DataBackupService.writeTemporaryBackupFile(
                dogs: dogs,
                contacts: contacts
            )
        } catch {
            backupURL = nil
            backupError = "Could not prepare JSON backup: \(error.localizedDescription)"
        }
    }
}
