import SwiftData
import SwiftUI

struct DogsListView: View {
    @Query(sort: \Dog.name) private var dogs: [Dog]
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState

    @State private var showAddDog = false
    @State private var dogToDelete: Dog?

    var body: some View {
        Group {
            if dogs.isEmpty {
                ScrollView {
                    VStack(spacing: 16) {
                        EmptyStateCard(
                            icon: "pawprint.fill",
                            title: "No Dogs Yet",
                            message: "Add your first dog profile to keep track of medications, vaccines, vet visits, and daily care routines.",
                            actionTitle: "Add Your First Dog",
                            action: { showAddDog = true }
                        )

                        Button {
                            SampleDataSeeder.loadDemoPack(context: modelContext)
                            try? modelContext.save()
                        } label: {
                            Label("Load Sample Pack", systemImage: "sparkles")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(PawPulseTheme.brandTeal)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(
                                    RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                                        .fill(PawPulseTheme.cardMaterial)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(16)
                }
                .pawPulseScreenBackground()
            } else {
                List {
                    ForEach(dogs) { dog in
                        NavigationLink {
                            DogDetailView(dog: dog)
                        } label: {
                            dogRow(dog)
                        }
                        .pawPulseFrostedListRow()
                        .swipeActions(edge: .leading, allowsFullSwipe: true) {
                            Button {
                                appState.selectDog(dog)
                            } label: {
                                Label("Select", systemImage: "checkmark.circle")
                            }
                            .tint(dog.accentColor.color)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                dogToDelete = dog
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .pawPulseScreenBackground()
            }
        }
        .navigationTitle("My Dogs")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAddDog = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Add dog")
            }
        }
        .sheet(isPresented: $showAddDog) {
            AddEditDogView()
        }
        .confirmationDialog(
            "Delete \(dogToDelete?.name ?? "Dog")?",
            isPresented: Binding(
                get: { dogToDelete != nil },
                set: { if !$0 { dogToDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete Profile & Records", role: .destructive) {
                if let dog = dogToDelete {
                    modelContext.delete(dog)
                    try? modelContext.save()
                }
                dogToDelete = nil
            }
            Button("Cancel", role: .cancel) {
                dogToDelete = nil
            }
        } message: {
            Text("This permanently removes \(dogToDelete?.name ?? "this dog") and all linked medications, vaccinations, vet visits, weights, and daily care logs.")
        }
    }

    private func dogRow(_ dog: Dog) -> some View {
        let isSelected = appState.selectedDog(from: dogs)?.id == dog.id
        let overdueMedsCount = dog.overdueMedications.count
        let overdueVaccinesCount = dog.overdueVaccinations.count
        let dueSoonVaccinesCount = dog.dueSoonVaccinations.count
        let activeSymptomsCount = dog.activeSymptoms.count
        let hasAlerts = overdueMedsCount > 0 || overdueVaccinesCount > 0 || dueSoonVaccinesCount > 0 || activeSymptomsCount > 0

        return HStack(spacing: 12) {
            DogAvatarView(dog: dog, size: 52)
                .overlay(
                    Circle()
                        .stroke(dog.accentColor.color.opacity(isSelected ? 0.9 : 0.25), lineWidth: isSelected ? 2.5 : 1)
                )

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(dog.name)
                        .font(.headline)
                        .lineLimit(1)

                    if isSelected {
                        StatusPill(text: "Active", color: dog.accentColor.color)
                    }
                }

                Text(dog.breed.isEmpty ? "Dog" : dog.breed)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(dog.ageDescription)
                    if let latest = dog.latestWeightEntry {
                        Text("•")
                        Text(appState.weightUnit.formatted(latest.weightKg))
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                HStack(spacing: 6) {
                    if overdueMedsCount > 0 {
                        StatusPill(
                            text: "\(overdueMedsCount) Med\(overdueMedsCount == 1 ? "" : "s") Overdue",
                            color: .red,
                            icon: "pills.fill"
                        )
                    }
                    if overdueVaccinesCount > 0 {
                        StatusPill(
                            text: "\(overdueVaccinesCount) Vax Overdue",
                            color: .red,
                            icon: "syringe.fill"
                        )
                    } else if dueSoonVaccinesCount > 0 {
                        StatusPill(
                            text: "\(dueSoonVaccinesCount) Vax Due",
                            color: .orange,
                            icon: "clock.fill"
                        )
                    }
                    if activeSymptomsCount > 0 && overdueMedsCount == 0 {
                        StatusPill(
                            text: "\(activeSymptomsCount) Symptom\(activeSymptomsCount == 1 ? "" : "s")",
                            color: .purple,
                            icon: "waveform.path.ecg"
                        )
                    }
                    if !hasAlerts {
                        StatusPill(text: "Up to Date", color: .green, icon: "checkmark.circle.fill")
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(.vertical, 4)
    }
}
