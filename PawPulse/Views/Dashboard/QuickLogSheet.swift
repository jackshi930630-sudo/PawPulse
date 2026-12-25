import SwiftData
import SwiftUI

struct QuickLogSheet: View {
    let dog: Dog
    var initialType: DailyCareType? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState

    @State private var selectedType: DailyCareType
    @State private var detailValue: String = ""
    @State private var mealAmount: String = "1"
    @State private var mealUnit: CareQuantityUnit = .cups
    @State private var appetitePercent: Int = 100
    @State private var waterAmount: String = "8"
    @State private var waterUnit: CareQuantityUnit = .fluidOunces
    @State private var durationMinutes: Int = 20
    @State private var includeDuration: Bool = false
    @State private var stoolQuality: StoolQuality = .normal
    @State private var rating: Int = 4
    @State private var notes: String = ""
    @State private var timestamp: Date = Date()
    @State private var saveTrigger: Int = 0

    init(dog: Dog, initialType: DailyCareType? = nil) {
        self.dog = dog
        self.initialType = initialType
        let resolvedType = initialType ?? .meal
        _selectedType = State(initialValue: resolvedType)
        _includeDuration = State(initialValue: resolvedType == .walk)
    }

    private var caregiverDisplayName: String {
        let trimmed = appState.caregiverName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Me" : trimmed
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    dogBadge

                    typeSelectorSection

                    typeSpecificSection

                    detailsAndTimestampSection

                    caregiverAttributionRow
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .pawPulseScreenBackground()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Quick Log")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveLog()
                    }
                    .fontWeight(.semibold)
                }
            }
            .sensoryFeedback(.success, trigger: saveTrigger)
            .onChange(of: selectedType) { _, newType in
                detailValue = ""
                if newType == .walk {
                    includeDuration = true
                    if durationMinutes <= 0 {
                        durationMinutes = 20
                    }
                } else {
                    includeDuration = false
                }
            }
        }
    }

    // MARK: - Sections

    private var dogBadge: some View {
        HStack(spacing: 10) {
            DogAvatarView(dog: dog, size: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text(dog.name)
                    .font(.subheadline.weight(.semibold))
                Text("Logging \(selectedType.rawValue.lowercased())")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            StatusPill(text: selectedType.rawValue, color: selectedType.tint, icon: selectedType.icon)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                .fill(PawPulseTheme.cardMaterial)
        )
    }

    private var typeSelectorSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Activity")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 4)

            LazyVGrid(columns: [
                GridItem(.flexible(), spacing: 10),
                GridItem(.flexible(), spacing: 10),
                GridItem(.flexible(), spacing: 10)
            ], spacing: 10) {
                ForEach(DailyCareType.allCases) { careType in
                    let isSelected = selectedType == careType
                    Button {
                        withAnimation(.snappy(duration: 0.2)) {
                            selectedType = careType
                        }
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: careType.icon)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(isSelected ? .white : careType.tint)
                            Text(shortLabel(for: careType))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(isSelected ? Color.white : Color.primary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(isSelected ? careType.tint : PawPulseTheme.cardBackground)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(isSelected ? careType.tint : Color.primary.opacity(0.06), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }

    @ViewBuilder
    private var typeSpecificSection: some View {
        HealthCard(
            title: "\(selectedType.rawValue) Details",
            icon: selectedType.icon,
            tint: selectedType.tint
        ) {
            VStack(alignment: .leading, spacing: 14) {
                if !presets(for: selectedType).isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Quick Presets")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)

                        presetChips(presets(for: selectedType), tint: selectedType.tint)
                    }
                }

                if selectedType == .potty {
                    pottyDetailsSection
                }

                if selectedType == .walk {
                    walkDetailsSection
                }

                if selectedType == .mood {
                    moodDetailsSection
                }

                if selectedType == .meal {
                    mealDetailsSection
                }

                if selectedType == .water {
                    waterDetailsSection
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(detailFieldTitle(for: selectedType))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    TextField(detailPlaceholder(for: selectedType), text: $detailValue)
                        .textFieldStyle(.roundedBorder)
                }
            }
        }
    }

    private var pottyDetailsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Stool / Output Quality")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)

            LazyVGrid(columns: [
                GridItem(.adaptive(minimum: 118), spacing: 8)
            ], spacing: 8) {
                ForEach(StoolQuality.allCases) { quality in
                    let isSelected = stoolQuality == quality
                    Button {
                        stoolQuality = quality
                    } label: {
                        Text(quality.rawValue)
                            .font(.caption.weight(isSelected ? .semibold : .medium))
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(isSelected ? selectedType.tint : Color.primary.opacity(0.06))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var walkDetailsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Duration")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(durationMinutes) min")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(selectedType.tint)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach([10, 15, 20, 30, 45, 60], id: \.self) { mins in
                        let isSelected = durationMinutes == mins
                        Button {
                            durationMinutes = mins
                            includeDuration = true
                        } label: {
                            Text("\(mins) min")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(isSelected ? .white : selectedType.tint)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(isSelected ? selectedType.tint : selectedType.tint.opacity(0.12))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Stepper("Custom minutes: \(durationMinutes)", value: $durationMinutes, in: 1...360, step: 5)
                .font(.subheadline)
                .onChange(of: durationMinutes) { _, _ in
                    includeDuration = true
                }
        }
    }

    private var moodDetailsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Energy & Mood")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(moodLabel(for: rating))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(selectedType.tint)
            }

            HStack(spacing: 12) {
                ForEach(1...5, id: \.self) { star in
                    Button {
                        withAnimation(.snappy(duration: 0.18)) {
                            rating = star
                        }
                    } label: {
                        Image(systemName: star <= rating ? "star.fill" : "star")
                            .font(.title2)
                            .foregroundStyle(star <= rating ? Color.yellow : Color.secondary.opacity(0.4))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(star) out of 5 stars")
                }
            }
        }
    }

    private var mealDetailsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Amount Served")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    TextField("Amount", text: $mealAmount)
                        #if canImport(UIKit)
                        .keyboardType(.decimalPad)
                        #endif
                        .textFieldStyle(.roundedBorder)

                    Picker("Meal Unit", selection: $mealUnit) {
                        ForEach(CareQuantityUnit.mealUnits) { unit in
                            Text(unit.rawValue).tag(unit)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 120)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Amount eaten")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(appetitePercent)%")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(selectedType.tint)
                }

                HStack(spacing: 6) {
                    ForEach([0, 25, 50, 75, 100], id: \.self) { pct in
                        let isSelected = appetitePercent == pct
                        Button {
                            appetitePercent = pct
                        } label: {
                            Text("\(pct)%")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(isSelected ? .white : selectedType.tint)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(isSelected ? selectedType.tint : selectedType.tint.opacity(0.12))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Appetite")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(rating)/5")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(selectedType.tint)
                }

                HStack(spacing: 10) {
                    ForEach(1...5, id: \.self) { star in
                        Button {
                            rating = star
                        } label: {
                            Image(systemName: star <= rating ? "star.fill" : "star")
                                .font(.title3)
                                .foregroundStyle(star <= rating ? selectedType.tint : Color.secondary.opacity(0.35))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Appetite \(star) out of 5")
                    }
                }
            }
        }
    }

    private var waterDetailsSection: some View {
        let quickAmounts: [String] = {
            switch waterUnit {
            case .fluidOunces: return ["4", "8", "12", "16", "24"]
            case .milliliters: return ["120", "250", "350", "500"]
            case .cups: return ["0.5", "1", "1.5", "2"]
            case .grams: return ["120", "250", "350", "500"]
            }
        }()

        return VStack(alignment: .leading, spacing: 10) {
            Text("Amount")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                TextField("Amount", text: $waterAmount)
                    #if canImport(UIKit)
                    .keyboardType(.decimalPad)
                    #endif
                    .textFieldStyle(.roundedBorder)

                Picker("Water Unit", selection: $waterUnit) {
                    ForEach(CareQuantityUnit.waterUnits) { unit in
                        Text(unit.rawValue).tag(unit)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 170)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(quickAmounts, id: \.self) { amount in
                        let isSelected = waterAmount == amount
                        Button {
                            waterAmount = amount
                        } label: {
                            Text("\(amount) \(waterUnit.rawValue)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(isSelected ? .white : selectedType.tint)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(isSelected ? selectedType.tint : selectedType.tint.opacity(0.12))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var detailsAndTimestampSection: some View {
        HealthCard(title: "Time & Notes", icon: "clock", tint: PawPulseTheme.brandTeal) {
            VStack(alignment: .leading, spacing: 12) {
                DatePicker(
                    "Logged Time",
                    selection: $timestamp,
                    in: ...Date(),
                    displayedComponents: [.date, .hourAndMinute]
                )
                .font(.subheadline)

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    Text("Optional Notes")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    TextField("Add any extra context...", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                        .textFieldStyle(.roundedBorder)
                }
            }
        }
    }

    private var caregiverAttributionRow: some View {
        HStack(spacing: 6) {
            Image(systemName: "person.circle.fill")
                .foregroundStyle(PawPulseTheme.brandTeal)
            Text("Logged by \(caregiverDisplayName)")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.horizontal, 6)
    }

    // MARK: - Helpers

    private func presetChips(_ items: [String], tint: Color) -> some View {
        LazyVGrid(columns: [
            GridItem(.adaptive(minimum: 112), spacing: 8)
        ], spacing: 8) {
            ForEach(items, id: \.self) { preset in
                let isSelected = detailValue == preset
                Button {
                    detailValue = preset
                } label: {
                    Text(preset)
                        .font(.caption.weight(isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? .white : tint)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(
                            Capsule(style: .continuous)
                                .fill(isSelected ? tint : tint.opacity(0.12))
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func shortLabel(for type: DailyCareType) -> String {
        switch type {
        case .mood: return "Mood"
        default: return type.rawValue
        }
    }

    private func presets(for type: DailyCareType) -> [String] {
        switch type {
        case .meal:
            return ["1 cup kibble", "½ cup wet food", "Breakfast", "Dinner", "Treat"]
        case .water:
            return ["Refilled bowl", "Drank well", "1 cup water", "½ bowl", "Low intake"]
        case .potty:
            return ["Morning break", "Outdoor potty", "Backyard", "Accident indoors"]
        case .walk:
            return ["Neighborhood walk", "Park play", "Quick sniff", "Training walk", "Long hike"]
        case .mood:
            return ["Playful", "Calm", "Sleepy", "Anxious", "Extra energetic"]
        case .grooming:
            return ["Brushed coat", "Bath", "Nail trim", "Teeth brushed", "Ear clean"]
        }
    }

    private func detailFieldTitle(for type: DailyCareType) -> String {
        switch type {
        case .meal: return "Food / Amount"
        case .water: return "Water Intake"
        case .potty: return "Location / Summary"
        case .walk: return "Route / Activity"
        case .mood: return "Mood Summary"
        case .grooming: return "Grooming Activity"
        }
    }

    private func detailPlaceholder(for type: DailyCareType) -> String {
        switch type {
        case .meal: return "e.g. 1 cup salmon kibble"
        case .water: return "e.g. Fresh bowl, drank half"
        case .potty: return "e.g. Normal outdoor break"
        case .walk: return "e.g. Park loop, great energy"
        case .mood: return "e.g. Happy and playful after walk"
        case .grooming: return "e.g. Brushed coat for 10 min"
        }
    }

    private func moodLabel(for value: Int) -> String {
        switch value {
        case 1: return "Very Low (1/5)"
        case 2: return "Subdued (2/5)"
        case 3: return "Normal (3/5)"
        case 4: return "Happy (4/5)"
        case 5: return "Energetic (5/5)"
        default: return "\(value)/5"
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
        let trimmedDetail = detailValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        var finalDetail = trimmedDetail
        var finalQuantityValue: Double? = nil
        var finalQuantityUnit: CareQuantityUnit? = nil
        var finalAppetitePercent: Int? = nil

        if selectedType == .meal {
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
            if !parts.isEmpty {
                finalDetail = parts.joined(separator: " • ")
            }
        } else if selectedType == .water {
            finalQuantityValue = parsePositiveAmount(waterAmount)
            finalQuantityUnit = finalQuantityValue != nil ? waterUnit : nil
            let amountText = waterAmount.trimmingCharacters(in: .whitespacesAndNewlines)
            if finalQuantityValue != nil, !amountText.isEmpty {
                let structured = "\(amountText) \(waterUnit.rawValue)"
                finalDetail = trimmedDetail.isEmpty ? structured : "\(structured) • \(trimmedDetail)"
            }
        }

        let log = DailyCareLog(
            type: selectedType,
            timestamp: timestamp,
            title: selectedType.rawValue,
            detailValue: finalDetail,
            durationMinutes: (selectedType == .walk && includeDuration) ? durationMinutes : nil,
            rating: (selectedType == .mood || selectedType == .meal) ? rating : nil,
            stoolQuality: selectedType == .potty ? stoolQuality : nil,
            quantityValue: finalQuantityValue,
            quantityUnit: finalQuantityUnit,
            appetitePercent: finalAppetitePercent,
            notes: trimmedNotes,
            loggedBy: caregiverDisplayName
        )

        modelContext.insert(log)
        log.dog = dog
        dog.updatedAt = Date()
        try? modelContext.save()
        saveTrigger += 1
        dismiss()
    }
}
