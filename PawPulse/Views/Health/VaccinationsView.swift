import SwiftData
import SwiftUI

struct VaccinationsView: View {
    let dog: Dog

    @Environment(\.modelContext) private var modelContext

    @State private var showingAddVaccination = false
    @State private var vaccinationToEdit: Vaccination?
    @State private var vaccinationToDelete: Vaccination?

    private var vaccinations: [Vaccination] {
        dog.sortedVaccinations
    }

    private var upToDateCount: Int {
        vaccinations.filter { $0.status == .upToDate }.count
    }

    private var dueSoonCount: Int {
        vaccinations.filter { $0.status == .dueSoon }.count
    }

    private var overdueCount: Int {
        vaccinations.filter { $0.status == .overdue }.count
    }

    private var noExpiryCount: Int {
        vaccinations.filter { $0.status == .noExpiry }.count
    }

    var body: some View {
        List {
            if vaccinations.isEmpty {
                Section {
                    EmptyStateCard(
                        icon: "syringe.fill",
                        title: "No Vaccinations",
                        message: "Record \(dog.name)'s vaccines, lot numbers, and expiration dates to get timely booster reminders.",
                        actionTitle: "Add Vaccination"
                    ) {
                        showingAddVaccination = true
                    }
                    .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                }
            } else {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            VaccineSummaryTile(title: "Up to Date", count: upToDateCount, color: .green)
                            VaccineSummaryTile(title: "Due Soon", count: dueSoonCount, color: .orange)
                            VaccineSummaryTile(title: "Overdue", count: overdueCount, color: .red)
                        }
                        if noExpiryCount > 0 {
                            Text("\(noExpiryCount) recorded without an expiration date")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 8, trailing: 16))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                }

                Section {
                    ForEach(vaccinations) { vaccination in
                        VaccinationCardRow(vaccination: vaccination)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                vaccinationToEdit = vaccination
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    vaccinationToDelete = vaccination
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }

                                Button {
                                    vaccinationToEdit = vaccination
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                }
                                .tint(PawPulseTheme.brandTeal)
                            }
                            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                    }
                }
            }
        }
        .listStyle(.plain)
        .pawPulseScreenBackground()
        .navigationTitle("Vaccinations")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingAddVaccination = true
                } label: {
                    Image(systemName: "plus")
                        .fontWeight(.semibold)
                }
                .accessibilityLabel("Add Vaccination")
            }
        }
        .sheet(isPresented: $showingAddVaccination) {
            AddVaccinationView(dog: dog)
        }
        .sheet(item: $vaccinationToEdit) { vaccination in
            AddVaccinationView(dog: dog, vaccination: vaccination)
        }
        .confirmationDialog(
            "Delete Vaccination?",
            isPresented: Binding(
                get: { vaccinationToDelete != nil },
                set: { if !$0 { vaccinationToDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let vaccination = vaccinationToDelete {
                    deleteVaccination(vaccination)
                    vaccinationToDelete = nil
                }
            }
            Button("Cancel", role: .cancel) {
                vaccinationToDelete = nil
            }
        } message: {
            if let vaccination = vaccinationToDelete {
                Text("This removes \(vaccination.vaccineName) and cancels any scheduled reminder.")
            }
        }
    }

    private func deleteVaccination(_ vaccination: Vaccination) {
        NotificationManager.shared.cancelVaccinationReminder(for: vaccination.id)
        dog.vaccinations?.removeAll { $0.id == vaccination.id }
        modelContext.delete(vaccination)
        try? modelContext.save()
    }
}

private struct VaccineSummaryTile: View {
    let title: String
    let count: Int
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(count)")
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

private struct VaccinationCardRow: View {
    let vaccination: Vaccination

    private var dueCountdownText: (text: String, color: Color)? {
        guard let days = vaccination.daysUntilDue else { return nil }
        if days < 0 {
            let absDays = abs(days)
            return ("Overdue by \(absDays) \(absDays == 1 ? "day" : "days")", .red)
        } else if days == 0 {
            return ("Due today", .orange)
        } else if days == 1 {
            return ("Due tomorrow", .orange)
        } else if days <= 30 {
            return ("Due in \(days) days", .orange)
        } else {
            return ("Due in \(days) days", .secondary)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(vaccination.vaccineName)
                        .font(.headline)
                    if let dueCountdownText {
                        Text(dueCountdownText.text)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(dueCountdownText.color)
                    }
                }

                Spacer(minLength: 6)

                StatusPill(
                    text: vaccination.status.rawValue,
                    color: vaccination.status.color,
                    icon: vaccination.status.icon
                )
            }

            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Administered")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(vaccination.dateAdministered.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption.weight(.semibold))
                }

                if let nextDue = vaccination.nextDueDate {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Next Due")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(nextDue.formatted(date: .abbreviated, time: .omitted))
                            .font(.caption.weight(.semibold))
                    }
                }

                Spacer()

                if vaccination.reminderEnabled && vaccination.nextDueDate != nil {
                    Image(systemName: "bell.fill")
                        .font(.caption)
                        .foregroundStyle(PawPulseTheme.brandTeal)
                        .accessibilityLabel("Reminder enabled")
                }
            }

            if !vaccination.clinicName.isEmpty || !vaccination.lotNumber.isEmpty {
                Divider()
                HStack(spacing: 12) {
                    if !vaccination.clinicName.isEmpty {
                        Label(vaccination.clinicName, systemImage: "building.2")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    if !vaccination.lotNumber.isEmpty {
                        Text("Lot \(vaccination.lotNumber)")
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
            }

            if !vaccination.notes.isEmpty {
                Text(vaccination.notes)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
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
