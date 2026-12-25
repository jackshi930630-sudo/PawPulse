import SwiftData
import SwiftUI

struct AddVaccinationView: View {
    let dog: Dog
    var vaccination: Vaccination? = nil

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var vaccineName: String
    @State private var dateAdministered: Date
    @State private var hasNextDueDate: Bool
    @State private var nextDueDate: Date
    @State private var clinicName: String
    @State private var lotNumber: String
    @State private var reminderEnabled: Bool
    @State private var notes: String
    @State private var showingDeleteConfirm = false

    private let presetVaccines = [
        "Rabies",
        "DHPP",
        "Bordetella",
        "Leptospirosis",
        "Lyme",
        "Canine Influenza"
    ]

    init(dog: Dog, vaccination: Vaccination? = nil) {
        self.dog = dog
        self.vaccination = vaccination

        let oneYearOut = Calendar.current.date(byAdding: .year, value: 1, to: Date()) ?? Date()

        if let existing = vaccination {
            _vaccineName = State(initialValue: existing.vaccineName)
            _dateAdministered = State(initialValue: existing.dateAdministered)
            _hasNextDueDate = State(initialValue: existing.nextDueDate != nil)
            _nextDueDate = State(initialValue: existing.nextDueDate ?? oneYearOut)
            _clinicName = State(initialValue: existing.clinicName)
            _lotNumber = State(initialValue: existing.lotNumber)
            _reminderEnabled = State(initialValue: existing.reminderEnabled)
            _notes = State(initialValue: existing.notes)
        } else {
            _vaccineName = State(initialValue: "")
            _dateAdministered = State(initialValue: Date())
            _hasNextDueDate = State(initialValue: true)
            _nextDueDate = State(initialValue: oneYearOut)
            _clinicName = State(initialValue: "")
            _lotNumber = State(initialValue: "")
            _reminderEnabled = State(initialValue: true)
            _notes = State(initialValue: "")
        }
    }

    private var isValid: Bool {
        !vaccineName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                Section("Quick Presets") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 8)], alignment: .leading, spacing: 8) {
                        ForEach(presetVaccines, id: \.self) { preset in
                            Button {
                                vaccineName = preset
                            } label: {
                                Text(preset)
                                    .font(.caption.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .padding(.horizontal, 6)
                                    .foregroundStyle(vaccineName == preset ? Color.white : Color.primary)
                                    .background(
                                        vaccineName == preset ? PawPulseTheme.brandTeal : Color.secondary.opacity(0.12),
                                        in: Capsule()
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Vaccination Details") {
                    TextField("Vaccine Name", text: $vaccineName)
                    DatePicker("Date Administered", selection: $dateAdministered, displayedComponents: .date)
                    Toggle("Set Next Due Date", isOn: $hasNextDueDate.animation())

                    if hasNextDueDate {
                        DatePicker("Next Due Date", selection: $nextDueDate, displayedComponents: .date)

                        HStack(spacing: 8) {
                            boosterChip(label: "+6 mo", months: 6)
                            boosterChip(label: "+1 yr", months: 12)
                            boosterChip(label: "+3 yrs", months: 36)
                        }
                        .padding(.vertical, 2)
                    }
                }

                Section("Clinic & Record Info") {
                    TextField("Clinic Name (optional)", text: $clinicName)
                    TextField("Lot / Serial Number (optional)", text: $lotNumber)
                }

                if hasNextDueDate {
                    Section("Reminders") {
                        Toggle("Notify Before Due Date", isOn: $reminderEnabled)
                    }
                }

                Section("Notes") {
                    TextField("Optional reactions or vet notes", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }

                if vaccination != nil {
                    Section {
                        Button("Delete Vaccination", role: .destructive) {
                            showingDeleteConfirm = true
                        }
                    }
                }
                }
                .pawPulseFrostedListRow()
            }
            .pawPulseScreenBackground()
            .navigationTitle(vaccination == nil ? "Add Vaccination" : "Edit Vaccination")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        saveVaccination()
                    }
                    .fontWeight(.semibold)
                    .disabled(!isValid)
                }
            }
            .confirmationDialog(
                "Delete Vaccination?",
                isPresented: $showingDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    deleteVaccination()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently deletes the vaccination and cancels its reminder.")
            }
        }
    }

    private func boosterChip(label: String, months: Int) -> some View {
        Button {
            if let computed = Calendar.current.date(byAdding: .month, value: months, to: dateAdministered) {
                nextDueDate = computed
            }
        } label: {
            Text(label)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .foregroundStyle(PawPulseTheme.brandTeal)
                .background(PawPulseTheme.brandTeal.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func saveVaccination() {
        let trimmedName = vaccineName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedClinic = clinicName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedLot = lotNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let targetDueDate: Date? = hasNextDueDate ? nextDueDate : nil

        let target: Vaccination
        if let existing = vaccination {
            existing.vaccineName = trimmedName
            existing.dateAdministered = dateAdministered
            existing.nextDueDate = targetDueDate
            existing.clinicName = trimmedClinic
            existing.lotNumber = trimmedLot
            existing.reminderEnabled = reminderEnabled
            existing.notes = trimmedNotes
            target = existing
        } else {
            let newVaccination = Vaccination(
                vaccineName: trimmedName,
                dateAdministered: dateAdministered,
                nextDueDate: targetDueDate,
                clinicName: trimmedClinic,
                lotNumber: trimmedLot,
                reminderEnabled: reminderEnabled,
                notes: trimmedNotes,
                dog: nil
            )
            modelContext.insert(newVaccination)
            newVaccination.dog = dog
            target = newVaccination
        }

        try? modelContext.save()

        if target.reminderEnabled && target.nextDueDate != nil {
            NotificationManager.shared.scheduleVaccinationReminder(for: target)
        } else {
            NotificationManager.shared.cancelVaccinationReminder(for: target.id)
        }

        dismiss()
    }

    private func deleteVaccination() {
        guard let existing = vaccination else { return }
        NotificationManager.shared.cancelVaccinationReminder(for: existing.id)
        dog.vaccinations?.removeAll { $0.id == existing.id }
        modelContext.delete(existing)
        try? modelContext.save()
        dismiss()
    }
}
