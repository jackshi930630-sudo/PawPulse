import SwiftData
import SwiftUI

struct DailyLogsView: View {
    let dog: Dog

    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState

    @State private var selectedFilter: DailyCareType? = nil
    @State private var showingAddLog = false
    @State private var addLogType: DailyCareType = .meal
    @State private var hapticTrigger = 0
    @State private var toastText: String?

    private var allLogs: [DailyCareLog] {
        (dog.dailyLogs ?? []).sorted { $0.timestamp > $1.timestamp }
    }

    private var filteredLogs: [DailyCareLog] {
        guard let selectedFilter else { return allLogs }
        return allLogs.filter { $0.type == selectedFilter }
    }

    private var groupedDays: [(day: Date, logs: [DailyCareLog])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: filteredLogs) { log in
            calendar.startOfDay(for: log.timestamp)
        }
        return grouped
            .map { (day: $0.key, logs: $0.value.sorted { $0.timestamp > $1.timestamp }) }
            .sorted { $0.day > $1.day }
    }

    var body: some View {
        List {
            if let toastText {
                Section {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text(toastText)
                            .font(.subheadline.weight(.medium))
                        Spacer()
                    }
                    .padding(.vertical, 2)
                }
                .pawPulseFrostedListRow()
            }

            Section {
                VStack(alignment: .leading, spacing: 12) {
                    quickAddRow
                    filterChipRow
                }
                .listRowInsets(EdgeInsets(top: 10, leading: 0, bottom: 10, trailing: 0))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }

            if filteredLogs.isEmpty {
                Section {
                    EmptyStateCard(
                        icon: selectedFilter?.icon ?? "list.clipboard.fill",
                        title: selectedFilter == nil ? "No Daily Logs" : "No \(selectedFilter?.rawValue ?? "") Logs",
                        message: selectedFilter == nil
                            ? "Use quick-log buttons above or add detailed notes for \(dog.name)'s meals, water, walks, and potty breaks."
                            : "No \(selectedFilter?.rawValue.lowercased() ?? "") entries recorded yet.",
                        actionTitle: "Add Detailed Log"
                    ) {
                        addLogType = selectedFilter ?? .meal
                        showingAddLog = true
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 16, trailing: 16))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                }
            } else {
                ForEach(groupedDays, id: \.day) { group in
                    Section {
                        ForEach(group.logs) { log in
                            DailyLogRow(log: log)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        deleteLog(log)
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                                .listRowSeparator(.hidden)
                                .listRowBackground(Color.clear)
                        }
                    } header: {
                        HStack {
                            Text(dayHeaderTitle(for: group.day))
                                .font(.headline)
                                .foregroundStyle(.primary)
                                .textCase(nil)
                            Spacer()
                            Text("\(group.logs.count)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 2, trailing: 16))
                    }
                }
            }
        }
        .listStyle(.plain)
        .pawPulseScreenBackground()
        .sensoryFeedback(.success, trigger: hapticTrigger)
        .sheet(isPresented: $showingAddLog) {
            AddDailyLogView(dog: dog, initialType: addLogType)
        }
    }

    private var quickAddRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Quick Log")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    addLogType = selectedFilter ?? .meal
                    showingAddLog = true
                } label: {
                    Label("Detailed", systemImage: "slider.horizontal.3")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(PawPulseTheme.brandTeal)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(DailyCareType.allCases) { type in
                        Button {
                            quickLog(type)
                        } label: {
                            VStack(spacing: 6) {
                                ZStack {
                                    Circle()
                                        .fill(type.tint.opacity(0.14))
                                        .frame(width: 42, height: 42)
                                    Image(systemName: type.icon)
                                        .font(.system(size: 17, weight: .semibold))
                                        .foregroundStyle(type.tint)
                                }
                                Text(shortLabel(for: type))
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                            }
                            .frame(width: 68)
                            .padding(.vertical, 10)
                            .background(
                                PawPulseTheme.cardMaterial,
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                            .shadow(color: .black.opacity(0.03), radius: 4, y: 1)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Quick log \(type.rawValue)")
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private var filterChipRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                DailyFilterChip(
                    title: "All",
                    icon: "square.grid.2x2",
                    isSelected: selectedFilter == nil,
                    tint: PawPulseTheme.brandTeal
                ) {
                    selectedFilter = nil
                }

                ForEach(DailyCareType.allCases) { type in
                    DailyFilterChip(
                        title: type.rawValue,
                        icon: type.icon,
                        isSelected: selectedFilter == type,
                        tint: type.tint
                    ) {
                        selectedFilter = selectedFilter == type ? nil : type
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func shortLabel(for type: DailyCareType) -> String {
        switch type {
        case .mood: return "Mood"
        default: return type.rawValue
        }
    }

    private func dayHeaderTitle(for date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "Today"
        } else if calendar.isDateInYesterday(date) {
            return "Yesterday"
        } else {
            return date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().year())
        }
    }

    private func quickLog(_ type: DailyCareType) {
        let caregiver = appState.caregiverName.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedCaregiver = caregiver.isEmpty ? "Me" : caregiver

        let detail: String
        let duration: Int?
        let stool: StoolQuality?
        let rating: Int?

        switch type {
        case .meal:
            detail = "Regular meal"
            duration = nil
            stool = nil
            rating = nil
        case .water:
            detail = "Fresh water refill"
            duration = nil
            stool = nil
            rating = nil
        case .potty:
            detail = ""
            duration = nil
            stool = .normal
            rating = nil
        case .walk:
            detail = ""
            duration = 20
            stool = nil
            rating = nil
        case .mood:
            detail = ""
            duration = nil
            stool = nil
            rating = 4
        case .grooming:
            detail = "Quick brush / care"
            duration = nil
            stool = nil
            rating = nil
        }

        let log = DailyCareLog(
            type: type,
            timestamp: Date(),
            title: type.rawValue,
            detailValue: detail,
            durationMinutes: duration,
            rating: rating,
            stoolQuality: stool,
            notes: "",
            loggedBy: resolvedCaregiver,
            dog: nil
        )
        modelContext.insert(log)
        log.dog = dog
        try? modelContext.save()

        hapticTrigger += 1
        let message = "Logged \(type.rawValue) • \(resolvedCaregiver)"
        withAnimation(.easeInOut(duration: 0.2)) {
            toastText = message
        }

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.0))
            if toastText == message {
                withAnimation(.easeInOut(duration: 0.2)) {
                    toastText = nil
                }
            }
        }
    }

    private func deleteLog(_ log: DailyCareLog) {
        dog.dailyLogs?.removeAll { $0.id == log.id }
        modelContext.delete(log)
        try? modelContext.save()
    }
}

private struct DailyFilterChip: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.caption.weight(.semibold))
                Text(title)
                    .font(.caption.weight(.semibold))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .background(
                isSelected ? tint : PawPulseTheme.cardBackground,
                in: Capsule()
            )
            .overlay(
                Capsule()
                    .stroke(isSelected ? Color.clear : Color.secondary.opacity(0.2), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct DailyLogRow: View {
    let log: DailyCareLog

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(log.type.tint.opacity(0.14))
                    .frame(width: 40, height: 40)
                Image(systemName: log.type.icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(log.type.tint)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(log.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Spacer()
                    Text(log.timestamp.formatted(date: .omitted, time: .shortened))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                if !log.summaryLine.isEmpty {
                    Text(log.summaryLine)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(log.type.tint)
                }

                if !log.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(log.notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text("by \(log.loggedBy)")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .padding(.top, 1)
            }
        }
        .padding(12)
        .background(
            PawPulseTheme.cardMaterial,
            in: RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
        )
        .shadow(color: .black.opacity(0.03), radius: 5, y: 1)
    }
}
