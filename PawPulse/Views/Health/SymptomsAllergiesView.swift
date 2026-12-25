import SwiftData
import SwiftUI

struct SymptomsAllergiesView: View {
    let dog: Dog

    private enum IssueSegment: String, CaseIterable, Identifiable {
        case symptoms = "Symptom Log"
        case allergies = "Allergies"

        var id: String { rawValue }
    }

    @Environment(\.modelContext) private var modelContext

    @State private var selectedSegment: IssueSegment = .symptoms
    @State private var showingAddSymptom = false
    @State private var showingAddAllergy = false
    @State private var resolveFeedbackTrigger = 0

    private var activeSymptoms: [SymptomEntry] {
        dog.activeSymptoms
    }

    private var resolvedSymptoms: [SymptomEntry] {
        (dog.symptoms ?? [])
            .filter { $0.isResolved }
            .sorted { ($0.resolvedDate ?? $0.date) > ($1.resolvedDate ?? $1.date) }
    }

    private var allergies: [Allergy] {
        (dog.allergies ?? []).sorted { lhs, rhs in
            if lhs.severity.numericValue != rhs.severity.numericValue {
                return lhs.severity.numericValue > rhs.severity.numericValue
            }
            return lhs.allergen.localizedCaseInsensitiveCompare(rhs.allergen) == .orderedAscending
        }
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: 12) {
                    HStack(spacing: 10) {
                        IssueSummaryTile(
                            title: "Active Symptoms",
                            value: "\(activeSymptoms.count)",
                            color: activeSymptoms.isEmpty ? .green : .orange
                        )
                        IssueSummaryTile(
                            title: "Known Allergies",
                            value: "\(allergies.count)",
                            color: allergies.isEmpty ? .secondary : .red
                        )
                    }

                    Picker("Section", selection: $selectedSegment) {
                        ForEach(IssueSegment.allCases) { segment in
                            Text(segment.rawValue).tag(segment)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 8, trailing: 16))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }

            switch selectedSegment {
            case .symptoms:
                symptomsSections
            case .allergies:
                allergiesSection
            }
        }
        .listStyle(.plain)
        .pawPulseScreenBackground()
        .navigationTitle("Symptoms & Allergies")
        .navigationBarTitleDisplayMode(.large)
        .sensoryFeedback(.success, trigger: resolveFeedbackTrigger)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    switch selectedSegment {
                    case .symptoms:
                        showingAddSymptom = true
                    case .allergies:
                        showingAddAllergy = true
                    }
                } label: {
                    Image(systemName: "plus")
                        .fontWeight(.semibold)
                }
                .accessibilityLabel(selectedSegment == .symptoms ? "Add Symptom" : "Add Allergy")
            }
        }
        .sheet(isPresented: $showingAddSymptom) {
            AddSymptomView(dog: dog)
        }
        .sheet(isPresented: $showingAddAllergy) {
            AddAllergyView(dog: dog)
        }
    }

    @ViewBuilder
    private var symptomsSections: some View {
        if activeSymptoms.isEmpty && resolvedSymptoms.isEmpty {
            Section {
                EmptyStateCard(
                    icon: "waveform.path.ecg",
                    title: "No Symptoms Logged",
                    message: "Record unusual behaviors or symptoms with severity and dates to share clearly with your vet.",
                    actionTitle: "Log Symptom"
                ) {
                    showingAddSymptom = true
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 16, trailing: 16))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
        } else {
            if !activeSymptoms.isEmpty {
                Section {
                    ForEach(activeSymptoms) { symptom in
                        SymptomCardRow(
                            symptom: symptom,
                            onMarkResolved: { markResolved(symptom) },
                            onReopen: nil
                        )
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                deleteSymptom(symptom)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                        .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                    }
                } header: {
                    Text("Active (\(activeSymptoms.count))")
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .textCase(nil)
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 2, trailing: 16))
                }
            }

            if !resolvedSymptoms.isEmpty {
                Section {
                    ForEach(resolvedSymptoms) { symptom in
                        SymptomCardRow(
                            symptom: symptom,
                            onMarkResolved: nil,
                            onReopen: { reopenSymptom(symptom) }
                        )
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                deleteSymptom(symptom)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                        .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                    }
                } header: {
                    Text("Resolved (\(resolvedSymptoms.count))")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                        .textCase(nil)
                        .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 2, trailing: 16))
                }
            }
        }
    }

    @ViewBuilder
    private var allergiesSection: some View {
        if allergies.isEmpty {
            Section {
                EmptyStateCard(
                    icon: "shield.lefthalf.filled",
                    title: "No Known Allergies",
                    message: "Keep food, medication, and environmental sensitivities handy for sitters and emergency vets.",
                    actionTitle: "Add Allergy"
                ) {
                    showingAddAllergy = true
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 16, trailing: 16))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
        } else {
            Section {
                ForEach(allergies) { allergy in
                    AllergyCardRow(allergy: allergy)
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                deleteAllergy(allergy)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                        .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
            } header: {
                Text("Allergies & Sensitivities (\(allergies.count))")
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .textCase(nil)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 2, trailing: 16))
            }
        }
    }

    private func markResolved(_ symptom: SymptomEntry) {
        symptom.isResolved = true
        symptom.resolvedDate = Date()
        try? modelContext.save()
        resolveFeedbackTrigger += 1
    }

    private func reopenSymptom(_ symptom: SymptomEntry) {
        symptom.isResolved = false
        symptom.resolvedDate = nil
        try? modelContext.save()
    }

    private func deleteSymptom(_ symptom: SymptomEntry) {
        dog.symptoms?.removeAll { $0.id == symptom.id }
        modelContext.delete(symptom)
        try? modelContext.save()
    }

    private func deleteAllergy(_ allergy: Allergy) {
        dog.allergies?.removeAll { $0.id == allergy.id }
        modelContext.delete(allergy)
        try? modelContext.save()
    }
}

private struct IssueSummaryTile: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value)
                .font(.title2.bold().monospacedDigit())
                .foregroundStyle(color)
            Text(title)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            PawPulseTheme.cardMaterial,
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
    }
}

private struct SymptomCardRow: View {
    let symptom: SymptomEntry
    let onMarkResolved: (() -> Void)?
    let onReopen: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(symptom.symptomName)
                        .font(.headline)
                        .foregroundStyle(symptom.isResolved ? .secondary : .primary)
                    Text(symptom.date.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 6)

                StatusPill(text: symptom.severity.rawValue, color: symptom.severity.color)
            }

            if !symptom.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(symptom.notes)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Logged by \(symptom.loggedBy)")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                    if symptom.isResolved, let resolvedDate = symptom.resolvedDate {
                        Text("Resolved \(resolvedDate.formatted(date: .abbreviated, time: .omitted))")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.green)
                    }
                }

                Spacer()

                if let onMarkResolved {
                    Button {
                        onMarkResolved()
                    } label: {
                        Label("Mark Resolved", systemImage: "checkmark.circle.fill")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .foregroundStyle(.green)
                            .background(Color.green.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)
                } else if let onReopen {
                    Button {
                        onReopen()
                    } label: {
                        Text("Reopen")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .foregroundStyle(.secondary)
                            .background(Color.secondary.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .background(
            PawPulseTheme.cardMaterial,
            in: RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
        )
        .shadow(color: .black.opacity(0.03), radius: 5, y: 1)
    }
}

private struct AllergyCardRow: View {
    let allergy: Allergy

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(allergy.allergen)
                        .font(.headline)
                    HStack(spacing: 6) {
                        Text(allergy.category.rawValue)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(PawPulseTheme.brandTeal)
                        Text("• Since \(allergy.discoveredDate.formatted(.dateTime.month(.abbreviated).year()))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 6)

                StatusPill(text: allergy.severity.rawValue, color: allergy.severity.color)
            }

            if !allergy.reactionNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(allergy.reactionNotes)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(
            PawPulseTheme.cardMaterial,
            in: RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
        )
        .shadow(color: .black.opacity(0.03), radius: 5, y: 1)
    }
}
