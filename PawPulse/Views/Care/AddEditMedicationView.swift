import SwiftData
import SwiftUI

struct AddEditMedicationView: View {
    let dog: Dog
    var medication: Medication? = nil

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var category: MedicationCategory
    @State private var dosage: String
    @State private var frequency: MedicationFrequency
    @State private var instructions: String
    @State private var startDate: Date
    @State private var hasEndDate: Bool
    @State private var endDate: Date
    @State private var isActive: Bool
    @State private var reminderEnabled: Bool
    @State private var reminderTime: Date
    @State private var secondReminderTime: Date
    @State private var prescribedBy: String
    @State private var hasRefillDate: Bool
    @State private var refillDate: Date
    @State private var showingDeleteConfirm = false

    init(dog: Dog, medication: Medication? = nil) {
        self.dog = dog
        self.medication = medication

        let calendar = Calendar.current
        let defaultFirstTime = calendar.date(bySettingHour: 8, minute: 0, second: 0, of: Date()) ?? Date()
        let defaultSecondTime = calendar.date(bySettingHour: 20, minute: 0, second: 0, of: Date()) ?? Date()

        if let med = medication {
            _name = State(initialValue: med.name)
            _category = State(initialValue: med.category)
            _dosage = State(initialValue: med.dosage)
            _frequency = State(initialValue: med.frequency)
            _instructions = State(initialValue: med.instructions)
            _startDate = State(initialValue: med.startDate)
            _hasEndDate = State(initialValue: med.endDate != nil)
            _endDate = State(initialValue: med.endDate ?? (calendar.date(byAdding: .day, value: 14, to: med.startDate) ?? Date()))
            _isActive = State(initialValue: med.isActive)
            _reminderEnabled = State(initialValue: med.reminderEnabled)

            let first = calendar.date(
                bySettingHour: med.reminderHour,
                minute: med.reminderMinute,
                second: 0,
                of: Date()
            ) ?? defaultFirstTime
            _reminderTime = State(initialValue: first)

            let second = calendar.date(
                bySettingHour: med.secondReminderHour ?? 20,
                minute: med.secondReminderMinute ?? 0,
                second: 0,
                of: Date()
            ) ?? defaultSecondTime
            _secondReminderTime = State(initialValue: second)

            _prescribedBy = State(initialValue: med.prescribedBy)
            _hasRefillDate = State(initialValue: med.refillDate != nil)
            _refillDate = State(initialValue: med.refillDate ?? (calendar.date(byAdding: .day, value: 30, to: Date()) ?? Date()))
        } else {
            _name = State(initialValue: "")
            _category = State(initialValue: .prescription)
            _dosage = State(initialValue: "")
            _frequency = State(initialValue: .onceDaily)
            _instructions = State(initialValue: "")
            _startDate = State(initialValue: Date())
            _hasEndDate = State(initialValue: false)
            _endDate = State(initialValue: calendar.date(byAdding: .day, value: 14, to: Date()) ?? Date())
            _isActive = State(initialValue: true)
            _reminderEnabled = State(initialValue: true)
            _reminderTime = State(initialValue: defaultFirstTime)
            _secondReminderTime = State(initialValue: defaultSecondTime)
            _prescribedBy = State(initialValue: "")
            _hasRefillDate = State(initialValue: false)
            _refillDate = State(initialValue: calendar.date(byAdding: .day, value: 30, to: Date()) ?? Date())
        }
    }

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !dosage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                Section("Medication Details") {
                    TextField("Name (e.g., Apoquel, Heartgard Plus)", text: $name)

                    Picker("Category", selection: $category) {
                        ForEach(MedicationCategory.allCases) { item in
                            Label(item.rawValue, systemImage: item.icon)
                                .tag(item)
                        }
                    }

                    TextField("Dosage (e.g., 16 mg tablet, 1 chew)", text: $dosage)

                    Picker("Frequency", selection: $frequency) {
                        ForEach(MedicationFrequency.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }

                    TextField("Instructions (e.g., give with food)", text: $instructions, axis: .vertical)
                        .lineLimit(2...5)
                }

                Section("Schedule") {
                    Toggle("Active Medication", isOn: $isActive)
                    DatePicker("Start Date", selection: $startDate, displayedComponents: .date)
                    Toggle("Set End Date", isOn: $hasEndDate.animation())
                    if hasEndDate {
                        DatePicker(
                            "End Date",
                            selection: $endDate,
                            in: startDate...,
                            displayedComponents: .date
                        )
                    }
                }

                if frequency != .asNeeded {
                    Section {
                        Toggle("Reminder Notifications", isOn: $reminderEnabled.animation())
                        if reminderEnabled {
                            DatePicker(
                                frequency == .twiceDaily ? "First Reminder" : "Reminder Time",
                                selection: $reminderTime,
                                displayedComponents: .hourAndMinute
                            )
                            if frequency == .twiceDaily {
                                DatePicker(
                                    "Second Reminder",
                                    selection: $secondReminderTime,
                                    displayedComponents: .hourAndMinute
                                )
                            }
                        }
                    } header: {
                        Text("Reminders")
                    } footer: {
                        if !isActive {
                            Text("Notifications stay paused while this medication is inactive.")
                        }
                    }
                }

                Section("Prescription & Refill") {
                    TextField("Prescribed By (vet or clinic)", text: $prescribedBy)
                    Toggle("Track Refill Date", isOn: $hasRefillDate.animation())
                    if hasRefillDate {
                        DatePicker("Refill Date", selection: $refillDate, displayedComponents: .date)
                    }
                }

                if medication != nil {
                    Section {
                        Button("Delete Medication", role: .destructive) {
                            showingDeleteConfirm = true
                        }
                    }
                }
                }
                .pawPulseFrostedListRow()
            }
            .pawPulseScreenBackground()
            .navigationTitle(medication == nil ? "Add Medication" : "Edit Medication")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        saveMedication()
                    }
                    .fontWeight(.semibold)
                    .disabled(!isValid)
                }
            }
            .confirmationDialog(
                "Delete Medication?",
                isPresented: $showingDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    deleteMedication()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently deletes the medication and its logged doses.")
            }
        }
    }

    private func saveMedication() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDosage = dosage.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedInstructions = instructions.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPrescribedBy = prescribedBy.trimmingCharacters(in: .whitespacesAndNewlines)

        let calendar = Calendar.current
        let firstComponents = calendar.dateComponents([.hour, .minute], from: reminderTime)
        let firstHour = firstComponents.hour ?? 8
        let firstMinute = firstComponents.minute ?? 0

        let secondComponents = calendar.dateComponents([.hour, .minute], from: secondReminderTime)
        let secondHour: Int? = frequency == .twiceDaily ? (secondComponents.hour ?? 20) : nil
        let secondMinute: Int? = frequency == .twiceDaily ? (secondComponents.minute ?? 0) : nil

        let targetEndDate: Date? = hasEndDate ? endDate : nil
        let targetRefillDate: Date? = hasRefillDate ? refillDate : nil

        let target: Medication
        if let existing = medication {
            existing.name = trimmedName
            existing.category = category
            existing.dosage = trimmedDosage
            existing.frequency = frequency
            existing.instructions = trimmedInstructions
            existing.startDate = startDate
            existing.endDate = targetEndDate
            existing.isActive = isActive
            existing.reminderEnabled = reminderEnabled
            existing.reminderHour = firstHour
            existing.reminderMinute = firstMinute
            existing.secondReminderHour = secondHour
            existing.secondReminderMinute = secondMinute
            existing.prescribedBy = trimmedPrescribedBy
            existing.refillDate = targetRefillDate
            target = existing
        } else {
            let newMedication = Medication(
                name: trimmedName,
                category: category,
                dosage: trimmedDosage,
                frequency: frequency,
                instructions: trimmedInstructions,
                startDate: startDate,
                endDate: targetEndDate,
                isActive: isActive,
                reminderEnabled: reminderEnabled,
                reminderHour: firstHour,
                reminderMinute: firstMinute,
                secondReminderHour: secondHour,
                secondReminderMinute: secondMinute,
                prescribedBy: trimmedPrescribedBy,
                refillDate: targetRefillDate,
                dog: nil
            )
            modelContext.insert(newMedication)
            newMedication.dog = dog
            target = newMedication
        }

        try? modelContext.save()

        if target.isActive && target.reminderEnabled && target.frequency != .asNeeded {
            NotificationManager.shared.scheduleMedicationReminders(for: target)
        } else {
            NotificationManager.shared.cancelMedicationReminders(for: target.id)
        }

        dismiss()
    }

    private func deleteMedication() {
        guard let existing = medication else { return }
        NotificationManager.shared.cancelMedicationReminders(for: existing.id)
        dog.medications?.removeAll { $0.id == existing.id }
        modelContext.delete(existing)
        try? modelContext.save()
        dismiss()
    }
}
