import Foundation

/// Fixed-order feature indices for `featureSchemaVersion = 1`.
enum WellnessFeatureIndex: Int, CaseIterable {
    case appetiteDrop = 0
    case mealCountDrop = 1
    case waterChange = 2
    case energyDrop = 3
    case walkDrop = 4
    case pottyChange = 5
    case stoolAbnormalRise = 6
    case symptomBurden48h = 7
    case missedDoses48h = 8

    var title: String {
        switch self {
        case .appetiteDrop: return "Appetite lower"
        case .mealCountDrop: return "Fewer meals"
        case .waterChange: return "Water intake shift"
        case .energyDrop: return "Energy lower"
        case .walkDrop: return "Shorter walks"
        case .pottyChange: return "Potty frequency shift"
        case .stoolAbnormalRise: return "Abnormal stool"
        case .symptomBurden48h: return "Recent symptoms"
        case .missedDoses48h: return "Missed medications"
        }
    }

    var icon: String {
        switch self {
        case .appetiteDrop: return "fork.knife"
        case .mealCountDrop: return "tray.full"
        case .waterChange: return "drop.fill"
        case .energyDrop: return "bolt.slash.fill"
        case .walkDrop: return "figure.walk"
        case .pottyChange: return "leaf.circle.fill"
        case .stoolAbnormalRise: return "exclamationmark.circle.fill"
        case .symptomBurden48h: return "waveform.path.ecg"
        case .missedDoses48h: return "pills.fill"
        }
    }
}

/// Aggregated daily care signals for a single dog and calendar day.
/// Optional fields are `nil` when not logged — missing data is NEVER treated as zero.
struct DailyWellnessSnapshot: Equatable {
    let date: Date
    let mealCount: Int?
    let meanAppetitePercent: Double?
    let foodGrams: Double?
    let waterMl: Double?
    let waterLogCount: Int?
    let walkMinutes: Double?
    let walkCount: Int?
    let meanEnergy: Double?
    let pottyCount: Int?
    /// Fraction of non-urine-only stool logs rated `.loose` or `.hard`.
    let abnormalStoolFraction: Double?
    /// Event-based sum of `SymptomEntry.severity.numericValue` on this day (`0` when no symptoms logged).
    let symptomBurden: Double
    /// Active once/twice daily expected doses minus logged doses (floored at 0); `nil` if no qualifying meds.
    let missedMedDoses: Int?
    /// Fraction (0...1) of core categories (meal, water, walk, mood, potty) with at least one log this day.
    let loggingCoverage: Double
}

struct RobustMetricStats: Equatable {
    let median: Double
    let mad: Double
    let scale: Double
    let sampleCount: Int
}

/// Comparison of a single metric's recent 48h value against the dog's personal 28-day baseline.
struct WellnessMetricComparison: Identifiable, Hashable {
    let id: String
    let label: String
    let unit: String
    let baselineMedian: Double?
    let recent48h: Double?
    let robustZ: Double?
    let baselineDays: Int
    let icon: String
}

/// Output of extracting directional features, confidence, explanations, and baseline table for an assessment day.
struct WellnessFeatureExtraction: Equatable {
    let date: Date
    let snapshot: DailyWellnessSnapshot
    let featureVector: [Double]
    let featureDetails: [String]
    let dataConfidence: Double
    let daysOfHistory: Int
    let baselineAvailableCount: Int
    let comparisons: [WellnessMetricComparison]
    let loggingTips: [String]
}

enum WellnessFeatureExtractor {
    static let baselineWindowDays: Int = 28
    static let minBaselineLoggedDays: Int = 5
    static let maxAbsZScore: Double = 5.0

    // MARK: - Robust Statistics

    /// Computes median, MAD, and scaled MAD (`1.4826 * MAD`) with a floor to avoid divide-by-near-zero.
    /// Returns `nil` when fewer than `minDays` finite samples are available.
    static func robustStats(
        values: [Double],
        minScale: Double,
        minDays: Int = minBaselineLoggedDays
    ) -> RobustMetricStats? {
        let finite = values.filter { $0.isFinite }
        guard finite.count >= minDays, let med = WellnessMath.median(finite) else {
            return nil
        }
        let deviations = finite.map { abs($0 - med) }
        let mad = WellnessMath.median(deviations) ?? 0.0
        let scale = max(mad * 1.4826, minScale)
        return RobustMetricStats(median: med, mad: mad, scale: scale, sampleCount: finite.count)
    }

    static func robustZ(recent: Double?, stats: RobustMetricStats?) -> Double? {
        guard let recent, recent.isFinite, let stats, stats.scale > 0 else { return nil }
        let raw = (recent - stats.median) / stats.scale
        return WellnessMath.clamp(raw, min: -maxAbsZScore, max: maxAbsZScore)
    }

    // MARK: - Daily Snapshot

    static func dailySnapshot(
        dog: Dog,
        on date: Date,
        calendar: Calendar = .current
    ) -> DailyWellnessSnapshot {
        let dayStart = calendar.startOfDay(for: date)
        let dayLogs = (dog.dailyLogs ?? []).filter { calendar.isDate($0.timestamp, inSameDayAs: dayStart) }

        let mealLogs = dayLogs.filter { $0.type == .meal }
        let waterLogs = dayLogs.filter { $0.type == .water }
        let walkLogs = dayLogs.filter { $0.type == .walk }
        let moodLogs = dayLogs.filter { $0.type == .mood }
        let pottyLogs = dayLogs.filter { $0.type == .potty }

        // Appetite: structured appetitePercent first, fallback meal rating 1...5 -> 20...100.
        let appetiteValues: [Double] = mealLogs.compactMap { log in
            if let pct = log.appetitePercent {
                return Double(min(100, max(0, pct)))
            }
            if let r = log.rating {
                return Double(min(5, max(1, r)) * 20)
            }
            return nil
        }
        let meanAppetite = appetiteValues.isEmpty ? nil : appetiteValues.reduce(0.0, +) / Double(appetiteValues.count)

        let foodValues = mealLogs.compactMap { $0.foodGrams }.filter { $0.isFinite && $0 >= 0 }
        let totalFoodGrams = foodValues.isEmpty ? nil : foodValues.reduce(0.0, +)

        let waterValues = waterLogs.compactMap { $0.waterMilliliters }.filter { $0.isFinite && $0 >= 0 }
        let totalWaterMl = waterValues.isEmpty ? nil : waterValues.reduce(0.0, +)

        let walkDurationValues = walkLogs.compactMap { log -> Double? in
            guard let mins = log.durationMinutes, mins >= 0 else { return nil }
            return Double(mins)
        }
        let totalWalkMinutes = walkDurationValues.isEmpty ? nil : walkDurationValues.reduce(0.0, +)

        let energyValues = moodLogs.compactMap { log -> Double? in
            guard let r = log.rating else { return nil }
            return Double(min(5, max(1, r)))
        }
        let meanEnergy = energyValues.isEmpty ? nil : energyValues.reduce(0.0, +) / Double(energyValues.count)

        // Stool quality: exclude urine-only from denominator.
        let stoolLogs = pottyLogs.compactMap { $0.stoolQuality }.filter { $0 != .peeOnly }
        let abnormalStoolFraction: Double?
        if stoolLogs.isEmpty {
            abnormalStoolFraction = nil
        } else {
            let abnormalCount = stoolLogs.filter { $0 == .loose || $0 == .hard }.count
            abnormalStoolFraction = Double(abnormalCount) / Double(stoolLogs.count)
        }

        // Symptoms are event-based.
        let symptomBurden = (dog.symptoms ?? [])
            .filter { calendar.isDate($0.date, inSameDayAs: dayStart) }
            .reduce(0.0) { $0 + Double($1.severity.numericValue) }

        // Missed daily medication doses (only onceDaily / twiceDaily active on `dayStart`).
        let dailyMeds = (dog.medications ?? []).filter { med in
            guard med.isActive,
                  med.frequency == .onceDaily || med.frequency == .twiceDaily else {
                return false
            }
            let start = calendar.startOfDay(for: med.startDate)
            if start > dayStart { return false }
            if let endDate = med.endDate, calendar.startOfDay(for: endDate) < dayStart {
                return false
            }
            return true
        }

        let missedMedDoses: Int?
        if dailyMeds.isEmpty {
            missedMedDoses = nil
        } else {
            var totalMissed = 0
            for med in dailyMeds {
                let expected = med.frequency.expectedDosesPerDay
                let logged = (med.doseLogs ?? []).filter {
                    calendar.isDate($0.administeredAt, inSameDayAs: dayStart)
                }.count
                totalMissed += max(0, expected - logged)
            }
            missedMedDoses = totalMissed
        }

        // Core logging coverage: fraction of {meal, water, walk, mood, potty} with >= 1 log.
        var covered = 0
        if !mealLogs.isEmpty { covered += 1 }
        if !waterLogs.isEmpty { covered += 1 }
        if !walkLogs.isEmpty { covered += 1 }
        if !moodLogs.isEmpty { covered += 1 }
        if !pottyLogs.isEmpty { covered += 1 }
        let loggingCoverage = Double(covered) / 5.0

        return DailyWellnessSnapshot(
            date: dayStart,
            mealCount: mealLogs.isEmpty ? nil : mealLogs.count,
            meanAppetitePercent: meanAppetite,
            foodGrams: totalFoodGrams,
            waterMl: totalWaterMl,
            waterLogCount: waterLogs.isEmpty ? nil : waterLogs.count,
            walkMinutes: totalWalkMinutes,
            walkCount: walkLogs.isEmpty ? nil : walkLogs.count,
            meanEnergy: meanEnergy,
            pottyCount: pottyLogs.isEmpty ? nil : pottyLogs.count,
            abnormalStoolFraction: abnormalStoolFraction,
            symptomBurden: symptomBurden,
            missedMedDoses: missedMedDoses,
            loggingCoverage: loggingCoverage
        )
    }

    // MARK: - Feature Extraction & Personal Baseline

    static func extract(
        dog: Dog,
        on date: Date = Date(),
        calendar: Calendar = .current
    ) -> WellnessFeatureExtraction {
        let dayStart = calendar.startOfDay(for: date)
        let endOfAssessmentDay = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? date
        let dogName = dog.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "your dog" : dog.name

        // Distinct logged days on or before assessment day (no future leakage).
        let historyDays: Set<Date> = Set(
            (dog.dailyLogs ?? [])
                .filter { $0.timestamp < endOfAssessmentDay }
                .map { calendar.startOfDay(for: $0.timestamp) }
        )
        let daysOfHistory = historyDays.count

        // Recent 48h window: yesterday and assessment day.
        let yesterdayStart = calendar.date(byAdding: .day, value: -1, to: dayStart) ?? dayStart
        let todaySnap = dailySnapshot(dog: dog, on: dayStart, calendar: calendar)
        let yesterdaySnap = dailySnapshot(dog: dog, on: yesterdayStart, calendar: calendar)

        // Baseline window: 28 days ending 2 days before assessment day (offsets -29 ... -2).
        var baselineSnaps: [DailyWellnessSnapshot] = []
        baselineSnaps.reserveCapacity(baselineWindowDays)
        for offset in 2..<(2 + baselineWindowDays) {
            if let d = calendar.date(byAdding: .day, value: -offset, to: dayStart) {
                baselineSnaps.append(dailySnapshot(dog: dog, on: d, calendar: calendar))
            }
        }

        func recentMean(_ selector: (DailyWellnessSnapshot) -> Double?) -> Double? {
            let vals = [yesterdaySnap, todaySnap].compactMap(selector).filter { $0.isFinite }
            guard !vals.isEmpty else { return nil }
            return vals.reduce(0.0, +) / Double(vals.count)
        }

        // Compute baseline stats with per-metric scale floors.
        let appetiteVals = baselineSnaps.compactMap { $0.meanAppetitePercent }
        let appetiteStats = robustStats(values: appetiteVals, minScale: 5.0)
        let appetiteRecent = recentMean { $0.meanAppetitePercent }
        let zAppetite = robustZ(recent: appetiteRecent, stats: appetiteStats)

        let mealVals = baselineSnaps.compactMap { $0.mealCount.map(Double.init) }
        let mealStats = robustStats(values: mealVals, minScale: 0.5)
        let mealRecent = recentMean { $0.mealCount.map(Double.init) }
        let zMeals = robustZ(recent: mealRecent, stats: mealStats)

        let waterVals = baselineSnaps.compactMap { $0.waterMl }
        let waterMedRaw = WellnessMath.median(waterVals) ?? 0.0
        let waterStats = robustStats(values: waterVals, minScale: max(50.0, waterMedRaw * 0.10))
        let waterRecent = recentMean { $0.waterMl }
        let zWater = robustZ(recent: waterRecent, stats: waterStats)

        let energyVals = baselineSnaps.compactMap { $0.meanEnergy }
        let energyStats = robustStats(values: energyVals, minScale: 0.5)
        let energyRecent = recentMean { $0.meanEnergy }
        let zEnergy = robustZ(recent: energyRecent, stats: energyStats)

        let walkVals = baselineSnaps.compactMap { $0.walkMinutes }
        let walkStats = robustStats(values: walkVals, minScale: 5.0)
        let walkRecent = recentMean { $0.walkMinutes }
        let zWalk = robustZ(recent: walkRecent, stats: walkStats)

        let pottyVals = baselineSnaps.compactMap { $0.pottyCount.map(Double.init) }
        let pottyStats = robustStats(values: pottyVals, minScale: 0.5)
        let pottyRecent = recentMean { $0.pottyCount.map(Double.init) }
        let zPotty = robustZ(recent: pottyRecent, stats: pottyStats)

        let stoolVals = baselineSnaps.compactMap { $0.abnormalStoolFraction }
        let stoolStats = robustStats(values: stoolVals, minScale: 0.1)
        let stoolRecent = recentMean { $0.abnormalStoolFraction }
        let zStool = robustZ(recent: stoolRecent, stats: stoolStats)

        // Optional display-only metric: food grams.
        let foodVals = baselineSnaps.compactMap { $0.foodGrams }
        let foodMedRaw = WellnessMath.median(foodVals) ?? 0.0
        let foodStats = robustStats(values: foodVals, minScale: max(15.0, foodMedRaw * 0.10))
        let foodRecent = recentMean { $0.foodGrams }
        let zFood = robustZ(recent: foodRecent, stats: foodStats)

        // Raw 48h event features.
        let symptomBurden48h = min(6.0, yesterdaySnap.symptomBurden + todaySnap.symptomBurden)
        let missedDoses48h = min(
            4.0,
            Double((yesterdaySnap.missedMedDoses ?? 0) + (todaySnap.missedMedDoses ?? 0))
        )

        // Directional feature vector (schema version 1).
        let featureVector: [Double] = [
            zAppetite.map { max(0.0, -$0) } ?? 0.0,
            zMeals.map { max(0.0, -$0) } ?? 0.0,
            zWater.map { abs($0) } ?? 0.0,
            zEnergy.map { max(0.0, -$0) } ?? 0.0,
            zWalk.map { max(0.0, -$0) } ?? 0.0,
            zPotty.map { abs($0) } ?? 0.0,
            zStool.map { max(0.0, $0) } ?? 0.0,
            symptomBurden48h,
            missedDoses48h
        ]

        // Human-readable explanations per feature.
        let featureDetails: [String] = [
            appetiteDetail(recent: appetiteRecent, stats: appetiteStats, dogName: dogName),
            mealCountDetail(recent: mealRecent, stats: mealStats, dogName: dogName),
            waterDetail(recent: waterRecent, stats: waterStats, dogName: dogName),
            energyDetail(recent: energyRecent, stats: energyStats, dogName: dogName),
            walkDetail(recent: walkRecent, stats: walkStats, dogName: dogName),
            pottyDetail(recent: pottyRecent, stats: pottyStats, dogName: dogName),
            stoolDetail(recent: stoolRecent, stats: stoolStats),
            symptomDetail(burden48h: symptomBurden48h),
            missedMedDetail(missed48h: missedDoses48h)
        ]

        // Data confidence built from recent coverage + baseline availability across the 7 baseline metrics.
        let availableZScores: [Double?] = [zAppetite, zMeals, zWater, zEnergy, zWalk, zPotty, zStool]
        let baselineAvailableCount = availableZScores.compactMap { $0 }.count
        let baselineAvailability = Double(baselineAvailableCount) / 7.0
        let recentCoverage = 0.5 * (yesterdaySnap.loggingCoverage + todaySnap.loggingCoverage)
        let dataConfidence = WellnessMath.clamp(0.45 * recentCoverage + 0.55 * baselineAvailability, min: 0.0, max: 1.0)

        let comparisons: [WellnessMetricComparison] = [
            WellnessMetricComparison(
                id: "appetite",
                label: "Appetite",
                unit: "%",
                baselineMedian: appetiteStats?.median,
                recent48h: appetiteRecent,
                robustZ: zAppetite,
                baselineDays: appetiteStats?.sampleCount ?? appetiteVals.count,
                icon: "fork.knife"
            ),
            WellnessMetricComparison(
                id: "meals",
                label: "Meals / day",
                unit: "",
                baselineMedian: mealStats?.median,
                recent48h: mealRecent,
                robustZ: zMeals,
                baselineDays: mealStats?.sampleCount ?? mealVals.count,
                icon: "tray.full"
            ),
            WellnessMetricComparison(
                id: "water",
                label: "Water / day",
                unit: "ml",
                baselineMedian: waterStats?.median,
                recent48h: waterRecent,
                robustZ: zWater,
                baselineDays: waterStats?.sampleCount ?? waterVals.count,
                icon: "drop.fill"
            ),
            WellnessMetricComparison(
                id: "energy",
                label: "Energy",
                unit: "/5",
                baselineMedian: energyStats?.median,
                recent48h: energyRecent,
                robustZ: zEnergy,
                baselineDays: energyStats?.sampleCount ?? energyVals.count,
                icon: "face.smiling.inverse"
            ),
            WellnessMetricComparison(
                id: "walk",
                label: "Walk / day",
                unit: "min",
                baselineMedian: walkStats?.median,
                recent48h: walkRecent,
                robustZ: zWalk,
                baselineDays: walkStats?.sampleCount ?? walkVals.count,
                icon: "figure.walk"
            ),
            WellnessMetricComparison(
                id: "potty",
                label: "Potty / day",
                unit: "",
                baselineMedian: pottyStats?.median,
                recent48h: pottyRecent,
                robustZ: zPotty,
                baselineDays: pottyStats?.sampleCount ?? pottyVals.count,
                icon: "leaf.circle.fill"
            ),
            WellnessMetricComparison(
                id: "stool",
                label: "Abnormal stool",
                unit: "%",
                baselineMedian: stoolStats.map { $0.median * 100.0 },
                recent48h: stoolRecent.map { $0 * 100.0 },
                robustZ: zStool,
                baselineDays: stoolStats?.sampleCount ?? stoolVals.count,
                icon: "exclamationmark.circle.fill"
            ),
            WellnessMetricComparison(
                id: "food",
                label: "Food served",
                unit: "g",
                baselineMedian: foodStats?.median,
                recent48h: foodRecent,
                robustZ: zFood,
                baselineDays: foodStats?.sampleCount ?? foodVals.count,
                icon: "scalemass.fill"
            )
        ]

        var loggingTips: [String] = []
        if appetiteStats == nil || appetiteRecent == nil {
            loggingTips.append("Log appetite % at meals to improve accuracy.")
        }
        if waterStats == nil || waterRecent == nil {
            loggingTips.append("Track water volume in ml, fl oz, or cups to catch hydration shifts.")
        }
        if energyStats == nil || energyRecent == nil {
            loggingTips.append("Add a quick mood & energy check-in each day.")
        }
        if walkStats == nil || walkRecent == nil {
            loggingTips.append("Include walk duration in minutes to build an activity baseline.")
        }
        if stoolStats == nil || stoolRecent == nil {
            loggingTips.append("Record stool quality during potty breaks for GI awareness.")
        }
        if loggingTips.isEmpty && dataConfidence < 0.85 {
            loggingTips.append("Log appetite % at meals and keep daily check-ins consistent to sharpen your baseline.")
        }

        return WellnessFeatureExtraction(
            date: dayStart,
            snapshot: todaySnap,
            featureVector: featureVector,
            featureDetails: featureDetails,
            dataConfidence: dataConfidence,
            daysOfHistory: daysOfHistory,
            baselineAvailableCount: baselineAvailableCount,
            comparisons: comparisons,
            loggingTips: loggingTips
        )
    }

    // MARK: - Explanation Formatters

    private static func appetiteDetail(recent: Double?, stats: RobustMetricStats?, dogName: String) -> String {
        guard let recent, let stats else { return "Not enough meal appetite logs yet" }
        let usual = stats.median
        guard usual > 0 else {
            return String(format: "Appetite averaging %.0f%%", recent)
        }
        let pctChange = Int((((usual - recent) / usual) * 100.0).rounded())
        if pctChange > 0 {
            return "Appetite \(pctChange)% below \(dogName)'s usual (\(Int(recent.rounded()))% vs \(Int(usual.rounded()))%)"
        }
        return "Appetite near usual (\(Int(recent.rounded()))% vs \(Int(usual.rounded()))%)"
    }

    private static func mealCountDetail(recent: Double?, stats: RobustMetricStats?, dogName: String) -> String {
        guard let recent, let stats else { return "Not enough meal count logs yet" }
        return String(format: "%.1f meals/day vs %@'s usual %.1f", recent, dogName, stats.median)
    }

    private static func waterDetail(recent: Double?, stats: RobustMetricStats?, dogName: String) -> String {
        guard let recent, let stats else { return "Not enough water volume logs yet" }
        let usual = stats.median
        guard usual > 0 else {
            return String(format: "Water averaging %.0f ml/day", recent)
        }
        let diff = recent - usual
        let pct = abs(Int(((diff / usual) * 100.0).rounded()))
        let direction = diff >= 0 ? "above" : "below"
        return "Water intake \(pct)% \(direction) \(dogName)'s usual (\(Int(recent.rounded())) vs \(Int(usual.rounded())) ml)"
    }

    private static func energyDetail(recent: Double?, stats: RobustMetricStats?, dogName: String) -> String {
        guard let recent, let stats else { return "Not enough mood & energy logs yet" }
        if recent < stats.median {
            return String(format: "Energy rating lower than usual (%.1f vs %.1f)", recent, stats.median)
        }
        return String(format: "Energy rating near %@'s usual (%.1f vs %.1f)", dogName, recent, stats.median)
    }

    private static func walkDetail(recent: Double?, stats: RobustMetricStats?, dogName: String) -> String {
        guard let recent, let stats else { return "Not enough walk duration logs yet" }
        let usual = stats.median
        guard usual > 0 else {
            return String(format: "Walks averaging %.0f min/day", recent)
        }
        let pctBelow = Int((((usual - recent) / usual) * 100.0).rounded())
        if pctBelow > 0 {
            return "Walk time \(pctBelow)% below \(dogName)'s usual (\(Int(recent.rounded())) vs \(Int(usual.rounded())) min/day)"
        }
        return "Walk time near usual (\(Int(recent.rounded())) vs \(Int(usual.rounded())) min/day)"
    }

    private static func pottyDetail(recent: Double?, stats: RobustMetricStats?, dogName: String) -> String {
        guard let recent, let stats else { return "Not enough potty frequency logs yet" }
        let direction = recent >= stats.median ? "more" : "fewer"
        return String(format: "Slightly %@ potty breaks than %@'s usual (%.1f vs %.1f/day)", direction, dogName, recent, stats.median)
    }

    private static func stoolDetail(recent: Double?, stats: RobustMetricStats?) -> String {
        guard let recent, let stats else { return "Not enough stool quality logs yet" }
        return "Abnormal stool rate \(Int((recent * 100.0).rounded()))% vs usual \(Int((stats.median * 100.0).rounded()))%"
    }

    private static func symptomDetail(burden48h: Double) -> String {
        if burden48h <= 0 { return "No symptoms logged in the last 48h" }
        return String(format: "Symptoms logged over the last 48h (severity score %.1f)", burden48h)
    }

    private static func missedMedDetail(missed48h: Double) -> String {
        let count = Int(missed48h.rounded())
        if count <= 0 { return "All scheduled daily medications logged" }
        return "\(count) missed scheduled dose\(count == 1 ? "" : "s") in the last 48h"
    }
}
