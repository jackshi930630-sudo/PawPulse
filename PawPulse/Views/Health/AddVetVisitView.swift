import SwiftData
import SwiftUI

struct AddVetVisitView: View {
    let dog: Dog
    var visit: VetVisit? = nil

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var date: Date
    @State private var clinicName: String
    @State private var veterinarianName: String
    @State private var visitType: VetVisitType
    @State private var reason: String
    @State private var diagnosis: String
    @State private var treatmentSummary: String
    @State private var costText: String
    @State private var hasFollowUp: Bool
    @State private var followUpDate: Date
    @State private var notes: String
    @State private var showingDeleteConfirm = false

    init(dog: Dog, visit: VetVisit? = nil) {
        self.dog = dog
        self.visit = visit

        let defaultFollowUp = Calendar.current.date(byAdding: .day, value: 14, to: Date()) ?? Date()

        if let existing = visit {
            _date = State(initialValue: existing.date)
            _clinicName = State(initialValue: existing.clinicName)
            _veterinarianName = State(initialValue: existing.veterinarianName)
            _visitType = State(initialValue: existing.visitType)
            _reason = State(initialValue: existing.reason)
            _diagnosis = State(initialValue: existing.diagnosis)
            _treatmentSummary = State(initialValue: existing.treatmentSummary)
            if let cost = existing.costAmount {
                _costText = State(initialValue: String(format: "%.2f", cost))
            } else {
                _costText = State(initialValue: "")
            }
            _hasFollowUp = State(initialValue: existing.followUpDate != nil)
            _followUpDate = State(initialValue: existing.followUpDate ?? defaultFollowUp)
            _notes = State(initialValue: existing.notes)
        } else {
            _date = State(initialValue: Date())
            _clinicName = State(initialValue: "")
            _veterinarianName = State(initialValue: "")
            _visitType = State(initialValue: .wellness)
            _reason = State(initialValue: "")
            _diagnosis = State(initialValue: "")
            _treatmentSummary = State(initialValue: "")
            _costText = State(initialValue: "")
            _hasFollowUp = State(initialValue: false)
            _followUpDate = State(initialValue: defaultFollowUp)
            _notes = State(initialValue: "")
        }
    }

    private var isValid: Bool {
        !clinicName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var parsedCost: Double? {
        let normalized = costText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard !normalized.isEmpty, let value = Double(normalized), value.isFinite, value >= 0 else {
            return nil
        }
        return value
    }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                Section("Visit Details") {
                    Picker("Visit Type", selection: $visitType) {
                        ForEach(VetVisitType.allCases) { type in
                            Label(type.rawValue, systemImage: type.icon)
                                .tag(type)
                        }
                    }

                    DatePicker("Visit Date", selection: $date, displayedComponents: .date)
                    TextField("Clinic Name", text: $clinicName)
                    TextField("Veterinarian (optional)", text: $veterinarianName)
                }

                Section("Clinical Summary") {
                    TextField("Reason for Visit", text: $reason, axis: .vertical)
                        .lineLimit(1...3)
                    TextField("Diagnosis (optional)", text: $diagnosis, axis: .vertical)
                        .lineLimit(1...4)
                    TextField("Treatment & Medications", text: $treatmentSummary, axis: .vertical)
                        .lineLimit(1...4)
                }

                Section("Cost & Follow-Up") {
                    HStack {
                        Text(Locale.current.currencySymbol ?? "$")
                            .foregroundStyle(.secondary)
                        TextField("Total Cost (optional)", text: $costText)
                            #if canImport(UIKit)
                            .keyboardType(.decimalPad)
                            #endif
                    }

                    Toggle("Schedule Follow-Up", isOn: $hasFollowUp.animation())
                    if hasFollowUp {
                        DatePicker("Follow-Up Date", selection: $followUpDate, displayedComponents: .date)
                    }
                }

                Section("Notes") {
                    TextField("Additional visit notes", text: $notes, axis: .vertical)
                        .lineLimit(2...5)
                }

                if visit != nil {
                    Section {
                        Button("Delete Vet Visit", role: .destructive) {
                            showingDeleteConfirm = true
                        }
                    }
                }
                }
                .pawPulseFrostedListRow()
            }
            .pawPulseScreenBackground()
            .navigationTitle(visit == nil ? "Add Vet Visit" : "Edit Vet Visit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        saveVisit()
                    }
                    .fontWeight(.semibold)
                    .disabled(!isValid)
                }
            }
            .confirmationDialog(
                "Delete Vet Visit?",
                isPresented: $showingDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    deleteVisit()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently deletes this vet visit record.")
            }
        }
    }

    private func saveVisit() {
        let trimmedClinic = clinicName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedVet = veterinarianName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedReason = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDiagnosis = diagnosis.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedTreatment = treatmentSummary.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let targetFollowUp: Date? = hasFollowUp ? followUpDate : nil

        if let existing = visit {
            existing.date = date
            existing.clinicName = trimmedClinic
            existing.veterinarianName = trimmedVet
            existing.visitType = visitType
            existing.reason = trimmedReason
            existing.diagnosis = trimmedDiagnosis
            existing.treatmentSummary = trimmedTreatment
            existing.costAmount = parsedCost
            existing.followUpDate = targetFollowUp
            existing.notes = trimmedNotes
        } else {
            let newVisit = VetVisit(
                date: date,
                clinicName: trimmedClinic,
                veterinarianName: trimmedVet,
                visitType: visitType,
                reason: trimmedReason,
                diagnosis: trimmedDiagnosis,
                treatmentSummary: trimmedTreatment,
                costAmount: parsedCost,
                followUpDate: targetFollowUp,
                notes: trimmedNotes,
                dog: nil
            )
            modelContext.insert(newVisit)
            newVisit.dog = dog
        }

        try? modelContext.save()
        dismiss()
    }

    private func deleteVisit() {
        guard let existing = visit else { return }
        dog.vetVisits?.removeAll { $0.id == existing.id }
        modelContext.delete(existing)
        try? modelContext.save()
        dismiss()
    }
}
