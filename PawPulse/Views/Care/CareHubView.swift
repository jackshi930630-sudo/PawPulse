import SwiftData
import SwiftUI

struct CareHubView: View {
    private enum CareSegment: String, CaseIterable, Identifiable {
        case medications = "Medications"
        case dailyLogs = "Daily Logs"

        var id: String { rawValue }
    }

    @Environment(AppState.self) private var appState
    @Query(sort: \Dog.createdAt) private var dogs: [Dog]

    @State private var selectedSegment: CareSegment = .medications
    @State private var showingAddDog = false
    @State private var showingAddMedication = false
    @State private var showingAddDailyLog = false

    init() {}

    private var selectedDog: Dog? {
        appState.selectedDog(from: dogs)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                headerArea

                if let dog = selectedDog {
                    Group {
                        switch selectedSegment {
                        case .medications:
                            MedicationsView(dog: dog)
                        case .dailyLogs:
                            DailyLogsView(dog: dog)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        EmptyStateCard(
                            icon: "pawprint.fill",
                            title: "No Dogs Yet",
                            message: "Add your dog's profile to manage medications, dose reminders, and daily care logs.",
                            actionTitle: "Add Dog"
                        ) {
                            showingAddDog = true
                        }
                        .padding()
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .pawPulseScreenBackground()
            .navigationTitle("Care")
            .toolbar {
                if selectedDog != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            switch selectedSegment {
                            case .medications:
                                showingAddMedication = true
                            case .dailyLogs:
                                showingAddDailyLog = true
                            }
                        } label: {
                            Image(systemName: "plus")
                                .fontWeight(.semibold)
                        }
                        .accessibilityLabel(
                            selectedSegment == .medications ? "Add Medication" : "Add Daily Log"
                        )
                    }
                }
            }
            .sheet(isPresented: $showingAddDog) {
                AddEditDogView()
            }
            .sheet(isPresented: $showingAddMedication) {
                if let dog = selectedDog {
                    AddEditMedicationView(dog: dog)
                }
            }
            .sheet(isPresented: $showingAddDailyLog) {
                if let dog = selectedDog {
                    AddDailyLogView(dog: dog)
                }
            }
        }
    }

    private var headerArea: some View {
        VStack(spacing: 12) {
            DogSwitcherHeader(
                dogs: dogs,
                selectedDog: selectedDog,
                onSelect: { dog in
                    appState.selectDog(dog)
                },
                onAddDog: {
                    showingAddDog = true
                }
            )
            .padding(.top, 4)

            if selectedDog != nil {
                Picker("Care Section", selection: $selectedSegment) {
                    ForEach(CareSegment.allCases) { segment in
                        Text(segment.rawValue).tag(segment)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.bottom, 10)
            }
        }
    }
}
