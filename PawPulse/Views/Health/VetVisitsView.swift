import SwiftData
import SwiftUI

struct VetVisitsView: View {
    let dog: Dog

    @Environment(\.modelContext) private var modelContext

    @State private var showingAddVisit = false
    @State private var visitToEdit: VetVisit?
    @State private var visitToDelete: VetVisit?

    private var visits: [VetVisit] {
        dog.sortedVetVisits
    }

    private var totalCost: Double {
        visits.compactMap { $0.costAmount }.reduce(0, +)
    }

    private var upcomingFollowUps: Int {
        let today = Calendar.current.startOfDay(for: Date())
        return visits.filter {
            guard let followUp = $0.followUpDate else { return false }
            return Calendar.current.startOfDay(for: followUp) >= today
        }.count
    }

    var body: some View {
        List {
            if visits.isEmpty {
                Section {
                    EmptyStateCard(
                        icon: "stethoscope",
                        title: "No Vet Visits",
                        message: "Keep a complete timeline of \(dog.name)'s checkups, diagnoses, treatments, costs, and follow-up dates.",
                        actionTitle: "Add Vet Visit"
                    ) {
                        showingAddVisit = true
                    }
                    .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                }
            } else {
                Section {
                    HStack(spacing: 10) {
                        VetVisitStatTile(title: "Visits", value: "\(visits.count)", tint: .indigo)
                        if totalCost > 0 {
                            VetVisitStatTile(
                                title: "Total Spent",
                                value: totalCost.formatted(.currency(code: Locale.current.currency?.identifier ?? "USD")),
                                tint: PawPulseTheme.brandTeal
                            )
                        }
                        if upcomingFollowUps > 0 {
                            VetVisitStatTile(title: "Follow-Ups", value: "\(upcomingFollowUps)", tint: .orange)
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 8, trailing: 16))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                }

                Section {
                    ForEach(visits) { visit in
                        VetVisitCardRow(visit: visit)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                visitToEdit = visit
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    visitToDelete = visit
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }

                                Button {
                                    visitToEdit = visit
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
        .navigationTitle("Vet Visits")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingAddVisit = true
                } label: {
                    Image(systemName: "plus")
                        .fontWeight(.semibold)
                }
                .accessibilityLabel("Add Vet Visit")
            }
        }
        .sheet(isPresented: $showingAddVisit) {
            AddVetVisitView(dog: dog)
        }
        .sheet(item: $visitToEdit) { visit in
            AddVetVisitView(dog: dog, visit: visit)
        }
        .confirmationDialog(
            "Delete Vet Visit?",
            isPresented: Binding(
                get: { visitToDelete != nil },
                set: { if !$0 { visitToDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let visit = visitToDelete {
                    deleteVisit(visit)
                    visitToDelete = nil
                }
            }
            Button("Cancel", role: .cancel) {
                visitToDelete = nil
            }
        } message: {
            Text("This vet visit record will be permanently removed.")
        }
    }

    private func deleteVisit(_ visit: VetVisit) {
        dog.vetVisits?.removeAll { $0.id == visit.id }
        modelContext.delete(visit)
        try? modelContext.save()
    }
}

private struct VetVisitStatTile: View {
    let title: String
    let value: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value)
                .font(.headline.monospacedDigit())
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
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

private struct VetVisitCardRow: View {
    let visit: VetVisit

    private var currencyCode: String {
        Locale.current.currency?.identifier ?? "USD"
    }

    private var visitTint: Color {
        switch visit.visitType {
        case .wellness: return PawPulseTheme.brandTeal
        case .vaccination: return .blue
        case .sickVisit: return .orange
        case .emergency: return .red
        case .dental: return .cyan
        case .surgery: return .purple
        case .labWork: return .indigo
        case .followUp: return .green
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(visitTint.opacity(0.14))
                        .frame(width: 42, height: 42)
                    Image(systemName: visit.visitType.icon)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(visitTint)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(visit.clinicName)
                        .font(.headline)
                    HStack(spacing: 6) {
                        Text(visit.visitType.rawValue)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(visitTint)
                        if !visit.veterinarianName.isEmpty {
                            Text("• \(visit.veterinarianName)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }

                Spacer(minLength: 6)

                Text(visit.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            if !visit.reason.isEmpty {
                detailRow(label: "Reason", text: visit.reason)
            }
            if !visit.diagnosis.isEmpty {
                detailRow(label: "Diagnosis", text: visit.diagnosis)
            }
            if !visit.treatmentSummary.isEmpty {
                detailRow(label: "Treatment", text: visit.treatmentSummary)
            }
            if !visit.notes.isEmpty {
                Text(visit.notes)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }

            if visit.costAmount != nil || visit.followUpDate != nil {
                Divider()

                HStack(spacing: 8) {
                    if let cost = visit.costAmount {
                        StatusPill(
                            text: cost.formatted(.currency(code: currencyCode)),
                            color: PawPulseTheme.brandTeal,
                            icon: "dollarsign.circle.fill"
                        )
                    }

                    if let followUp = visit.followUpDate {
                        let isUpcoming = Calendar.current.startOfDay(for: followUp) >= Calendar.current.startOfDay(for: Date())
                        StatusPill(
                            text: "Follow-up \(followUp.formatted(.dateTime.month(.abbreviated).day()))",
                            color: isUpcoming ? .orange : .secondary,
                            icon: "calendar.badge.clock"
                        )
                    }

                    Spacer(minLength: 0)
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

    private func detailRow(label: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text("\(label):")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(text)
                .font(.caption)
                .foregroundStyle(.primary)
        }
    }
}
