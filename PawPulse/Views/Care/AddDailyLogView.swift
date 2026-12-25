import SwiftData
import SwiftUI

struct AddDailyLogView: View {
    let dog: Dog
    var initialType: DailyCareType = .meal

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState

    @State private var careType: DailyCareType
    @State private var timestamp = Date()
    @State private var title = ""
    @State private var detailValue = ""
    @State private var mealAmount = "1"
    @State private var mealUnit: CareQuantityUnit = .cups
    @State private var appetitePercent: Int = 100
    @State private var waterAmount = "8"
    @State private var waterUnit: CareQuantityUnit = .fluidOunces
    @State private var walkMinutes = 30
    @State private var stoolQuality: StoolQuality = .normal
    @State private var rating = 4
    @State private var includeMealRating = true
    @State private var notes = ""

    private let mealPresetsCups = ["0.5", "1", "1.5", "2"]
    private let mealPresetsGrams = ["50", "100", "150", "200", "300"]
    private let appetitePercentOptions = [0, 25, 50, 75, 100]
    private let waterPresetsOz = ["4", "8", "12", "16", "24"]
    private let waterPresetsMl = ["120", "250", "350", "500"]
    private let waterPresetsCups = ["0.5", "1", "1.5", "2"]
    private let walkPresets = [15, 20, 30, 45, 60]
    private let moodTags = ["Playful", "Calm", "Alert", "Sleepy", "Anxious"]
    private let groomingTags = ["Brush", "Bath", "Nail Trim", "Ear Clean", "Teeth Brush"]

    init(dog: Dog, initialType: DailyCareType = .meal) {
        self.dog = dog
        self.initialType = initialType
        _careType = State(initialValue: initialType)
    }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section("Activity Type") {
                        Picker("Type", selection: $careType) {
                            ForEach(DailyCareType.allCases) { type in
                                Label(type.rawValue, systemImage: type.icon)
                                    .tag(type)
                            }
                        }

                        TextField(titlePlaceholder, text: $title)
                        DatePicker("Date & Time", selection: $timestamp)
                    }

                    dynamicFieldsSection

                    Section("Notes") {
                        TextField("Add optional observations or details", text: $notes, axis: .vertical)
                            .lineLimit(2...5)
                    }

                    Section {
                        LabeledContent("Logged By", value: resolvedCaregiver)
                    }
                }
                .pawPulseFrostedListRow()
            }
            .pawPulseScreenBackground()
            .navigationTitle("Log Daily Care")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        saveLog()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }

    private var resolvedCaregiver: String {
        let trimmed = appState.caregiverName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Me" : trimmed
    }

    private var titlePlaceholder: String {
        switch careType {
        case .meal: return "Title (e.g., Morning Breakfast)"
        case .water: return "Title (e.g., Fresh Water Bowl)"
        case .potty: return "Title (e.g., Backyard Potty)"
        case .walk: return "Title (e.g., Park Walk)"
        case .mood: return "Title (e.g., Afternoon Check-In)"
        case .grooming: return "Title (e.g., Evening Brush)"
        }
    }

    @ViewBuilder
    private var dynamicFieldsSection: some View {
        switch careType {
        case .meal:
            mealSection
        case .water:
            waterSection
        case .potty:
            pottySection
        case .walk:
            walkSection
        case .mood:
            moodSection
        case .grooming:
            groomingSection
        }
    }

    private var mealSection: some View {
        Section("Meal Details") {
            HStack {
                TextField("Amount", text: $mealAmount)
                    #if canImport(UIKit)
                    .keyboardType(.decimalPad)
                    #endif
                Picker("Unit", selection: $mealUnit) {
                    ForEach(CareQuantityUnit.mealUnits) { unit in
                        Text(unit.rawValue).tag(unit)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 120)
            }

            let amountPresets = mealUnit == .cups ? mealPresetsCups : mealPresetsGrams
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(amountPresets, id: \.self) { preset in
                        QuickSelectChip(
                            title: "\(preset) \(mealUnit.rawValue)",
                            isSelected: mealAmount == preset,
                            tint: DailyCareType.meal.tint
                        ) {
                            mealAmount = preset
                        }
                    }
                }
                .padding(.vertical, 2)
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Amount eaten")
                        .font(.subheadline)
                    Spacer()
                    Text("\(appetitePercent)%")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(DailyCareType.meal.tint)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(appetitePercentOptions, id: \.self) { pct in
                            QuickSelectChip(
                                title: "\(pct)%",
                                isSelected: appetitePercent == pct,
                                tint: DailyCareType.meal.tint
                            ) {
                                appetitePercent = pct
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
            }

            TextField("Food description (e.g., salmon kibble)", text: $detailValue)

            Toggle("Rate Appetite", isOn: $includeMealRating)
            if includeMealRating {
                RatingSelectorRow(
                    title: "Appetite",
                    rating: $rating,
                    tint: DailyCareType.meal.tint,
                    descriptor: appetiteLabel(for: rating)
                )
            }
        }
    }

    private var waterSection: some View {
        Section("Water Intake") {
            HStack {
                TextField("Amount", text: $waterAmount)
                    #if canImport(UIKit)
                    .keyboardType(.decimalPad)
                    #endif
                Picker("Unit", selection: $waterUnit) {
                    ForEach(CareQuantityUnit.waterUnits) { unit in
                        Text(unit.rawValue).tag(unit)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 170)
            }

            let presets: [String] = {
                switch waterUnit {
                case .fluidOunces: return waterPresetsOz
                case .milliliters: return waterPresetsMl
                case .cups: return waterPresetsCups
                case .grams: return waterPresetsMl
                }
            }()
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(presets, id: \.self) { amount in
                        QuickSelectChip(
                            title: "\(amount) \(waterUnit.rawValue)",
                            isSelected: waterAmount == amount,
                            tint: DailyCareType.water.tint
                        ) {
                            waterAmount = amount
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var pottySection: some View {
        Section("Potty Details") {
            Picker("Stool / Output Quality", selection: $stoolQuality) {
                ForEach(StoolQuality.allCases) { quality in
                    Text(quality.rawValue).tag(quality)
                }
            }
            TextField("Extra detail (optional)", text: $detailValue)
        }
    }

    private var walkSection: some View {
        Section("Walk Details") {
            Stepper(value: $walkMinutes, in: 5...240, step: 5) {
                HStack {
                    Text("Duration")
                    Spacer()
                    Text("\(walkMinutes) min")
                        .fontWeight(.semibold)
                        .foregroundStyle(DailyCareType.walk.tint)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(walkPresets, id: \.self) { mins in
                        QuickSelectChip(
                            title: "\(mins)m",
                            isSelected: walkMinutes == mins,
                            tint: DailyCareType.walk.tint
                        ) {
                            walkMinutes = mins
                        }
                    }
                }
                .padding(.vertical, 2)
            }

            TextField("Route or distance (optional)", text: $detailValue)
        }
    }

    private var moodSection: some View {
        Section("Mood & Energy") {
            RatingSelectorRow(
                title: "Energy Level",
                rating: $rating,
                tint: DailyCareType.mood.tint,
                descriptor: energyLabel(for: rating)
            )

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(moodTags, id: \.self) { tag in
                        QuickSelectChip(
                            title: tag,
                            isSelected: detailValue == tag,
                            tint: DailyCareType.mood.tint
                        ) {
                            detailValue = tag
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var groomingSection: some View {
        Section("Grooming Activity") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(groomingTags, id: \.self) { tag in
                        QuickSelectChip(
                            title: tag,
                            isSelected: detailValue == tag,
                            tint: DailyCareType.grooming.tint
                        ) {
                            detailValue = tag
                            if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                title = tag
                            }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
            TextField("Details (e.g., Front paws & ears)", text: $detailValue)
        }
    }

    private func appetiteLabel(for value: Int) -> String {
        switch value {
        case 1: return "Refused"
        case 2: return "Poor"
        case 3: return "Fair"
        case 4: return "Good"
        default: return "Eager"
        }
    }

    private func energyLabel(for value: Int) -> String {
        switch value {
        case 1: return "Lethargic"
        case 2: return "Low"
        case 3: return "Calm"
        case 4: return "Active"
        default: return "Energetic"
        }
    }

    private func parsePositiveAmount(_ text: String) -> Double? {
        let normalized = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard !normalized.isEmpty, let value = Double(normalized), value.isFinite, value > 0 else {
            return nil
        }
        return value
    }

    private func saveLog() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDetail = detailValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        let finalDetail: String
        var finalDuration: Int? = nil
        var finalRating: Int? = nil
        var finalStool: StoolQuality? = nil
        var finalQuantityValue: Double? = nil
        var finalQuantityUnit: CareQuantityUnit? = nil
        var finalAppetitePercent: Int? = nil

        switch careType {
        case .meal:
            finalQuantityValue = parsePositiveAmount(mealAmount)
            finalQuantityUnit = finalQuantityValue != nil ? mealUnit : nil
            finalAppetitePercent = appetitePercent
            var parts: [String] = []
            let amountText = mealAmount.trimmingCharacters(in: .whitespacesAndNewlines)
            if finalQuantityValue != nil, !amountText.isEmpty {
                parts.append("\(amountText) \(mealUnit.rawValue)")
            }
            if !trimmedDetail.isEmpty {
                parts.append(trimmedDetail)
            }
            if appetitePercent < 100 {
                parts.append("\(appetitePercent)% eaten")
            }
            finalDetail = parts.joined(separator: " • ")
            finalRating = includeMealRating ? rating : nil
        case .water:
            let amountText = waterAmount.trimmingCharacters(in: .whitespacesAndNewlines)
            finalQuantityValue = parsePositiveAmount(waterAmount)
            finalQuantityUnit = finalQuantityValue != nil ? waterUnit : nil
            finalDetail = amountText.isEmpty ? "" : "\(amountText) \(waterUnit.rawValue)"
        case .potty:
            finalDetail = trimmedDetail
            finalStool = stoolQuality
        case .walk:
            finalDetail = trimmedDetail
            finalDuration = walkMinutes
        case .mood:
            finalDetail = trimmedDetail
            finalRating = rating
        case .grooming:
            finalDetail = trimmedDetail
        }

        let log = DailyCareLog(
            type: careType,
            timestamp: timestamp,
            title: trimmedTitle.isEmpty ? careType.rawValue : trimmedTitle,
            detailValue: finalDetail,
            durationMinutes: finalDuration,
            rating: finalRating,
            stoolQuality: finalStool,
            quantityValue: finalQuantityValue,
            quantityUnit: finalQuantityUnit,
            appetitePercent: finalAppetitePercent,
            notes: trimmedNotes,
            loggedBy: resolvedCaregiver,
            dog: nil
        )
        modelContext.insert(log)
        log.dog = dog
        try? modelContext.save()
        dismiss()
    }
}

private struct QuickSelectChip: View {
    let title: String
    let isSelected: Bool
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .background(
                    isSelected ? tint : Color.secondary.opacity(0.12),
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
    }
}

private struct RatingSelectorRow: View {
    let title: String
    @Binding var rating: Int
    let tint: Color
    let descriptor: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.subheadline)
                Spacer()
                Text("\(rating)/5 • \(descriptor)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(tint)
            }

            HStack(spacing: 10) {
                ForEach(1...5, id: \.self) { value in
                    Button {
                        rating = value
                    } label: {
                        Text("\(value)")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .foregroundStyle(rating == value ? Color.white : Color.primary)
                            .background(
                                rating == value ? tint : Color.secondary.opacity(0.12),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.vertical, 2)
    }
}
