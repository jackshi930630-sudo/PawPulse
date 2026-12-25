import Charts
import SwiftData
import SwiftUI

struct DashboardView: View {
    @Query(sort: \Dog.createdAt) private var dogs: [Dog]
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState

    @State private var showAddDog = false
    @State private var quickLogContext: QuickLogPresentation?
    @State private var showQuickWeightSheet = false
    @State private var showDetailedLogSheet = false
    @State private var showAddMedicationSheet = false
    @State private var showExportSheet = false
    @State private var showAskPawPulseSheet = false
    @State private var doseFeedbackTrigger = 0

    private var selectedDog: Dog? {
        appState.selectedDog(from: dogs)
    }

    var body: some View {
        NavigationStack {
            Group {
                if dogs.isEmpty {
                    emptyDashboardView
                } else if let dog = selectedDog {
                    ScrollView {
                        VStack(spacing: 18) {
                            DogSwitcherHeader(
                                dogs: dogs,
                                selectedDog: dog,
                                onSelect: { appState.selectDog($0) },
                                onAddDog: { showAddDog = true }
                            )

                            VStack(spacing: 16) {
                                selectedDogBanner(dog)

                                WellnessInsightCard(dog: dog)

                                if hasAttentionItems(for: dog) {
                                    attentionNeededCard(dog)
                                }

                                quickLogGrid(dog)

                                askPawPulseCard(dog)

                                todaysCareSummaryCard(dog)

                                healthHighlightsSection(dog)
                            }
                            .padding(.horizontal, 16)
                        }
                        .padding(.top, 8)
                        .padding(.bottom, 28)
                    }
                    .pawPulseScreenBackground()
                }
            }
            .navigationTitle("Summary")
            .toolbar {
                if !dogs.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        NavigationLink {
                            DogsListView()
                        } label: {
                            Label("Dogs", systemImage: "pawprint.circle")
                        }
                        .accessibilityLabel("Manage Dogs")
                    }
                }

                if let dog = selectedDog {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Section("Quick Care Log") {
                                ForEach(DailyCareType.allCases) { type in
                                    Button {
                                        quickLogContext = QuickLogPresentation(dog: dog, initialType: type)
                                    } label: {
                                        Label(type.rawValue, systemImage: type.icon)
                                    }
                                }
                            }

                            Section("Health") {
                                Button {
                                    showQuickWeightSheet = true
                                } label: {
                                    Label("Log Weight", systemImage: "scalemass.fill")
                                }
                                Button {
                                    showAddMedicationSheet = true
                                } label: {
                                    Label("Add Medication", systemImage: "pills.fill")
                                }
                                Button {
                                    showDetailedLogSheet = true
                                } label: {
                                    Label("Detailed Care Entry", systemImage: "square.and.pencil")
                                }
                            }

                            Section("Profiles") {
                                Button {
                                    showAddDog = true
                                } label: {
                                    Label("Add Dog", systemImage: "plus.circle")
                                }
                            }
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title3)
                                .foregroundStyle(PawPulseTheme.brandTeal)
                        }
                        .accessibilityLabel("Quick add menu")
                    }
                } else {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            showAddDog = true
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title3)
                                .foregroundStyle(PawPulseTheme.brandTeal)
                        }
                        .accessibilityLabel("Add dog")
                    }
                }
            }
            .sensoryFeedback(.success, trigger: doseFeedbackTrigger)
            .sheet(isPresented: $showAddDog) {
                AddEditDogView()
            }
            .sheet(item: $quickLogContext) { presentation in
                QuickLogSheet(dog: presentation.dog, initialType: presentation.initialType)
            }
            .sheet(isPresented: $showQuickWeightSheet) {
                if let dog = selectedDog {
                    QuickWeightSheet(dog: dog)
                        .presentationDetents([.height(340), .medium])
                }
            }
            .sheet(isPresented: $showDetailedLogSheet) {
                if let dog = selectedDog {
                    AddDailyLogView(dog: dog, initialType: .meal)
                }
            }
            .sheet(isPresented: $showAddMedicationSheet) {
                if let dog = selectedDog {
                    AddEditMedicationView(dog: dog)
                }
            }
            .sheet(isPresented: $showExportSheet) {
                if let dog = selectedDog {
                    HealthSummaryExportView(dog: dog)
                }
            }
            .sheet(isPresented: $showAskPawPulseSheet) {
                AskPawPulseView(initialDog: selectedDog)
            }
        }
    }

    // MARK: - Empty State

    private var emptyDashboardView: some View {
        ScrollView {
            VStack(spacing: 16) {
                EmptyStateCard(
                    icon: "pawprint.fill",
                    title: "Welcome to PawPulse",
                    message: "Track daily meals, walks, medications, vaccinations, vet visits, and weight trends for all of your dogs in one place.",
                    actionTitle: "Add Your First Dog",
                    action: { showAddDog = true }
                )

                Button {
                    SampleDataSeeder.loadDemoPack(context: modelContext)
                    try? modelContext.save()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                        Text("Load Sample Pack")
                            .fontWeight(.semibold)
                    }
                    .font(.subheadline)
                    .foregroundStyle(PawPulseTheme.brandTeal)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                            .fill(PawPulseTheme.cardMaterial)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                            .stroke(PawPulseTheme.brandTeal.opacity(0.3), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
            .padding(16)
            .padding(.top, 24)
        }
        .pawPulseScreenBackground()
    }

    // MARK: - Selected Dog Banner

    private func selectedDogBanner(_ dog: Dog) -> some View {
        VStack(spacing: 0) {
            NavigationLink {
                DogDetailView(dog: dog)
            } label: {
                HStack(spacing: 14) {
                    DogAvatarView(dog: dog, size: 60)
                        .overlay(
                            Circle()
                                .stroke(dog.accentColor.color.opacity(0.35), lineWidth: 2)
                        )

                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 8) {
                            Text(dog.name)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)

                            if appState.cloudSyncActive {
                                Image(systemName: "icloud.fill")
                                    .font(.caption2)
                                    .foregroundStyle(PawPulseTheme.brandTeal)
                                    .accessibilityLabel("iCloud sync active")
                            }
                        }

                        Text(dog.breed.isEmpty ? "Dog Profile" : dog.breed)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)

                        HStack(spacing: 8) {
                            Label(dog.ageDescription, systemImage: "calendar")
                            if let latest = dog.latestWeightEntry {
                                Text("•")
                                Label(appState.weightUnit.formatted(latest.weightKg), systemImage: "scalemass")
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 4)

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(14)
            }
            .buttonStyle(.plain)

            Divider()
                .padding(.horizontal, 14)

            HStack(spacing: 10) {
                if !dog.microchipNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    StatusPill(text: "Microchipped", color: dog.accentColor.color, icon: "checkmark.shield.fill")
                } else {
                    StatusPill(text: "No Chip Listed", color: .secondary, icon: "shield")
                }

                Spacer()

                Button {
                    showExportSheet = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "doc.richtext")
                            .font(.caption.weight(.semibold))
                        Text("Export PDF")
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(dog.accentColor.color)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        Capsule(style: .continuous)
                            .fill(dog.accentColor.color.opacity(0.12))
                    )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .background(
            RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                .fill(PawPulseTheme.cardMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                .stroke(dog.accentColor.color.opacity(0.14), lineWidth: 1)
        )
    }

    // MARK: - Attention Needed Card

    private func attentionItemsCount(for dog: Dog) -> Int {
        dog.dueTodayMedications.count
            + dog.overdueVaccinations.count
            + dog.dueSoonVaccinations.count
            + dog.activeSymptoms.count
    }

    private func hasAttentionItems(for dog: Dog) -> Bool {
        attentionItemsCount(for: dog) > 0
    }

    private func attentionNeededCard(_ dog: Dog) -> some View {
        let overdueMeds = dog.overdueMedications
        let dueTodayOnlyMeds = dog.dueTodayMedications.filter { !$0.isOverdue }
        let overdueVaccines = dog.overdueVaccinations
        let dueSoonVaccines = dog.dueSoonVaccinations
        let activeSymptoms = dog.activeSymptoms
        let hasUrgent = !overdueMeds.isEmpty || !overdueVaccines.isEmpty

        return HealthCard(
            title: "Attention Needed",
            icon: "bell.badge.fill",
            tint: hasUrgent ? .red : .orange,
            trailingText: "\(attentionItemsCount(for: dog))"
        ) {
            VStack(spacing: 10) {
                ForEach(overdueMeds) { med in
                    medicationAttentionRow(medication: med, isOverdue: true)
                }

                ForEach(dueTodayOnlyMeds) { med in
                    medicationAttentionRow(medication: med, isOverdue: false)
                }

                ForEach(overdueVaccines) { vaccine in
                    NavigationLink {
                        VaccinationsView(dog: dog)
                    } label: {
                        simpleAttentionRow(
                            icon: "syringe.fill",
                            tint: .red,
                            title: vaccine.vaccineName,
                            subtitle: vaccineSubtitle(vaccine, overdue: true),
                            pillText: "Overdue"
                        )
                    }
                    .buttonStyle(.plain)
                }

                ForEach(dueSoonVaccines) { vaccine in
                    NavigationLink {
                        VaccinationsView(dog: dog)
                    } label: {
                        simpleAttentionRow(
                            icon: "syringe.fill",
                            tint: .orange,
                            title: vaccine.vaccineName,
                            subtitle: vaccineSubtitle(vaccine, overdue: false),
                            pillText: "Due Soon"
                        )
                    }
                    .buttonStyle(.plain)
                }

                ForEach(activeSymptoms.prefix(3)) { symptom in
                    NavigationLink {
                        SymptomsAllergiesView(dog: dog)
                    } label: {
                        simpleAttentionRow(
                            icon: "waveform.path.ecg",
                            tint: symptom.severity.color,
                            title: symptom.symptomName,
                            subtitle: "Active since \(symptom.date.formatted(date: .abbreviated, time: .omitted))",
                            pillText: symptom.severity.rawValue
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func medicationAttentionRow(medication: Medication, isOverdue: Bool) -> some View {
        let tint: Color = isOverdue ? .red : .orange
        return HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(tint.opacity(0.14))
                    .frame(width: 36, height: 36)
                Image(systemName: medication.category.icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(medication.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(medication.dosage)
                    Text("•")
                    Text(isOverdue ? "Overdue" : "Due today")
                        .foregroundStyle(tint)
                        .fontWeight(.medium)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }

            Spacer(minLength: 6)

            Button {
                giveDose(for: medication)
            } label: {
                Text("Give Dose")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(
                        Capsule(style: .continuous)
                            .fill(tint)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Give dose of \(medication.name)")
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(tint.opacity(0.06))
        )
    }

    private func simpleAttentionRow(icon: String, tint: Color, title: String, subtitle: String, pillText: String) -> some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(tint.opacity(0.14))
                    .frame(width: 36, height: 36)
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            StatusPill(text: pillText, color: tint)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(tint.opacity(0.06))
        )
    }

    private func vaccineSubtitle(_ vaccine: Vaccination, overdue: Bool) -> String {
        guard let days = vaccine.daysUntilDue else { return "Action needed" }
        if overdue {
            let past = abs(days)
            return past == 1 ? "Overdue by 1 day" : "Overdue by \(past) days"
        } else if days == 0 {
            return "Due today"
        } else {
            return days == 1 ? "Due tomorrow" : "Due in \(days) days"
        }
    }

    private func giveDose(for medication: Medication) {
        let trimmedCaregiver = appState.caregiverName.trimmingCharacters(in: .whitespacesAndNewlines)
        let log = MedicationDoseLog(
            administeredAt: Date(),
            loggedBy: trimmedCaregiver.isEmpty ? "Me" : trimmedCaregiver,
            notes: "Logged from Summary"
        )
        withAnimation(.snappy) {
            modelContext.insert(log)
            log.medication = medication
            medication.dog?.updatedAt = Date()
            try? modelContext.save()
        }
        NotificationManager.shared.scheduleMedicationReminders(for: medication)
        doseFeedbackTrigger += 1
    }

    // MARK: - Quick Log 3x2 Grid

    private func quickLogGrid(_ dog: Dog) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeaderRow(title: "Quick Log")

            LazyVGrid(columns: [
                GridItem(.flexible(), spacing: 10),
                GridItem(.flexible(), spacing: 10),
                GridItem(.flexible(), spacing: 10)
            ], spacing: 10) {
                quickLogTile(title: "Meal", icon: DailyCareType.meal.icon, tint: DailyCareType.meal.tint) {
                    quickLogContext = QuickLogPresentation(dog: dog, initialType: .meal)
                }

                quickLogTile(title: "Water", icon: DailyCareType.water.icon, tint: DailyCareType.water.tint) {
                    quickLogContext = QuickLogPresentation(dog: dog, initialType: .water)
                }

                quickLogTile(title: "Potty", icon: DailyCareType.potty.icon, tint: DailyCareType.potty.tint) {
                    quickLogContext = QuickLogPresentation(dog: dog, initialType: .potty)
                }

                quickLogTile(title: "Walk", icon: DailyCareType.walk.icon, tint: DailyCareType.walk.tint) {
                    quickLogContext = QuickLogPresentation(dog: dog, initialType: .walk)
                }

                quickLogTile(title: "Weight", icon: "scalemass.fill", tint: .indigo) {
                    showQuickWeightSheet = true
                }

                NavigationLink {
                    SymptomsAllergiesView(dog: dog)
                } label: {
                    quickLogTileLabel(title: "Symptom", icon: "waveform.path.ecg", tint: .pink)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func quickLogTile(title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            quickLogTileLabel(title: title, icon: icon, tint: tint)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Quick log \(title)")
    }

    private func quickLogTileLabel(title: String, icon: String, tint: Color) -> some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.15))
                    .frame(width: 40, height: 40)
                Image(systemName: icon)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(tint)
            }
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 13)
        .background(
            RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                .fill(PawPulseTheme.cardMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                .stroke(tint.opacity(0.12), lineWidth: 1)
        )
    }

    // MARK: - Ask PawPulse Card

    private func askPawPulseCard(_ dog: Dog) -> some View {
        Button {
            showAskPawPulseSheet = true
        } label: {
            HealthCard(
                title: "Ask PawPulse",
                icon: "sparkles",
                tint: PawPulseTheme.brandTeal,
                trailingText: PetPhotoAnalyzerFactory.isConfigured() ? "Photo Q&A" : "Setup"
            ) {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(PawPulseTheme.brandTeal.opacity(0.14))
                            .frame(width: 44, height: 44)
                        Image(systemName: "camera.viewfinder")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(PawPulseTheme.brandTeal)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Have a photo question about \(dog.name)?")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Text("Food labels, skin spots, stool, and more — not a diagnosis.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }

                    Spacer(minLength: 4)

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Ask PawPulse photo question for \(dog.name)")
    }

    // MARK: - Today's Care Summary

    private func todaysCareSummaryCard(_ dog: Dog) -> some View {
        let todayLogs = dog.todayDailyLogs
        let mealCount = todayLogs.filter { $0.type == .meal }.count
        let walkLogs = todayLogs.filter { $0.type == .walk }
        let walkMinutes = walkLogs.reduce(0) { $0 + ($1.durationMinutes ?? 0) }
        let pottyCount = todayLogs.filter { $0.type == .potty }.count
        let latestMoodRating = todayLogs.first(where: { $0.type == .mood && $0.rating != nil })?.rating

        return VStack(alignment: .leading, spacing: 10) {
            SectionHeaderRow(title: "Today's Care", actionTitle: "Detailed Log") {
                showDetailedLogSheet = true
            }

            HealthCard {
                VStack(spacing: 14) {
                    HStack(spacing: 8) {
                        careMetricBox(
                            value: "\(mealCount)",
                            label: "Meals",
                            icon: DailyCareType.meal.icon,
                            tint: DailyCareType.meal.tint
                        )
                        careMetricBox(
                            value: walkMinutes > 0 ? "\(walkMinutes)m" : "\(walkLogs.count)",
                            label: walkMinutes > 0 ? "Walks" : "Walk Logs",
                            icon: DailyCareType.walk.icon,
                            tint: DailyCareType.walk.tint
                        )
                        careMetricBox(
                            value: "\(pottyCount)",
                            label: "Potty",
                            icon: DailyCareType.potty.icon,
                            tint: DailyCareType.potty.tint
                        )
                        careMetricBox(
                            value: latestMoodRating.map { "\($0)/5" } ?? "—",
                            label: "Energy",
                            icon: DailyCareType.mood.icon,
                            tint: DailyCareType.mood.tint
                        )
                    }

                    Divider()

                    if todayLogs.isEmpty {
                        HStack {
                            Image(systemName: "sun.max")
                                .foregroundStyle(.secondary)
                            Text("No care logs recorded today yet.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Log") {
                                quickLogContext = QuickLogPresentation(dog: dog, initialType: .meal)
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(PawPulseTheme.brandTeal)
                        }
                    } else {
                        VStack(spacing: 10) {
                            ForEach(Array(todayLogs.prefix(3))) { log in
                                HStack(spacing: 10) {
                                    ZStack {
                                        Circle()
                                            .fill(log.type.tint.opacity(0.14))
                                            .frame(width: 32, height: 32)
                                        Image(systemName: log.type.icon)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(log.type.tint)
                                    }

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(log.title)
                                            .font(.subheadline.weight(.medium))
                                            .lineLimit(1)
                                        let summary = log.summaryLine
                                        if !summary.isEmpty {
                                            Text(summary)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                    }

                                    Spacer(minLength: 6)

                                    VStack(alignment: .trailing, spacing: 1) {
                                        Text(log.timestamp.formatted(date: .omitted, time: .shortened))
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(.secondary)
                                        if !log.loggedBy.isEmpty {
                                            Text(log.loggedBy)
                                                .font(.caption2)
                                                .foregroundStyle(.tertiary)
                                        }
                                    }
                                }
                            }

                            HStack {
                                Spacer()
                                Button {
                                    appState.selectedTab = .care
                                } label: {
                                    HStack(spacing: 4) {
                                        Text("See All in Care")
                                        Image(systemName: "chevron.right")
                                            .font(.caption2.weight(.semibold))
                                    }
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(PawPulseTheme.brandTeal)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.top, 2)
                        }
                    }
                }
            }
        }
    }

    private func careMetricBox(value: String, label: String, icon: String, tint: Color) -> some View {
        VStack(spacing: 5) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
            Text(value)
                .font(.headline.weight(.bold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(tint.opacity(0.08))
        )
    }

    // MARK: - Health Highlights

    private func healthHighlightsSection(_ dog: Dog) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeaderRow(title: "Health Highlights")

            weightHighlightCard(dog)

            vaccinationsHighlightCard(dog)

            symptomsAllergiesHighlightCard(dog)
        }
    }

    private func weightHighlightCard(_ dog: Dog) -> some View {
        let entries = dog.sortedWeightEntries
        let latest = entries.last
        let previous = entries.count >= 2 ? entries[entries.count - 2] : nil

        return NavigationLink {
            WeightChartView(dog: dog)
        } label: {
            HealthCard(
                title: "Weight Trend",
                icon: "chart.line.uptrend.xyaxis",
                tint: .indigo,
                trailingText: latest.map { $0.date.formatted(date: .abbreviated, time: .omitted) }
            ) {
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        if let latest {
                            Text(appState.weightUnit.formatted(latest.weightKg))
                                .font(.title2.weight(.bold))
                                .foregroundStyle(.primary)

                            if let previous {
                                let deltaKg = latest.weightKg - previous.weightKg
                                let deltaDisplay = appState.weightUnit.convertFromKg(deltaKg)
                                let sign = deltaDisplay > 0 ? "+" : ""
                                let deltaColor: Color = abs(deltaKg) < 0.05 ? .secondary : (deltaKg > 0 ? .orange : .teal)

                                HStack(spacing: 4) {
                                    Image(systemName: deltaKg > 0.05 ? "arrow.up.right" : (deltaKg < -0.05 ? "arrow.down.right" : "minus"))
                                        .font(.caption2.weight(.bold))
                                    Text(abs(deltaKg) < 0.05 ? "Steady" : String(format: "%@%.1f %@", sign, deltaDisplay, appState.weightUnit.rawValue))
                                        .font(.caption.weight(.semibold))
                                }
                                .foregroundStyle(deltaColor)
                            } else {
                                Text("Log another entry for trend")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } else {
                            Text("No weight logged")
                                .font(.headline)
                                .foregroundStyle(.secondary)
                            Text("Tap to track weight history")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }

                    Spacer(minLength: 8)

                    if entries.count >= 2 {
                        let convertedValues = entries.map { appState.weightUnit.convertFromKg($0.weightKg) }
                        let minW = convertedValues.min() ?? 0
                        let maxW = convertedValues.max() ?? 1
                        let pad = max((maxW - minW) * 0.25, 0.5)

                        Chart(entries) { entry in
                            let value = appState.weightUnit.convertFromKg(entry.weightKg)
                            AreaMark(
                                x: .value("Date", entry.date),
                                yStart: .value("Baseline", minW - pad),
                                yEnd: .value("Weight", value)
                            )
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [dog.accentColor.color.opacity(0.28), dog.accentColor.color.opacity(0.02)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .interpolationMethod(.catmullRom)

                            LineMark(
                                x: .value("Date", entry.date),
                                y: .value("Weight", value)
                            )
                            .foregroundStyle(dog.accentColor.color)
                            .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                            .interpolationMethod(.catmullRom)

                            if entry.id == latest?.id {
                                PointMark(
                                    x: .value("Date", entry.date),
                                    y: .value("Weight", value)
                                )
                                .foregroundStyle(dog.accentColor.color)
                                .symbolSize(36)
                            }
                        }
                        .chartXAxis(.hidden)
                        .chartYAxis(.hidden)
                        .chartYScale(domain: (minW - pad)...(maxW + pad))
                        .frame(width: 120, height: 54)
                    } else {
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func vaccinationsHighlightCard(_ dog: Dog) -> some View {
        let allVaccines = dog.vaccinations ?? []
        let upToDateCount = allVaccines.filter { $0.status == .upToDate }.count
        let recordedNoExpiryCount = allVaccines.filter { $0.status == .noExpiry }.count
        let dueSoonCount = dog.dueSoonVaccinations.count
        let overdueCount = dog.overdueVaccinations.count

        return NavigationLink {
            VaccinationsView(dog: dog)
        } label: {
            HealthCard(
                title: "Vaccinations",
                icon: "syringe.fill",
                tint: overdueCount > 0 ? .red : (dueSoonCount > 0 ? .orange : .green),
                trailingText: "\(allVaccines.count) total"
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        vaccineStatPill(count: upToDateCount, label: "Up to Date", color: .green)
                        vaccineStatPill(count: dueSoonCount, label: "Due Soon", color: .orange)
                        vaccineStatPill(count: overdueCount, label: "Overdue", color: .red)
                    }

                    if recordedNoExpiryCount > 0 {
                        Text("\(recordedNoExpiryCount) additional vaccine record(s) without expiry date")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func vaccineStatPill(count: Int, label: String, color: Color) -> some View {
        VStack(spacing: 3) {
            Text("\(count)")
                .font(.headline.weight(.bold))
                .foregroundStyle(count > 0 ? color : .secondary)
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(count > 0 ? color.opacity(0.10) : Color.primary.opacity(0.04))
        )
    }

    private func symptomsAllergiesHighlightCard(_ dog: Dog) -> some View {
        let allergies = dog.allergies ?? []
        let activeSymptoms = dog.activeSymptoms

        return NavigationLink {
            SymptomsAllergiesView(dog: dog)
        } label: {
            HealthCard(
                title: "Allergies & Symptoms",
                icon: "allergens",
                tint: !activeSymptoms.isEmpty ? .orange : (!allergies.isEmpty ? .red : PawPulseTheme.brandTeal),
                trailingText: "View"
            ) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        StatusPill(
                            text: "\(allergies.count) Allerg\(allergies.count == 1 ? "y" : "ies")",
                            color: allergies.isEmpty ? .secondary : .red,
                            icon: "exclamationmark.shield.fill"
                        )

                        StatusPill(
                            text: "\(activeSymptoms.count) Active Symptom\(activeSymptoms.count == 1 ? "" : "s")",
                            color: activeSymptoms.isEmpty ? .green : .orange,
                            icon: activeSymptoms.isEmpty ? "checkmark.circle.fill" : "waveform.path.ecg"
                        )
                    }

                    if !allergies.isEmpty {
                        let names = allergies.prefix(3).map(\.allergen).joined(separator: ", ")
                        Text("Known allergens: \(names)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    } else if let firstSymptom = activeSymptoms.first {
                        Text("Most recent: \(firstSymptom.symptomName) (\(firstSymptom.severity.rawValue))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    } else {
                        Text("No allergies or active symptoms recorded.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Supporting Sheet Types

private struct QuickLogPresentation: Identifiable {
    let id = UUID()
    let dog: Dog
    let initialType: DailyCareType
}

private struct QuickWeightSheet: View {
    let dog: Dog

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState

    @State private var weightText: String = ""
    @State private var notes: String = ""
    @State private var date: Date = Date()
    @FocusState private var weightFocused: Bool

    private var parsedWeightKg: Double? {
        let normalized = weightText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard !normalized.isEmpty, let value = Double(normalized), value.isFinite, value > 0 else {
            return nil
        }
        return appState.weightUnit.convertToKg(value)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("Weight")
                        Spacer()
                        TextField("0.0", text: $weightText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .focused($weightFocused)
                        Text(appState.weightUnit.rawValue)
                            .foregroundStyle(.secondary)
                    }

                    DatePicker("Date", selection: $date, in: ...Date(), displayedComponents: [.date])

                    TextField("Optional note (e.g. home scale, vet visit)", text: $notes)
                } header: {
                    Text(dog.name)
                } footer: {
                    if let minKg = dog.targetMinWeightKg, let maxKg = dog.targetMaxWeightKg {
                        Text("Target range: \(appState.weightUnit.formatted(minKg)) – \(appState.weightUnit.formatted(maxKg))")
                    } else if let latest = dog.latestWeightEntry {
                        Text("Last recorded: \(appState.weightUnit.formatted(latest.weightKg)) on \(latest.date.formatted(date: .abbreviated, time: .omitted))")
                    }
                }
                .pawPulseFrostedListRow()
            }
            .pawPulseScreenBackground()
            .navigationTitle("Log Weight")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveWeight()
                    }
                    .fontWeight(.semibold)
                    .disabled(parsedWeightKg == nil)
                }
            }
            .onAppear {
                weightFocused = true
            }
        }
    }

    private func saveWeight() {
        guard let weightKg = parsedWeightKg else { return }
        let trimmedCaregiver = appState.caregiverName.trimmingCharacters(in: .whitespacesAndNewlines)
        let entry = WeightEntry(
            date: date,
            weightKg: weightKg,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            loggedBy: trimmedCaregiver.isEmpty ? "Me" : trimmedCaregiver
        )
        modelContext.insert(entry)
        entry.dog = dog
        dog.updatedAt = Date()
        try? modelContext.save()
        dismiss()
    }
}
