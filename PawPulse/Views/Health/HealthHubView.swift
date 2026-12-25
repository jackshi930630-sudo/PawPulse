import SwiftData
import SwiftUI

struct HealthHubView: View {
    @Environment(AppState.self) private var appState
    @Query(sort: \Dog.createdAt) private var dogs: [Dog]
    @Query private var allModelStates: [DogWellnessModelState]

    @State private var showingAddDog = false
    @State private var showingExportSheet = false
    @State private var showingAskPawPulseSheet = false

    init() {}

    private var selectedDog: Dog? {
        appState.selectedDog(from: dogs)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    DogSwitcherHeader(
                        dogs: dogs,
                        selectedDog: selectedDog,
                        onSelect: { dog in
                            appState.selectDog(dog)
                        },
                        onAddDog: {
                            showingAddDog = true
                        }
                    )

                    if let dog = selectedDog {
                        VStack(alignment: .leading, spacing: 16) {
                            earlyWellnessAlertLink(for: dog)

                            askPawPulseButton(for: dog)

                            exportSummaryButton(for: dog)

                            SectionHeaderRow(title: "Health Records")

                            weightCardLink(for: dog)
                            vaccinationsCardLink(for: dog)
                            vetVisitsCardLink(for: dog)
                            symptomsAllergiesCardLink(for: dog)
                        }
                        .padding(.horizontal)
                    } else {
                        EmptyStateCard(
                            icon: "heart.text.square.fill",
                            title: "No Dogs Yet",
                            message: "Add your dog's profile to track weight trends, vaccinations, vet visits, allergies, and symptoms.",
                            actionTitle: "Add Dog"
                        ) {
                            showingAddDog = true
                        }
                        .padding(.horizontal)
                        .padding(.top, 8)
                    }
                }
                .padding(.vertical)
                .padding(.bottom, 16)
            }
            .pawPulseScreenBackground()
            .navigationTitle("Health")
            .sheet(isPresented: $showingAddDog) {
                AddEditDogView()
            }
            .sheet(isPresented: $showingExportSheet) {
                if let dog = selectedDog {
                    HealthSummaryExportView(dog: dog)
                }
            }
            .sheet(isPresented: $showingAskPawPulseSheet) {
                AskPawPulseView(initialDog: selectedDog)
            }
        }
    }

    private func earlyWellnessAlertLink(for dog: Dog) -> some View {
        let modelState = allModelStates.first { $0.dogID == dog.id }
        let assessment = WellnessEngine.assess(dog: dog, on: Date(), modelState: modelState)

        return NavigationLink {
            WellnessInsightsView(dog: dog)
        } label: {
            HStack(spacing: 14) {
                WellnessScoreRing(
                    score: assessment.riskScore,
                    level: assessment.level,
                    size: 46,
                    lineWidth: 5
                )

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("Early Wellness Alert")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        StatusPill(
                            text: assessment.level.displayTitle,
                            color: assessment.level.tint
                        )
                    }
                    Text(assessment.headline)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(14)
            .background(
                PawPulseTheme.cardMaterial,
                in: RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                    .stroke(
                        assessment.level == .urgent
                            ? Color.red.opacity(0.45)
                            : assessment.level.tint.opacity(0.24),
                        lineWidth: 1
                    )
            )
            .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
        }
        .buttonStyle(.plain)
    }

    private func askPawPulseButton(for dog: Dog) -> some View {
        Button {
            showingAskPawPulseSheet = true
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(PawPulseTheme.brandTeal.opacity(0.14))
                        .frame(width: 46, height: 46)
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(PawPulseTheme.brandTeal)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("Ask PawPulse")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text("Snap a photo to ask about \(dog.name)'s food, skin, or care")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Spacer()

                Image(systemName: "sparkles")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(PawPulseTheme.brandTeal)
            }
            .padding(14)
            .background(
                PawPulseTheme.cardMaterial,
                in: RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                    .stroke(PawPulseTheme.brandTeal.opacity(0.22), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
        }
        .buttonStyle(.plain)
    }

    private func exportSummaryButton(for dog: Dog) -> some View {
        Button {
            showingExportSheet = true
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(PawPulseTheme.brandTeal.opacity(0.14))
                        .frame(width: 46, height: 46)
                    Image(systemName: "doc.richtext.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(PawPulseTheme.brandTeal)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("Health Summary Export")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text("Share \(dog.name)'s vet-ready records & medications")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Spacer()

                Image(systemName: "square.and.arrow.up")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(PawPulseTheme.brandTeal)
            }
            .padding(14)
            .background(
                PawPulseTheme.cardMaterial,
                in: RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                    .stroke(PawPulseTheme.brandTeal.opacity(0.22), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
        }
        .buttonStyle(.plain)
    }

    private func weightCardLink(for dog: Dog) -> some View {
        let latest = dog.latestWeightEntry
        let sorted = dog.sortedWeightEntries
        let unit = appState.weightUnit

        return NavigationLink {
            WeightChartView(dog: dog)
        } label: {
            HealthCard(
                title: "Weight Trends",
                icon: "chart.xyaxis.line",
                tint: PawPulseTheme.brandTeal,
                trailingText: sorted.isEmpty ? nil : "\(sorted.count) logs"
            ) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        if let latest {
                            Text(unit.formatted(latest.weightKg))
                                .font(.title2.bold().monospacedDigit())
                                .foregroundStyle(.primary)

                            HStack(spacing: 8) {
                                weightStatusPill(for: dog, latestKg: latest.weightKg)

                                if sorted.count >= 2 {
                                    let prev = sorted[sorted.count - 2]
                                    let delta = unit.convertFromKg(latest.weightKg - prev.weightKg)
                                    Text(formatSignedDelta(delta, unit: unit))
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        } else {
                            Text("No weight logged")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.secondary)
                            Text("Tap to record baseline weight and chart trends")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func vaccinationsCardLink(for dog: Dog) -> some View {
        let all = dog.sortedVaccinations
        let upToDateCount = all.filter { $0.status == .upToDate }.count
        let dueSoonCount = dog.dueSoonVaccinations.count
        let overdueCount = dog.overdueVaccinations.count

        return NavigationLink {
            VaccinationsView(dog: dog)
        } label: {
            HealthCard(
                title: "Vaccinations",
                icon: "syringe.fill",
                tint: .blue,
                trailingText: all.isEmpty ? nil : "\(all.count) total"
            ) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        if all.isEmpty {
                            Text("No vaccinations recorded")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.secondary)
                            Text("Track Rabies, DHPP, Bordetella & due dates")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        } else {
                            HStack(spacing: 14) {
                                miniCount(value: upToDateCount, label: "Up to Date", color: .green)
                                miniCount(value: dueSoonCount, label: "Due Soon", color: .orange)
                                miniCount(value: overdueCount, label: "Overdue", color: .red)
                            }
                        }
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func vetVisitsCardLink(for dog: Dog) -> some View {
        let visits = dog.sortedVetVisits
        let latest = visits.first

        return NavigationLink {
            VetVisitsView(dog: dog)
        } label: {
            HealthCard(
                title: "Vet Visits",
                icon: "stethoscope",
                tint: .indigo,
                trailingText: visits.isEmpty ? nil : "\(visits.count) visits"
            ) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        if let latest {
                            Text(latest.clinicName)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("Last visit: \(latest.date.formatted(date: .abbreviated, time: .omitted)) • \(latest.visitType.rawValue)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("No vet visits yet")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.secondary)
                            Text("Log exams, diagnoses, treatments & follow-ups")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func symptomsAllergiesCardLink(for dog: Dog) -> some View {
        let activeSymptoms = dog.activeSymptoms.count
        let allergyCount = (dog.allergies ?? []).count

        return NavigationLink {
            SymptomsAllergiesView(dog: dog)
        } label: {
            HealthCard(
                title: "Symptoms & Allergies",
                icon: "allergens.fill",
                tint: .orange,
                trailingText: activeSymptoms > 0 ? "\(activeSymptoms) active" : nil
            ) {
                HStack(alignment: .center, spacing: 12) {
                    HStack(spacing: 16) {
                        miniCount(
                            value: activeSymptoms,
                            label: "Active Symptoms",
                            color: activeSymptoms == 0 ? .green : .orange
                        )
                        miniCount(
                            value: allergyCount,
                            label: allergyCount == 1 ? "Allergy" : "Allergies",
                            color: allergyCount == 0 ? .secondary : .red
                        )
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func miniCount(value: Int, label: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(value)")
                .font(.title3.bold().monospacedDigit())
                .foregroundStyle(color)
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private func weightStatusPill(for dog: Dog, latestKg: Double) -> some View {
        if let rawMin = dog.targetMinWeightKg, let rawMax = dog.targetMaxWeightKg {
            let minKg = min(rawMin, rawMax)
            let maxKg = max(rawMin, rawMax)
            if latestKg < minKg {
                StatusPill(text: "Below Target", color: .orange, icon: "arrow.down.circle.fill")
            } else if latestKg > maxKg {
                StatusPill(text: "Above Target", color: .orange, icon: "arrow.up.circle.fill")
            } else {
                StatusPill(text: "In Target Range", color: .green, icon: "checkmark.circle.fill")
            }
        } else {
            StatusPill(text: "No Target Set", color: .secondary, icon: "target")
        }
    }

    private func formatSignedDelta(_ delta: Double, unit: WeightUnit) -> String {
        if abs(delta) < 0.05 {
            return String(format: "0.0 %@", unit.rawValue)
        }
        return String(format: "%+.1f %@", delta, unit.rawValue)
    }
}
