import SwiftData
import SwiftUI

struct AddSymptomView: View {
    let dog: Dog

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState

    @State private var symptomName = ""
    @State private var severity: SeverityLevel = .mild
    @State private var date = Date()
    @State private var isResolved = false
    @State private var resolvedDate = Date()
    @State private var notes = ""

    private let commonSymptoms = [
        "Vomiting",
        "Diarrhea",
        "Itching / Scratching",
        "Limping",
        "Lethargy",
        "Coughing",
        "Ear Shaking",
        "Loss of Appetite"
    ]

    private var isValid: Bool {
        !symptomName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                Section("Common Symptoms") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: 8)], alignment: .leading, spacing: 8) {
                        ForEach(commonSymptoms, id: \.self) { item in
                            Button {
                                symptomName = item
                            } label: {
                                Text(item)
                                    .font(.caption.weight(.semibold))
                                    .multilineTextAlignment(.center)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .padding(.horizontal, 6)
                                    .foregroundStyle(symptomName == item ? Color.white : Color.primary)
                                    .background(
                                        symptomName == item ? PawPulseTheme.brandTeal : Color.secondary.opacity(0.12),
                                        in: Capsule()
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Symptom Details") {
                    TextField("Symptom name", text: $symptomName)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Severity")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Picker("Severity", selection: $severity) {
                            ForEach(SeverityLevel.allCases) { level in
                                Text(level.rawValue).tag(level)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    DatePicker("Observed", selection: $date)

                    Toggle("Already Resolved", isOn: $isResolved.animation())
                    if isResolved {
                        DatePicker("Resolved Date", selection: $resolvedDate, displayedComponents: .date)
                    }
                }

                Section("Notes") {
                    TextField("Triggers, frequency, or context", text: $notes, axis: .vertical)
                        .lineLimit(2...5)
                }

                Section {
                    LabeledContent("Logged By", value: resolvedCaregiver)
                }
                }
                .pawPulseFrostedListRow()
            }
            .pawPulseScreenBackground()
            .navigationTitle("Log Symptom")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        saveSymptom()
                    }
                    .fontWeight(.semibold)
                    .disabled(!isValid)
                }
            }
        }
    }

    private var resolvedCaregiver: String {
        let trimmed = appState.caregiverName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Me" : trimmed
    }

    private func saveSymptom() {
        let entry = SymptomEntry(
            date: date,
            symptomName: symptomName.trimmingCharacters(in: .whitespacesAndNewlines),
            severity: severity,
            isResolved: isResolved,
            resolvedDate: isResolved ? resolvedDate : nil,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            loggedBy: resolvedCaregiver,
            dog: nil
        )
        modelContext.insert(entry)
        entry.dog = dog
        try? modelContext.save()
        dismiss()
    }
}

struct AddAllergyView: View {
    let dog: Dog

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var allergen = ""
    @State private var category: AllergyCategory = .food
    @State private var severity: SeverityLevel = .moderate
    @State private var discoveredDate = Date()
    @State private var reactionNotes = ""

    private var isValid: Bool {
        !allergen.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section("Allergy Details") {
                        TextField("Allergen (e.g., Chicken, Pollen, Flea Bites)", text: $allergen)

                        Picker("Category", selection: $category) {
                            ForEach(AllergyCategory.allCases) { item in
                                Text(item.rawValue).tag(item)
                            }
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Severity")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Picker("Severity", selection: $severity) {
                                ForEach(SeverityLevel.allCases) { level in
                                    Text(level.rawValue).tag(level)
                                }
                            }
                            .pickerStyle(.segmented)
                        }

                        DatePicker("Discovered Date", selection: $discoveredDate, displayedComponents: .date)
                    }

                    Section("Reaction Notes") {
                        TextField("Describe symptoms or vet guidance", text: $reactionNotes, axis: .vertical)
                            .lineLimit(2...5)
                    }
                }
                .pawPulseFrostedListRow()
            }
            .pawPulseScreenBackground()
            .navigationTitle("Add Allergy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        saveAllergy()
                    }
                    .fontWeight(.semibold)
                    .disabled(!isValid)
                }
            }
        }
    }

    private func saveAllergy() {
        let allergy = Allergy(
            allergen: allergen.trimmingCharacters(in: .whitespacesAndNewlines),
            category: category,
            severity: severity,
            reactionNotes: reactionNotes.trimmingCharacters(in: .whitespacesAndNewlines),
            discoveredDate: discoveredDate,
            dog: nil
        )
        modelContext.insert(allergy)
        allergy.dog = dog
        try? modelContext.save()
        dismiss()
    }
}
