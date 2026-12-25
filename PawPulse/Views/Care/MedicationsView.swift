import SwiftData
import SwiftUI

struct MedicationsView: View {
    let dog: Dog

    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState

    @State private var showingAddMedication = false
    @State private var medicationToEdit: Medication?
    @State private var medicationForHistory: Medication?
    @State private var medicationToDelete: Medication?
    @State private var doseFeedbackTrigger = 0
    @State private var toastMessage: String?

    private var allMedications: [Medication] {
        dog.medications ?? []
    }

    private var dueAndOverdue: [Medication] {
        allMedications
            .filter { $0.isActive && $0.frequency != .asNeeded && ($0.isOverdue || ($0.isDueToday && !$0.isCompletedToday)) }
            .sorted { lhs, rhs in
                if lhs.isOverdue != rhs.isOverdue {
                    return lhs.isOverdue && !rhs.isOverdue
                }
                let lhsDate = lhs.nextDueDate ?? .distantFuture
                let rhsDate = rhs.nextDueDate ?? .distantFuture
                if lhsDate != rhsDate {
                    return lhsDate < rhsDate
                }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
    }

    private var activeScheduled: [Medication] {
        allMedications
            .filter { $0.isActive && $0.frequency != .asNeeded && !$0.isOverdue && !($0.isDueToday && !$0.isCompletedToday) }
            .sorted { lhs, rhs in
                let lhsDate = lhs.nextDueDate ?? .distantFuture
                let rhsDate = rhs.nextDueDate ?? .distantFuture
                if lhsDate != rhsDate {
                    return lhsDate < rhsDate
                }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
    }

    private var asNeededMedications: [Medication] {
        allMedications
            .filter { $0.isActive && $0.frequency == .asNeeded }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var pausedOrPastMedications: [Medication] {
        allMedications
            .filter { !$0.isActive }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var completedTodayCount: Int {
        allMedications.filter { $0.isActive && $0.isCompletedToday }.count
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                if let toastMessage {
                    toastBanner(text: toastMessage)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                if allMedications.isEmpty {
                    EmptyStateCard(
                        icon: "pills.fill",
                        title: "No Medications",
                        message: "Track prescriptions, preventatives, supplements, and dose reminders for \(dog.name).",
                        actionTitle: "Add Medication"
                    ) {
                        showingAddMedication = true
                    }
                    .padding(.top, 8)
                } else {
                    summaryStrip

                    if !dueAndOverdue.isEmpty {
                        medicationSection(
                            title: "Due & Overdue",
                            medications: dueAndOverdue,
                            accent: .orange
                        )
                    }

                    if !activeScheduled.isEmpty {
                        medicationSection(
                            title: "Active Schedule",
                            medications: activeScheduled,
                            accent: PawPulseTheme.brandTeal
                        )
                    }

                    if !asNeededMedications.isEmpty {
                        medicationSection(
                            title: "As Needed",
                            medications: asNeededMedications,
                            accent: .indigo
                        )
                    }

                    if !pausedOrPastMedications.isEmpty {
                        medicationSection(
                            title: "Paused / Past",
                            medications: pausedOrPastMedications,
                            accent: .secondary
                        )
                    }
                }
            }
            .padding()
            .padding(.bottom, 16)
        }
        .pawPulseScreenBackground()
        .sensoryFeedback(.success, trigger: doseFeedbackTrigger)
        .sheet(isPresented: $showingAddMedication) {
            AddEditMedicationView(dog: dog)
        }
        .sheet(item: $medicationToEdit) { medication in
            AddEditMedicationView(dog: dog, medication: medication)
        }
        .sheet(item: $medicationForHistory) { medication in
            MedicationDoseHistorySheet(medication: medication)
        }
        .confirmationDialog(
            "Delete Medication?",
            isPresented: Binding(
                get: { medicationToDelete != nil },
                set: { if !$0 { medicationToDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let medication = medicationToDelete {
                    deleteMedication(medication)
                    medicationToDelete = nil
                }
            }
            Button("Cancel", role: .cancel) {
                medicationToDelete = nil
            }
        } message: {
            if let medication = medicationToDelete {
                Text("This will remove \(medication.name) and all of its dose history.")
            }
        }
    }

    private var summaryStrip: some View {
        HStack(spacing: 10) {
            MedicationStatTile(
                title: "Due Now",
                value: "\(dueAndOverdue.count)",
                color: dueAndOverdue.contains(where: { $0.isOverdue }) ? .red : .orange
            )
            MedicationStatTile(
                title: "Done Today",
                value: "\(completedTodayCount)",
                color: .green
            )
            MedicationStatTile(
                title: "Active",
                value: "\(allMedications.filter { $0.isActive }.count)",
                color: PawPulseTheme.brandTeal
            )
        }
    }

    private func medicationSection(title: String, medications: [Medication], accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Circle()
                    .fill(accent)
                    .frame(width: 8, height: 8)
                Text(title)
                    .font(.headline)
                Text("\(medications.count)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.14), in: Capsule())
                Spacer()
            }

            ForEach(medications) { medication in
                MedicationCardRow(
                    medication: medication,
                    onLogDose: { logDose(for: medication) },
                    onShowHistory: { medicationForHistory = medication },
                    onEdit: { medicationToEdit = medication },
                    onToggleActive: { toggleActive(for: medication) },
                    onDelete: { medicationToDelete = medication }
                )
            }
        }
    }

    private func toastBanner(text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
            Text(text)
                .font(.subheadline.weight(.medium))
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(PawPulseTheme.cardMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 6, y: 2)
    }

    private func logDose(for medication: Medication) {
        let caregiver = appState.caregiverName.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedCaregiver = caregiver.isEmpty ? "Me" : caregiver

        let log = MedicationDoseLog(
            administeredAt: Date(),
            loggedBy: resolvedCaregiver,
            notes: "",
            medication: nil
        )
        modelContext.insert(log)
        log.medication = medication
        try? modelContext.save()

        doseFeedbackTrigger += 1
        withAnimation(.easeInOut(duration: 0.25)) {
            toastMessage = "Logged \(medication.name) • \(resolvedCaregiver)"
        }

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.2))
            if toastMessage == "Logged \(medication.name) • \(resolvedCaregiver)" {
                withAnimation(.easeInOut(duration: 0.25)) {
                    toastMessage = nil
                }
            }
        }
    }

    private func toggleActive(for medication: Medication) {
        medication.isActive.toggle()
        if medication.isActive && medication.reminderEnabled && medication.frequency != .asNeeded {
            NotificationManager.shared.scheduleMedicationReminders(for: medication)
        } else {
            NotificationManager.shared.cancelMedicationReminders(for: medication.id)
        }
        try? modelContext.save()
    }

    private func deleteMedication(_ medication: Medication) {
        NotificationManager.shared.cancelMedicationReminders(for: medication.id)
        dog.medications?.removeAll { $0.id == medication.id }
        modelContext.delete(medication)
        try? modelContext.save()
    }
}

private struct MedicationStatTile: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.title2.bold().monospacedDigit())
                .foregroundStyle(color)
            Text(title)
                .font(.caption.weight(.medium))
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

private struct MedicationCardRow: View {
    let medication: Medication
    let onLogDose: () -> Void
    let onShowHistory: () -> Void
    let onEdit: () -> Void
    let onToggleActive: () -> Void
    let onDelete: () -> Void

    private var statusInfo: (text: String, color: Color, icon: String) {
        if !medication.isActive {
            return ("Paused", .secondary, "pause.circle.fill")
        }
        if medication.frequency == .asNeeded {
            return ("As Needed", .indigo, "clock.arrow.circlepath")
        }
        if medication.isOverdue, let next = medication.nextDueDate {
            let days = Calendar.current.dateComponents(
                [.day],
                from: Calendar.current.startOfDay(for: next),
                to: Calendar.current.startOfDay(for: Date())
            ).day ?? 1
            let label = days == 1 ? "Overdue 1d" : "Overdue \(days)d"
            return (label, .red, "exclamationmark.triangle.fill")
        }
        if medication.isCompletedToday {
            return ("Done Today", .green, "checkmark.circle.fill")
        }
        if medication.isDueToday {
            if medication.frequency == .twiceDaily {
                return ("Due (\(medication.dosesGivenToday)/2)", .orange, "clock.fill")
            }
            return ("Due Today", .orange, "clock.fill")
        }
        if let next = medication.nextDueDate {
            return ("Next \(next.formatted(.dateTime.month(.abbreviated).day()))", PawPulseTheme.brandTeal, "calendar")
        }
        return ("Active", PawPulseTheme.brandTeal, "checkmark.circle")
    }

    private var refillSoonText: String? {
        guard medication.isActive, let refill = medication.refillDate else { return nil }
        let days = Calendar.current.dateComponents(
            [.day],
            from: Calendar.current.startOfDay(for: Date()),
            to: Calendar.current.startOfDay(for: refill)
        ).day ?? 0
        if days < 0 {
            return "Refill overdue"
        } else if days <= 14 {
            return days == 0 ? "Refill today" : "Refill in \(days)d"
        }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(medication.category.tint.opacity(medication.isActive ? 0.14 : 0.08))
                        .frame(width: 44, height: 44)
                    Image(systemName: medication.category.icon)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(medication.isActive ? medication.category.tint : Color.secondary)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(medication.name)
                        .font(.headline)
                        .foregroundStyle(medication.isActive ? .primary : .secondary)
                    Text("\(medication.dosage) • \(medication.frequency.rawValue)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 4)

                Menu {
                    Button {
                        onShowHistory()
                    } label: {
                        Label("Dose History", systemImage: "clock.arrow.circlepath")
                    }

                    Button {
                        onEdit()
                    } label: {
                        Label("Edit", systemImage: "pencil")
                    }

                    Button {
                        onToggleActive()
                    } label: {
                        Label(
                            medication.isActive ? "Pause / Archive" : "Reactivate",
                            systemImage: medication.isActive ? "pause.circle" : "play.circle"
                        )
                    }

                    Divider()

                    Button(role: .destructive) {
                        onDelete()
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .padding(2)
                }
                .accessibilityLabel("Options for \(medication.name)")
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    StatusPill(text: statusInfo.text, color: statusInfo.color, icon: statusInfo.icon)

                    if medication.isActive && medication.reminderEnabled && medication.frequency != .asNeeded {
                        Label(medication.reminderTimeFormatted, systemImage: "bell.fill")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)
                }

                if let refillSoonText {
                    StatusPill(text: refillSoonText, color: .orange, icon: "bag.fill")
                }
            }

            if !medication.instructions.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(medication.instructions)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Divider()

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    if let lastDose = medication.sortedDoseLogs.first {
                        Text("Last: \(lastDose.administeredAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.primary)
                        Text("Logged by \(lastDose.loggedBy)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("No doses logged yet")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Button {
                        onShowHistory()
                    } label: {
                        let count = medication.sortedDoseLogs.count
                        Text(count == 0 ? "View history" : "History (\(count))")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(PawPulseTheme.brandTeal)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 2)
                }

                Spacer(minLength: 8)

                if medication.isActive {
                    Button {
                        onLogDose()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: medication.isCompletedToday ? "plus.circle" : "checkmark.circle.fill")
                            Text("Log Dose")
                        }
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .foregroundStyle(medication.isCompletedToday ? PawPulseTheme.brandTeal : .white)
                        .background(
                            medication.isCompletedToday
                                ? PawPulseTheme.brandTeal.opacity(0.12)
                                : PawPulseTheme.brandTeal,
                            in: Capsule()
                        )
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
        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
    }
}

private struct MedicationDoseHistorySheet: View {
    let medication: Medication

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState

    @State private var showingLogPastDose = false
    @State private var pastDoseDate = Date()
    @State private var pastDoseNotes = ""

    private var logs: [MedicationDoseLog] {
        medication.sortedDoseLogs
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(medication.category.tint.opacity(0.14))
                                .frame(width: 40, height: 40)
                            Image(systemName: medication.category.icon)
                                .foregroundStyle(medication.category.tint)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(medication.name)
                                .font(.headline)
                            Text("\(medication.dosage) • \(medication.frequency.rawValue)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if !medication.prescribedBy.isEmpty {
                        LabeledContent("Prescribed By", value: medication.prescribedBy)
                    }
                    if let refill = medication.refillDate {
                        LabeledContent("Refill Date", value: refill.formatted(date: .abbreviated, time: .omitted))
                    }
                }
                .pawPulseFrostedListRow()

                if showingLogPastDose {
                    Section("Log Dose Entry") {
                        DatePicker("Given At", selection: $pastDoseDate)
                        TextField("Notes (optional)", text: $pastDoseNotes, axis: .vertical)
                            .lineLimit(1...3)
                        HStack {
                            Button("Cancel") {
                                showingLogPastDose = false
                                pastDoseNotes = ""
                            }
                            .foregroundStyle(.secondary)
                            Spacer()
                            Button("Save Dose") {
                                savePastDose()
                            }
                            .fontWeight(.semibold)
                            .foregroundStyle(PawPulseTheme.brandTeal)
                        }
                    }
                    .pawPulseFrostedListRow()
                }

                Section {
                    if logs.isEmpty {
                        Text("No doses have been logged for this medication yet.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 8)
                    } else {
                        ForEach(logs) { log in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(log.administeredAt.formatted(date: .abbreviated, time: .shortened))
                                        .font(.subheadline.weight(.semibold))
                                    Spacer()
                                    Text("by \(log.loggedBy)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                if !log.notes.isEmpty {
                                    Text(log.notes)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                        .onDelete(perform: deleteLogs)
                    }
                } header: {
                    HStack {
                        Text("Dose History (\(logs.count))")
                        Spacer()
                        if !showingLogPastDose {
                            Button("Log Dose") {
                                pastDoseDate = Date()
                                pastDoseNotes = ""
                                showingLogPastDose = true
                            }
                            .font(.caption.weight(.semibold))
                            .textCase(nil)
                        }
                    }
                }
                .pawPulseFrostedListRow()
            }
            .pawPulseScreenBackground()
            .navigationTitle("Dose History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func savePastDose() {
        let caregiver = appState.caregiverName.trimmingCharacters(in: .whitespacesAndNewlines)
        let log = MedicationDoseLog(
            administeredAt: pastDoseDate,
            loggedBy: caregiver.isEmpty ? "Me" : caregiver,
            notes: pastDoseNotes.trimmingCharacters(in: .whitespacesAndNewlines),
            medication: nil
        )
        modelContext.insert(log)
        log.medication = medication
        try? modelContext.save()
        showingLogPastDose = false
        pastDoseNotes = ""
    }

    private func deleteLogs(at offsets: IndexSet) {
        let snapshot = logs
        let toDelete = offsets.compactMap { snapshot.indices.contains($0) ? snapshot[$0] : nil }
        for log in toDelete {
            medication.doseLogs?.removeAll { $0.id == log.id }
            modelContext.delete(log)
        }
        try? modelContext.save()
    }
}
