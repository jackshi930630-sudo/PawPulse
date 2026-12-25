import Foundation

enum SafetyFlagLevel: String, Codable, CaseIterable {
    case elevated
    case urgent

    var severityRank: Int {
        switch self {
        case .elevated: return 1
        case .urgent: return 2
        }
    }
}

struct SafetyFlag: Identifiable, Hashable {
    let id: String
    let level: SafetyFlagLevel
    let title: String
    let message: String
    let icon: String
}

/// Deterministic veterinary safety rules that ALWAYS override the ML model risk level.
/// All comparisons are breed- and size-independent (using the dog's own logged history).
enum WellnessSafetyRules {
    static func evaluate(
        dog: Dog,
        on date: Date = Date(),
        calendar: Calendar = .current
    ) -> [SafetyFlag] {
        var flags: [SafetyFlag] = []
        let dogName = dog.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Your dog" : dog.name
        let windowEnd = date
        let windowStart = date.addingTimeInterval(-24 * 3600)

        let recentLogs = (dog.dailyLogs ?? []).filter { log in
            log.timestamp >= windowStart && log.timestamp <= windowEnd
        }
        let recentSymptoms = (dog.symptoms ?? []).filter { entry in
            entry.date >= windowStart && entry.date <= windowEnd
        }

        // 1. No meals eating >0% for >= 24h while meals were logged (>= 2 meals with appetitePercent == 0).
        let recentMeals = recentLogs.filter { $0.type == .meal }
        if recentMeals.count >= 2 && recentMeals.allSatisfy({ $0.appetitePercent == 0 }) {
            flags.append(
                SafetyFlag(
                    id: "no-eating-24h",
                    level: .urgent,
                    title: "Hasn't eaten in 24h",
                    message: "Hasn't eaten in 24h — contact your vet.",
                    icon: "fork.knife.circle.fill"
                )
            )
        }

        // 2. Repeated loose/diarrhea stool (>= 3 in 24h) and/or vomiting symptom (>= 2 in 24h).
        let looseCount = recentLogs.filter { $0.type == .potty && $0.stoolQuality == .loose }.count
        let vomitCount = recentSymptoms.filter {
            $0.symptomName.localizedCaseInsensitiveContains("vomit")
        }.count

        if looseCount >= 3 && vomitCount >= 2 {
            flags.append(
                SafetyFlag(
                    id: "gi-vomiting-diarrhea",
                    level: .urgent,
                    title: "Repeated vomiting & diarrhea",
                    message: "\(vomitCount) vomiting logs and \(looseCount) loose/diarrhea logs in the last 24h — contact your vet promptly.",
                    icon: "exclamationmark.triangle.fill"
                )
            )
        } else if looseCount >= 3 {
            flags.append(
                SafetyFlag(
                    id: "repeated-diarrhea",
                    level: .elevated,
                    title: "Repeated diarrhea",
                    message: "\(looseCount) loose/diarrhea potty logs in the last 24h. Keep water available and check in with your vet if it continues.",
                    icon: "drop.triangle.fill"
                )
            )
        } else if vomitCount >= 2 {
            flags.append(
                SafetyFlag(
                    id: "repeated-vomiting",
                    level: .elevated,
                    title: "Repeated vomiting",
                    message: "Vomiting was logged \(vomitCount) times in the last 24h. Contact your vet for guidance.",
                    icon: "exclamationmark.bubble.fill"
                )
            )
        }

        // 3. Any active SymptomEntry with severity .severe.
        let activeSevere = (dog.symptoms ?? []).filter {
            !$0.isResolved && $0.severity == .severe && $0.date <= windowEnd
        }
        if !activeSevere.isEmpty {
            let names = activeSevere.prefix(2).map(\.symptomName).joined(separator: ", ")
            flags.append(
                SafetyFlag(
                    id: "active-severe-symptom",
                    level: .urgent,
                    title: "Severe symptom active",
                    message: "Active severe symptom logged (\(names)) — contact your vet right away.",
                    icon: "cross.case.fill"
                )
            )
        }

        // 4. Energy rating 1 on >= 2 logs within 24h.
        let veryLowEnergyCount = recentLogs.filter { $0.type == .mood && $0.rating == 1 }.count
        if veryLowEnergyCount >= 2 {
            flags.append(
                SafetyFlag(
                    id: "repeated-low-energy",
                    level: .elevated,
                    title: "Very low energy",
                    message: "Energy was rated 1/5 on \(veryLowEnergyCount) logs in the last 24h. Monitor \(dogName) closely and call your vet if lethargic.",
                    icon: "battery.0"
                )
            )
        }

        // 5. Unexplained weight loss >= 5% (elevated) or >= 10% (urgent) vs median weight 30–90 days ago.
        if let ninetyDaysAgo = calendar.date(byAdding: .day, value: -90, to: windowEnd),
           let thirtyDaysAgo = calendar.date(byAdding: .day, value: -30, to: windowEnd) {
            let eligibleWeights = (dog.weightEntries ?? []).filter { $0.date <= windowEnd && $0.weightKg > 0 }
            let referenceWeights = eligibleWeights
                .filter { $0.date >= ninetyDaysAgo && $0.date <= thirtyDaysAgo }
                .map(\.weightKg)
            let recentLatest = eligibleWeights
                .filter { $0.date > thirtyDaysAgo }
                .max { $0.date < $1.date }

            if let refMedian = WellnessMath.median(referenceWeights),
               refMedian > 0,
               let latest = recentLatest {
                let dropFraction = (refMedian - latest.weightKg) / refMedian
                let pctText = String(format: "%.1f%%", dropFraction * 100.0)
                if dropFraction >= 0.10 {
                    flags.append(
                        SafetyFlag(
                            id: "weight-loss-urgent",
                            level: .urgent,
                            title: "Significant weight loss",
                            message: "\(dogName) is down \(pctText) compared with the 30–90 day baseline — schedule a prompt vet check.",
                            icon: "scalemass.fill"
                        )
                    )
                } else if dropFraction >= 0.05 {
                    flags.append(
                        SafetyFlag(
                            id: "weight-loss-elevated",
                            level: .elevated,
                            title: "Noticeable weight loss",
                            message: "\(dogName) is down \(pctText) compared with the 30–90 day baseline. Consider checking in with your vet.",
                            icon: "scalemass.fill"
                        )
                    )
                }
            }
        }

        // 6. Water intake > 2x personal median for 2 consecutive logged days (recent window).
        let dayStart = calendar.startOfDay(for: windowEnd)
        var baselineWaterValues: [Double] = []
        for offset in 2..<(2 + WellnessFeatureExtractor.baselineWindowDays) {
            if let d = calendar.date(byAdding: .day, value: -offset, to: dayStart),
               let ml = WellnessFeatureExtractor.dailySnapshot(dog: dog, on: d, calendar: calendar).waterMl,
               ml > 0 {
                baselineWaterValues.append(ml)
            }
        }
        if baselineWaterValues.count >= WellnessFeatureExtractor.minBaselineLoggedDays,
           let medianWater = WellnessMath.median(baselineWaterValues),
           medianWater > 0 {
            // Check the 2 most recent days with logged water volume within [dayStart - 3d, dayStart].
            var recentLoggedWater: [(date: Date, ml: Double)] = []
            for offset in 0...3 {
                if let d = calendar.date(byAdding: .day, value: -offset, to: dayStart),
                   let ml = WellnessFeatureExtractor.dailySnapshot(dog: dog, on: d, calendar: calendar).waterMl,
                   ml > 0 {
                    recentLoggedWater.append((date: d, ml: ml))
                }
            }
            if recentLoggedWater.count >= 2 {
                let latestTwo = Array(recentLoggedWater.prefix(2))
                if latestTwo.allSatisfy({ $0.ml > medianWater * 2.0 }) {
                    flags.append(
                        SafetyFlag(
                            id: "high-water-intake-2d",
                            level: .elevated,
                            title: "Increased water intake",
                            message: "Water intake exceeded 2× \(dogName)'s usual median for 2 consecutive logged days. Worth mentioning to your vet.",
                            icon: "drop.fill"
                        )
                    )
                }
            }
        }

        // Present urgent flags first.
        return flags.sorted { $0.level.severityRank > $1.level.severityRank }
    }
}
