import SwiftData
import SwiftUI
import UIKit

struct DogDetailView: View {
    let dog: Dog

    @Query(sort: \Dog.createdAt) private var dogs: [Dog]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState

    @State private var showEditSheet = false
    @State private var showExportSheet = false
    @State private var showAddMedicationSheet = false
    @State private var showDeleteConfirmation = false
    @State private var copiedField: String?
    @State private var copyTrigger = 0

    private var isActiveDog: Bool {
        appState.selectedDog(from: dogs)?.id == dog.id
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                heroHeader

                keyStatGrid

                if let allergies = dog.allergies, !allergies.isEmpty {
                    allergiesAlertStrip(allergies)
                }

                exportSummaryButton

                microchipAndInsuranceCard

                healthRecordsCard

                activeMedicationsCard

                if !dog.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    notesCard
                }

                deleteProfileButton
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .pawPulseScreenBackground()
        .navigationTitle(dog.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") {
                    showEditSheet = true
                }
                .fontWeight(.semibold)
            }
        }
        .sensoryFeedback(.success, trigger: copyTrigger)
        .sheet(isPresented: $showEditSheet) {
            AddEditDogView(dog: dog)
        }
        .sheet(isPresented: $showExportSheet) {
            HealthSummaryExportView(dog: dog)
        }
        .sheet(isPresented: $showAddMedicationSheet) {
            AddEditMedicationView(dog: dog)
        }
        .confirmationDialog(
            "Delete \(dog.name)?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete Profile & Records", role: .destructive) {
                let targetDog = dog
                let context = modelContext
                dismiss()
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(350))
                    guard !targetDog.isDeleted else { return }
                    context.delete(targetDog)
                    try? context.save()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("All medications, vaccinations, vet visits, weights, symptoms, allergies, and daily care logs for \(dog.name) will be permanently deleted.")
        }
    }

    // MARK: - Hero Header

    private var heroHeader: some View {
        VStack(spacing: 10) {
            DogAvatarView(dog: dog, size: 92)
                .overlay(
                    Circle()
                        .stroke(dog.accentColor.color, lineWidth: 3)
                )
                .shadow(color: dog.accentColor.color.opacity(0.24), radius: 8, x: 0, y: 4)

            VStack(spacing: 4) {
                Text(dog.name)
                    .font(.title2.weight(.bold))

                Text(dog.breed.isEmpty ? "Dog Profile" : dog.breed)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    Label("Born \(dog.birthDate.formatted(date: .abbreviated, time: .omitted))", systemImage: "birthday.cake")
                    if let adoption = dog.adoptionDate {
                        Text("•")
                        Label("Gotcha \(adoption.formatted(date: .abbreviated, time: .omitted))", systemImage: "heart.fill")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            if isActiveDog {
                StatusPill(text: "Active in Summary", color: dog.accentColor.color, icon: "checkmark.circle.fill")
            } else {
                Button {
                    withAnimation(.snappy) {
                        appState.selectDog(dog)
                    }
                } label: {
                    Text("Set as Active Dog")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(dog.accentColor.color)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule(style: .continuous)
                                .fill(dog.accentColor.color.opacity(0.12))
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .padding(.horizontal, 14)
        .background(
            RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                .fill(PawPulseTheme.cardMaterial)
        )
    }

    // MARK: - Key Stats 2x2 Grid

    private var keyStatGrid: some View {
        let fixedLabel: String = {
            if !dog.isSpayedOrNeutered { return "Intact" }
            switch dog.sex {
            case .female: return "Spayed"
            case .male: return "Neutered"
            case .unknown: return "Fixed"
            }
        }()

        let weightSubtitle: String = {
            if let minKg = dog.targetMinWeightKg, let maxKg = dog.targetMaxWeightKg {
                return "Target \(appState.weightUnit.formatted(minKg))–\(appState.weightUnit.formatted(maxKg))"
            } else if let latest = dog.latestWeightEntry {
                return "Logged \(latest.date.formatted(date: .abbreviated, time: .omitted))"
            }
            return "Tap Weight History"
        }()

        let medsSubtitle: String = {
            let overdue = dog.overdueMedications.count
            let dueToday = dog.dueTodayMedications.count
            if overdue > 0 { return "\(overdue) overdue" }
            if dueToday > 0 { return "\(dueToday) due today" }
            return dog.activeMedications.isEmpty ? "None active" : "On track"
        }()

        return LazyVGrid(columns: [
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10)
        ], spacing: 10) {
            statTile(
                title: "Age",
                value: dog.ageDescription,
                subtitle: dog.birthDate.formatted(.dateTime.month().year()),
                icon: "calendar",
                tint: dog.accentColor.color
            )

            statTile(
                title: "Current Weight",
                value: dog.latestWeightEntry.map { appState.weightUnit.formatted($0.weightKg) } ?? "—",
                subtitle: weightSubtitle,
                icon: "scalemass.fill",
                tint: .indigo
            )

            statTile(
                title: "Sex",
                value: dog.sex.rawValue,
                subtitle: fixedLabel,
                icon: "pawprint.fill",
                tint: .teal
            )

            statTile(
                title: "Active Meds",
                value: "\(dog.activeMedications.count)",
                subtitle: medsSubtitle,
                icon: "pills.fill",
                tint: dog.overdueMedications.isEmpty ? .blue : .red
            )
        }
    }

    private func statTile(title: String, value: String, subtitle: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            Text(value)
                .font(.title3.weight(.bold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                .fill(PawPulseTheme.cardMaterial)
        )
    }

    // MARK: - Allergies Alert Strip

    private func allergiesAlertStrip(_ allergies: [Allergy]) -> some View {
        NavigationLink {
            SymptomsAllergiesView(dog: dog)
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.body)
                    .foregroundStyle(.red)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Known Allergies (\(allergies.count))")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(allergies) { allergy in
                                StatusPill(text: allergy.allergen, color: allergy.severity.color)
                            }
                        }
                    }
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .padding(.top, 4)
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                    .fill(Color.red.opacity(0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                    .stroke(Color.red.opacity(0.25), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Export PDF Button

    private var exportSummaryButton: some View {
        Button {
            showExportSheet = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "doc.richtext.fill")
                    .font(.body.weight(.semibold))
                Text("Export Vet Health Summary (PDF)")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Image(systemName: "square.and.arrow.up")
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 15)
            .background(
                RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                    .fill(dog.accentColor.color)
            )
            .shadow(color: dog.accentColor.color.opacity(0.24), radius: 6, x: 0, y: 3)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Microchip & Insurance

    private var microchipAndInsuranceCard: some View {
        let chip = dog.microchipNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        let provider = dog.insuranceProvider.trimmingCharacters(in: .whitespacesAndNewlines)
        let policy = dog.insurancePolicyNumber.trimmingCharacters(in: .whitespacesAndNewlines)

        return HealthCard(title: "Microchip & Insurance", icon: "checkmark.shield.fill", tint: PawPulseTheme.brandTeal) {
            if chip.isEmpty && provider.isEmpty && policy.isEmpty {
                HStack {
                    Text("No microchip or insurance details added yet.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Add") {
                        showEditSheet = true
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(PawPulseTheme.brandTeal)
                }
            } else {
                VStack(spacing: 12) {
                    if !chip.isEmpty {
                        copyableInfoRow(
                            label: "Microchip ID",
                            value: chip,
                            fieldKey: "microchip",
                            monospaced: true
                        )
                    }

                    if !chip.isEmpty && (!provider.isEmpty || !policy.isEmpty) {
                        Divider()
                    }

                    if !provider.isEmpty {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Insurance Provider")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(provider)
                                    .font(.subheadline.weight(.medium))
                            }
                            Spacer()
                        }
                    }

                    if !policy.isEmpty {
                        copyableInfoRow(
                            label: "Policy Number",
                            value: policy,
                            fieldKey: "policy",
                            monospaced: true
                        )
                    }
                }
            }
        }
    }

    private func copyableInfoRow(label: String, value: String, fieldKey: String, monospaced: Bool) -> some View {
        let isCopied = copiedField == fieldKey
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(monospaced ? .system(.subheadline, design: .monospaced).weight(.medium) : .subheadline.weight(.medium))
                    .textSelection(.enabled)
            }

            Spacer()

            Button {
                UIPasteboard.general.string = value
                copyTrigger += 1
                withAnimation(.snappy) {
                    copiedField = fieldKey
                }
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(1.8))
                    if copiedField == fieldKey {
                        withAnimation(.snappy) {
                            copiedField = nil
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                        .font(.caption.weight(.semibold))
                    Text(isCopied ? "Copied" : "Copy")
                        .font(.caption.weight(.semibold))
                }
                .foregroundStyle(isCopied ? .green : PawPulseTheme.brandTeal)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Capsule(style: .continuous)
                        .fill((isCopied ? Color.green : PawPulseTheme.brandTeal).opacity(0.12))
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Copy \(label)")
        }
    }

    // MARK: - Health Records Links

    private var healthRecordsCard: some View {
        let weightCount = dog.weightEntries?.count ?? 0
        let vaxCount = dog.vaccinations?.count ?? 0
        let overdueVax = dog.overdueVaccinations.count
        let visitCount = dog.vetVisits?.count ?? 0
        let activeSymptomCount = dog.activeSymptoms.count
        let allergyCount = dog.allergies?.count ?? 0

        return HealthCard(title: "Health Records", icon: "heart.text.square.fill", tint: dog.accentColor.color) {
            VStack(spacing: 0) {
                NavigationLink {
                    WeightChartView(dog: dog)
                } label: {
                    recordNavRow(
                        icon: "chart.line.uptrend.xyaxis",
                        tint: .indigo,
                        title: "Weight History",
                        subtitle: weightCount == 0 ? "No entries yet" : "\(weightCount) entr\(weightCount == 1 ? "y" : "ies")"
                    )
                }
                .buttonStyle(.plain)

                Divider().padding(.leading, 48)

                NavigationLink {
                    VaccinationsView(dog: dog)
                } label: {
                    recordNavRow(
                        icon: "syringe.fill",
                        tint: overdueVax > 0 ? .red : .green,
                        title: "Vaccinations",
                        subtitle: vaxCount == 0 ? "No vaccines recorded" : "\(vaxCount) record\(vaxCount == 1 ? "" : "s")",
                        badge: overdueVax > 0 ? "\(overdueVax) Overdue" : nil,
                        badgeColor: .red
                    )
                }
                .buttonStyle(.plain)

                Divider().padding(.leading, 48)

                NavigationLink {
                    VetVisitsView(dog: dog)
                } label: {
                    recordNavRow(
                        icon: "stethoscope",
                        tint: .blue,
                        title: "Vet Visits",
                        subtitle: visitCount == 0 ? "No visits recorded" : "\(visitCount) visit\(visitCount == 1 ? "" : "s")"
                    )
                }
                .buttonStyle(.plain)

                Divider().padding(.leading, 48)

                NavigationLink {
                    SymptomsAllergiesView(dog: dog)
                } label: {
                    recordNavRow(
                        icon: "allergens",
                        tint: activeSymptomCount > 0 ? .orange : .pink,
                        title: "Symptoms & Allergies",
                        subtitle: "\(allergyCount) allerg\(allergyCount == 1 ? "y" : "ies") • \(activeSymptomCount) active symptom\(activeSymptomCount == 1 ? "" : "s")",
                        badge: activeSymptomCount > 0 ? "\(activeSymptomCount) Active" : nil,
                        badgeColor: .orange
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func recordNavRow(
        icon: String,
        tint: Color,
        title: String,
        subtitle: String,
        badge: String? = nil,
        badgeColor: Color = .red
    ) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(tint.opacity(0.14))
                    .frame(width: 34, height: 34)
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if let badge {
                StatusPill(text: badge, color: badgeColor)
            }

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }

    // MARK: - Active Medications Preview

    private var activeMedicationsCard: some View {
        let meds = dog.activeMedications

        return HealthCard(
            title: "Active Medications",
            icon: "pills.fill",
            tint: .blue,
            trailingText: "\(meds.count)"
        ) {
            VStack(spacing: 10) {
                if meds.isEmpty {
                    Text("No active medications listed.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ForEach(meds.prefix(5)) { med in
                        HStack(spacing: 10) {
                            Image(systemName: med.category.icon)
                                .font(.subheadline)
                                .foregroundStyle(med.category.tint)
                                .frame(width: 24)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(med.name)
                                    .font(.subheadline.weight(.medium))
                                Text("\(med.dosage) • \(med.frequency.rawValue)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            if med.isOverdue {
                                StatusPill(text: "Overdue", color: .red)
                            } else if med.isDueToday && !med.isCompletedToday {
                                StatusPill(text: "Due", color: .orange)
                            } else {
                                Text(med.reminderTimeFormatted)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Divider()

                Button {
                    showAddMedicationSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus.circle.fill")
                        Text("Add Medication")
                            .fontWeight(.semibold)
                    }
                    .font(.subheadline)
                    .foregroundStyle(PawPulseTheme.brandTeal)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 2)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Notes Card

    private var notesCard: some View {
        HealthCard(title: "Care Notes", icon: "note.text", tint: dog.accentColor.color) {
            Text(dog.notes)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var deleteProfileButton: some View {
        Button(role: .destructive) {
            showDeleteConfirmation = true
        } label: {
            Label("Delete Dog Profile", systemImage: "trash")
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.red)
        .padding(.top, 6)
    }
}
