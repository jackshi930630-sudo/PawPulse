import Foundation
import SwiftData

enum WellnessRiskLevel: String, Codable, CaseIterable {
    case insufficientData
    case normal
    case watch
    case elevated
    case urgent

    var severityRank: Int {
        switch self {
        case .insufficientData: return 0
        case .normal: return 1
        case .watch: return 2
        case .elevated: return 3
        case .urgent: return 4
        }
    }

    var displayTitle: String {
        switch self {
        case .insufficientData: return "Learning"
        case .normal: return "Normal"
        case .watch: return "Watch"
        case .elevated: return "Elevated"
        case .urgent: return "Urgent"
        }
    }
}

struct WellnessFactor: Identifiable, Hashable {
    let id: String
    let title: String
    let detail: String
    let contribution: Double
    let icon: String
}

struct WellnessAssessment: Identifiable {
    let id: UUID
    let dogID: UUID
    let date: Date
    let riskScore: Double /* 0...100 */
    let level: WellnessRiskLevel
    let dataConfidence: Double
    let topFactors: [WellnessFactor]
    let safetyFlags: [SafetyFlag]
    let modelKind: String
    let featureVector: [Double]
    let headline: String
    let guidance: String
    let daysOfHistory: Int
}

@MainActor
enum WellnessEngine {
    static let disclaimerText = "PawPulse Insights is a heads-up, not a diagnosis. If you're worried, call your vet."
    static let minHistoryDaysForScore = 7
    static let minConfidenceForScore = 0.25
    static let feedbackSampleWeight = 3.0

    private enum ResolvedPredictor {
        case logistic(LogisticRegressionModel, kind: String)
        case mlp(TinyMLP)

        var modelKind: String {
            switch self {
            case .logistic(_, let kind): return kind
            case .mlp: return WellnessModelKind.mlp.rawValue
            }
        }

        func predictProbability(_ features: [Double]) -> Double {
            switch self {
            case .logistic(let model, _):
                return model.predictProbability(features)
            case .mlp(let model):
                return model.predictProbability(features)
            }
        }

        func contributions(_ features: [Double]) -> [Double] {
            switch self {
            case .logistic(let model, _):
                return model.contributions(features)
            case .mlp(let model):
                return model.inputAttributions(features)
            }
        }
    }

    // MARK: - Public API

    static func assess(
        dog: Dog,
        on date: Date = Date(),
        modelState: DogWellnessModelState?
    ) -> WellnessAssessment {
        let calendar = Calendar.current
        let extraction = WellnessFeatureExtractor.extract(dog: dog, on: date, calendar: calendar)
        let predictor = resolvePredictor(modelState: modelState)
        let probability = predictor.predictProbability(extraction.featureVector)
        let riskScore = WellnessMath.clamp(probability * 100.0, min: 0.0, max: 100.0)
        let contribs = predictor.contributions(extraction.featureVector)

        let safetyFlags = WellnessSafetyRules.evaluate(dog: dog, on: date, calendar: calendar)

        var level: WellnessRiskLevel
        if extraction.daysOfHistory < minHistoryDaysForScore || extraction.dataConfidence < minConfidenceForScore {
            level = .insufficientData
        } else if riskScore < 25.0 {
            level = .normal
        } else if riskScore < 50.0 {
            level = .watch
        } else if riskScore < 75.0 {
            level = .elevated
        } else {
            level = .urgent
        }

        // Safety rules ALWAYS raise the risk level to at least their level.
        for flag in safetyFlags {
            let flagRisk: WellnessRiskLevel = flag.level == .urgent ? .urgent : .elevated
            if flagRisk.severityRank > level.severityRank {
                level = flagRisk
            }
        }

        let topFactors = buildTopFactors(
            featureVector: extraction.featureVector,
            featureDetails: extraction.featureDetails,
            contributions: contribs
        )

        let headline = makeHeadline(for: dog, level: level, safetyFlags: safetyFlags)
        let guidance = makeGuidance(for: dog, level: level, daysOfHistory: extraction.daysOfHistory)

        return WellnessAssessment(
            id: UUID(),
            dogID: dog.id,
            date: extraction.date,
            riskScore: riskScore,
            level: level,
            dataConfidence: extraction.dataConfidence,
            topFactors: topFactors,
            safetyFlags: safetyFlags,
            modelKind: predictor.modelKind,
            featureVector: extraction.featureVector,
            headline: headline,
            guidance: guidance,
            daysOfHistory: extraction.daysOfHistory
        )
    }

    static func dailyScoreHistory(
        dog: Dog,
        days: Int,
        modelState: DogWellnessModelState?
    ) -> [(date: Date, score: Double)] {
        guard days > 0 else { return [] }
        let calendar = Calendar.current
        let now = Date()
        let todayStart = calendar.startOfDay(for: now)
        var results: [(date: Date, score: Double)] = []
        results.reserveCapacity(days)

        for offset in stride(from: days - 1, through: 0, by: -1) {
            guard let dayStart = calendar.date(byAdding: .day, value: -offset, to: todayStart) else {
                continue
            }
            let evalTime: Date
            if offset == 0 {
                evalTime = now
            } else {
                let nextDay = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
                evalTime = nextDay.addingTimeInterval(-1)
            }
            let assessment = assess(dog: dog, on: evalTime, modelState: modelState)
            results.append((date: dayStart, score: assessment.riskScore))
        }
        return results
    }

    @discardableResult
    static func retrain(
        dog: Dog,
        feedback: [WellnessFeedback],
        context: ModelContext
    ) -> DogWellnessModelState {
        let now = Date()
        let examples = buildTrainingExamples(dog: dog, feedback: feedback, on: now)
        let totalCount = examples.count
        let positiveCount = examples.filter { $0.label >= 0.5 }.count

        let existingStates = (try? context.fetch(FetchDescriptor<DogWellnessModelState>())) ?? []
        let state: DogWellnessModelState
        if let found = existingStates.first(where: { $0.dogID == dog.id }) {
            state = found
        } else {
            let created = DogWellnessModelState(dogID: dog.id)
            context.insert(created)
            state = created
        }

        state.featureSchemaVersion = WellnessMath.featureSchemaVersion
        state.trainingExampleCount = totalCount
        state.positiveExampleCount = positiveCount
        state.lastTrainedAt = now

        // Gate 1: Keep cold-start prior until >= 20 labeled examples with >= 3 positives.
        guard totalCount >= 20, positiveCount >= 3 else {
            state.modelKind = .prior
            state.parametersData = try? JSONEncoder().encode(LogisticRegressionModel.defaultPrior)
            state.validationLogLoss = nil
            try? context.save()
            return state
        }

        // Time-ordered train/validation split (last 25% held out).
        let valCount = max(1, Int((Double(totalCount) * 0.25).rounded()))
        let trainCount = max(1, totalCount - valCount)
        let trainExamples = Array(examples.prefix(trainCount))
        let valExamples = Array(examples.suffix(totalCount - trainCount))

        var logisticCandidate = LogisticRegressionModel.defaultPrior
        logisticCandidate.train(examples: trainExamples, prior: .defaultPrior)
        let logisticValProbs = valExamples.map { logisticCandidate.predictProbability($0.features) }
        let logisticValLoss = WellnessMath.meanWeightedLogLoss(probabilities: logisticValProbs, examples: valExamples)

        var logisticFinal = LogisticRegressionModel.defaultPrior
        logisticFinal.train(examples: examples, prior: .defaultPrior)

        var chosenKind: WellnessModelKind = .logistic
        var chosenData: Data? = try? JSONEncoder().encode(logisticFinal)
        var chosenValLoss: Double = logisticValLoss

        // Gate 2: Upgrade to TinyMLP only when >= 60 examples, >= 8 positives, and > 5% lower val log-loss.
        let trainHasBothClasses = trainExamples.contains { $0.label >= 0.5 } && trainExamples.contains { $0.label < 0.5 }
        if totalCount >= 60 && positiveCount >= 8 && trainHasBothClasses {
            var mlpCandidate = TinyMLP.randomInitialized(seed: 42)
            mlpCandidate.train(examples: trainExamples, seed: 42)
            let mlpValProbs = valExamples.map { mlpCandidate.predictProbability($0.features) }
            let mlpValLoss = WellnessMath.meanWeightedLogLoss(probabilities: mlpValProbs, examples: valExamples)

            if logisticValLoss > 0, mlpValLoss < logisticValLoss * 0.95 {
                var mlpFinal = TinyMLP.randomInitialized(seed: 42)
                mlpFinal.train(examples: examples, seed: 42)
                if let encodedMLP = try? JSONEncoder().encode(mlpFinal) {
                    chosenKind = .mlp
                    chosenData = encodedMLP
                    chosenValLoss = mlpValLoss
                }
            }
        }

        state.modelKind = chosenKind
        state.parametersData = chosenData
        state.validationLogLoss = chosenValLoss.isFinite ? chosenValLoss : nil
        try? context.save()
        return state
    }

    static func recordFeedback(
        for assessment: WellnessAssessment,
        wasUseful: Bool,
        note: String,
        context: ModelContext
    ) {
        let encodedFeatures = try? JSONEncoder().encode(assessment.featureVector)
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let entry = WellnessFeedback(
            dogID: assessment.dogID,
            createdAt: Date(),
            assessmentDate: Calendar.current.startOfDay(for: assessment.date),
            riskScore: assessment.riskScore,
            wasUseful: wasUseful,
            featureVectorData: encodedFeatures,
            note: trimmedNote
        )
        context.insert(entry)
        try? context.save()
    }

    // MARK: - Training Data (Weak Supervision + Feedback)

    /// Exposed internally for verification/testing of weak-supervision labels.
    static func buildTrainingExamples(
        dog: Dog,
        feedback: [WellnessFeedback],
        on referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> [WellnessTrainingExample] {
        let todayStart = calendar.startOfDay(for: referenceDate)

        // Event days: moderate+ symptoms or sick/emergency vet visits.
        var eventDays: Set<Date> = []
        for symptom in (dog.symptoms ?? []) where symptom.severity.numericValue >= SeverityLevel.moderate.numericValue {
            eventDays.insert(calendar.startOfDay(for: symptom.date))
        }
        for visit in (dog.vetVisits ?? []) where visit.visitType == .sickVisit || visit.visitType == .emergency {
            eventDays.insert(calendar.startOfDay(for: visit.date))
        }

        var examples: [WellnessTrainingExample] = []

        // Weak supervision over the past 180 days (oldest first).
        for offset in stride(from: 180, through: 1, by: -1) {
            guard let dayD = calendar.date(byAdding: .day, value: -offset, to: todayStart) else {
                continue
            }

            let isPositive = eventDays.contains { eventDay in
                let delta = calendar.dateComponents([.day], from: dayD, to: eventDay).day ?? 0
                return delta >= 1 && delta <= 3
            }

            let extraction = WellnessFeatureExtractor.extract(dog: dog, on: dayD, calendar: calendar)
            guard extraction.baselineAvailableCount >= 1 else { continue }

            if isPositive {
                examples.append(
                    WellnessTrainingExample(
                        features: extraction.featureVector,
                        label: 1.0,
                        weight: 1.0,
                        date: dayD
                    )
                )
            } else if offset >= 7 && extraction.snapshot.loggingCoverage >= 0.4 {
                let hasNearbyEvent = eventDays.contains { eventDay in
                    let delta = calendar.dateComponents([.day], from: dayD, to: eventDay).day ?? 999
                    return delta >= -7 && delta <= 7
                }
                if !hasNearbyEvent {
                    examples.append(
                        WellnessTrainingExample(
                            features: extraction.featureVector,
                            label: 0.0,
                            weight: 1.0,
                            date: dayD
                        )
                    )
                }
            }
        }

        // Explicit user feedback rows (3x weight).
        for item in feedback where item.dogID == dog.id {
            guard let vector = item.featureVector,
                  vector.count == WellnessMath.featureCount,
                  vector.allSatisfy({ $0.isFinite }) else {
                continue
            }
            examples.append(
                WellnessTrainingExample(
                    features: vector,
                    label: item.wasUseful ? 1.0 : 0.0,
                    weight: feedbackSampleWeight,
                    date: item.assessmentDate
                )
            )
        }

        return examples.sorted { $0.date < $1.date }
    }

    // MARK: - Helpers

    private static func resolvePredictor(modelState: DogWellnessModelState?) -> ResolvedPredictor {
        guard let state = modelState,
              state.featureSchemaVersion == WellnessMath.featureSchemaVersion,
              let data = state.parametersData else {
            return .logistic(.defaultPrior, kind: WellnessModelKind.prior.rawValue)
        }

        switch state.modelKind {
        case .mlp:
            if let mlp = try? JSONDecoder().decode(TinyMLP.self, from: data), mlp.isValid {
                return .mlp(mlp)
            }
        case .logistic:
            if let lr = try? JSONDecoder().decode(LogisticRegressionModel.self, from: data), lr.isValid {
                return .logistic(lr, kind: WellnessModelKind.logistic.rawValue)
            }
        case .prior:
            break
        }
        return .logistic(.defaultPrior, kind: WellnessModelKind.prior.rawValue)
    }

    private static func buildTopFactors(
        featureVector: [Double],
        featureDetails: [String],
        contributions: [Double]
    ) -> [WellnessFactor] {
        var factors: [WellnessFactor] = []
        for feature in WellnessFeatureIndex.allCases {
            let idx = feature.rawValue
            guard idx < featureVector.count,
                  idx < featureDetails.count,
                  idx < contributions.count else { continue }
            let val = featureVector[idx]
            let contrib = contributions[idx]
            guard val > 0.01, contrib > 0.02 else { continue }
            factors.append(
                WellnessFactor(
                    id: String(idx),
                    title: feature.title,
                    detail: featureDetails[idx],
                    contribution: contrib,
                    icon: feature.icon
                )
            )
        }
        return Array(factors.sorted { $0.contribution > $1.contribution }.prefix(5))
    }

    private static func makeHeadline(
        for dog: Dog,
        level: WellnessRiskLevel,
        safetyFlags: [SafetyFlag]
    ) -> String {
        let name = dog.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Your dog" : dog.name
        let pronoun: String
        switch dog.sex {
        case .male: pronoun = "his"
        case .female: pronoun = "her"
        case .unknown: pronoun = "their"
        }

        if let firstUrgent = safetyFlags.first(where: { $0.level == .urgent }) {
            return "\(name): \(firstUrgent.title)"
        }

        switch level {
        case .insufficientData:
            return "Getting to know \(name)'s routine"
        case .normal:
            return "\(name) seems like \(pronoun) usual self"
        case .watch:
            return "Keep an eye on \(name) today"
        case .elevated:
            return "\(name) is showing a few changes"
        case .urgent:
            return "Check in on \(name) right away"
        }
    }

    private static func makeGuidance(
        for dog: Dog,
        level: WellnessRiskLevel,
        daysOfHistory: Int
    ) -> String {
        let name = dog.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "your dog" : dog.name
        let lead: String
        switch level {
        case .insufficientData:
            let remaining = max(1, minHistoryDaysForScore - daysOfHistory)
            lead = "Log a few more daily meals, water, walks, energy, and potty breaks (\(remaining) more day\(remaining == 1 ? "" : "s") needed) so PawPulse can learn \(name)'s personal baseline."
        case .normal:
            lead = "Recent logs look steady compared to \(name)'s usual routine. Keep logging meals and energy to stay tuned in."
        case .watch:
            lead = "A couple of signals dipped slightly from \(name)'s usual pattern. Keep an eye on appetite, water intake, and bathroom habits today."
        case .elevated:
            lead = "Multiple changes or a safety rule stood out compared with \(name)'s baseline. Consider checking in with your vet if these continue."
        case .urgent:
            lead = "One or more urgent wellness signals appeared for \(name). Please contact your veterinarian promptly."
        }
        return "\(lead) \(disclaimerText)"
    }
}
