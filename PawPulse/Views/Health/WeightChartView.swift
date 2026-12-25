import Charts
import SwiftData
import SwiftUI

struct WeightChartView: View {
    let dog: Dog

    private enum Timeframe: String, CaseIterable, Identifiable {
        case threeMonths = "3M"
        case sixMonths = "6M"
        case oneYear = "1Y"
        case all = "All"

        var id: String { rawValue }
    }

    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState

    @State private var timeframe: Timeframe = .sixMonths
    @State private var showingAddWeight = false

    private var unit: WeightUnit {
        appState.weightUnit
    }

    private var allEntriesAscending: [WeightEntry] {
        dog.sortedWeightEntries
    }

    private var filteredEntries: [WeightEntry] {
        let calendar = Calendar.current
        let cutoff: Date?
        switch timeframe {
        case .threeMonths:
            cutoff = calendar.date(byAdding: .month, value: -3, to: Date())
        case .sixMonths:
            cutoff = calendar.date(byAdding: .month, value: -6, to: Date())
        case .oneYear:
            cutoff = calendar.date(byAdding: .year, value: -1, to: Date())
        case .all:
            cutoff = nil
        }

        guard let cutoff else { return allEntriesAscending }
        return allEntriesAscending.filter { $0.date >= cutoff }
    }

    private var entriesNewestFirst: [WeightEntry] {
        Array(allEntriesAscending.reversed())
    }

    private var targetRangeKg: (min: Double, max: Double)? {
        guard let rawMin = dog.targetMinWeightKg, let rawMax = dog.targetMaxWeightKg else {
            return nil
        }
        return (min: min(rawMin, rawMax), max: max(rawMin, rawMax))
    }

    private var targetRangeConverted: (min: Double, max: Double)? {
        guard let range = targetRangeKg else { return nil }
        return (min: unit.convertFromKg(range.min), max: unit.convertFromKg(range.max))
    }

    private var periodDeltaFormatted: String? {
        guard filteredEntries.count >= 2,
              let first = filteredEntries.first,
              let last = filteredEntries.last else {
            return nil
        }
        let delta = unit.convertFromKg(last.weightKg - first.weightKg)
        if abs(delta) < 0.05 {
            return String(format: "0.0 %@", unit.rawValue)
        }
        return String(format: "%+.1f %@", delta, unit.rawValue)
    }

    private var chartYDomain: ClosedRange<Double> {
        var values = filteredEntries.map { unit.convertFromKg($0.weightKg) }.filter(\.isFinite)
        if let target = targetRangeConverted {
            if target.min.isFinite { values.append(target.min) }
            if target.max.isFinite { values.append(target.max) }
        }

        guard let minVal = values.min(), let maxVal = values.max() else {
            return 0...10
        }

        let span = max(maxVal - minVal, 1.0)
        let padding = span * 0.18
        let lower = max(0, minVal - padding)
        let upper = max(lower + 0.1, maxVal + padding)
        return lower...upper
    }

    private var previousWeightMap: [UUID: Double] {
        var map: [UUID: Double] = [:]
        for idx in 1..<allEntriesAscending.count {
            map[allEntriesAscending[idx].id] = allEntriesAscending[idx - 1].weightKg
        }
        return map
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: 14) {
                    summaryHeader

                    Picker("Timeframe", selection: $timeframe) {
                        ForEach(Timeframe.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)

                    chartCard
                }
                .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }

            if allEntriesAscending.isEmpty {
                Section {
                    EmptyStateCard(
                        icon: "scalemass.fill",
                        title: "No Weight Entries",
                        message: "Log \(dog.name)'s weight to track growth, healthy range, and long-term trends.",
                        actionTitle: "Log Weight"
                    ) {
                        showingAddWeight = true
                    }
                    .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 16, trailing: 16))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                }
            } else {
                Section {
                    ForEach(entriesNewestFirst) { entry in
                        WeightEntryRow(
                            entry: entry,
                            previousWeightKg: previousWeightMap[entry.id],
                            unit: unit
                        )
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                deleteEntry(entry)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                        .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                    }
                } header: {
                    HStack {
                        Text("History")
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .textCase(nil)
                        Spacer()
                        Text("\(entriesNewestFirst.count) entries")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 2, trailing: 16))
                }
            }
        }
        .listStyle(.plain)
        .pawPulseScreenBackground()
        .navigationTitle("Weight Trends")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingAddWeight = true
                } label: {
                    Label("Log Weight", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showingAddWeight) {
            AddWeightEntrySheet(dog: dog, targetRangeKg: targetRangeKg)
        }
    }

    private var summaryHeader: some View {
        HStack(spacing: 10) {
            WeightStatCard(
                title: "Current",
                value: dog.latestWeightEntry.map { unit.formatted($0.weightKg) } ?? "—",
                subtitle: dog.latestWeightEntry?.date.formatted(date: .abbreviated, time: .omitted) ?? "Not logged",
                tint: PawPulseTheme.brandTeal
            )

            WeightStatCard(
                title: "\(timeframe.rawValue) Change",
                value: periodDeltaFormatted ?? "—",
                subtitle: filteredEntries.count >= 2 ? "\(filteredEntries.count) entries" : "Need 2+ logs",
                tint: .indigo
            )
        }
    }

    private var chartCard: some View {
        HealthCard(
            title: "\(dog.name)'s Weight",
            icon: "chart.xyaxis.line",
            tint: PawPulseTheme.brandTeal,
            trailingText: targetRangeLabel
        ) {
            VStack(alignment: .leading, spacing: 10) {
                if let latest = dog.latestWeightEntry {
                    targetStatusBadge(latestKg: latest.weightKg)
                }

                if filteredEntries.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "chart.line.uptrend.xyaxis")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        Text(allEntriesAscending.isEmpty ? "Add a weight entry to see the chart." : "No weight entries in this timeframe.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 190)
                } else {
                    weightChart
                        .frame(height: 220)
                }
            }
        }
    }

    private var chartDateFormat: Date.FormatStyle {
        if timeframe == .oneYear || timeframe == .all {
            return .dateTime.month(.abbreviated).year(.twoDigits)
        }
        return .dateTime.month(.abbreviated).day()
    }

    private var weightChart: some View {
        let domain = chartYDomain
        let lineColor = PawPulseTheme.brandTeal
        let latestId = filteredEntries.last?.id
        let dateFormat = chartDateFormat

        return Chart {
            if let target = targetRangeConverted {
                RectangleMark(
                    yStart: .value("Target Min", target.min),
                    yEnd: .value("Target Max", target.max)
                )
                .foregroundStyle(Color.green.opacity(0.12))

                RuleMark(y: .value("Target Min", target.min))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .foregroundStyle(Color.green.opacity(0.55))

                RuleMark(y: .value("Target Max", target.max))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .foregroundStyle(Color.green.opacity(0.55))
            }

            ForEach(filteredEntries) { entry in
                AreaMark(
                    x: .value("Date", entry.date),
                    yStart: .value("Baseline", domain.lowerBound),
                    yEnd: .value("Weight", unit.convertFromKg(entry.weightKg))
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(
                    LinearGradient(
                        colors: [lineColor.opacity(0.28), lineColor.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                LineMark(
                    x: .value("Date", entry.date),
                    y: .value("Weight", unit.convertFromKg(entry.weightKg))
                )
                .interpolationMethod(.catmullRom)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                .foregroundStyle(lineColor)

                PointMark(
                    x: .value("Date", entry.date),
                    y: .value("Weight", unit.convertFromKg(entry.weightKg))
                )
                .symbolSize(entry.id == latestId ? 64 : 36)
                .foregroundStyle(lineColor)
            }
        }
        .chartYScale(domain: domain)
        .chartYAxis {
            AxisMarks(position: .leading) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let numeric = value.as(Double.self) {
                        Text(String(format: "%.0f", numeric))
                            .font(.caption2)
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                AxisValueLabel(format: dateFormat)
            }
        }
    }

    private var targetRangeLabel: String? {
        guard let target = targetRangeConverted else { return nil }
        return String(format: "Target %.1f–%.1f %@", target.min, target.max, unit.rawValue)
    }

    @ViewBuilder
    private func targetStatusBadge(latestKg: Double) -> some View {
        if let range = targetRangeKg {
            if latestKg < range.min {
                StatusPill(text: "Below Target Range", color: .orange, icon: "arrow.down.circle.fill")
            } else if latestKg > range.max {
                StatusPill(text: "Above Target Range", color: .orange, icon: "arrow.up.circle.fill")
            } else {
                StatusPill(text: "Within Target Range", color: .green, icon: "checkmark.circle.fill")
            }
        } else {
            StatusPill(text: "Target Range Not Set", color: .secondary, icon: "target")
        }
    }

    private func deleteEntry(_ entry: WeightEntry) {
        dog.weightEntries?.removeAll { $0.id == entry.id }
        modelContext.delete(entry)
        try? modelContext.save()
    }
}

private struct WeightStatCard: View {
    let title: String
    let value: String
    let subtitle: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.bold().monospacedDigit())
                .foregroundStyle(tint)
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            PawPulseTheme.cardMaterial,
            in: RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
        )
        .shadow(color: .black.opacity(0.03), radius: 5, y: 1)
    }
}

private struct WeightEntryRow: View {
    let entry: WeightEntry
    let previousWeightKg: Double?
    let unit: WeightUnit

    private var deltaString: String? {
        guard let previousWeightKg else { return nil }
        let delta = unit.convertFromKg(entry.weightKg - previousWeightKg)
        if abs(delta) < 0.05 {
            return String(format: "0.0 %@", unit.rawValue)
        }
        return String(format: "%+.1f %@", delta, unit.rawValue)
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.subheadline.weight(.semibold))
                if !entry.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(entry.notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text("by \(entry.loggedBy)")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 3) {
                Text(unit.formatted(entry.weightKg))
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(.primary)
                if let deltaString {
                    Text(deltaString)
                        .font(.caption.weight(.medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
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

private struct AddWeightEntrySheet: View {
    let dog: Dog
    let targetRangeKg: (min: Double, max: Double)?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState

    @State private var weightText = ""
    @State private var date = Date()
    @State private var notes = ""

    private var parsedWeight: Double? {
        let normalized = weightText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value.isFinite, value > 0 else { return nil }
        return value
    }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section {
                        HStack {
                            TextField("Weight", text: $weightText)
                                #if canImport(UIKit)
                                .keyboardType(.decimalPad)
                                #endif
                                .font(.title3.weight(.semibold))
                            Text(appState.weightUnit.rawValue)
                                .font(.headline)
                                .foregroundStyle(.secondary)
                        }
                        DatePicker("Date", selection: $date, displayedComponents: .date)
                    } header: {
                        Text("Weight Measurement")
                    } footer: {
                        if let target = targetRangeKg {
                            let minText = String(format: "%.1f", appState.weightUnit.convertFromKg(target.min))
                            let maxText = String(format: "%.1f", appState.weightUnit.convertFromKg(target.max))
                            Text("Target range for \(dog.name): \(minText)–\(maxText) \(appState.weightUnit.rawValue)")
                        }
                    }

                    Section("Notes") {
                        TextField("Optional context (e.g., vet scale, post-diet check)", text: $notes, axis: .vertical)
                            .lineLimit(2...4)
                    }
                }
                .pawPulseFrostedListRow()
            }
            .pawPulseScreenBackground()
            .navigationTitle("Log Weight")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        saveWeight()
                    }
                    .fontWeight(.semibold)
                    .disabled(parsedWeight == nil)
                }
            }
        }
    }

    private func saveWeight() {
        guard let displayValue = parsedWeight else { return }
        let weightKg = appState.weightUnit.convertToKg(displayValue)
        let caregiver = appState.caregiverName.trimmingCharacters(in: .whitespacesAndNewlines)

        let entry = WeightEntry(
            date: date,
            weightKg: weightKg,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            loggedBy: caregiver.isEmpty ? "Me" : caregiver,
            dog: nil
        )
        modelContext.insert(entry)
        entry.dog = dog
        try? modelContext.save()
        dismiss()
    }
}
