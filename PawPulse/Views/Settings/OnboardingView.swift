import SwiftData
import SwiftUI
import UIKit

struct OnboardingView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState

    @State private var showAddDogSheet = false

    init() {}

    var body: some View {
        @Bindable var bindableAppState = appState

        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    heroHeader

                    // Card 1: Storage Mode
                    onboardingCard(
                        icon: "icloud.and.arrow.up.fill",
                        iconColor: PawPulseTheme.brandTeal,
                        title: "Choose Storage & Sync"
                    ) {
                        VStack(spacing: 10) {
                            ForEach(SyncStorageMode.allCases) { mode in
                                storageOptionRow(mode: mode, isSelected: appState.storageMode == mode)
                            }
                        }
                    }

                    // Card 2: Preferences
                    onboardingCard(
                        icon: "slider.horizontal.3",
                        iconColor: .indigo,
                        title: "Personalize Your Pack"
                    ) {
                        VStack(alignment: .leading, spacing: 14) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Preferred Weight Unit")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Picker("Weight Unit", selection: $bindableAppState.weightUnit) {
                                    ForEach(WeightUnit.allCases) { unit in
                                        Text(unit.label).tag(unit)
                                    }
                                }
                                .pickerStyle(.segmented)
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text("Your Caregiver Name")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                TextField("e.g. Alex", text: $bindableAppState.caregiverName)
                                    .textContentType(.givenName)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                Text("Shown on care logs, medications, and weight updates.")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    // Card 3: Highlights
                    onboardingCard(
                        icon: "heart.text.square.fill",
                        iconColor: .pink,
                        title: "Everything in One Place"
                    ) {
                        VStack(alignment: .leading, spacing: 12) {
                            featureRow(
                                icon: "pills.fill",
                                tint: .blue,
                                title: "Medications & Reminders",
                                subtitle: "Track daily doses, prevent double-dosing, and get timely alerts."
                            )
                            featureRow(
                                icon: "doc.richtext.fill",
                                tint: PawPulseTheme.brandTeal,
                                title: "Vet Health Summary PDF",
                                subtitle: "Share allergies, vaccines, and weight trends in one tap."
                            )
                            featureRow(
                                icon: "person.2.fill",
                                tint: .orange,
                                title: "Family Caregiver Ready",
                                subtitle: "Keep partners, family, and emergency contacts in sync."
                            )
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .pawPulseScreenBackground()
            .interactiveDismissDisabled()
            .safeAreaInset(edge: .bottom) {
                bottomCTABar
            }
            .sheet(
                isPresented: $showAddDogSheet,
                onDismiss: {
                    appState.hasCompletedOnboarding = true
                    dismiss()
                }
            ) {
                AddEditDogView(dog: nil)
            }
        }
    }

    // MARK: - Subviews

    private var heroHeader: some View {
        VStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [PawPulseTheme.brandTeal, PawPulseTheme.brandTeal.opacity(0.75)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 72, height: 72)
                    .shadow(color: PawPulseTheme.brandTeal.opacity(0.28), radius: 12, y: 6)

                Image(systemName: "pawprint.fill")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(.white)
            }

            Text("Welcome to PawPulse")
                .font(.largeTitle.weight(.bold))
                .multilineTextAlignment(.center)

            Text("An Apple Health-inspired home for your dogs' daily care, medications, vet records, and emergencies.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)
        }
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private func onboardingCard<Content: View>(
        icon: String,
        iconColor: Color,
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(iconColor, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                Text(title)
                    .font(.headline)
            }
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                .fill(PawPulseTheme.cardMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private func storageOptionRow(mode: SyncStorageMode, isSelected: Bool) -> some View {
        Button {
            appState.storageMode = mode
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: mode == .localOnly ? "iphone" : "icloud.fill")
                    .font(.headline)
                    .foregroundStyle(isSelected ? .white : PawPulseTheme.brandTeal)
                    .frame(width: 32, height: 32)
                    .background(
                        isSelected ? PawPulseTheme.brandTeal : PawPulseTheme.brandTeal.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(mode.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(mode.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }

                Spacer()

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? PawPulseTheme.brandTeal : Color.secondary.opacity(0.4))
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? PawPulseTheme.brandTeal.opacity(0.08) : Color(uiColor: .tertiarySystemFill))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(isSelected ? PawPulseTheme.brandTeal : .clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
    }

    private func featureRow(icon: String, tint: Color, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)
                .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 7, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var bottomCTABar: some View {
        VStack(spacing: 10) {
            Button {
                showAddDogSheet = true
            } label: {
                Label("Add My First Dog", systemImage: "plus.circle.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(PawPulseTheme.brandTeal)

            Button {
                SampleDataSeeder.loadDemoPack(context: modelContext)
                if let firstDog = try? modelContext.fetch(FetchDescriptor<Dog>()).first {
                    appState.selectDog(firstDog)
                }
                appState.hasCompletedOnboarding = true
                dismiss()
            } label: {
                Label("Explore with Demo Pack", systemImage: "sparkles")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.bordered)
            .tint(PawPulseTheme.brandTeal)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }
}
